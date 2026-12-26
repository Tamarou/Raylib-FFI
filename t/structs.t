#!/usr/bin/env perl
# ABOUTME: Checks struct sizes and nested fields against the layouts in raylib.h.
# ABOUTME: Passes structs through raylib functions that work without a window.
use 5.36.3;
use Test::More;
use Config;
use Raylib::FFI qw(:all);

SetTraceLogLevel(7);    # LOG_NONE

sub v2 ( $x, $y ) { Raylib::FFI::Vector2D->new( x => $x, y => $y ) }

sub v3 ( $x, $y, $z ) {
    Raylib::FFI::Vector3D->new( x => $x, y => $y, z => $z );
}
sub near ($v) {
    [ map { sprintf( '%.3f', $_ ) + 0 } map { $v->$_ } grep { $v->can($_) }
          qw(x y z) ];
}

subtest 'sizes' => sub {
    plan skip_all => 'sizes are for 64-bit pointers' if $Config{ptrsize} != 8;
    my %size = (
        Vector2D       => 8,   Vector3D            => 12, Vector4D     => 16,
        Matrix         => 64,  Color               => 4,  Rectangle    => 16,
        Image          => 24,  Texture             => 20, RenderTexture => 44,
        NPatchInfo     => 36,  GlyphInfo           => 40, Font         => 48,
        Camera3D       => 44,  Camera2D            => 24, Mesh         => 120,
        Shader         => 16,  MaterialMap         => 28, Material     => 40,
        Transform      => 40,  BoneInfo            => 36, Model        => 120,
        ModelAnimation => 56,  Ray                 => 24, RayCollision => 32,
        BoundingBox    => 24,  Wave                => 24, AudioStream  => 32,
        Sound          => 40,  Music               => 56, VrDeviceInfo => 60,
        VrStereoConfig => 304, FilePathList        => 16,
        AutomationEvent => 24, AutomationEventList => 16,
    );
    is "Raylib::FFI::$_"->_ffi_record_size, $size{$_}, $_ for sort keys %size;
};

subtest 'nested fields' => sub {
    my $ray = Raylib::FFI::Ray->new(
        position  => v3( 1, 2, 3 ),
        direction => v3( 0, 0, 1 ),
    );
    isa_ok $ray->position, 'Raylib::FFI::Vector3D';
    is_deeply near( $ray->position ),  [ 1, 2, 3 ], 'first field';
    is_deeply near( $ray->direction ), [ 0, 0, 1 ], 'second field';
    $ray->position( v3( 7, 8, 9 ) );
    is_deeply near( $ray->position ),  [ 7, 8, 9 ], 'field is replaced';
    is_deeply near( $ray->direction ), [ 0, 0, 1 ], 'neighbour is untouched';
    ok !eval { $ray->position( v2( 1, 2 ) ); 1 }, 'wrong struct is refused';
    like $@, qr/position must be a Raylib::FFI::Vector3D/, 'and says why';
};

subtest 'colors are unsigned' => sub {
    my $color = Raylib::FFI::Color->new( r => 255, g => 200, b => 0, a => 255 );
    is_deeply [ map { $color->$_ } qw(r g b a) ], [ 255, 200, 0, 255 ],
      'read back as written';
};

subtest 'cameras' => sub {
    my $camera = Raylib::FFI::Camera3D->new(
        position   => v3( 0, 0, 10 ),
        target     => v3( 0, 0, 0 ),
        up         => v3( 0, 1, 0 ),
        fovy       => 90,
        projection => 0,
    );
    is_deeply near( GetWorldToScreenEx( v3( 0, 0, 0 ), $camera, 200, 100 ) ),
      [ 100, 50 ], 'the target is in the middle of the screen';
    is_deeply near( GetWorldToScreenEx( v3( 0, 10, 0 ), $camera, 200, 100 ) ),
      [ 100, 0 ], 'the field of view is used';

    my $ray = GetScreenToWorldRayEx( v2( 100, 50 ), $camera, 200, 100 );
    is_deeply near( $ray->position ),  [ 0, 0, 10 ], 'ray starts at the camera';
    is_deeply near( $ray->direction ), [ 0, 0, -1 ], 'ray points at the target';

    my $flat = Raylib::FFI::Camera2D->new(
        offset => v2( 5, 6 ), target => v2( 1, 1 ), zoom => 2
    );
    is_deeply near( GetWorldToScreen2D( v2( 2, 3 ), $flat ) ), [ 7, 10 ],
      '2D camera';
};

subtest 'ray collisions' => sub {
    my $ray = Raylib::FFI::Ray->new(
        position  => v3( 0, 0, 10 ),
        direction => v3( 0, 0, -1 ),
    );
    my $hit = GetRayCollisionSphere( $ray, v3( 0, 0, 0 ), 2 );
    ok $hit->hit, 'hits the sphere';
    is sprintf( '%.3f', $hit->distance ), '8.000', 'distance';
    is_deeply near( $hit->point ),  [ 0, 0, 2 ], 'point';
    is_deeply near( $hit->normal ), [ 0, 0, 1 ], 'normal';

    my $box = Raylib::FFI::BoundingBox->new(
        min => v3( -1, -1, -1 ), max => v3( 1, 1, 1 )
    );
    is sprintf( '%.3f', GetRayCollisionBox( $ray, $box )->distance ), '9.000',
      'distance to a box';
};

subtest 'names are fixed-size strings' => sub {
    my $bone = Raylib::FFI::BoneInfo->new( name => 'spine', parent => 3 );
    is $bone->parent, 3, 'parent';
    is $bone->name =~ s/\0+\z//r, 'spine', 'name';
};

done_testing;
