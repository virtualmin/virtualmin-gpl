#!/usr/local/bin/perl

=head1 create-api-account.pl

Creates a dedicated API account.

Only root on the command line, or the master administrator through the remote
API using POST, can run this command. It cannot be granted to an API account.

Run C<virtualmin create-api-account --help> for supported options.

On Virtualmin Pro, allow a billing script to create virtual servers:

  virtualmin create-api-account --name billing-api \
      --passfile /root/billing-api.pass --command create-domain

The password must be at least 24 characters long. Use C<--pass> to give it
directly, C<--passfile> to read it from a file on the server, or C<--pass-stdin>
to read it from standard input. On the command line, prefer the last two,
because they keep the password out of the process list and shell history.
Through the remote API, send C<pass> in the POST body or give C<passfile> an
absolute path. C<--pass-stdin> works only on the command line.

New accounts start enabled with no command permissions. All virtual servers,
templates and plans are allowed for any commands you grant.
Use C<--allow-ip> to accept connections only from listed addresses or networks,
or C<--deny-ip> to block them. Repeat the option for each address or CIDR network.

Use C<--command> to allow individual commands. C<--command-mode exclude> allows
every available command and extra permission, except the commands named with
C<--command> and their extra permissions.
C<--command-mode all> grants every available command and its extra permissions.
Commands added later or unlocked by an upgrade to Pro need explicit permission.

C<create-domain>, C<clone-domain>, C<disable-domain> and C<enable-domain> require
Pro when run by an API account. Plan changes with C<modify-domain> remain
available on GPL. These restrictions do not change root's terminal access.

=cut

package virtual_server;
use File::Basename ();
# Load the shared entry point, which also checks the caller's access.
require(File::Basename::dirname(__FILE__).'/api-account-cli.pl');
&api_account_cli('create', \@ARGV);
