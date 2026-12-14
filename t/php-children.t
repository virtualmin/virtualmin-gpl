#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use FindBin;
use Test::More;

local $INC{'./virtual-server-lib.pl'} = 1;
do "$FindBin::Bin/../php-lib.pl" or die $@ || $!;

# Stop the form after validation, before it applies any settings.
local *main::ReadParse = sub {};
local *main::licence_status = sub {};
local *main::error_setup = sub {};
local *main::get_domain = sub { return {}; };
local *main::can_edit_domain = sub { 1 };
local *main::can_edit_phpmode = sub { 1 };
local *main::can_edit_phpver = sub { 0 };
local *main::require_apache = sub {};
local *main::domain_has_website = sub { 'web' };
local *main::supported_php_modes = sub { 'fpm' };
local *main::domain_in = sub {};
local *main::ui_print_unbuffered_header = sub { die "accepted\n" };
local *main::error = sub { die "$_[0]\n" };
local *main::text = sub { $_[0] };
local $main::max_php_fcgid_children = 10;
local $main::text{'phpmode_echildren'} = 'count';
local $main::text{'phpmode_emaxtime'} = 'timeout';

# Submit both settings so either error must stop the entire save.
for my $case (
	['automatic count', 'accepted', children_def => 1, children => ''],
	['zero count', 'count', children => 0],
	['fractional count', 'count', children => '7.5'],
	['trailing newline', 'count', children => "7\n", nophpsanity_check => 1],
	['trailing text', 'count', children => '7x', nophpsanity_check => 1],
	['above maximum', 'phpmode_echildren2', children => 11],
	['override maximum', 'accepted', children => 11, nophpsanity_check => 1],
	['one second', 'accepted', maxtime => 1],
	['one day', 'accepted', maxtime => 86400],
	['over one day', 'timeout', maxtime => 86401],
	['trailing newline in timeout', 'timeout', maxtime => "30\n"],
	['zero timeout', 'timeout', maxtime => 0],
	['unlimited', 'accepted', maxtime_def => 1, maxtime => '']) {
	my ($label, $expected, %fields) = @$case;
	local %main::in = (mode => 'fpm', children_def => 0, children => 7,
			   maxtime_def => 0, maxtime => 30, %fields);
	do "$FindBin::Bin/../save_phpmode.cgi";
	is($@, "$expected\n", $label);
	}

# The shared writer also accepts zero to restore the automatic limit.
local *main::domain_has_website = sub { 'fixture' };
local *main::plugin_call = sub { 1 };
ok(save_domain_php_children({}, 0), 'accepts the automatic limit');
ok(save_domain_php_children({}, 7), 'accepts a process count');
ok(!save_domain_php_children({}, "7\n"), 'rejects trailing whitespace before dispatch');

done_testing();
