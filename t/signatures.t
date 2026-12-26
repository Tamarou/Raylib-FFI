#!/usr/bin/env perl
# ABOUTME: Checks each binding's argument count against the bundled raylib header.
# ABOUTME: Compares counts only; it does not check argument or return types.
use 5.36.3;
use Test::More;

sub slurp ($file) { local ( @ARGV, $/ ) = $file; <> }

my %arity;
my $header = slurp('docs/raylib.h');
while ( $header =~ /^RLAPI [^(]*?(\w+)\(([^)]*)\)/mg ) {
    my ( $name, $args ) = ( $1, $2 );
    $args =~ s{,\s*\.\.\.}{};    # Platypus binds only the fixed arguments
    $arity{$name} = $args eq 'void' ? 0 : scalar split /,/, $args;
}
cmp_ok scalar keys %arity, '>', 500, 'parsed the header';

my ($table) = slurp('lib/Raylib/FFI.pm') =~ /^my %functions = (\(.*?^\));/ms;
my %functions = eval $table or die "can't read the bindings: $@";

for my $name ( sort keys %functions ) {
    my $args = $functions{$name}[0];
    if ( !exists $arity{$name} ) { fail "$name is in raylib.h"; next }
    is scalar @$args, $arity{$name}, "$name argument count";
}

done_testing;
