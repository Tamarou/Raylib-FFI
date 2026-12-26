#!/usr/bin/env perl
# ABOUTME: Checks the raylib key state functions that Raylib::Keyboard aliases.
# ABOUTME: Compares code refs, so it needs no window or key presses.
use 5.36.3;
use Test::More;
use Raylib::Keyboard;

my %alias = (
    key_down     => 'IsKeyDown',
    key_up       => 'IsKeyUp',
    key_released => 'IsKeyReleased',
    key_pressed  => 'GetKeyPressed',
);

for my $name ( sort keys %alias ) {
    is Raylib::Keyboard->can($name), Raylib::FFI->can( $alias{$name} ),
      "$name is $alias{$name}";
}

done_testing;
