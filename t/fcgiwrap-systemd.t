#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use FindBin;
use File::Temp qw(tempdir);

# Exercise the systemd fcgiwrap units without systemd. Webmin's systemd module
# renders the unit files, so load it from the Webmin source tree.
my ($webmin) = grep { defined($_) && -r "$_/systemd/systemd-lib.pl" }
	$ENV{'WEBMIN_ROOT'}, "$FindBin::Bin/../..", "$FindBin::Bin/../../webmin";
plan(skip_all => 'Set WEBMIN_ROOT to the Webmin source tree') if (!$webmin);
{
	my $conf = tempdir(CLEANUP => 1);
	mkdir("$conf/systemd");
	foreach my $f ([ 'config', "os_type=generic-linux\nos_version=0\n" ],
		       [ 'var-path', "$conf\n" ], [ 'systemd/config', '' ]) {
		open(my $fh, '>', "$conf/$f->[0]") or die $!;
		print $fh $f->[1];
		close($fh);
		}
	local @ENV{qw(WEBMIN_CONFIG WEBMIN_VAR FOREIGN_MODULE_NAME
		      FOREIGN_ROOT_DIRECTORY)} = ($conf, $conf, 'systemd', $webmin);
	local @INC = ($webmin, @INC);
	package systemd;
	do "$webmin/systemd/systemd-lib.pl" or die "$@ $!";
}
do "$FindBin::Bin/../feature-web.pl" or die "$@ $!";
my $units = tempdir(CLEANUP => 1);
my (@calls, $fail, $start_error, $active);
my $d = { 'id' => 1234, 'dom' => 'example.com', 'user' => 'example',
	  'ugroup' => 'shared-primary' };
local $main::module_config_directory = '/etc/webmin/virtual-server';

# Stub foreign_require(module) and has_command(name) so setup needs no install.
local *main::foreign_require = sub { };
local *main::has_command = sub { return "/usr/sbin/$_[0]"; };
# get_apache_user([domain]) supplies the owner. html_escape(text) returns
# plain fixture messages unchanged.
local *main::get_apache_user = sub { return 'apache'; };
local *main::html_escape = sub { return $_[0]; };
# read_file_contents(path) reads the last unit definition written by setup.
local *main::read_file_contents = sub {
	open(my $fh, '<', $_[0]) or return '';
	local $/;
	return scalar(<$fh>);
	};
# get_local_unit_root() and write_unit_file(path, text) use the fixture.
local *systemd::get_local_unit_root = sub { return $units; };
local *systemd::write_unit_file = sub {
	push(@calls, "write $_[0]");
	open(my $fh, '>', $_[0]) or die $!;
	print $fh $_[1];
	close($fh);
	};
# Record stop_unit(unit) and let start_unit(unit) return a test error.
local *systemd::stop_unit = sub { push(@calls, "stop $_[0]"); return (1, ''); };
local *systemd::start_unit = sub {
	push(@calls, "start $_[0]");
	return $start_error ? (0, $start_error) : (1, '');
	};
# enable_unit(unit) can fail. disable_unit(unit) just records the call.
local *systemd::enable_unit = sub {
	push(@calls, "enable $_[0]");
	return $fail ? (0, "Failed to enable unit") : (1, "");
	};
local *systemd::disable_unit = sub { push(@calls, "disable $_[0]"); };
# delete_system_unit(unit, file) removes the fixture's copy.
local *systemd::delete_system_unit = sub {
	push(@calls, "delete $_[0]");
	unlink($_[1]);
	};
# is_active(unit) returns the socket state selected by the test.
local *systemd::is_active = sub { push(@calls, "active $_[0]"); $active; };

# read_unit(file)
# Return the lines of a unit file written by the test.
sub read_unit
{
my ($file) = @_;
open(my $fh, '<', "$units/$file") or return ( );
chomp(my @lines = <$fh>);
close($fh);
return @lines;
}

# Setup writes both units and enables only the socket.
my $name = 'fcgiwrap-virtualmin@1234';
my ($s, $v) = ( "$name.socket", "$name.service" );
my ($ok, $socket) = main::setup_fcgiwrap_server($d);
ok($ok, 'setup succeeds');
is($socket, '/run/virtualmin-fcgiwrap/1234.sock', 'socket path uses the domain ID');
is_deeply(\@calls,
	[ "write $units/$v", "write $units/$s",
	  "enable $s", "start $s" ],
	'only the socket is enabled and started');

# Only the web server needs to connect, even when sites share a primary group.
my @sock = read_unit($s);
foreach my $l ('ListenStream=/run/virtualmin-fcgiwrap/1234.sock', 'SocketUser=apache',
	       'SocketMode=0600', 'RemoveOnStop=yes',
	       'WantedBy=sockets.target') {
	ok((grep { $_ eq $l } @sock), "socket unit has $l");
	}
# The server runs as the domain user and reads requests from the socket.
my @serv = read_unit($v);
foreach my $l ("Requires=$s", 'ExecStart=/usr/sbin/fcgiwrap $DAEMON_OPTS -c ${DAEMON_PROCS}',
	       'EnvironmentFile=-/etc/webmin/virtual-server/fcgiwrap',
	       'User=example', 'Group=shared-primary', 'StandardInput=socket',
	       'StandardOutput=journal') {
	ok((grep { $_ eq $l } @serv), "service unit has $l");
	}
ok(!(grep { /^\[Install\]/ } @serv), 'the service itself is never enabled');

# Saving unchanged units keeps the worker running.
@calls = ( );
main::setup_fcgiwrap_server($d);
ok(!(grep { /^(stop|write) / } @calls), 'saving the same units preserves the worker');
# Names that collided before socket activation now use distinct site IDs.
isnt(main::fcgiwrap_unit_name({ %$d, id => 2, dom => 'a.b.test' }),
     main::fcgiwrap_unit_name({ %$d, id => 3, dom => 'a-b.test' }),
     'a dot and a dash in domain names cannot collide');

# A socket that cannot be stopped must keep its existing settings.
{
	local *systemd::stop_unit = sub { return (0, 'Stop refused'); };
	my ($ok, $err) = main::setup_fcgiwrap_server($d, 'nginx');
	ok(!$ok && $err =~ /Stop refused/, 'reports a refused socket stop');
	ok((grep { $_ eq 'SocketUser=apache' } read_unit($s)),
		'keeps existing settings when the socket cannot be stopped');
}

# Another web server, such as Nginx, can own the socket instead of Apache.
@calls = ( );
main::setup_fcgiwrap_server($d, 'nginx');
ok((grep { $_ eq 'SocketUser=nginx' } read_unit($s)),
	'socket unit is owned by the given web server user');

# A failed enable reports systemctl's output and does not start the socket.
($fail, @calls) = (1);
my ($failed, $err) = main::setup_fcgiwrap_server({ %$d, id => 9 });
ok(!$failed, 'a failed enable is reported');
like($err, qr/Failed to enable unit/, 'error includes the systemctl output');
ok(!(grep { /^start / } @calls), 'the socket is not started');
ok(!-e "$units/fcgiwrap-virtualmin\@9.socket", 'failed setup leaves no socket unit');
$fail = 0;

# Keep existing units for retry and omit journal entries from the start error.
$start_error = "Socket start failed\nUnrelated journal entry";
($failed, $err) = main::setup_fcgiwrap_server($d, 'nginx');
is($err, '<pre>Socket start failed</pre>', 'only the socket error is returned');
ok(-f "$units/$s" && -f "$units/$v", 'existing units remain available for retry');
$start_error = undef;

# A listening socket is healthy even before a request starts the worker.
($active, @calls) = (1);
is(main::get_fcgiwrap_status($d), 2, 'listening socket counts as running');
is_deeply(\@calls, [ "active $s" ], 'status asks systemd about the socket');
$active = 0;
is(main::get_fcgiwrap_status($d), 1, 'stopped socket counts as down');

# Delete removes the socket before its worker.
@calls = ( );
main::delete_fcgiwrap_server({ %$d, 'fcgiwrap_port' => $socket });
is_deeply(\@calls,
	[ "disable $s", "stop $s", "delete $s",
	  "stop $v", "delete $v" ],
	'socket goes first so no request restarts the server');
ok(!-e "$units/$s" && !-e "$units/$v", 'both unit files are removed');

# Without the socket unit, status reports no server.
is(main::get_fcgiwrap_status($d), 0, 'removed socket reports no server');

# fcgiwrap is offered only where systemd can create its sockets.
local *main::require_apache = sub { };
local %apache::site = ( );
local $apache::httpd_modules{'core'} = 2.462;
foreach my $systemd (1, 0) {
	local *main::foreign_installed = sub { $_[0] eq 'systemd' && $systemd };
	is(main::supports_fcgiwrap() ? 1 : 0, $systemd,
	   $systemd ? 'fcgiwrap is offered with systemd'
		    : 'fcgiwrap is not offered without systemd');
	}

done_testing();
