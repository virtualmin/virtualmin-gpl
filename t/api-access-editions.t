#!/usr/bin/perl
# Test GPL and Pro rules with the shared save service and in-memory accounts.
use strict;
use warnings;
use Test::More;
use FindBin;
our (%text, %access, $virtualmin_pro, %api_account_pro_features,
     @api_access_commands, $api_access_commands_loaded, $api_access_command,
     $module_name, $locked, %users, %policies, $writes);
# Use the real permission and save helpers without initializing Webmin.
do "$FindBin::Bin/../security-lib.pl" or die $@ || $!;
do "$FindBin::Bin/../commands-lib.pl" or die $@ || $!;
do "$FindBin::Bin/../api-access-lib.pl" or die $@ || $!;
# Load only the CLI parameter builder, without its root guard or initialization.
open(my $cli, '<', "$FindBin::Bin/../api-account-cli.pl") or die $!;
my $source = do { local $/; <$cli> };
close($cli);
$source =~ /(sub api_account_cli_params\n.*?)(?=\n# list_api_accounts_cli)/s
    or die 'Missing CLI parameter builder';
eval $1;
# Stop if the extracted builder cannot be compiled into this test package.
die $@ if $@;
# Use the shipped messages so errors match the UI and HTTP API.
open(my $lang, '<', "$FindBin::Bin/../lang/en") or die $!;
while (<$lang>) {
    chomp;
    $text{$1} = $2 if /^(apiaccess_\w+)=(.*)$/;
}
close($lang);
# A fixed catalog tests canonical names and aliases without scanning providers.
$module_name = 'virtual-server';
my @gated = qw(create-domain clone-domain disable-domain enable-domain);
my @free = qw(modify-domain rename-domain create-user list-users list-domains run-api-command);
@api_access_commands = map { { name => $_, key => "$module_name:$_",
    pro => exists($api_account_pro_features{$_}), scoped => 1,
    aliases => [ $_, "alias-$_" ] } } (@gated, @free);
push @api_access_commands, { name => 'create-domain-jail',
    key => "$module_name:create-domain-jail", parent => "$module_name:create-domain",
    pro => 1, virtual => 1 };
$api_access_commands_loaded = 1;

# text(key, [values...]): expand a language key without loading Webmin.
sub text {
    my ($key, @values) = @_;
    my $message = $text{$key};
    $message =~ s/\$(\d+)/$values[$1-1]/ge;
    return $message;
}
# master_admin(): use the role from the saved module ACL.
sub master_admin { return !$access{noconfig}; }
# require_acl(): use the stubs below instead of Webmin's user module.
sub require_acl { }
# read_file(path, &config): the fixture has no global Webmin settings.
sub read_file { return 1; }
# obtain_lock_webmin(): mark the simulated lock held for write assertions.
sub obtain_lock_webmin { $locked = 1; }
# release_lock_webmin(): mark the lock released so failures can be checked too.
sub release_lock_webmin { $locked = 0; }
# reload_miniserv(): keep account tests from touching a running server.
sub reload_miniserv { }
# webmin_log(action, type, name, &details): suppress system audit writes.
sub webmin_log { }
# get_miniserv_config(&config): leave sessions disabled in the fixture.
sub get_miniserv_config { }
# list_feature_plugins(): build ACLs without installed plugins.
sub list_feature_plugins { return (); }
# unique([values...]): deduplicate grant keys while preserving selection order.
sub unique { my %seen; return grep { !$seen{$_}++ } @_; }
# trim(value): match Webmin's whitespace helper without loading its config.
sub trim { my ($s) = @_; $s =~ s/^\s+//; $s =~ s/\s+$//; return $s; }
# list_domains(): provide no targets, including for batch authorization checks.
sub list_domains { return (); }
# list_templates(): provide the template accepted by creation validation.
sub list_templates { return ({ id => 0, name => 'Default' }); }
# list_plans(): provide the plan accepted by creation validation.
sub list_plans { return ({ id => 1, name => 'Default' }); }
# get_default_plan(): use the fixture's only plan for new accounts.
sub get_default_plan { return { id => 1 }; }
# get_init_template(subdomain): use template 0 regardless of server type.
sub get_init_template { return 0; }
# acl::list_users(): expose only the in-memory accounts created by this test.
sub acl::list_users { return values %users; }
# acl::get_user(name): resolve one account without reading Webmin's user store.
sub acl::get_user { return $users{$_[0]}; }
# acl::generate_random_id(): return a fixed fixture ID instead of using entropy.
sub acl::generate_random_id { return 'fixture-identity'; }
# acl::check_password_restrictions(name, password): accept fixture passwords.
sub acl::check_password_restrictions { return undef; }
# acl::encrypt_password(password, salt): return a fake SHA-512 hash.
sub acl::encrypt_password { return '$6$fixture-hash'; }
# get_module_acl(name, module): return a copy of the in-memory policy.
sub get_module_acl { return %{$policies{$_[0]}{$_[1]} || {}}; }
# save_module_acl(&acl, name, module, [replace]): store a policy under lock.
# The optional replace flag is ignored; this stub always replaces the saved ACL.
sub save_module_acl {
    die 'Unlocked write' unless $locked;
    $policies{$_[1]}{$_[2]} = { %{$_[0]} };
    $writes++;
}
# acl::create_user(&user): record a new fixture without touching system users.
sub acl::create_user { $users{$_[0]->{name}} = { %{$_[0]} }; $writes++; }
# acl::modify_user(name, &user): replace an existing fixture record.
sub acl::modify_user { $users{$_[0]} = { %{$_[1]} }; $writes++; }
# acl::delete_user(name): remove fixture login and ACLs together.
sub acl::delete_user { delete $users{$_[0]}; delete $policies{$_[0]}; $writes++; }

# save_cli(action, &options): call the shared save service with CLI parameters.
# action is create, modify or delete; options contains parsed CLI settings.
# Return an empty string on success or the caught error on failure.
sub save_cli {
    my ($action, $opts) = @_;
    eval { save_api_access_accounts(sub { api_account_cli_params($action, $opts) }) };
    my $error = $@;
    ok(!$locked, 'save releases the account lock');
    return $error;
}
# grants(name): return the saved command list without applying edition filters.
sub grants { return $policies{$_[0]}{$module_name}{api_commands}; }

# Every restriction shares one rule and leaves ordinary terminal commands alone.
$virtualmin_pro = 0;
is_deeply([sort keys %api_account_pro_features], [sort @gated],
    'only the four listed commands require Pro for API accounts');
for my $command (@gated) {
    like(api_account_pro_message("/module/$command.pl"), qr/requires Virtualmin Pro/,
        "$command reports its Pro requirement on GPL");
    ok(!api_command_unavailable_message($command), "$command remains available through GPL's CLI");
    ok(can_remote($command), "$command remains available to ordinary master logins");
}

# Explicit Pro grants must fail before creating an account or writing ACLs.
my $name = 'api-edition-fixture-93457';
my $before = $writes || 0;
eval { save_api_access_accounts({ new => 1, name => "$name\n" }) };
is($@, $text{apiaccess_ename}."\n", 'a trailing newline is invalid in a login name');
like(save_cli('create', { name => $name, password => 'x' x 32,
    commands => ['create-domain'] }), qr/requires Virtualmin Pro/,
    'GPL rejects a new account with an explicit Pro grant');
is($writes || 0, $before, 'rejected creation leaves no account or ACL');
# All mode saves the GPL catalog; later explicit grants still need validation.
is(save_cli('create', { name => $name, password => 'x' x 32,
    command_mode => 'all' }), '', 'create a GPL all-commands account');
is_deeply([sort split /\s+/, grants($name)],
    [sort map { "$module_name:$_" } @free], 'all mode saves only commands available on GPL');
for my $command (@gated) {
    my $before = $writes;
    like(save_cli('modify', { name => $name, commands => [$command] }),
        qr/requires Virtualmin Pro/, "GPL cannot add $command through the CLI");
    is($writes, $before, 'denial happens before account writes');
}
# Exclude mode removes selected commands from the GPL catalog only.
is(save_cli('modify', { name => $name, command_mode => 'exclude',
    commands => ['list-users'] }), '', 'GPL excludes from available commands');
unlike(grants($name), qr/create-domain|clone-domain|disable-domain|enable-domain|list-users/,
    'exclude does not grant Pro commands');
my $gpl_grants = grants($name);

# The login owns the IP list. An omitted option or a rejected edit preserves it.
{
    my $rules = '192.0.2.0/32 2001:db8::/48';
    is(save_cli('modify', { name => $name,
        allow_ips => ['192.0.2.0', '2001:DB8::/48'] }), '', 'set allowed IPs');
    is($users{$name}{allow}, $rules, 'a bare IP ending in zero is one host');
    is(save_cli('modify', { name => $name, desc => 'Restricted' }), '', 'edit description');
    is($users{$name}{allow}, $rules, 'unrelated edits keep the IP rule');
    for my $bad ('', '192.0.2.999', '192.0.2.1/33', '2001:db8::/129', '2001:db8:') {
        my $writes_before = $writes;
        like(save_cli('modify', { name => $name, deny_ips => [$bad] }),
            qr/IPv4 or IPv6/, 'reject invalid IP rule');
        is($writes, $writes_before, 'invalid IP rule writes nothing');
    }
    # An existing Webmin login may already use hostname or network shorthand.
    $users{$name}{allow} = '*.example.test 192.0.2.0';
    is(save_cli('modify', { name => $name, allow_ips => ['*.example.test', '192.0.2.0'] }),
        '', 'resave an existing Webmin rule');
    is($users{$name}{allow}, '*.example.test 192.0.2.0', 'preserve existing rule meanings');
    is(save_cli('modify', { name => $name,
        deny_ips => ['::ffff:192.0.2.7', '::FFFF:C000:200/120', '::ffff:192.0.2.0'] }),
        '', 'switch to deny using IPv4-mapped rules');
    ok(!$users{$name}{allow} && $users{$name}{deny} eq '192.0.2.7 192.0.2.0/24 192.0.2.0/32',
        'mapped rules are saved as IPv4 and replace the allow list');
    is(api_access_ip_list('allow', '::ffff:0.0.0.0/96'), '0.0.0.0/0',
        'the entire mapped range is IPv4 CIDR zero');
    my $writes_before = $writes;
    like(save_cli('modify', { name => $name, deny_ips => ['::ffff:192.0.2.7/95'] }),
        qr/prefix shorter than \/96/, 'reject a mapped prefix that includes native IPv6');
    is($writes, $writes_before, 'a rejected mapped rule writes nothing');
    is(save_cli('modify', { name => $name, all_ips => 1 }), '', 'clear IP restrictions');
    ok(!$users{$name}{allow} && !$users{$name}{deny}, 'all mode clears both lists');
}

# All resource kinds retain the same selection, default and error behavior.
{
    no warnings 'redefine';
    # list_domains(): make one existing server available for scope validation.
    local *list_domains = sub { return ({ id => '42', dom => 'selected.example' }); };
    my $base = api_account_cli_params('modify', { name => $name });
    for my $kind ('domain', 'template', 'plan') {
        my $id = $kind eq 'domain' ? '42' : $kind eq 'template' ? '0' : '1';
        for my $case (
            ['all', 'missing', '*', 0],
            ['selected', '', '', 0],
            ['selected', "$id $id", "$id $id", 0],
            ['selected', 'missing', undef, 1],
            ['invalid', $id, undef, 1],
            [undef, $id, undef, 1]) {
            my ($mode, $selection, $expected, $denied) = @$case;
            my %form = (%$base, $kind.'_mode' => $mode, $kind.'s' => $selection);
            # Empty selections are valid when they have no creation default.
            $form{$kind} = '' if ($kind ne 'domain' && $selection eq '');
            my $before = $writes;
            eval { save_api_access_accounts(\%form) };
            if ($denied) {
                # Invalid selections must fail before any account write.
                is($@, $text{apiaccess_escope}."\n", "$kind selection keeps its error");
                is($writes, $before, 'invalid selection changes no account data');
            }
            else {
                # All and selected modes preserve their exact saved values.
                is($@, '', "$kind selection is accepted");
                is($policies{$name}{$module_name}{'api_'.$kind.'s'}, $expected,
                    "$kind selection is saved unchanged");
            }
            ok(!$locked, 'resource validation releases the account lock');
        }
        if ($kind ne 'domain') {
            # A creation default cannot refer to an excluded resource.
            eval { save_api_access_accounts({ %$base, $kind.'_mode' => 'selected',
                $kind.'s' => '', $kind => $id }) };
            is($@, $text{apiaccess_edefault}."\n", "$kind default must remain allowed");
        }
    }
    # Description normalization still clears blanks and keeps literal zero.
    for my $case ([" \tBilling\r\n\0account\t ", 'Billing account'],
                  [" \t\r\n ", undef], ['0', '0']) {
        eval { save_api_access_accounts({ %$base, desc => $case->[0] }) };
        is($@, '', 'description edit succeeds');
        is($users{$name}{real}, $case->[1], 'description is normalized as before');
    }
    # Saved grants for deleted servers or removed commands must not block a
    # later edit, such as disabling the account. Unknown new values still fail.
    $policies{$name}{$module_name}{api_domains} = '42 99';
    $policies{$name}{$module_name}{api_commands} .= " $module_name:removed";
    is(save_cli('modify', { name => $name, enabled => 0 }), '',
        'stale saved grants do not block disabling the account');
    is($policies{$name}{$module_name}{api_disabled}, 1, 'account is disabled');
    is($policies{$name}{$module_name}{api_domains}, '42',
        'deleted server is dropped from the saved selection');
    unlike(grants($name), qr/:removed\b/, 'removed command is dropped');
    {
        # Save valid defaults, then simulate those resources being removed.
        local $virtualmin_pro = 1;
        my $plan = { id => 99, name => 'Retired plan' };
        my $template = { id => 99, name => 'Retired template' };
        {
            local *list_plans = sub { return ({ id => 1 }, $plan); };
            local *list_templates = sub { return ({ id => 0 }, $template); };
            is(save_cli('modify', {name => $name, enabled => 1,
                plan => 99, template => 99, commands => ['create-domain']}), '',
                'save an enabled account with valid creation defaults');
        }
        like(save_cli('modify', {name => $name, enabled => 1, plan => 1}),
            qr/\Q$text{apiaccess_edefault}\E/, 'enabling still requires both defaults');
        is(save_cli('modify', {name => $name, enabled => 0}), '',
            'deleted defaults do not prevent disabling an account');
        my $policy = $policies{$name}{$module_name};
        is_deeply([ @{$policy}{qw(api_disabled api_template api_plan)} ],
            [ 1, '', '' ], 'disable clears deleted defaults without replacing them');
        is(save_cli('modify', {name => $name, enabled => 1, plan => 1, template => 0}),
            '', 'valid replacement defaults allow the account to be enabled again');
    }
    eval { save_api_access_accounts({ %$base, domain_mode => 'selected',
        domains => '42 98' }) };
    is($@, $text{apiaccess_escope}."\n", 'a new unknown server is rejected');
    eval { save_api_access_accounts({ %$base, commands => "$module_name:nope" }) };
    is($@, $text{apiaccess_ecommand}."\n", 'a new unknown command is rejected');
    # Omitted descriptions survive later policy-only edits.
    eval { save_api_access_accounts($base) };
    is($@, '', 'restore the base policy for the edition checks');
    is($users{$name}{real}, '0', 'omitting description preserves its value');
}

# Upgrading alone leaves the saved command list unchanged.
$virtualmin_pro = 1;
is(save_cli('modify', { name => $name, desc => 'Upgraded' }), '',
    'upgrade permits ordinary account edits');
is(grants($name), $gpl_grants, 'upgrade does not expand stored grants');
# Saving all on Pro expands the grant and permits each canonical name and alias.
is(save_cli('modify', { name => $name, command_mode => 'all' }), '',
    'explicit all on Pro grants the full current catalog');
my $pro_grants = grants($name);
for my $command (@gated) {
    local %access = %{ $policies{$name}{$module_name} };
    ok(api_access_can_command($command), "$command can use its Pro grant");
    is(prepare_api_access_command("alias-$command", [])->{name}, $command,
        'aliases use the canonical grant');
}

# Downgraded policies can be maintained without silently removing old grants.
$virtualmin_pro = 0;
is(save_cli('modify', { name => $name, desc => 'Downgraded', enabled => 0 }), '',
    'description edits and account disabling work after downgrade');
is(grants($name), $pro_grants, 'CLI partial edits preserve stored Pro grants');
is($users{$name}{real}, 'Downgraded', 'description is saved');
ok($policies{$name}{$module_name}{api_disabled}, 'account is disabled');
# Build complete form parameters to test the service's password-change path.
# The live fixture separately checks what the UI actually submits.
my $form = api_account_cli_params('modify', { name => $name, enabled => 1,
    password => 'y' x 32 });
eval { save_api_access_accounts($form) };
is($@, '', 'full form and password change accept unchanged Pro grants');
is(grants($name), $pro_grants, 'form edit preserves stored Pro grants');
# Retained grants cannot authorize direct or nested calls through an alias.
for my $command (@gated) {
    local %access = %{ $policies{$name}{$module_name} };
    ok(!api_access_can_command($command), 'stored Pro grant is inactive on GPL');
    ok(!can_remote($command), 'can_remote denies the inactive Pro grant');
    eval { prepare_api_access_command("alias-$command", []) };
    like($@, qr/requires Virtualmin Pro/, 'dispatch rejects aliases after downgrade');
    eval { run_api_access_batch(['--test', '--command', "alias-$command"]) };
    like($@, qr/requires Virtualmin Pro/, 'batch rejects a Pro command even with no domains');
}
# The dispatcher still accepts plan flags on GPL. The live fixture checks
# the command's plan validation; this test does not execute modify-domain.
{
    local %access = %{ $policies{$name}{$module_name} };
    for my $flag (qw(--plan --apply-plan --plan-features)) {
        eval { prepare_api_access_command('modify-domain', [$flag, '1']) };
        is($@, '', "$flag remains available on GPL");
    }
}
# Revocation is allowed, but re-adding a revoked Pro grant on GPL is not.
is(save_cli('modify', { name => $name, commands => ['create-domain', 'list-users'] }),
    '', 'GPL can remove saved Pro grants');
like(save_cli('modify', { name => $name, commands => ['create-domain', 'clone-domain'] }),
    qr/requires Virtualmin Pro/, 'GPL rejects re-adding a removed Pro grant');
is(save_cli('delete', { name => $name }), '', 'GPL can delete a downgraded account');
ok(!$users{$name}, 'account is removed');
# Extra permissions must retain their parent in every saved selection mode.
{
    my @parents = qw(modify-domain rename-domain create-user);
    my @extra = ((map { "modify-domain-$_" }
        qw(quotas quotas-reapply bandwidth protection 2fa home hooks)),
        'rename-domain-user', 'create-user-encpass');
    my %parent = map { my $entry = $_;
        ($entry, (grep { index($entry, $_.'-') == 0 } @parents)[0]) } @extra;
    local @api_access_commands = (@api_access_commands, map {
        { name => $_, key => "$module_name:$_", virtual => 1,
          parent => "$module_name:$parent{$_}" }
    } @extra);
    for my $edition (0, 1) {
        local $virtualmin_pro = $edition;
        my $name = 'api-dependency-fixture-93457';
        my $new = api_account_cli_params('create',
            { name => $name, password => 'x' x 32 });
        for my $extra (@extra) {
            my $before = $writes;
            my $message = "$extra requires $parent{$extra} to be allowed too.\n";
            eval { save_api_access_accounts({ %$new,
                commands => "$module_name:$extra" }) };
            is($@, $message, "UI rejects creating $extra without its parent");
            is(save_cli('create', { name => $name, password => 'x' x 32,
                commands => [$extra] }), $message,
                "CLI rejects creating $extra without its parent");
            is($writes, $before, 'rejected creation writes nothing');
            ok(!$users{$name}, 'rejected creation leaves no account');
        }
        is(save_cli('create', { name => $name, password => 'x' x 32,
            commands => [@parents, @extra] }), '',
            'create an account with all extra permissions and their parent');
        my $saved = grants($name);
        my $form = api_account_cli_params('modify', { name => $name });
        for my $extra (@extra) {
            my $before = $writes;
            my $message = "$extra requires $parent{$extra} to be allowed too.\n";
            eval { save_api_access_accounts({ %$form,
                commands => "$module_name:$extra" }) };
            is($@, $message, "UI rejects removing the parent of $extra");
            is(save_cli('modify', { name => $name, commands => [$extra] }),
                $message, "CLI rejects removing the parent of $extra");
            is(grants($name), $saved, 'failed edit preserves saved permissions');
            is($writes, $before, 'failed edit writes nothing');
        }
        is(save_cli('modify', { name => $name, command_mode => 'exclude',
            commands => ['modify-domain'] }), '',
            'excluding a command also excludes its extra permissions');
        unlike(grants($name), qr/modify-domain/, 'no excluded command or extra permission is granted');
        like(grants($name), qr/\brename-domain\b/, 'other commands remain granted');
        is(save_cli('modify', { name => $name, command_mode => 'exclude',
            commands => [@parents, @extra] }), '',
            'excluding the parent together with its extra permissions succeeds');
        unlike(grants($name), qr/modify-domain/, 'exclusion grants none of the removed entries');
        is(save_cli('modify', { name => $name, command_mode => 'all' }), '',
            'all mode saves extra permissions together with their parent');
        is(save_cli('modify', { name => $name,
            commands => [(map { 'alias-'.$_ } @parents), @extra] }), '',
            'a parent alias satisfies the same provider-bound dependency');
        is(grants($name), $saved, 'alias selection saves the same grant keys');
        is(save_cli('modify', { name => $name, command_mode => 'include' }), '',
            'revoking all command permissions still succeeds');
        is(grants($name), '', 'empty selection saves no permissions');
        is(save_cli('delete', { name => $name }), '', 'remove the dependency fixture');
    }
}
done_testing();
