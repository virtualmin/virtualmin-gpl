#!/usr/local/bin/perl

=head1 delete-api-account.pl

Deletes a dedicated API account without deleting its virtual servers.

Only root on the command line, or the master administrator through the remote
API using POST, can run this command. It cannot be granted to an API account.

Run C<virtualmin delete-api-account --help> for supported options.

=cut

package virtual_server;
use File::Basename ();
# Load the shared entry point, which also checks the caller's access.
require(File::Basename::dirname(__FILE__).'/api-account-cli.pl');
&api_account_cli('delete', \@ARGV);
