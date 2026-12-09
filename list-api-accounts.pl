#!/usr/local/bin/perl

=head1 list-api-accounts.pl

Lists dedicated API accounts without exposing passwords.

Only root on the command line, or the master administrator through the remote
API, can run this command. It cannot be granted to an API account.

Run C<virtualmin list-api-accounts --help> for supported options.

With C<json> over the remote API, each account includes its status and
permissions. Add C<name-only> to return just the account names.

=cut

package virtual_server;
use File::Basename ();
# Load the shared entry point, which also checks the caller's access.
require(File::Basename::dirname(__FILE__).'/api-account-cli.pl');
&api_account_cli('list', \@ARGV);
