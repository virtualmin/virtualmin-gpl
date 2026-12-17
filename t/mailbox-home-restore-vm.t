#!/usr/bin/perl
use strict;
use warnings;
use File::Basename qw(dirname);
use File::Temp qw(tempdir tempfile);
use Test::More;

plan skip_all => 'Set VIRTUALMIN_MAILBOX_RESTORE_VM_TEST=1 on a disposable VM'
	unless ($ENV{'VIRTUALMIN_MAILBOX_RESTORE_VM_TEST'} || '') eq '1';
plan skip_all => 'Requires root on a Linux VM with local mail users'
	unless $^O eq 'linux' && $> == 0;

# Run the installed CLI and capture its output without logging fixture data.
sub cli
{
my ($command, @args) = @_;
open(my $fh, '-|', 'timeout', '120', 'virtualmin', $command, @args) or die $!;
local $/;
my $output = <$fh>;
close($fh) or die "$command failed (status $?)\n";
return $output;
}

my $tmp = tempdir(CLEANUP => 1);
my $owner = sprintf('mr%x%04x', $$, int(rand(65536)));
my $domain = "$owner.invalid";
my @domain = ('--domain', $domain);
die 'Fixture already exists' if getpwnam($owner) ||
	grep { $_ eq $domain } split(/\n/, cli('list-domains', '--name-only'));
my ($pass, $passfile) = tempfile(DIR => $tmp);
open(my $random, '<', '/dev/urandom') or die $!;
read($random, my $bytes, 24) == 24 or die 'Cannot generate fixture password';
print $pass unpack('H*', $bytes), "\n" or die $!;
close($pass) or die $!;
close($random);

my $completed = eval {
	cli('create-domain', @domain, '--user', $owner, '--passfile', $passfile,
	    '--unix', '--dir', '--mail', '--no-email',
	    '--no-ip6', '--no-dns-ip');
	cli('create-user', @domain, '--user', 'sales', '--passfile', $passfile);
	my $user = cli('list-users', @domain, '--user', 'sales', '--name-only');
	chomp($user);
	my $home = (getpwnam($user))[7] or die 'Missing fixture account';
	my $mode = (stat($home))[2] & 07777;
	my $info = cli('list-users', @domain, '--user', 'sales', '--multiline');
	my ($mail) = $info =~ /^\s*Mail location: (.+)$/m;
	my $maildir = $info =~ /^\s*Mail storage type: Maildir$/m;
	my @archive = ('--source', "$tmp/mail.tar.gz", '--feature', 'mail');
	cli('backup-domain', @domain, '--dest', "$tmp/mail.tar.gz",
	    '--feature', 'mail');

	# A mail-only backup contains account settings. Keep existing home data.
	my ($marker, $path) = tempfile(DIR => $home);
	print $marker "existing mail\n" or die $!;
	close($marker) or die $!;
	cli('restore-domain', @domain, @archive);
	open(my $saved, '<', $path) or die 'Existing mailbox data was lost';
	is(scalar(<$saved>), "existing mail\n", 'existing home data survives');
	close($saved);
	is((stat($home))[2] & 07777, $mode, 'existing home keeps its mode');

	# Restoring a deleted mailbox must also give the new account a
	# usable home.
	cli('delete-user', @domain, '--user', 'sales');
	die 'Fixture home was not deleted' if -e $home;
	cli('restore-domain', @domain, @archive);
	my @pw = getpwnam($user);
	my @st = stat($home);
	is($pw[7], $home, 'restores the original home path');
	is_deeply([ @st[4, 5] ], [ @pw[2, 3] ], 'restored user owns the home');
	is(@st ? $st[2] & 07777 : undef, 0700, 'new home is private');
	ok(-d "$home/.usermin/changepass", 'Usermin can initialize the home');
	if ($maildir) {
		ok(-d "$mail/$_", "restores Maildir/$_") for qw(cur new tmp);
		}
	# A custom home can have an administrator-owned parent. A rejected
	# creation must leave both the directory and the account untouched.
	my $ownerhome = (getpwnam($owner))[7] or die 'Missing domain owner';
	my $private = tempdir(DIR => $ownerhome);
	my $created = eval {
		cli('create-user', @domain, '--user', 'private', '--home',
		    "$private/mailbox", '--passfile', $passfile);
		1;
		};
	ok(!$created && !-e "$private/mailbox",
	   'a mailbox cannot be created in an administrator-only directory');
	is(cli('list-users', @domain, '--user', 'private', '--name-only'), '',
	   'a refused home leaves no mailbox account');

	# A missing home must not prevent an edit or leave mail logins enabled.
	my @sales = (@domain, '--user', 'sales');
	my $quotas = $info =~ /^\s*Home byte quota:/m;
	cli('modify-user', @sales, '--quota', '4096') if ($quotas);
	cli('create-user', @domain, '--user', 'support',
	    '--passfile', $passfile);
	my $homes = dirname($home);
	my $perms = (stat($homes))[2] & 07777;
	rename($home, "$home.saved") or die $!;
	chmod(0555, $homes) or die $!;
	my $edit = eval { cli('modify-user', @sales, '--real', 'Sales team') };
	my $sales = cli('list-users', @sales, '--multiline');
	ok(defined($edit) && $sales =~ /^\s*Real name: Sales team$/m,
	   'saves an edit when the home cannot be created');
	cli('disable-domain', @domain, '--feature', 'mail');
	foreach my $name ('sales', 'support') {
		my $data = cli('list-users', @domain, '--user', $name,
			       '--multiline');
		ok($data =~ /^\s*Disabled: Yes$/m, "locks the $name mailbox");
		}
	ok(!-e $home, 'leaves the unwritable parent alone');
	chmod($perms, $homes) or die $!;
	cli('enable-domain', @domain);
	is((stat($home))[4], $pw[2], 'recreates the home on enable');
	if ($quotas) {
		my $data = cli('list-users', @sales, '--multiline');
		ok($data =~ /^\s*Home byte quota: 4194304$/m,
		   'the recreated home keeps the mailbox quota');
		}

	# Restore deletes all logins first. A home that cannot be created
	# must not stop the logins after it from being restored.
	my $custom = "$ownerhome/custom";
	mkdir($custom) or die $!;
	chown((getpwnam($owner))[2, 3], $custom) or die $!;
	cli('create-user', @domain, '--user', 'custom', '--home',
	    "$custom/box", '--passfile', $passfile);
	cli('create-user', @domain, '--user', 'after', '--passfile', $passfile);
	cli('backup-domain', @domain, '--dest', "$tmp/custom.tar.gz",
	    '--feature', 'mail');
	cli('delete-user', @domain, '--user', 'custom');
	rmdir($custom) or die $!;
	my $restored = cli('restore-domain', @domain, '--source',
			   "$tmp/custom.tar.gz", '--feature', 'mail');
	foreach my $name ('custom', 'after') {
		isnt(cli('list-users', @domain, '--user', $name, '--name-only'),
		     '', "restores the $name login");
		}
	ok(!-e $custom, 'leaves the missing parent alone');
	like($restored, qr/\Q$custom\E\/box could not be created/,
	     'reports the home that could not be created');

	1;
	};
my $error = $@;
if (grep { $_ eq $domain } split(/\n/, cli('list-domains', '--name-only'))) {
	cli('delete-domain', @domain);
	}
ok($completed, 'mailbox restore and account edits completed') or diag($error);
done_testing();
