#!/usr/bin/perl
# api-access-account.pl(mode, fixture-file, [database])
# Runs fixture operations using the driver's mode-0600 JSON file.
# Requires a disposable VM. API_TEST_WEBMIN_ROOT overrides /usr/share/webmin.
# Modes: setup, catalog, make-alias, module-root, inspect, block-policy,
# unblock-policy, edition-info, seed-pro-grants, make-pro-alias,
# theme-authentic, theme-gray, clear-policy, restore-policy, inspect-options,
# seed-options-2fa, seed-options-hash, drift-options-quota, inspect-warning,
# database-defaults, overlapping-edit, accounts-only, restore-accounts-only,
# and cleanup.

use strict;
use warnings;
no warnings 'uninitialized';
use JSON::PP;
our (%access, %config, @features, $module_name, $module_config_directory,
     $module_root_directory, $virtualmin_pro);
# Allow the installed Webmin path to vary between disposable test VMs.
my $webmin_root = $ENV{'API_TEST_WEBMIN_ROOT'} || '/usr/share/webmin';
unshift(@INC, $webmin_root);
my ($mode, $file) = @ARGV;
# Load only the VM-local fixture file supplied by the test driver.
open(my $fh, '<', $file) or die "Cannot read fixture\n";
my $fixture = decode_json(do { local $/; <$fh> });
close($fh);
# Initialize the installed guest instance; this helper must not run locally.
$ENV{'WEBMIN_CONFIG'} = '/etc/webmin';
$ENV{'WEBMIN_VAR'} = '/var/webmin';
$main::no_acl_check = 1;
$0 = "$webmin_root/virtual-server/api-access-account.pl";
chdir("$webmin_root/virtual-server") or die $!;
require './virtual-server-lib.pl';
&require_acl();
my $policy_file = "$module_config_directory/$fixture->{user}.acl";
my $saved_policy = "$file.policy";
my $saved_config = "$file.config";
my $alias_file = "$fixture->{user}-acme-alias.pl";
my $pro_alias_file = "$fixture->{user}-create-alias.pl";

if ($mode eq 'setup') {
	# Use a temporary Webmin master credential to exercise the real admin UI.
	my $user = { name => $fixture->{admin},
		pass => &acl::encrypt_password($fixture->{admin_password}, '$6$fixture$'),
		modules => ['virtual-server'], nochange => 1 };
	&acl::get_user($user->{name}) && die 'Name clash';
	&acl::create_user($user);
	&save_module_acl({ noconfig => 0, domains => '*' }, $user->{name}, 'virtual-server', 1);
	&save_module_acl({ rpc => 0 }, $user->{name}, '', 1);
	# Distinct plans let the driver test allowed and forbidden selections.
	my $base = &get_default_plan();
	for my $name ('allowed', 'forbidden') {
		my $plan = { %$base, id => '', name => $fixture->{user}."-$name",
			featurelimits => 'unix dir webmin web mysql', quota => 131072,
			uquota => 65536, domslimit => 5, mailboxlimit => 3, dbslimit => 2 };
		&save_plan($plan);
		$fixture->{$name.'_plan'} = $plan->{id};
		}
	# Return generated plan IDs through the existing private fixture file.
	open($fh, '>', $file) or die $!;
	print $fh encode_json($fixture);
	close($fh);
	&reload_miniserv();
	}
elsif ($mode eq 'catalog') {
	# Return the current grant keys to check a saved all-commands selection.
	print encode_json([ map { $_->{'key'} } &list_api_access_commands() ]);
	}
elsif ($mode eq 'module-root') {
	# Return the configured module path for direct CLI tests.
	print "$module_root_directory\n";
	}
elsif ($mode eq 'edition-info') {
	# Pick an installed feature excluded by the fixture plan for the live test.
	my $plan = &get_plan($fixture->{'allowed_plan'});
	my ($excluded) = grep { $config{$_} &&
		!&api_access_contains($plan->{'featurelimits'}, $_) } @features;
	print encode_json({ pro => $virtualmin_pro ? 1 : 0,
		excluded_feature => $excluded,
		commands => [ &list_api_access_commands() ] });
	}
elsif ($mode eq 'overlapping-edit') {
	# Load the CLI before another administrator changes the description.
	&foreign_require('virtual-server');
	&foreign_require('virtual-server', 'api-account-cli.pl');
	system('virtualmin', 'modify-api-account', '--name', $fixture->{user},
	       '--desc', 'Concurrent edit') == 0 or die "Description update failed";
	# Disabling the account must preserve that newer description.
	&virtual_server::api_account_cli('modify', [ '--name', $fixture->{user},
	                                            '--disable' ]);
	}
elsif ($mode eq 'database-defaults') {
	# Read the new database's defaults through the domain's MySQL connection.
	my $d = &get_domain_by('dom', $fixture->{domain}) or die "Missing fixture domain";
	my $result = &execute_dom_sql($d, $ARGV[2],
		'select @@character_set_database, @@collation_database');
	print encode_json($result->{'data'}->[0]);
	}
elsif ($mode eq 'seed-pro-grants') {
	# Simulate a downgrade or hand-edited ACL on this fixture account only.
	my %a = &get_module_acl($fixture->{user}, $module_name);
	$a{'api_id'} || die "Missing fixture account";
	my @pro = map { $_->{'key'} } grep { $_->{'pro'} }
		&list_api_access_commands();
	$a{'api_commands'} = join(' ', &unique(split(/\s+/, $a{'api_commands'}), @pro));
	&save_module_acl(\%a, $fixture->{user}, $module_name, 1);
	}
elsif ($mode eq 'make-pro-alias' || $mode eq 'make-alias') {
	# Test copied aliases for commands with and without a Pro requirement.
	my ($original, $target) = $mode eq 'make-pro-alias' ?
		('create-domain.pl', $pro_alias_file) :
		('generate-acme-cert.pl', $alias_file);
	!-e $target || die "Alias fixture already exists";
	my $source = &read_file_contents($original);
	$source || die "Missing alias source";
	# Keep the POD title and contents so the copy shares the original
	# command's grant.
	open(my $alias, '>', $target) or die $!;
	print $alias $source;
	close($alias) or die $!;
	chmod(0755, $target) or die $!;
	}
elsif ($mode =~ /^theme-(authentic|gray)$/) {
	# Change only the temporary administrator's theme, never the server default.
	my $theme = "$1-theme";
	-d "$webmin_root/$theme" || die "Missing test theme $theme";
	my $admin = &acl::get_user($fixture->{admin});
	$admin || die "Missing fixture administrator";
	$admin->{theme} = $theme;
	&acl::modify_user($admin->{name}, $admin);
	}
elsif ($mode eq 'inspect') {
	# Return only the fields asserted by the tests, never saved passwords.
	# A directory at the ACL path represents the injected write failure.
	my %a = -d $policy_file ? () : &get_module_acl($fixture->{user}, 'virtual-server');
	my %g = &get_module_acl($fixture->{user}, '');
	my $d = &get_domain_by('dom', $fixture->{domain});
	my $outside = &get_domain_by('dom', $fixture->{outside});
	my $clone = &get_domain_by('dom', $fixture->{clone});
	my $account = &acl::get_user($fixture->{user});
	# Include saved ownership and limits for the driver's assertions.
	print encode_json({ api_id => $a{api_id}, noconfig => $a{noconfig},
		account_exists => $account ? 1 : 0,
		description => $account ? $account->{real} : undef,
		other_descriptions => scalar(grep {
			$_->{name} ne $fixture->{user} && $_->{real} =~ /\S/
			} &list_api_access_users()),
		account_locked => $account && $account->{pass} eq '!' ? 1 : 0,
		api_commands => $a{api_commands}, api_domains => $a{api_domains},
		api_template => $a{api_template}, api_plan => $a{api_plan},
		api_disabled => $a{api_disabled},
		rpc => $g{rpc}, api_only => $g{api_only},
		outside_id => $outside ? $outside->{id} : undef,
		clone_owner => $clone ? $clone->{api_owner} : undef,
		domain => $d ? { map { $_ => $d->{$_} }
			qw(id dom user api_owner plan template quota uquota) } : undef,
		unix_user => scalar(getpwnam($fixture->{user})) });
	}
elsif ($mode eq 'seed-options-hash') {
	# Keep the imported password hash inside the guest credential file.
	$fixture->{'import_hash'} = &acl::encrypt_password(
		$fixture->{'domain_password'}, '$6$optionfixture$');
	$fixture->{'import_hash'} =~ /^\$6\$/ || die "Missing SHA-512 crypt support";
	open($fh, '>', $file) or die $!;
	print $fh encode_json($fixture);
	close($fh) or die $!;
	}
elsif ($mode eq 'drift-options-quota') {
	# Alter only the generated user's filesystem quota, preserving its cache.
	my $d = &get_domain_by('dom', $fixture->{'domain'});
	$d && &has_home_quotas() || die "Missing fixture domain or quota support";
	my ($u) = grep { &remove_userdom($_->{'user'}, $d) eq 'quotaprobe' }
		&list_domain_users($d, 1, 1, 0, 1);
	$u && !$u->{'noquota'} || die "Missing quota fixture user";
	&set_user_quotas($u->{'user'}, 1024, $d);
	}
elsif ($mode eq 'inspect-options' || $mode eq 'seed-options-2fa') {
	# Inspect only fixture domains and seed 2FA only on their Webmin logins.
	my %state;
	foreach my $kind ('domain', 'outside') {
		my $d = &get_domain_by('dom', $fixture->{$kind});
		$d && $d->{'webmin'} || die "Missing fixture domain $kind";
		my $u = &acl::get_user($d->{'user'});
		$u || die "Missing fixture domain login";
		if ($mode eq 'seed-options-2fa') {
			# The generated fixture secret stays on this disposable guest.
			$u->{'twofactor_provider'} = 'totp';
			$u->{'twofactor_id'} = &acl::generate_random_id();
			&acl::modify_user($u->{'name'}, $u);
			}
		$state{$kind} = { map { $_ => $d->{$_} }
			qw(id dom user home quota uquota bw_limit bw_no_disable protected) };
		$state{$kind}->{'twofactor'} = $u->{'twofactor_provider'} ? 1 : 0;
		# Report quota values and hash checks, never the stored hashes themselves.
		$state{$kind}->{'users'} = { map {
			my $mailuser = $_;
			my $name = &remove_userdom($mailuser->{'user'}, $d);
			($name, { (map { $_ => $mailuser->{$_} }
				qw(user quota quota_cache)),
				'hash_matches' => $fixture->{'import_hash'} &&
					$mailuser->{'pass'} eq $fixture->{'import_hash'} ? 1 : 0,
				'password_matches' => $fixture->{'import_hash'} &&
					crypt($fixture->{'domain_password'}, $mailuser->{'pass'}) eq
					$mailuser->{'pass'} ? 1 : 0 })
			} &list_domain_users($d, 1, 1, 0, 1) };
		}
	# Check the API account's role without exposing credentials or ACL data.
	local %access = &get_module_acl($fixture->{user}, $module_name);
	$state{'master'} = &master_admin() ? 1 : 0;
	print encode_json(\%state);
	}
elsif ($mode eq 'inspect-warning') {
	# Return only the tested pool setting and a password comparison result.
	my $d = &get_domain_by('dom', $fixture->{'domain'});
	$d || die "Missing fixture domain";
	&require_useradmin();
	my ($user) = grep { $_->{'user'} eq $d->{'user'} }
		&useradmin::list_users();
	$user || die "Missing fixture Unix user";
	# Keep the password and its stored hash inside this guest process.
	my $matches = defined($fixture->{'file_password'}) &&
		crypt($fixture->{'file_password'}, $user->{'pass'}) eq $user->{'pass'};
	print encode_json({ file_password_matches => $matches ? 1 : 0,
		php_admin_memory =>
		&get_php_fpm_config_value($d, 'php_admin_value[memory_limit]') });
	}
elsif ($mode eq 'clear-policy') {
	# Remove only the fixture's module policy while retaining its login.
	my %policy = &get_module_acl($fixture->{user}, $module_name);
	$policy{'api_id'} && !-e $saved_policy || die "Cannot save fixture policy";
	open(my $saved, '>', $saved_policy) or die $!;
	chmod(0600, $saved_policy) or die $!;
	print $saved encode_json(\%policy);
	close($saved) or die $!;
	&save_module_acl({}, $fixture->{user}, $module_name, 1);
	}
elsif ($mode eq 'restore-policy') {
	# Restore the policy saved before the missing-policy request.
	local *SAVED;
	&open_readfile(\*SAVED, $saved_policy) or die $!;
	my $policy = decode_json(do { local $/; <SAVED> });
	close(SAVED);
	&save_module_acl($policy, $fixture->{user}, $module_name, 1);
	unlink($saved_policy) or die $!;
	}
elsif ($mode eq 'accounts-only') {
	# Save the current setting, then limit remote.cgi to API accounts.
	!-e $saved_config || die "Option fixture already exists";
	open(my $saved, '>', $saved_config) or die $!;
	print $saved encode_json({ value => $config{'api_accounts_only'} });
	close($saved) or die $!;
	&save_module_config_keys({ 'api_accounts_only' => 1 });
	}
elsif ($mode eq 'restore-accounts-only') {
	# Put back the saved setting, removing the key if it was unset.
	&restore_accounts_only();
	}
elsif ($mode eq 'block-policy') {
	# Force a real file-backed ACL write failure for this new fixture only.
	my $account = &acl::get_user($fixture->{user});
	!$account && !-e $policy_file || die "Fixture already exists";
	mkdir($policy_file) || die "Cannot block fixture policy: $!";
	}
elsif ($mode eq 'unblock-policy') {
	# Remove the fault and any locked account left by the failed creation.
	rmdir($policy_file) || die "Cannot unblock fixture policy: $!";
	my $account = &acl::get_user($fixture->{user});
	# Creation may have failed before a login was saved.
	&acl::delete_user($fixture->{user}) if ($account);
	&reload_miniserv();
	}
elsif ($mode eq 'cleanup') {
	# The driver handles domain deletion through the administrator API.
	unlink($saved_policy) or die $! if (-e $saved_policy);
	# Undo an option change left by an interrupted test.
	&restore_accounts_only() if (-e $saved_config);
	# Remove test aliases only if their setup steps completed.
	unlink($alias_file) or die $! if (-e $alias_file);
	unlink($pro_alias_file) or die $! if (-e $pro_alias_file);
	# Remove the directory left by an interrupted write-failure test.
	rmdir($policy_file) || die "Cannot remove fixture fault: $!" if (-d $policy_file);
	# Delete only fixture logins; leave other accounts unchanged.
	my %names = map { $_->{name} => 1 } &acl::list_users();
	for my $name ($fixture->{user}, $fixture->{admin}) {
		# Setup may have failed before creating both accounts.
		&acl::delete_user($name) if ($names{$name});
		}
	# Check plan names as well as IDs before removing fixture data.
	for my $kind ('allowed', 'forbidden') {
		my $p = &get_plan($fixture->{$kind.'_plan'});
		&delete_plan($p) if ($p && $p->{name} eq $fixture->{user}."-$kind");
		}
	&reload_miniserv();
	# Domain cleanup runs first; report anything left instead of hiding it.
	my @left = grep { &get_domain_by('dom', $_) }
		($fixture->{domain}, $fixture->{outside}, $fixture->{clone},
		 $fixture->{user}.'-blocked.example.test');
	die "Fixture domains remain: ".join(', ', @left)."\n" if (@left);
	}
else {
	# Reject unknown operations instead of leaving ambiguous fixture state.
	die "Unknown fixture operation\n";
	}

# restore_accounts_only()
# Restores the remote API option saved by the accounts-only mode.
sub restore_accounts_only
{
local *SAVED;
&open_readfile(\*SAVED, $saved_config) or die $!;
my $saved = decode_json(do { local $/; <SAVED> });
close(SAVED);
if (defined($saved->{'value'})) {
	# Put back the value the system had before the test.
	&save_module_config_keys({ 'api_accounts_only' => $saved->{'value'} });
	}
else {
	# The key was unset before the test.
	&save_module_config_keys({ }, [ 'api_accounts_only' ]);
	}
unlink($saved_config) or die $!;
}
