#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use FindBin;

our @waits;
BEGIN { *CORE::GLOBAL::sleep = sub { push(@waits, $_[0]); }; }

do "$FindBin::Bin/../feature-ssl.pl" or die "$@ $!";

my $day = 24 * 60 * 60;
local $main::config{'acme_renewal_max_days'};

# Use the 21-day default for a 90-day certificate.
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 90 * $day), 21 * $day,
	'90-day certificate uses a 21-day renewal window');

# A 64-day certificate keeps the 21-day window, which opens after 43 days.
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 64 * $day), 21 * $day,
	'64-day certificate uses a 21-day renewal window');

# Limit a large hidden override to the final third of the certificate lifetime.
$main::config{'acme_renewal_max_days'} = 60;
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 64 * $day), 64 * $day / 3,
	'64-day certificate limits a large global renewal window');

# A 45-day certificate uses a 15-day window, which opens after 30 days.
delete($main::config{'acme_renewal_max_days'});
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 45 * $day), 15 * $day,
	'45-day certificate uses a 15-day renewal window');

# Preserve a smaller hidden override because it opens renewal later.
$main::config{'acme_renewal_max_days'} = 7;
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 45 * $day), 7 * $day,
	'smaller global renewal window is preserved');

# A six-day certificate uses the final half of its lifetime for renewal.
delete($main::config{'acme_renewal_max_days'});
is(main::letsencrypt_renewal_before_seconds(
	1, 1 + 6 * $day), 3 * $day,
	'six-day certificate uses a three-day renewal window');

# Keep the hidden override if certificate dates cannot be compared.
$main::config{'acme_renewal_max_days'} = 9;
is(main::letsencrypt_renewal_before_seconds(undef, undef), 9 * $day,
	'missing certificate dates keep the global renewal window');

# Ignore a malformed hidden override and use the default.
$main::config{'acme_renewal_max_days'} = 'invalid';
is(main::letsencrypt_renewal_before_seconds(1, 1 + 90 * $day), 21 * $day,
	'invalid global renewal window uses the default');

# Treat zero as unset and use the default.
$main::config{'acme_renewal_max_days'} = 0;
is(main::letsencrypt_renewal_before_seconds(1, 1 + 90 * $day), 21 * $day,
	'zero global renewal window uses the default');

# Treat a zero value with leading zeroes as unset too.
$main::config{'acme_renewal_max_days'} = '000';
is(main::letsencrypt_renewal_before_seconds(1, 1 + 90 * $day), 21 * $day,
	'zero-padded global renewal window uses the default');

subtest 'the schedule includes only certificate owners with renewal enabled' => sub {
	local $main::module_root_directory = "$FindBin::Bin/..";
	do "$main::module_root_directory/virtual-server-lib-funcs.pl" or die "$@ $!";
	local %main::access = (domains => '*');
	local *main::urlize = sub { $_[0] };
	local *main::unique = sub { my %seen; return grep { !$seen{$_}++ } @_; };
	do "$FindBin::Bin/../acme_renewals.pl" or die "$@ $!";
	my $info = main::acme_renewal_info();
	is($info->{'source'}, 'virtualmin', 'identifies Virtualmin requests');
	ok($info->{'requests'}, 'master sees all Virtualmin attempts');
	ok(!exists($info->{'days_key'}), 'renewal schedules are read-only');
	local $main::config{'acme_renewal_max_days'} = 7;
	local *main::domain_has_ssl_cert = sub { 1 };
	local *main::parse_notafter_date = sub { $_[0] };
	local $main::gconfig{'webmin_email_to'} = 'admin@example.org';
	local *main::cert_info = sub {
		return {issuer_o => "Let's Encrypt", notbefore => 1, notafter => 1 + 90 * $day,
			cn => 'owner.example', alt => ['owner.example','*.owner.example','alias.example'],
			algo => 'ec', size => 256};
		};
	local *main::list_domains = sub {
		return ({id => 1, dom => 'owner.example', letsencrypt_renew => 1,
			 letsencrypt_ctype => 'rsa', letsencrypt_size => 4096,
			 letsencrypt_email => 1, letsencrypt_email_master => 1},
			{id => 2, dom => 'alias.example', letsencrypt_renew => 1, ssl_same => 1},
			{id => 3, dom => 'manual.example', letsencrypt_renew => 0},
			{id => 4, dom => 'paused.example', letsencrypt_renew => 1, disabled => 1},
			{id => 5, dom => 'silent.example', letsencrypt_renew => 1,
			 letsencrypt_email => 2, letsencrypt_email_master => 1});
		};
	my @jobs = main::list_acme_renewals();
	is($jobs[0]->{'link'}, 'cert_form.cgi?dom=1&mode=lets', 'module supplies the certificate link');
	is_deeply([map { $_->{'id'} } @jobs], [1,4,5], 'no shared or manual duplicates');
	is_deeply([@{$jobs[0]}{qw(algo size)}], ['ec',256], 'reports installed key, not future settings');
	is_deeply($jobs[0]->{'names'}, ['owner.example','*.owner.example','alias.example'],
		'certificate owner includes all names without repeating the common name');
	is_deeply([map { $_->{'renewal_email'} } @jobs], [qw(failure always never)],
		'renewal email follows the worker, including an unset preference');
	is_deeply([map { $_->{'email_master'} } @jobs], [1,0,0], 'admin copies only for enabled email');
	local $main::gconfig{'webmin_email_to'} = '';
	my ($owner) = main::list_acme_renewals();
	ok(!$owner->{'email_master'}, 'admin copy needs a configured recipient');
	is($jobs[0]->{'window'}, 7 * $day, 'same renewal window as automatic renewal');
	ok($jobs[1]->{'disabled'}, 'disabled domains marked separately');
	$main::gconfig{'webmin_email_to'} = 'admin@example.org';
	%main::access = (noconfig => 1, domains => '1 2', edit_ssl => 1);
	my $limited = main::acme_renewal_info();
	ok($limited && !$limited->{'requests'}, 'SSL editors see schedules without request history');
	my @visible = main::list_acme_renewals();
	is_deeply([map { $_->{'id'} } @visible], [1], 'only assigned certificate owners appear');
	ok(!$visible[0]->{'email_master'}, 'master notification details stay private');
	$main::access{'edit_ssl'} = 0;
	ok(!main::acme_renewal_info(), 'SSL permission required for the schedule');
	is_deeply([main::list_acme_renewals()], [], 'no certificate data without SSL permission');
};

subtest 'new domains use the shared wait and report both validation attempts' => sub {
	local *main::get_template = sub { return { ssl_key_size => 4096 }; };
	local *main::filter_ssl_wildcards = sub { $_[0] };
	local *main::foreign_require = sub { };
	local *main::public_html_dir = sub { '/fixture' };
	local *main::cert_info = sub { return {algo => 'rsa', size => 4096}; };
	local *main::is_acme_cert = sub { 1 };
	local *main::letsencrypt_is_ip_cert_identifier = sub { 0 };
	local *main::lock_file = sub { };
	local *main::unlock_file = sub { };
	local *main::disable_quotas = sub { };
	local *main::enable_quotas = sub { };
	local *main::extract_address_parts = sub { 'test@example.org' };
	local *main::get_global_from_address = sub { '' };
	local *main::domain_has_website = sub { 1 };
	local *main::clear_domain_dns_records_and_file = sub { };
	local *main::text = sub { 'failure' };
	local $webmin::acme_settings = {dns_wait => 60};
	my @attempts;
	local *webmin::request_letsencrypt_cert = sub {
		push(@attempts, [@_[4,7,13]]);
		return $_[4] eq 'dns' ? (1, 'issued') : (0, 'unreachable');
		};
	my ($ok) = main::request_domain_letsencrypt_cert({dns => 1}, ['new.example'],
		0, 4096, undef, 'ecdsa', undef, 0, 1);
	ok($ok, 'DNS fallback succeeds');
	is_deeply(\@waits, [60], 'initial web validation waits for the configured delay once');
	is_deeply(\@attempts, [['web','ecdsa','virtualmin'], ['dns','ecdsa','virtualmin']],
		'preserves domain key choice and identifies both attempts');
};
done_testing();
