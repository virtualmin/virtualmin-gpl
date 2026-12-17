#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use FindBin;
use Test::More;

do "$FindBin::Bin/../feature-mysql.pl" or die $@ || $!;

# The owner also has a localhost account. The extra user only has '%'.
my $dom = { mysql_user => 'owner' };
my %hosts = (owner => ['%', 'localhost'], extra => ['%']);
my @changes;
local $main::mysql_user_size = 32;
local *main::require_mysql = sub {};
local *main::unique = sub { @_ };
local *main::get_mysql_user_allowed_hosts = sub { @{$hosts{$_[1]}} };
local *main::delete_mysql_db_grant = sub {
	push(@changes, defined($_[1]) ? "revoke $_[1] $_[2]\@$_[3]" : 'revoke all');
	};
local *main::create_mysql_db_grant = sub { push(@changes, "grant $_[2] $_[3]\@$_[1]") };

modify_mysql_database_user($dom, ['one'], ['one', 'two'], 'extra', 'extra');
is_deeply(\@changes, ['grant one extra@%', 'grant two extra@%'],
	  'adding a database uses only the wildcard account');

@changes = ();
$hosts{'extra'} = ['localhost', '127.0.0.1'];
modify_mysql_database_user($dom, ['one', 'two'], ['two'], 'extra', 'extra');
is_deeply(\@changes, ['revoke one extra@localhost', 'grant two extra@localhost',
		      'revoke one extra@127.0.0.1', 'grant two extra@127.0.0.1'],
	  'removing a database preserves both local accounts');

done_testing();
