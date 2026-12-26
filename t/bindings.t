#!/usr/bin/env perl
# ABOUTME: Calls bindings that work without a window and checks what they return.
# ABOUTME: Covers pointer, array and by-value struct arguments.
use 5.36.3;
use Test::More;
use File::Temp ();
use FFI::Platypus::Buffer qw(scalar_to_buffer);
use Raylib::FFI           qw(:all);

SetTraceLogLevel(7);    # LOG_NONE

sub v2 ( $x, $y ) { Raylib::FFI::Vector2D->new( x => $x, y => $y ) }
sub v3 ( $x, $y, $z ) {
    Raylib::FFI::Vector3D->new( x => $x, y => $y, z => $z );
}

sub color ( $r, $g, $b, $a = 127 ) {
    Raylib::FFI::Color->new( r => $r, g => $g, b => $b, a => $a );
}
sub rgb  ($color) { [ map { $color->$_ } qw(r g b) ] }
sub size ($image) { [ $image->width, $image->height ] }
sub xy   ($v)     { [ map { sprintf '%.3f', $_ } $v->x, $v->y ] }

subtest 'splines' => sub {
    my @p = ( v2( 0, 0 ), v2( 1, 2 ), v2( 3, 2 ), v2( 4, 0 ) );
    is_deeply xy( GetSplinePointLinear( @p[ 0, 3 ], 0.5 ) ),
      [ '2.000', '0.000' ], 'linear';
    is_deeply xy( GetSplinePointBasis( @p, 0.5 ) ), [ '2.000', '1.917' ],
      'basis';
    is_deeply xy( GetSplinePointCatmullRom( @p, 0.5 ) ),
      [ '2.000', '2.250' ], 'catmull-rom';
    is_deeply xy( GetSplinePointBezierQuad( @p[ 0, 1, 3 ], 0.5 ) ),
      [ '1.500', '1.000' ], 'quadratic bezier';
    is_deeply xy( GetSplinePointBezierCubic( @p, 0.5 ) ),
      [ '2.000', '1.500' ], 'cubic bezier';
};

subtest 'collisions' => sub {
    my $hit = v2( 0, 0 );
    ok CheckCollisionLines( v2( 0, 0 ), v2( 2, 2 ), v2( 0, 2 ), v2( 2, 0 ),
        $hit ), 'lines cross';
    is_deeply xy($hit), [ '1.000', '1.000' ], 'collision point is filled in';
    ok CheckCollisionSpheres( v3( 0, 0, 0 ), 1, v3( 1.5, 0, 0 ), 1 ),
      'spheres touch';
    ok !CheckCollisionSpheres( v3( 0, 0, 0 ), 1, v3( 5, 0, 0 ), 1 ),
      'spheres apart';
};

subtest 'image generation' => sub {
    my ( $from, $to ) = ( color( 10, 20, 30 ), color( 100, 110, 120 ) );
    my %image = (
        linear => GenImageGradientLinear( 6, 4, 0, $from, $to ),
        radial => GenImageGradientRadial( 6, 4, 0.5, $from, $to ),
        square => GenImageGradientSquare( 6, 4, 0.5, $from, $to ),
        perlin   => GenImagePerlinNoise( 6, 4, 1, 2, 1.5 ),
        cellular => GenImageCellular( 6, 4, 2 ),
        text     => GenImageText( 6, 4, 'abc' ),
    );
    is_deeply size( $image{$_} ), [ 6, 4 ], "$_ size" for sort keys %image;
    is_deeply rgb( GetImageColor( $image{linear}, 0, 0 ) ), [ 10, 20, 30 ],
      'linear gradient starts at the first color';
    UnloadImage($_) for values %image;
};

subtest 'image regions and palettes' => sub {
    my $image = GenImageColor( 8, 8, color( 1, 2, 3 ) );
    my $part  = ImageFromImage( $image,
        Raylib::FFI::Rectangle->new( x => 1, y => 1, width => 3, height => 2 )
    );
    is_deeply size($part), [ 3, 2 ], 'region size';

    ImageDrawPixel( $image, 4, 4, color( 9, 8, 7 ) );
    is_deeply [ map { rgb($_) } LoadImagePalette( $image, 16 ) ],
      [ [ 1, 2, 3 ], [ 9, 8, 7 ] ], 'palette is a list of colors';

    ImageDither( $image, 5, 6, 5, 0 );
    is $image->format, 3, 'dither changes the image in place (R5G6B5)';
    UnloadImage($_) for $image, $part;
};

subtest 'pixels' => sub {
    is GetPixelDataSize( 4, 4, 7 ), 64, '4x4 RGBA is 64 bytes';
    my $bytes = "\0" x 4;
    my ($ptr) = scalar_to_buffer($bytes);
    SetPixelColor( $ptr, color( 9, 8, 7, 6 ), 7 );
    is_deeply [ unpack 'C4', $bytes ], [ 9, 8, 7, 6 ], 'pixel written';
    is_deeply rgb( GetPixelColor( $ptr, 7 ) ), [ 9, 8, 7 ], 'pixel read';
};

subtest 'raw images' => sub {
    my $file = File::Temp->new( SUFFIX => '.raw' );
    binmode $file;
    print $file 'HEAD', pack 'C*', 1 .. 16;
    close $file;
    my $image = LoadImageRaw( "$file", 2, 2, 7, 4 );
    is_deeply size($image), [ 2, 2 ], 'size';
    is_deeply rgb( GetImageColor( $image, 0, 0 ) ), [ 1, 2, 3 ],
      'header skipped';
    UnloadImage($image);
};

subtest 'codepoints' => sub {
    is_deeply [ LoadCodepoints('abc') ], [ 97, 98, 99 ], 'list of codepoints';
    is_deeply [ LoadCodepoints('') ], [], 'empty text';
    is scalar( LoadCodepoints('abc') ), 3, 'count in scalar context';

    is CodepointToUTF8( 65, \my $bytes ), 'A', 'to UTF-8';
    is $bytes, 1, 'byte count is filled in';
};

subtest 'images change in place' => sub {
    my $image = GenImageColor( 4, 2, color( 1, 2, 3 ) );
    ImageDrawPixel( $image, 0, 0, color( 100, 0, 0 ) );
    ImageFlipHorizontal($image);
    is_deeply rgb( GetImageColor( $image, 3, 0 ) ), [ 100, 0, 0 ],
      'drawn on, then flipped';
    ImageResize( $image, 8, 6 );
    is_deeply size($image), [ 8, 6 ], 'resized';

    my @colors = LoadImageColors($image);
    is scalar @colors, 48, 'a color for every pixel';
    is_deeply [ map { rgb($_) } @colors[ 0, 7 ] ],
      [ map { rgb( GetImageColor( $image, $_, 0 ) ) } 0, 7 ], 'in order';
    UnloadImage($image);
};

subtest 'colors' => sub {
    my $hsv = ColorToHSV( color( 0, 255, 0, 255 ) );
    is_deeply [ map { sprintf '%.0f', $_ } $hsv->x, $hsv->y, $hsv->z ],
      [ 120, 1, 1 ], 'green in HSV';
    my $round = ColorFromNormalized( ColorNormalize( color( 255, 0, 51, 255 ) ) );
    is_deeply rgb($round), [ 255, 0, 51 ], 'normalized and back';
};

subtest 'points and polygons' => sub {
    ok CheckCollisionPointLine( v2( 5, 1 ), v2( 0, 0 ), v2( 10, 0 ), 2 ),
      'point near a line';
    my @square = ( v2( 0, 0 ), v2( 4, 0 ), v2( 4, 4 ), v2( 0, 4 ) );
    ok CheckCollisionPointPoly( v2( 2, 2 ), \@square ),  'inside';
    ok !CheckCollisionPointPoly( v2( 5, 2 ), \@square ), 'outside';
};

subtest 'bad points are refused before they reach raylib' => sub {
    my $color = color( 1, 2, 3 );
    my %call  = (
        CheckCollisionPointPoly => sub ($p) { CheckCollisionPointPoly( v2( 0, 0 ), $p ) },
        DrawLineStrip       => sub ($p) { DrawLineStrip( $p, $color ) },
        DrawTriangleFan     => sub ($p) { DrawTriangleFan( $p, $color ) },
        DrawTriangleStrip   => sub ($p) { DrawTriangleStrip( $p, $color ) },
        DrawTriangleStrip3D => sub ($p) { DrawTriangleStrip3D( $p, $color ) },
        DrawSplineLinear    => sub ($p) { DrawSplineLinear( $p, 1, $color ) },
        DrawSplineBasis     => sub ($p) { DrawSplineBasis( $p, 1, $color ) },
        DrawSplineCatmullRom => sub ($p) { DrawSplineCatmullRom( $p, 1, $color ) },
        DrawSplineBezierQuadratic =>
          sub ($p) { DrawSplineBezierQuadratic( $p, 1, $color ) },
        DrawSplineBezierCubic =>
          sub ($p) { DrawSplineBezierCubic( $p, 1, $color ) },
    );
    for my $name ( sort keys %call ) {
        my $class = $name =~ /3D/ ? 'Raylib::FFI::Vector3D' : 'Raylib::FFI::Vector2D';
        for my $bad ( 12345, [ [ 1, 2 ] ], [$color] ) {
            ok !eval { $call{$name}->($bad); 1 }, "$name refuses " . ( ref $bad || $bad );
            like $@, qr/^points must be an array of $class objects at \Q$0\E/, 'and says why';
        }
    }
    ok !eval { DrawLineStrip( [ v2( 0, 0 ) ], 1, $color ); 1 }, 'extra arguments';
    like $@, qr/^DrawLineStrip takes 2 arguments, not 3 at \Q$0\E/, 'and says why';
};

subtest 'model animations' => sub {
    is_deeply [ LoadModelAnimations('missing.iqm') ], [], 'none in a missing file';
};

subtest 'waves' => sub {
    my $samples = pack 's*', map { $_ * 1000 } 0 .. 9;
    my $wav = pack 'a4Va4a4VvvVVvva4V', 'RIFF', 36 + length $samples, 'WAVE',
      'fmt ', 16, 1, 1, 8000, 16000, 2, 16, 'data', length $samples;
    $wav .= $samples;
    my $wave = LoadWaveFromMemory( '.wav', $wav, length $wav );
    is $wave->frameCount, 10, 'loaded';
    WaveCrop( $wave, 2, 6 );
    is $wave->frameCount, 4, 'cropped in place';
    is_deeply [ map { sprintf '%.3f', $_ } LoadWaveSamples($wave) ],
      [qw(0.061 0.092 0.122 0.153)], 'list of samples';
    is scalar( LoadWaveSamples($wave) ), 4, 'count in scalar context';
    UnloadWave($wave);
};

done_testing;
