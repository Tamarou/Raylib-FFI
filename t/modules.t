#!/usr/bin/env perl
# ABOUTME: Checks that every module in the distribution loads without warnings.
# ABOUTME: A binding that raylib doesn't provide warns at load time, so it fails here.
use 5.36.3;
use Test::More;

for my $module (qw(FFI App Color Keyboard Text Texture)) {
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, @_ };
    ok eval "require Raylib::$module; 1", "Raylib::$module loads" or diag $@;
    is_deeply \@warnings, [], "Raylib::$module loads without warnings";
}

done_testing;
