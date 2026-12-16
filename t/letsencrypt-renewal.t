#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use FindBin;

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
	my $admin = 1;
	local *main::master_admin = sub { $admin };
	local *main::urlize = sub { $_[0] };
	local *main::unique = sub { my %seen; return grep { !$seen{$_}++ } @_; };
	do "$FindBin::Bin/../acme_renewals.pl" or die "$@ $!";
	my $info = main::acme_renewal_info();
	is($info->{'source'}, 'virtualmin', 'identifies Virtualmin requests');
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
	$admin = 0;
	ok(!main::acme_renewal_info(), 'non-master cannot access renewal details');
	is_deeply([main::list_acme_renewals()], [], 'non-master cannot list all certificates');
};

done_testing();
