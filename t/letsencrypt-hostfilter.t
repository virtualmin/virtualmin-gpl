#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use FindBin;

local $INC{'./virtual-server-lib.pl'} = 1;
local $main::module_root_directory = "$FindBin::Bin/..";
do "$main::module_root_directory/virtual-server-lib-funcs.pl" or die $@ || $!;
do "$main::module_root_directory/feature-ssl.pl" or die $@ || $!;

# Run the certificate form without Webmin or a live ACME provider.
local $main::config{'web'} = 1;
local $main::config{'dns_default_ip4'} = '192.0.2.53';
local $main::config{'dns_default_ip6'} = '2001:db8::53';
local *main::get_domain = sub { { dom => 'example.test', web => 1 } };
local %main::access = (domains => '*');
local *main::get_hostnames_for_ssl = sub { qw(example.test www.example.test) };
local *main::has_command = sub { $_[0] eq 'dig' };
local *main::error = sub { die "Unexpected error: $_[0]\n" };
local $main::first_print = local $main::second_print = sub {};
foreach my $func (qw(ReadParse error_setup get_domain_by domain_in text
		     ui_print_unbuffered_header domain_footer_link ui_print_footer
		     set_domain_envs making_changes reset_domain_envs foreign_require
		     check_ipaddress public_html_dir before_letsencrypt_website
		     get_all_domain_service_ssl_certs)) {
	no strict 'refs';
	*{$func} = sub {};
	}

# Capture the request with a missing www record and the given A and AAAA replies.
sub request
{
my ($mode, %answers) = @_;
local %main::in = (dom => 1, dname_def => 1, hostfilter => $mode);
local @main::dnames;
local *main::backquote_command = sub {
	my $type = $_[0] =~ /AAAA/ ? 'AAAA' : 'A';
	die "Unexpected $type lookup\n" unless exists $answers{$type};
	$? = 0;
	return ";; status: NXDOMAIN,\n" if $_[0] =~ /www/;
	# An IPv4-only server can still ask its IPv4 resolver for AAAA records.
	if ($answers{'ipv4_only'} && index($_[0], quotemeta($main::config{'dns_default_ip4'})) < 0) {
		$? = 9 << 8;
		return ";; no servers could be reached\n";
		}
	my $record = $answers{$type};
	return ";; status: SERVFAIL,\n" if !defined($record);
	my $out = ";; status: NOERROR,\n;example.test. IN $type\n\n";
	$out .= ";; ANSWER SECTION:\nexample.test. 60 IN $record\n" if $record;
	return $out.";; Query time: 1 msec\n";
	};
my $request;
local *main::request_domain_letsencrypt_cert = sub {
	$request = [ $_[7], @{$_[1]} ];
	die "requested\n";
	};
do "$main::module_root_directory/letsencrypt.cgi";
die $@ if ($@ && $@ ne "requested\n");
return $request;
}

my $apex = [0, 'example.test'];
is_deeply(request(0), [0, qw(example.test www.example.test)], 'Request every name');
is_deeply(request(2), [1, qw(example.test www.example.test)], 'Let the provider validate a subset');
is_deeply(request(1, A => 'A 192.0.2.1'), $apex, 'Skip unresolvable hostnames');
is_deeply(request(1, A => '', AAAA => 'AAAA 2001:db8::1'), $apex, 'Keep an IPv6-only name');
is_deeply(request(1, A => 'CNAME site.example.test.'), $apex, 'Keep a CNAME');
is(request(1, A => '', AAAA => ''), undef, 'No request when no names resolve');
is(request(1, A => '', AAAA => '', ipv4_only => 1), undef,
	'Skip names without addresses when the IPv6 resolver is unreachable');
is_deeply(request(1, A => '', AAAA => 'AAAA 2001:db8::1', ipv4_only => 1), $apex,
	'Keep an IPv6-only name found through the IPv4 resolver');
is_deeply(request(1, A => undef), $apex, 'Keep the name if the IPv4 lookup fails');
is_deeply(request(1, A => '', AAAA => undef), $apex, 'Keep the name if the IPv6 lookup fails');

done_testing();
