#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use FindBin;

do "$FindBin::Bin/../feature-web.pl" or die "$@ $!";
do "$FindBin::Bin/../feature-ssl.pl" or die "$@ $!";

# An IPv4-only website behind an external proxy with an IPv6 address.
my $d = { dom => 'example.test', web => 1, web_port => 80, dns => 0 };
my $vhost = { words => [ '192.0.2.1:80' ] };
local %main::config = (web => 1, dns => 1);
local *main::get_apache_virtual = sub { $vhost };
local *main::get_domain_php_mode = sub { 'mod_php' };
local *main::get_domain_cgi_mode = sub { 'none' };
local *main::public_html_dir = sub { '/home/example/public_html' };
local *apache::test_config = sub { undef };
local *apache::find_directive = sub { main::public_html_dir() };
local *apache::find_directive_struct = sub {
	return $_[0] eq 'Directory' ? ({ words => [ main::public_html_dir() ] }) : ();
	};
local *main::get_system_hostname = sub { 'server.example.test' };
local *main::to_ip6address = sub { $_[0] eq 'www.example.test' ? '2001:db8::1' : undef };
local *main::text = sub { $_[0] };
local *main::indexof = sub {
	my ($value, @values) = @_;
	for (0 .. $#values) { return $_ if $values[$_] eq $value; }
	return -1;
	};

is_deeply([main::validate_letsencrypt_config($d)], [],
	'External IPv6 does not block a certificate for an IPv4-only website');
is(main::validate_web($d), 'validate_ewebipv6',
	'Ordinary website validation still reports the IPv6 record');

my ($err) = main::validate_letsencrypt_config({ %$d, dns => 1 }, ['web']);
is($err->{'error'}, 'validate_ewebipv6',
	'Web validation still checks records managed by Virtualmin');

$d->{'ip6'} = '2001:db8::1';
($err) = main::validate_letsencrypt_config($d);
is($err->{'error'}, 'validate_ewebipv6virt',
	'Apache must still listen on the configured shared IPv6 address');
push(@{$vhost->{'words'}}, '[2001:db8::1]:80');
is_deeply([main::validate_letsencrypt_config($d)], [],
	'Apache accepts the configured shared IPv6 address');

done_testing();
