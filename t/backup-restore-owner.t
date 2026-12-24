#!/usr/bin/perl

package virtual_server;
use strict;
use warnings;
use Test::More;
use FindBin;

our $remote_user;
my $master;
sub master_admin { return $master; }
sub get_default_s3_account { return undef; }

do "$FindBin::Bin/../backups-lib.pl" or die $@ || $!;

# The owner can replace their own backup after it was logged.
$remote_user = 'owner';
my $log = { 'user' => 'owner', 'doms' => 'owner.test' };
ok(!&can_trust_backup($log), 'owner cannot fully restore their own backup');
ok(&can_trust_backup({ %$log, 'user' => 'root', 'ownrestore' => 1 }),
   'owner can fully restore a shared administrator backup');

$master = 1;
$remote_user = 'root';
ok(!&can_trust_backup($log), 'administrator restores an owner backup as owner');
ok(&can_trust_backup({ %$log, 'user' => 'root' }),
   'administrator can fully restore a root backup');
$remote_user = 'admin';
ok(&can_trust_backup({ %$log, 'user' => 'admin' }),
   'administrator can fully restore their own backup');

done_testing();
