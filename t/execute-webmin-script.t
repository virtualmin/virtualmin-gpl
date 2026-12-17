#!/usr/bin/perl
# Check that commands run in-process by remote.cgi get EOF on standard input.
use strict;
use warnings;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
our ($config_directory, $var_directory, $remote_user, $virtualmin_remote_api);
do "$FindBin::Bin/../json-lib.pl" or die $@ || $!;

# to_ipaddress(host): avoid resolver lookups for the request address.
sub to_ipaddress { return '127.0.0.1'; }
# clean_environment(): leave the test process environment alone.
sub clean_environment { }

my $tmp = tempdir(CLEANUP => 1);
$config_directory = $var_directory = $tmp;
# The command reports whatever it reads from standard input.
open(my $script, '>', "$tmp/read-stdin.pl") or die $!;
print $script 'my $in = join("", <STDIN>); print "read:[$in]\n";';
close($script) or die $!;

# Keep the parent's standard input open with data, like a request connection
# that the client has not closed.
pipe(my $stdin_read, my $stdin_write) or die $!;
print $stdin_write "request body\n";
open(STDIN, '<&', $stdin_read) or die $!;

local $virtualmin_remote_api = 1;
pipe(my $out_read, my $out_write) or die $!;
my $pid = execute_webmin_script("$tmp/read-stdin.pl", 'virtual-server', [ ],
	$out_write);
# Fail instead of hanging if the child still waits on the parent's input.
my $out = eval {
	local $SIG{ALRM} = sub { die "timeout\n" };
	alarm(10);
	my $data = join('', <$out_read>);
	alarm(0);
	$data;
	};
kill('KILL', $pid) if (!defined($out));
waitpid($pid, 0);
close($stdin_write);
is($out, "read:[]\n", 'command reads EOF instead of the caller input');

# Give the local command fresh input independent of the remote child.
pipe($stdin_read, $stdin_write) or die $!;
print $stdin_write "local input\n";
close($stdin_write);
open(STDIN, '<&', $stdin_read) or die $!;
$virtualmin_remote_api = 0;
pipe($out_read, $out_write) or die $!;
$pid = execute_webmin_script("$tmp/read-stdin.pl", 'virtual-server', [ ], $out_write);
$out = join('', <$out_read>);
waitpid($pid, 0);
is($out, "read:[local input\n]\n", 'local command retains standard input');
done_testing();
