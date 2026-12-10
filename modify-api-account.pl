#!/usr/local/bin/perl

=head1 modify-api-account.pl

Updates a dedicated API account.

Only root on the command line, or the master administrator through the remote
API using POST, can run this command. It cannot be granted to an API account.

Run C<virtualmin modify-api-account --help> for supported options.

Settings you leave out stay unchanged. A list you supply replaces the saved
list. For example, allow only these two commands:

  virtualmin modify-api-account --name billing-api \
      --command list-domains --command list-users

To disable the account:

  virtualmin modify-api-account --name billing-api --disable

Use C<--pass>, C<--passfile> or C<--pass-stdin> to change the password.
Through the remote API, send C<pass> in the POST body or give C<passfile> an
absolute path. C<--pass-stdin> works only on the command line.
Use C<--desc ""> to clear the description.

Use C<--allow-ip> or C<--deny-ip> to replace the account's IP list. Repeat the
option for each address or CIDR network. Use C<--all-ips> to clear the list.

C<--command-mode include> without any C<--command> options removes all command
permissions.

=cut

package virtual_server;
use File::Basename ();
# Load the shared entry point, which also checks the caller's access.
require(File::Basename::dirname(__FILE__).'/api-account-cli.pl');
&api_account_cli('modify', \@ARGV);
