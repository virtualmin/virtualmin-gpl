#!/usr/bin/perl

use strict;
use warnings;
no warnings qw(once redefine);
use Test::More;
use MIME::Base64 ();
use FindBin;
use File::Temp qw(tempdir);

# Exercise the rule writer, path checks and template save hook without Webmin.
do "$FindBin::Bin/../php-lib.pl" or die "$@ $!";
do "$FindBin::Bin/../feature-web.pl" or die "$@ $!";
my (%vhosts, $listen, $saves, $changed);
my ($extra, $owner) = ('', -1);

# get_template(id) supplies the extra socket paths for this test.
local *main::get_template = sub { return { 'web_fcgisockets' => $extra }; };
# text(key, [values...]) lets assertions identify errors by translation key.
local *main::text = sub { return $_[0]; };
# html_escape(value) passes the path through since the tests never render HTML.
local *main::html_escape = sub { return $_[0]; };
# encode_base64(value, noeol) supplies Webmin's single-line encoding.
local *main::encode_base64 = sub { MIME::Base64::encode_base64($_[0], '') };
# get_domain_by(field, uid) treats the fixture UID as a domain owner.
local *main::get_domain_by = sub { return $_[1] == $owner ? ( { } ) : ( ); };
# compare_versions(left, right) compares dotted Apache versions numerically.
local *main::compare_versions = sub {
	return join('', map { sprintf('%05d', $_) } split(/\./, $_[0])) cmp
	       join('', map { sprintf('%05d', $_) } split(/\./, $_[1]));
	};
# get_php_fpm_config(&domain) points the pool reader at the fixture.
local *main::get_php_fpm_config = sub { return { dir => 'pools' }; };
# read_file_lines(file, [readonly]) supplies a pool named team in 1234.conf.
local *main::read_file_lines = sub {
	return [ '[global]', '[team]', "listen = $listen" ];
	};
# get_apache_virtual(domain, port) looks up the in-memory host by port.
local *main::get_apache_virtual = sub {
	my $conf = $vhosts{$_[1]};
	return $conf ? ( { 'file' => "vhost-$_[1]" }, $conf, [ ] ) : ( );
	};
# find_directive(name, &config) returns the fixture's ProxyFCGISetEnvIf values.
local *apache::find_directive = sub { @{$_[1]} };
# save_directive(name, &values, &config, &root) counts writes to the fixture.
local *apache::save_directive = sub { @{$_[2]} = @{$_[1]}; $saves++; };
# flush_file_lines(file) has no disk writes to finish for an in-memory host.
local *main::flush_file_lines = sub { };
local %apache::all_httpd_modules = ( 'mod_proxy_fcgi' => 2.4 );
local %apache::site = ( 'fullversion' => '2.4.62' );

# sync(&domain, listen, [&existing-directives])
# Start both hosts with the supplied directives and return their updated lists.
sub sync
{
my ($d, $l, $existing) = @_;
%vhosts = map { $_ => [ @{$existing || [ ]} ] } (80, 443);
($listen, $saves) = ($l, 0);
$changed = main::save_domain_fcgi_socket_limit(
	{ 'id' => 1234, 'web_port' => 80, 'web_sslport' => 443, %$d });
return @vhosts{80, 443};
}

# allowed(directive)
# Return the rule's single-quoted paths, or undef if the format differs.
# Tests for encoded paths check the expression separately.
sub allowed
{
my ($rule) = @_;
return undef if (!defined($rule) || $rule !~ /^"note\('uds_path'\) != ''(.*)/);
my $rest = $1;
my @socks;
# Accept the paths only if the rejection condition and marker follow them.
push(@socks, $1) while ($rest =~ s/^ && note\('uds_path'\) != '([^']+)'//);
return $rest eq q( && file('/dev/null/fcgi-socket-of-another-site') == '').
		q(" VIRTUALMIN_FCGI_SOCKET_LIMIT 1) ? \@socks : undef;
}

my $fpm = '/run/php/1234.sock';

# With an empty template list, only the pool's Unix socket is allowed.
my ($http, $https) = sync({ 'ssl' => 1 }, $fpm);
is_deeply(allowed($http->[0]), [ $fpm ], 'own PHP-FPM socket allowed');
is_deeply($https, $http, 'SSL virtual host gets the same rule');
ok($changed, 'new rules need an Apache reload');
($http, $https) = sync({ }, "\"$fpm\"");
is_deeply(allowed($http->[0]), [ $fpm ], 'quoted PHP-FPM socket allowed');
is_deeply($https, [ ], 'HTTP-only site writes no HTTPS rule');

# A quoted listen path can include spaces or an apostrophe.
($http) = sync({ }, '"/run/php/team pool.sock" ; pool for this site');
is_deeply(allowed($http->[0]), [ '/run/php/team pool.sock' ],
	'quoted pool paths keep embedded spaces and exclude the INI comment');
my $custom = "/run/php/team's.sock";
($http) = sync({ }, qq("$custom"));
my $literal = MIME::Base64::encode_base64($custom, '');
like($http->[0], qr/!= unbase64\('\Q$literal\E'\)/,
	'Apache rule encodes a path containing an apostrophe');

# The rule expands $pool. Callers editing the pool file need the raw value.
($http) = sync({ }, '/run/php/$pool.sock');
is_deeply(allowed($http->[0]), [ '/run/php/team.sock' ],
	'the listen socket uses the pool section name');
is(main::get_php_fpm_config_value({ id => 1234 }, 'listen'), $listen,
	'ordinary pool reads preserve the original setting');
($http) = sync({ }, q{"/run/php/\$pool-$pool worker.sock" ; comment});
is_deeply(allowed($http->[0]), [ '/run/php/team-team worker.sock' ],
	'double-quoted path expands both occurrences of $pool');
($http) = sync({ }, '127.0.0.1:8000');
is_deeply(allowed($http->[0]), [ ], 'TCP port is not listed');

# Keep an administrator's directive even when its value mentions our marker.
my $other = '"true" NOTE "see VIRTUALMIN_FCGI_SOCKET_LIMIT 1"';
my ($stale) = @{(sync({ }, '/run/php/999.sock'))[0]};
($http) = sync({ }, $fpm, [ $other, $stale ]);
is($http->[0], $other, 'unrelated directive kept');
is_deeply(allowed($http->[1]), [ $fpm ], 'stale rule replaced');
is(scalar(@$http), 2, 'rule not duplicated');
sync({ }, $fpm, [ $http->[1] ]);
is($saves, 0, 'unchanged rule is not rewritten');
ok(!$changed, 'an unchanged rule needs no Apache reload');

# Shared aliases use the target's pool and template, even if their own differ.
($http) = sync({ 'alias_mode' => 1 }, '', [ $stale ]);
is_deeply($http, [ $stale ], "a shared alias preserves its target's socket rule");

# Regenerating the rule picks up additions and removals from the template.
$extra = "/run/app/a.sock\t/run/app/b.sock";
my ($with) = sync({ }, $fpm);
is_deeply(allowed($with->[0]), [ $fpm, '/run/app/a.sock', '/run/app/b.sock' ],
	'template sockets allowed');
$extra = '';
($http) = sync({ }, $fpm, $with);
is_deeply(allowed($http->[0]), [ $fpm ], 'removed sockets disappear from the rule');

# The site ID selects the allowed fcgiwrap socket, even with an old or
# copied path in the domain record.
my $wrap = '/run/virtualmin-fcgiwrap/1234.sock';
($http) = sync({ 'fcgiwrap_port' => $wrap }, $fpm);
is_deeply(allowed($http->[0]), [ $fpm, $wrap ],
	'own systemd fcgiwrap socket allowed');
($http) = sync({ 'fcgiwrap_port' => '/var/fcgiwrap/1234.sock/socket' }, $fpm);
is_deeply(allowed($http->[0]), [ $fpm, $wrap ],
	'a record that still names the old socket allows only the systemd one');
($http) = sync({ 'id' => 5678, 'fcgiwrap_port' => $wrap }, $fpm);
is_deeply(allowed($http->[0]), [ $fpm, '/run/virtualmin-fcgiwrap/5678.sock' ],
	"another site's socket copied into the record is not allowed");

# Call the save hook directly with the old and new template settings.
{
	my @updated;
	my $reloads = 0;
	my $written = 1;
	# list_domains() supplies two independent sites and one shared alias.
	local *main::list_domains = sub { return
		{ id => 1, template => 5, web => 1 },
		{ id => 2, template => 6, web => 1 },
		{ id => 3, template => 5, web => 1, alias_mode => 1 }; };
	# obtain_lock_web(&domain) and release_lock_web(&domain) skip file
	# locking because the sites exist only in memory.
	local *main::obtain_lock_web = sub { };
	local *main::release_lock_web = sub { };
	# register_post_action(&callback) counts scheduled actions.
	local *main::register_post_action = sub { $reloads++; };
	# save_domain_fcgi_socket_limit(&domain) records which sites the hook
	# visits and reports whether their rules changed.
	local *main::save_domain_fcgi_socket_limit = sub {
		push(@updated, $_[0]->{id});
		return $written;
		};
	# Clear the last explicit path, then save the same settings again.
	my $old = { id => 5, web => 'custom', web_fcgisockets => '/run/app.sock' };
	my $new = { %$old, web_fcgisockets => '' };
	main::postsave_template_web($new, $old);
	is_deeply(\@updated, [ 1 ], 'clearing the last socket updates its website');
	is($reloads, 1, 'a changed rule schedules one post-action');
	@updated = ( );
	main::postsave_template_web($new, $new);
	is_deeply(\@updated, [ ], 'unchanged socket list skips the website check');
	# Inheritance still needs a check when the explicit list was empty.
	$written = 0;
	main::postsave_template_web({ %$new, web => '' }, $new);
	is_deeply(\@updated, [ 1 ], 'switching to inherited settings checks the website');
	is($reloads, 1, 'inheriting the same rule schedules no further action');
}

# A missing socket is valid under an existing directory with safe permissions.
my $ok = '/fcgi-socket-limit-test.sock';
is(main::check_fcgi_socket_path($ok), undef, 'socket path under the filesystem root');
my $long = '/'.('a' x 300);
is(main::parse_fcgi_socket_paths(\$long), 'newweb_efcgisock',
	'overlong filename rejected even when the parent exists');
# Reject relative paths, patterns, directory paths and expression syntax.
foreach my $bad ('app.sock', '/run/php/*.sock', '/run/php/', '/',
		 '/run/../x.sock', "/run/x.sock' || 'a") {
	is(main::check_fcgi_socket_path($bad), 'newweb_efcgisock',
		"path $bad rejected");
	}
# Check the socket entry and its parents for symbolic links.
my $open = tempdir(CLEANUP => 1);
symlink('self.sock', "$open/self.sock") or die $!;
is(main::check_fcgi_socket_path("$open/self.sock"), 'newweb_efcgisocklink',
	'self-referencing symbolic link rejected');
open(my $regular, '>', "$open/file") or die $!;
close($regular) or die $!;
is(main::check_fcgi_socket_path("$open/file"), 'newweb_efcgisock',
	'regular file rejected');
symlink('.', "$open/linked") or die $!;
is(main::check_fcgi_socket_path("$open/linked/app.sock"),
	'newweb_efcgisocklink', 'symbolic link in a parent directory rejected');

# Normalize whitespace only after every path passes validation.
my $paths = "$ok  \n$ok";
is(main::parse_fcgi_socket_paths(\$paths), undef, 'multiple valid paths');
is($paths, "$ok\t$ok", 'paths stored with one tab between them');
my $badlist = "$ok relative.sock";
is(main::parse_fcgi_socket_paths(\$badlist), 'newweb_efcgisock',
	'invalid entry rejected');
is($badlist, "$ok relative.sock", 'invalid list left untouched');

# Treat the root directory's owner as a domain owner to exercise the UID check.
$owner = (stat('/'))[4];
is(main::check_fcgi_socket_path($ok), 'newweb_efcgisockowner',
	"directory of a virtual server's user rejected");
is(main::parse_fcgi_socket_paths(\$ok, 1), undef,
	'explicit trust allows a listed socket in a domain-owned directory');
is(main::parse_fcgi_socket_paths(\$ok, 0), 'newweb_efcgisockowner',
	'turning off trust rechecks the current socket list');
$owner = -1;
# Reject a writable parent even when the socket itself does not exist.
chmod(0777, $open);
is(main::check_fcgi_socket_path("$open/x.sock", 1), 'newweb_efcgisockdir',
	'trusting the owner still rejects a directory writable by others');
foreach my $dir ($open, '/fcgi-socket-limit-missing') {
	is(main::check_fcgi_socket_path("$dir/x.sock"), 'newweb_efcgisockdir',
		"directory $dir rejected");
	}

# Remove only Virtualmin's rule if Apache can no longer enforce it.
foreach my $case ([ 'older Apache', '2.4.41', 2.4 ],
		  [ 'missing mod_proxy_fcgi', '2.4.62', undef ]) {
	local %apache::site = ( 'fullversion' => $case->[1] );
	local %apache::all_httpd_modules = ( 'mod_proxy_fcgi' => $case->[2] );
	($http) = sync({ }, $fpm, [ $other, $stale ]);
	is_deeply($http, [ $other ], "$case->[0] removes the rule");
	sync({ }, $fpm);
	is($saves, 0, "$case->[0] adds nothing");
	}

done_testing();
