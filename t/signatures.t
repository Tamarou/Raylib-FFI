#!/usr/bin/env perl
# ABOUTME: Checks each binding's argument and return types against raylib.h.
# ABOUTME: Reads the prototypes from the bundled header, docs/raylib.h.
use 5.36.3;
use Test::More;

sub slurp ($file) { local ( @ARGV, $/ ) = $file; <> }

# Reduce a C type and a Platypus type to a common name
my %same = (
    Vector2D  => 'Vector2',  Vector3D        => 'Vector3', Vector4D => 'Vector4',
    Texture2D => 'Texture',  TextureCubemap  => 'Texture', Camera3D => 'Camera',
    uint      => 'int',      RenderTexture2D => 'RenderTexture',
);

sub canonical ($type) {
    $type =~ s/\b(?:const|unsigned)\b//g;
    $type =~ s/^\s+|\s+$//g;
    return 'string'  if $type =~ /^(?:char \*|string)$/;
    return 'pointer' if $type =~ /\*|\[\]|^opaque$/;
    return $same{$type} // $type;
}

my ( %prototype, %points );
my $header = slurp('docs/raylib.h');
while ( $header =~ /^RLAPI ([^(]*?)(\w+)\(([^)]*)\)/mg ) {
    my ( $return, $name, $args ) = ( $1, $2, $3 );
    $args =~ s{,\s*\.\.\.}{};    # Platypus binds only the fixed arguments
    my @args = split m{,}, $args;
    ( $points{$name} ) = grep { $args[$_] =~ m{\*points$} } 0 .. $#args;
    my @types = $args eq 'void' ? () : map { s/\w+\s*$//r } split /,/, $args;
    $prototype{$name} = [ [ map { canonical($_) } @types ], canonical($return) ];
}
cmp_ok scalar keys %prototype, '>', 500, 'parsed the header';

my ($table) = slurp('lib/Raylib/FFI.pm') =~ /^my %functions = (\(.*?^\));/ms;
my %functions = eval $table or die "can't read the bindings: $@";

for my $name ( sort keys %functions ) {
    my ( $args, $return ) = $functions{$name}->@*;
    if ( !exists $prototype{$name} ) { fail "$name is in raylib.h"; next }
    is_deeply [ [ map { canonical($_) } @$args ], canonical( $return // '' ) ],
      $prototype{$name}, $name;

    # A typed pointer would be copied, and raylib could not free the copy
    is $return, 'opaque', "$name returns the address"
      if $prototype{$name}[1] eq 'pointer';

    # A typed pointer holds one struct, and warns when given a list of them
    is $args->[ $points{$name} ], 'opaque', "$name takes the address of its points"
      if defined $points{$name};
}

done_testing;
