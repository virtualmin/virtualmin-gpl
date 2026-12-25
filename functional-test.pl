#!/usr/local/bin/perl
# Runs all Virtualmin tests

package virtual_server;
if (!$module_name) {
	$main::no_acl_check++;
	$ENV{'WEBMIN_CONFIG'} ||= "/etc/webmin";
	$ENV{'WEBMIN_VAR'} ||= "/var/webmin";
	if ($0 =~ /^(.*)\/[^\/]+$/) {
		chdir($pwd = $1);
		}
	else {
		chop($pwd = `pwd`);
		}
	$0 = "$pwd/functional-test.pl";
	require './virtual-server-lib.pl';
	$< == 0 || die "functional-test.pl must be run as root";
	}
$ENV{'PATH'} = "$module_root_directory:$module_root_directory/pro:$ENV{'PATH'}";
&require_mysql();
&require_postgres();
&require_mail();
&foreign_require("dovecot");
$mysql::mysql_login ||= 'root';

# Make sure wget doesn't use a cache
$ENV{'http_proxy'} = undef;
$ENV{'ftp_proxy'} = undef;

$test_domain = "example.com";	# Never really exists
$test_ssl_subdomain = "ssl.".$test_domain;
$test_ssl2_subdomain = "ssl2.".$test_domain;
$test_dns_subdomain = "dns.".$test_domain;
$test_rename_domain = "examplerename.com";
$test_target_domain = "exampletarget.com";
$test_clone_domain = "exampleclone.com";
$test_subdomain = "example.net";
$test_parallel_domain1 = "example1.net";
$test_parallel_domain2 = "example2.net";
$test_cloud_domain = "webmincloudexample.com";
$test_cloud_rename_domain = "webmincloudrename.com";
$test_cloud_subdomain = "dns.webmincloudexample.com";
$test_letsencrypt_domain = "letsencrypt.webmin.com";
$test_ip_address = &get_default_ip();
$test_user = "testy";
$test_alias = "testing";
$test_alias_two = "yetanothertesting";
$test_reseller = "testsel";
$test_reseller_two = "anothersel";
$test_plan = "Test plan";
$test_admin = "testadmin";
$timeout = 240;			# Longest time a test should take
$nowdate = strftime("%Y-%m-%d", localtime(time()));
$yesterdaydate = strftime("%Y-%m-%d", localtime(time()-24*60*60));
$wget_command = "wget -O - --cache=off --proxy=off --no-check-certificate ";
$curl_command = "curl --fail ";
$migration_dir = "/usr/local/webadmin/virtualmin/migration";
$migration_cpanel_domain = "hyccchina.com";
$migration_cpanel = "$migration_dir/$migration_cpanel_domain.cpanel.tar.gz";
$migration_plesk_domain = "urbaman.it";
$migration_plesk = "$migration_dir/$migration_plesk_domain.plesk.tar";
$test_backup_file = "/tmp/$test_domain.tar.gz";
$test_zip_backup_file = "/tmp/$test_domain.zip";
$test_tar_backup_file = "/tmp/$test_domain.tar";
$test_bzip2_backup_file = "/tmp/$test_domain.tar.bz2";
$test_zstd_backup_file = "/tmp/$test_domain.tar.zst";
$test_differential_backup_file = "/tmp/$test_domain.differential.tar.gz";
$test_differential_backup_file2 = "/tmp/$test_domain.differential2.tar.gz";
$test_backup_dir = "/tmp/functional-test-backups";
$test_backup_dir2 = "/tmp/functional-test-backups2";
$test_email_dir = "/usr/local/webadmin/virtualmin/testmail";
$spam_email_file = "$test_email_dir/spam.txt";
$virus_email_file = "$test_email_dir/virus.txt";
$ok_email_file = "$test_email_dir/ok.txt";
$dkim_email_file = "$test_email_dir/dkim.txt";
$supports_fcgid = &indexof("fcgid", &supported_php_modes()) >= 0;
$supports_fpm = &indexof("fpm", &supported_php_modes()) >= 0;
$supports_cgi = &indexof("cgi", &supported_php_modes()) >= 0;
@php_versions = sort { &compare_versions($a->[0], $b->[0]) }
		  grep { &indexof("fcgid", @{$_->[2]}) >= 0 }
		     &list_available_php_versions();
# Fall back to any available version, as systems that only support FPM and
# CGI have no PHP version on the fcgid list
if (!@php_versions) {
	@php_versions = sort { &compare_versions($a->[0], $b->[0]) }
			     &list_available_php_versions();
	}
$max_php_version = @php_versions ? $php_versions[$#php_versions]->[0] : undef;
$scriptdb = 'mysql';
$test_ssh_private_key = "/tmp/functional-test.key";
$test_ssh_public_key = "/tmp/functional-test.key.pub";
$test_ipcert_prefix = "/tmp/functional-test-ipcert";
$test_ipcert_ca_key = "$test_ipcert_prefix.ca.key";
$test_ipcert_ca_cert = "$test_ipcert_prefix.ca.cert";
$test_ipcert_ca_serial = "$test_ipcert_prefix.ca.srl";
$test_ipcert_key = "$test_ipcert_prefix.key";
$test_ipcert_csr = "$test_ipcert_prefix.csr";
$test_ipcert_cert = "$test_ipcert_prefix.cert";
$test_ipcert_ext = "$test_ipcert_prefix.ext";
$test_ipcert_files = join(" ", $test_ipcert_ca_key, $test_ipcert_ca_cert,
			  $test_ipcert_ca_serial, $test_ipcert_key,
			  $test_ipcert_csr, $test_ipcert_cert,
			  $test_ipcert_ext);

@create_args = ( [ 'limits-from-plan' ],
		 [ 'no-email' ],
		 [ 'no-slaves' ],
	  	 [ 'no-secondaries' ],
		 [ 'default-cert-owner' ], );

@other_webmin_pages = ( 'cert_form', 'edit_spf', 'edit_domain',
			'edit_domdkim', 'edit_limits', 'edit_mail',
			'edit_phpmode', 'edit_spam', 'edit_spf',
			'edit_website', 'list_users', 'list_aliases',
			'list_databases', 'list_scripts', 'rename_form',
			'move_form', 'transfer_form', 'clone_form',
			'newip_form', 'pro/edit_res', 'list_admins',
			'list_balancers', 'list_redirects',
			'list_records', 'view_records', 'usage',
			'pro/maillog', 'disable_domain',
			'assoc_form', 'pro/edit_html' );

@other_webmin_modules = ( 'bind8', 'apache', 'phpini', 'mysql', 'postgresql',
			  'passwd', 'filemin', 'proc', 'cron', 'at', 'xterm',
			  'updown', 'change-user', 'mailboxes', 'logviewer', );

%skip_by_default = ( 'allscript' => 1 );

$max_output = 2048;

# Parse command-line args
$web = 'web';
$ssl = 'ssl';
&load_plugin_libraries();
while(@ARGV > 0) {
	my $a = shift(@ARGV);
	if ($a eq "--domain") {
		$test_domain = shift(@ARGV);
		}
	elsif ($a eq "--sub-domain") {
		$test_subdomain = shift(@ARGV);
		}
	elsif ($a eq "--test") {
		push(@tests, split(/\s+/, shift(@ARGV)));
		}
	elsif ($a eq "--skip-test") {
		push(@skips, shift(@ARGV));
		}
	elsif ($a eq "--no-cleanup") {
		$no_cleanup = 1;
		}
	elsif ($a eq "--skip-cleanup") {
		$no_cleanup = 2;
		}
	elsif ($a eq "--output") {
		$output = 1;
		}
	elsif ($a eq "--migrate") {
		$migrate = shift(@ARGV);
		}
	elsif ($a eq "--user") {
		$webmin_user = shift(@ARGV);
		}
	elsif ($a eq "--pass") {
		$webmin_pass = shift(@ARGV);
		}
	elsif ($a eq "--web-feature") {
		$web = shift(@ARGV);
		&indexof($web, @plugins) >= 0 || &usage("$web is not a plugin");
		&plugin_call($web, "feature_provides_web") ||
			&usage("$web is not a website plugin");
		}
	elsif ($a eq "--ssl-feature") {
		$ssl = shift(@ARGV);
		&indexof($ssl, @plugins) >= 0 || &usage("$ssl is not a plugin");
		}
	elsif ($a eq "--list-tests") {
		$list_tests = 1;
		}
	elsif ($a eq "--script") {
		push(@testscripts, split(/\s+/, shift(@ARGV)));
		}
	elsif ($a eq "--script-db") {
		$scriptdb = shift(@ARGV);
		}
	elsif ($a eq "--version") {
		push(@testversions, split(/\s+/, shift(@ARGV)));
		}
	elsif ($a eq "--template") {
		$tmplname = shift(@ARGV);
		$tmplname || &usage("--template must be followed by a ".
				    "template name or ID");
		}
	elsif ($a eq "--max-output") {
		$max_output = shift(@ARGV);
		}
	elsif ($a eq "--max-php-version") {
		$max_php_version = shift(@ARGV);
		}
	elsif ($a eq "--timeout") {
		$timeout = shift(@ARGV);
		}
	elsif ($a eq "--letsencrypt-domain") {
		$test_letsencrypt_domain = shift(@ARGV);
		}
	elsif ($a eq "--letsencrypt-address") {
		$test_letsencrypt_ip = shift(@ARGV);
		}
	else {
		&usage("Unknown parameter $a");
		}
	}

if ($tmplname) {
	push(@create_args, [ 'template', $tmplname ]);
	}

($test_domain_user) = &unixuser_name($test_domain);
($test_domain_group) = &unixgroup_name($test_domain);
($test_rename_domain_user) = &unixuser_name($test_rename_domain);
($test_clone_domain_user) = &unixuser_name($test_clone_domain);
($test_ssl_subdomain_user) = &unixuser_name($test_ssl_subdomain);
$prefix = &compute_prefix($test_domain, $test_domain_group, undef, 1);
$rename_prefix = &compute_prefix($test_rename_domain, $test_rename_domain_user,
				 undef, 1);
$clone_prefix = &compute_prefix($test_clone_domain, $test_clone_domain_user,
				 undef, 1);
$ssl_prefix = &compute_prefix($test_ssl_subdomain, $test_ssl_subdomain_user,
			      undef, 1);

%test_domain = ( 'dom' => $test_domain,
		 'prefix' => $prefix,
		 'user' => $test_domain_user,
		 'group' => $test_domain_user,
		 'template' => &get_init_template() );
$test_full_user = &userdom_name($test_user, \%test_domain);
$test_user_extra = $test_user."_extra";
$test_full_user_extra = &userdom_name($test_user_extra, \%test_domain);
$test_full_atuser = &userdom_name($test_user, \%test_domain, 6);
$test_full_user_mysql = &mysql_username($test_full_user);
$test_full_user_mysql_extra = &mysql_username($test_full_user_extra);
$test_user_mysql_extra = &mysql_username($test_user_extra);
$test_full_user_postgres = &postgres_username($test_full_user);
($test_target_domain_user) = &unixuser_name($test_target_domain);
$test_target_domain_db = 'targetdb';
$test_domain_home = $test_domain{'home'} =
	&server_home_directory(\%test_domain);
$test_domain_html = $test_domain_home.'/public_html';
$test_full_user_home = $test_domain_home.'/homes/'.$test_user;
$test_domain_db = &database_name(\%test_domain);

%test_rename_domain = ( 'dom' => $test_rename_domain,
		        'prefix' => $rename_prefix,
       		        'user' => $test_rename_domain_user,
		        'group' => $test_rename_domain_user,
		        'template' => &get_init_template() );
$test_rename_full_user = &userdom_name($test_user, \%test_drename_omain);

%test_clone_domain = ( 'dom' => $test_clone_domain,
		       'prefix' => $clone_prefix,
       		       'user' => $test_clone_domain_user,
		       'group' => $test_clone_domain_user,
		       'template' => &get_init_template() );
$test_clone_domain_home = $test_clone_domain{'home'} =
	&server_home_directory(\%test_clone_domain);
$test_clone_domain_db = &database_name(\%test_clone_domain);
$test_full_clone_user = &userdom_name($test_user, \%test_clone_domain);
$test_full_clone_user_mysql = &mysql_username($test_full_clone_user);

%test_ssl_subdomain = ( 'dom' => $test_ssl_subdomain,
		        'prefix' => $ssl_prefix,
       		        'user' => $test_ssl_subdomain_user,
		        'group' => $test_ssl_subdomain_user,
		        'template' => &get_init_template() );
$test_ssl_subdomain{'home'} = &server_home_directory(\%test_ssl_subdomain);

# Create various wget commands
$webmin_wget_command = "wget -q -O - --cache=off --proxy=off --http-user=$webmin_user --http-passwd=$webmin_pass --user-agent=Webmin ";
$admin_webmin_wget_command = "wget -q -O - --cache=off --proxy=off --http-user=$test_admin --http-passwd=smeg --user-agent=Webmin ";
$owner_webmin_wget_command = "wget -q -O - --cache=off --proxy=off --http-user=$test_domain_user --http-passwd=smeg --user-agent=Webmin ";

&get_miniserv_config(\%miniserv);
$webmin_proto = "http";
if ($miniserv{'ssl'}) {
	eval "use Net::SSLeay";
	$webmin_proto = "https" if (!$@);
	}
$webmin_port = $miniserv{'port'};
$webmin_url = "$webmin_proto://localhost:$webmin_port";
if ($webmin_proto eq "https") {
	$webmin_wget_command .= "--no-check-certificate ";
	$admin_webmin_wget_command .= "--no-check-certificate ";
	$owner_webmin_wget_command .= "--no-check-certificate ";
	}
$normal_agent_wget_command = $webmin_wget_command;
$normal_agent_wget_command =~ s/--user-agent=\S+//;

if (&foreign_installed("usermin")) {
	&foreign_require("usermin");
	&usermin::get_usermin_miniserv_config(\%uminiserv);
	$usermin_port = $uminiserv{'port'};
	$usermin_proto = "http";
	if ($uminiserv{'ssl'}) {
		eval "use Net::SSLeay";
		$usermin_proto = "https" if (!$@);
		}
	}

# Create PostgreSQL password file for root logins
$pg_pass_file = "/tmp/pgpass.txt";
open(PGPASS, ">$pg_pass_file");
print PGPASS "*:*:*:${postgresql::postgres_login}:${postgresql::postgres_pass}\n";
close(PGPASS);
$ENV{'PGPASSFILE'} = $pg_pass_file;
chmod(0600, $pg_pass_file);

# Get the theme for the Webmin user
if ($webmin_user) {
	&foreign_require("acl");
	($uinfo) = grep { $_->{'name'} eq $webmin_user } &acl::list_users();
	$webmin_user_theme = $uinfo ? $uinfo->{'theme'} : undef;
	}
$webmin_user_theme ||= $current_theme;

# Check that global configs are setup for the test
$config{'auto_redirect'} && die "auto_redirect must be set to 0";
$config{'spam_client'} eq 'spamassassin' ||
	die "Spam client must be spamassassin";
$config{'ip6enabled'} || die "ip6enabled must be set to 1";

# Work out which DNS server is being used
if ($tmplname) {
	($tmpl) = grep { $_->{'name'} eq $tmplname } &list_templates();
	$tmpl || die "No template named $tmplname exists";
	}
else {
	$tmpl = &get_template(0);
	}

# Work out the template-based certificate paths. Domain IDs are filled in
# from list-domains after each server has been created.
$test_domain_tmpl = $tmplname ? $tmpl :
	&get_template(&get_init_template());
%test_cert_domain = ( %test_domain,
		      'template' => $test_domain_tmpl->{'id'},
		      'id' => '${DOMAIN_ID}' );
$test_domain_key = &default_certificate_file(\%test_cert_domain, "key");
$test_domain_cert = &default_certificate_file(\%test_cert_domain, "cert");

# Child servers use the explicitly selected template, or the configured
# initial sub-server template when none was selected.
$test_sub_tmpl = $tmplname ? $tmpl :
	&get_template(&get_init_template(1));
%test_ssl_child_domain = ( 'dom' => $test_ssl_subdomain,
			   'prefix' => $prefix,
			   'user' => $test_domain_user,
			   'group' => $test_domain_user,
			   'template' => $test_sub_tmpl->{'id'},
			   'id' => '${SSL_SUBDOMAIN_ID}' );
$test_ssl_child_domain{'home'} =
	&server_home_directory(
		{ %test_ssl_child_domain, 'parent' => 1 }, \%test_domain);
$test_ssl_subdomain_key =
	&default_certificate_file(\%test_ssl_child_domain, "key");
$test_ssl_subdomain_cert =
	&default_certificate_file(\%test_ssl_child_domain, "cert");

# The second SSL server is also a child, but has its own runtime ID.
%test_ssl2_child_domain = ( %test_ssl_child_domain,
			    'dom' => $test_ssl2_subdomain,
			    'id' => '${SSL2_SUBDOMAIN_ID}' );
$test_ssl2_child_domain{'home'} =
	&server_home_directory(
		{ %test_ssl2_child_domain, 'parent' => 1 }, \%test_domain);
$test_ssl2_subdomain_key =
	&default_certificate_file(\%test_ssl2_child_domain, "key");
$test_ssl2_subdomain_cert =
	&default_certificate_file(\%test_ssl2_child_domain, "cert");

# Later SSL tests re-create the first subdomain as an independent server.
%test_ssl_independent_domain = ( %test_ssl_subdomain,
				 'template' => $test_domain_tmpl->{'id'},
				 'id' => '${SSL_SUBDOMAIN_ID}' );
$test_ssl_independent_key =
	&default_certificate_file(\%test_ssl_independent_domain, "key");
$test_ssl_independent_cert =
	&default_certificate_file(\%test_ssl_independent_domain, "cert");

if ($tmpl->{'dns_cloud'} =~ /^remote_(\S+)$/) {
	$dnsserver = $1;
	}
else {
	$dnsserver = "127.0.0.1";
	}

$_config_tests = [
	# Just validate global config
	{ 'command' => 'check-config.pl' },

	# Is lookup-domain running?
	{ 'command' => 'ps auxwww | grep -v grep | grep lookup-domain-daemon' },
	
	# Bandwidth monitoring enabled?
	{ 'command' => 'grep bw_active=1 '.$module_config_directory.'/config' },

	# Has some backup keys
	defined(&list_backup_keys) ?
		( { 'command' => 'list-backup-keys.pl',
		    'args' => [ [ 'multiline' ] ],
		    'grep' => 'Description' } ) :
		( ),

	# Is Webmin running?
	{ 'command' => $normal_agent_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/",
	},
	];

$domains_tests = [
	# Make sure domain creation works
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( [ 'virtualmin-awstats' ] ) : ( ),
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Make sure the domain was created
	{ 'command' => 'list-domains.pl',
	  'grep' => "^$test_domain",
	},

	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check SMTP to admin mailbox
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_domain_user.'@'.$test_domain ] ],
	},

	# Check IMAP and POP3 for admin mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Check PostgreSQL login
	$config{'postgres'} ?
		&postgresql_login_commands($test_domain_user, 'smeg',
					   $test_domain_db, $test_domain_home)
		: ( ),

	# Check AWstats login
	&indexof('virtualmin-awstats', @plugins) >= 0 ? (
		{ 'command' => $wget_command.'http://'.$test_domain_user.':smeg@'.$test_domain.'/cgi-bin/awstats.pl',
		  'grep' => 'AWStats',
		},
		) : ( ),

	# Check PHP execution
	{ 'command' => 'echo "<?php phpinfo(); ?>" >~'.
		       $test_domain_user.'/public_html/test.php',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
	  'grep' => 'PHP Version',
	},

	# Enable PHP error log
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'php-log', 'logs/php_error_log' ] ],
	},

	# Write to PHP error log
	{ 'command' => 'echo "<?php error_log(\"foo\"); ?>" >~'.
		       $test_domain_user.'/public_html/log.php',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/log.php',
	},

	# Check PHP error log
	{ 'command' => 'cat '.$test_domain_home.'/logs/php_error_log',
	  'grep' => 'foo',
	},

	# Check log rotation for the PHP error log
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'feature' => 'logrotate' ] ],
	},

	# Turn off PHP error log
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'no-php-log' ] ],
	},

	# Write a PHP error, which won't get logged
	{ 'command' => 'echo "<?php error_log(\"bar\"); ?>" >~'.
		       $test_domain_user.'/public_html/log.php',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/log.php',
	},

	# Check PHP error log
	{ 'command' => 'cat '.$test_domain_home.'/logs/php_error_log',
	  'antigrep' => 'bar',
	},

	# Re-enable PHP error log
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'php-log', 'logs/php_error_log' ] ],
	},

	# Check log rotation for the PHP error log again
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'feature' => 'logrotate' ] ],
	},

	# Create a test PHP script
	{ 'command' => 'echo "<?php system(\'id -a\'); '.
		       'echo php_sapi_name(),\' \'; '.
		       'echo phpversion(); ?>" >~'.
		       $test_domain_user.'/public_html/test.php',
	},

	# Enable content negotiation for extensionless PHP requests
	{ 'command' => 'echo "Options +MultiViews" >~'.
		       $test_domain_user.'/public_html/.htaccess',
	},

	# Create a test sub-directory
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.' -c "mkdir ~/public_html/foo"',
	},

	# Create a test PHP script in the sub-directory
	{ 'command' => 'echo "<?php system(\'id -a\'); '.
		       'echo php_sapi_name(),\' \'; '.
		       'echo phpversion(); ?>" >~'.
		       $test_domain_user.'/public_html/foo/test.php',
	},

	$supports_cgi ? (
		# Switch PHP mode to CGI
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'cgi' ] ],
		},

		# Validate PHP mode
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: cgi' ],
		},

		# Validate PHP mode cache
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'simple-multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: cgi' ],
		},

		# Check PHP running via CGI
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'cgi-fcgi' ],
		},

		# Set the PHP version for a sub-directory
		{ 'command' => 'set-php-directory.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'dir' => 'foo' ],
			      [ 'version' => $max_php_version ] ],
		},

		# Make sure it worked
		{ 'command' => 'list-php-directories.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'multiline' ] ],
		  'grep' => [ '/foo$',
			      'PHP version: '.$max_php_version ],
		},

		# Make sure it really worked
		{ 'command' => $wget_command.'http://'.$test_domain.'/foo/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      $max_php_version,
			      'cgi-fcgi' ],
		},

		# Delete the custom PHP directory
		{ 'command' => 'delete-php-directory.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'dir' => 'foo' ] ],
		},

		# Make sure it is gone
		{ 'command' => 'list-php-directories.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'multiline' ] ],
		  'antigrep' => [ '/foo$' ],
		},
		) : ( ),

	$supports_fcgid ? (
		# Switch PHP mode to fCGId
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'fcgid' ] ],
		},

		# Validate PHP mode
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: fcgid' ],
		},

		# Validate PHP mode cache
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'simple-multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: fcgid' ],
		},

		# Check PHP running via fCGId
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'cgi-fcgi' ],
		},

		# Check PHP running via fCGId through MultiViews
		{ 'command' => $wget_command.'http://'.$test_domain.'/test',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'cgi-fcgi' ],
		},

		# Set the PHP version for a sub-directory
		{ 'command' => 'set-php-directory.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'dir' => 'foo' ],
			      [ 'version' => $max_php_version ] ],
		},

		# Make sure it worked
		{ 'command' => 'list-php-directories.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'multiline' ] ],
		  'grep' => [ '/foo$',
			      'PHP version: '.$max_php_version ],
		},

		# Make sure it really worked
		{ 'command' => $wget_command.'http://'.$test_domain.'/foo/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      $max_php_version,
			      'cgi-fcgi' ],
		},

		# Delete the custom PHP directory
		{ 'command' => 'delete-php-directory.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'dir' => 'foo' ] ],
		},

		# Make sure it is gone
		{ 'command' => 'list-php-directories.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'multiline' ] ],
		  'antigrep' => [ '/foo$' ],
		},
		) : ( ),

	$supports_fpm ? (
		# Switch PHP mode to FPM
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'fpm' ] ],
		},

		# Validate PHP mode
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: fpm' ],
		},

		# Validate PHP mode cache
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'simple-multiline' ],
			      [ 'domain', $test_domain ] ],
		  'grep' => [ 'PHP execution mode: fpm' ],
		},

		# Check PHP running via FPM
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'fpm-fcgi' ],
		},

		# Switch to an FPM socket file
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'php-fpm-socket' ] ],
		},
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'fpm-fcgi' ],
		  'sleep' => 1,
		},

		# Switch back to an FPM port
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'php-fpm-port' ] ],
		},
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => [ 'uid=[0-9]+\\('.$test_domain_user.'\\)',
			      'fpm-fcgi' ],
		  'sleep' => 1,
		},
		) : ( ),

	# Switch PHP mode to None
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'mode', 'none' ] ],
	},

	# Validate PHP mode
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'PHP execution mode: none' ],
	},

	# Validate PHP mode cache
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'simple-multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'PHP execution mode: none' ],
	},

	# Check PHP scripts don't run
	{ 'command' => 'echo "<?php print 22222+22222; ?>" >~'.
		       $test_domain_user.'/public_html/test.php',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
	  'antigrep' => '44444',
	  'grep' => '22222\+22222',
	},

	# Switch PHP mode to one that works
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'default-mode' ] ],
	},

	# Check that script runs now
	{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
	  'grep' => '44444',
	  'antigrep' => '22222\+22222',
	  'sleep' => 1,
	},

	# Disable a feature
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'webalizer' ] ],
	},

	# Re-enable a feature
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'webalizer' ] ],
	},

	# Change some attributes
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'desc' => 'New description' ],
		      [ 'pass' => 'newpass' ],
		      [ 'quota' => 555*1024 ],
		      [ 'bw' => 666*1024 ] ],
	},

	# Check attribute changes
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'Password: newpass',
		      'Description: New description',
		      'Server quota: 555',
		      'Bandwidth limit: 666', ],
	},

	# Check new FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':newpass@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check new IMAP and POP3 for admin mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'newpass' ],
		      [ 'server', &get_system_hostname() ] ],
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'newpass' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check new Webmin password
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password newpass '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check new MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -pnewpass '.$test_domain_db.' -e "select version()"',
	},

	# Check new AWstats password
	&indexof('virtualmin-awstats', @plugins) >= 0 ? (
		{ 'command' => $wget_command.'http://'.$test_domain_user.':newpass@'.$test_domain.'/cgi-bin/awstats.pl',
		  'grep' => 'AWStats',
		},
		) : ( ),

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ],
		      @create_args, ],
	},

	# Make sure it worked
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_subdomain ] ],
	  'grep' => [ 'Description: Test sub-domain',
		      'Parent domain: '.$test_domain ],
	},

	# Add some DNS records
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing A 1.2.3.4' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record-with-ttl', 'ttltest A 3600 5.6.7.8' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', '@ TXT apex test record' ] ],
	},

	# Verify that it worked
	{ 'command' => 'host -t A testing.'.$test_domain,
	  'grep' => '1.2.3.4',
	},
	{ 'command' => 'host -t A ttltest.'.$test_domain,
	  'grep' => '5.6.7.8',
	},
	{ 'command' => 'dig TXT '.$test_domain,
	  'grep' => 'apex test record',
	},

	# Modify one of the records
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'update-record', 'testing A', 'testing A 5.5.5.5' ] ],
	},

	# Verify that it worked
	{ 'command' => 'host -t A testing.'.$test_domain,
	  'grep' => '5.5.5.5',
	},

	# Delete the records
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-record', 'testing A' ] ],
	  'sleep' => 1,
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-record', 'ttltest A 5.6.7.8' ] ],
	  'sleep' => 1,
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-record', '@ TXT apex test record' ] ],
	  'sleep' => 1,
	},

	# Make sure they are gone
	{ 'command' => 'host -t A testing.'.$test_domain,
	  'fail' => 1,
	},
	{ 'command' => 'host -t A ttltest.'.$test_domain,
	  'fail' => 1,
	},
	{ 'command' => 'dig TXT '.$test_domain,
	  'antigrep' => 'apex test record',
	},

	# Disable SPF, then re-enable
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-spf' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'spf' ] ],
	},

	# Verify the record
	{ 'command' => 'dig TXT '.$test_domain.' ; dig SPF '.$test_domain,
	  'grep' => 'v=spf1',
	  'sleep' => 5,
	},

	# Disable SPF again
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-spf' ] ],
	},

	# Verify the record is gone
	{ 'command' => 'dig TXT '.$test_domain.' ; dig SPF '.$test_domain,
	  'antigrep' => 'v=spf1',
	  'sleep' => 5,
	},

	# Disable DMARC, then re-enable
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-dmarc' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dmarc' ] ],
	},

	# Verify the record
	{ 'command' => 'dig TXT _dmarc.'.$test_domain,
	  'grep' => 'DMARC',
	  'sleep' => 5,
	},

	# Disable DMARC again
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-dmarc' ] ],
	},

	# Verify the record is gone
	{ 'command' => 'dig TXT _dmarc.'.$test_domain,
	  'antigrep' => 'DMARC',
	  'sleep' => 5,
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$jail_tests = [
	# Create a jailed domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      [ 'enable-jail' ],
		      @create_args, ],
	},

	# Make sure it is chroot'd
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => "Jail directory:",
	},

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'shell', '/bin/sh' ] ],
	},

	# Check that the domain owner Unix user is chroot'd
	{ 'command' => 'su '.$test_domain_user." -c 'ls $home_base' | wc -l",
	  'grep' => '^1$',
	},

	# Check that the mailbox Unix user is chroot'd
	{ 'command' => 'su '.$test_full_user." -c 'ls $home_base' | wc -l",
	  'grep' => '^1$',
	},

	# Check the mailbox user's shell
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Shell: /bin/sh' ],
	},

	# Check shells in /etc/passwd
	{ 'command' => 'grep ^'.$test_full_user.': /etc/passwd',
	  'antigrep' => '/bin/sh',
	},

	$supports_fpm ? (
		# Switch PHP mode to FPM
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'fpm' ] ],
		},

		# Make sure that PHP scripts are also chrooted
		{ 'command' => 'echo "<?php system(\'ls '.$home_base.' | wc -l\'); ?>" >~'.
			       $test_domain_user.'/public_html/test.php',
		},
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
		  'grep' => '^1$',
		},
		) : ( ),

	# Change the mailbox user's shell
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'shell' => '/bin/bash' ] ],
	},

	# Check that the mailbox Unix user is chroot'd still
	{ 'command' => 'su '.$test_full_user." -c 'ls $home_base' | wc -l",
	  'grep' => '^1$',
	},

	# Check the mailbox user's shell is the new one
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Shell: /bin/bash' ],
	},

	# Check shells in /etc/passwd again
	{ 'command' => 'grep ^'.$test_full_user.': /etc/passwd',
	  'antigrep' => [ '/bin/bash', '/bin/sh' ],
	},

	# Turn off the chroot
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'disable-jail' ] ],
	},

	# Make sure it is not chroot'd
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => "Jail directory:",
	},

	# Check that the Unix user is not chroot'd
	{ 'command' => 'su '.$test_domain_user." -c 'ls $home_base' | wc -l",
	  'antigrep' => '^1$',
	},

	# Check that the mailbox Unix user is not chroot'd
	{ 'command' => 'su '.$test_full_user." -c 'ls $home_base' | wc -l",
	  'antigrep' => '^1$',
	},

	# Check the user's shell was preserved
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Shell: /bin/bash' ],
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];
if (&check_jailkit_support()) {
	$jail_tests = [ { 'command' => 'echo Jailkit support is not available on this system' } ];
	}

$disable_tests = [
	# Create a domain that we will disable
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Disable the whole domain
	{ 'command' => 'disable-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	},

	# Check that it was disabled
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Disabled: Manually',
	},

	# Test that DNS lookup fails
	{ 'command' => 'host -t A '.$test_domain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Test that DNS lookup works for the disabled domain
	{ 'command' => 'host -t A '.$test_domain.'.disabled',
	  'grep' => &get_default_ip(),
	},

	# Make sure website is gone
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'antigrep' => 'Test home page',
	  'quiet' => 1,
	},

	# Check FTP login fails
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'grep' => 'Login incorrect',
	  'fail' => 1,
	},

	# Check IMAP and POP3 for admin mailbox fails
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'fail' => 1,
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'fail' => 1,
	},

	# Check Webmin login fails
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	  'fail' => 1,
	},

	# Make sure MySQL login is no longer working
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	  'fail' => 1,
	},

	$config{'postgres'} ?
		# Make sure PostgreSQL login doesn't work
		&postgresql_login_commands($test_domain_user, 'smeg',
                                           $test_domain_db, $test_domain_home,
					   1)
		: ( ),

	# Check FTP login as the mailbox fails
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_full_user.':smeg@localhost/',
	  'grep' => 'Login incorrect',
	  'fail' => 1,
	},

	# Check IMAP and POP3 for mailbox fails
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'fail' => 1,
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'fail' => 1,
	},

	# Re-enable the domain
	{ 'command' => 'enable-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	},

	# Check website again
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Validate all features
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Schedule a disable for a few seconds into the future
	{ 'command' => 'disable-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'schedule' => 0.0001 ] ],
	},

	# Check that it shows up in list-domains
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Disable scheduled on',
	},

	# Wait a bit for the disable time
	{ 'command' => 'sleep 8',
	},

	# Run a schedule collection, which should trigger the disable
	{ 'command' => $module_config_directory."/collectinfo.pl",
	  'antigrep' => 'Already running',
	  'tries' => 10,
	},

	# Check that it was disabled
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Disabled: Manually configured schedule',
	},

	# Make sure website is gone
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'antigrep' => 'Test home page',
	  'quiet' => 1,
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# Mailbox tests
$mailbox_tests = [
	# Create a domain for testing
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mail' ], [ 'mysql' ],
		      @create_args, ],
        },

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Make sure the mailbox exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "^$test_user",
	},

	# Check attributes
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Password: smeg',
		      'Email address: '.$test_user.'@'.$test_domain,
		      'Home byte quota: '.(100*1024*1024) ],
	  'antigrep' => [ 'Home quota expected:' ],
	},

	# Check Unix account
	{ 'command' => $gconfig{'os_type'} =~ /-linux/ ? 
			'su -s /bin/sh '.$test_full_user.' -c "id -a"' :
			'id -a '.$test_full_user,
	  'grep' => 'uid=',
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_full_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check SMTP to mailbox
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_user.'@'.$test_domain ] ],
	},

	# Check IMAP and POP3 for mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Modify the user
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'pass' => 'newpass' ],
		      [ 'real' => 'New name' ],
		      [ 'quota' => 200*1024 ],
		      [ 'add-mysql' => $test_domain_user ],
		      [ 'add-email' => 'extra@'.$test_domain ] ],
	},

	# Validate the modifications
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Password: newpass',
		      'Real name: New name',
		      'Home byte quota: '.(200*1024*1024),
		      'Databases:.*'.$test_domain_user,
		      'Extra addresses:.*extra@'.$test_domain, ],
	  'antigrep' => [ 'Home quota expected:' ],
	},

	# Check user's MySQL login
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -pnewpass '.$test_domain_db.' -e "select version()"',
	},

	# Break the quota by editing directly
	{ 'command' => 'setquota '.$test_full_user.' 555555 555555 0 0 '.
		       $config{'home_quotas'},
	},

	# Make sure the cached quota is still known
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Home byte quota expected: '.(200*1024*1024) ],
	},

	# Fix the broken quota
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'apply-all-quotas' ] ],
	},

	# Check the fix
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Home byte quota: '.(200*1024*1024) ],
	  'antigrep' => [ 'Home byte quota expected:' ],
	},

	# Delete the user
	{ 'command' => 'delete-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user' => $test_user ] ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# SSH user tests
$sshuser_tests = [
	# Create a domain for testing
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      @create_args, ],
        },

	# Generate a keypair for SSH
	{ 'command' => 'rm -f '.$test_ssh_private_key.' '.$test_ssh_public_key,
	},
	{ 'command' => 'ssh-keygen -f '.$test_ssh_private_key.' </dev/null',
	},

	# Add a user with an SSH key
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'shell', '/bin/sh' ],
		      [ 'ssh-pubkey', $test_ssh_public_key ] ],
	},

	# Make sure we can SSH as that user
	{ 'command' => 'ssh -i '.$test_ssh_private_key.' '.$test_full_user.'@localhost echo OK',
	  'grep' => 'OK',
	},

	# Remove the user
	{ 'command' => 'delete-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user' => $test_user ] ],
	},

	# Re-create without an SSH key
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'shell', '/bin/sh' ] ],
	},

	# SSH should now fail
	{ 'command' => 'ssh -i '.$test_ssh_private_key.' '.$test_full_user.'@localhost echo OK',
	  'antigrep' => 'OK',
	  'fail' => 1,
	},

	# Add an SSH key to the user
	{ 'command' => 'modify-user.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'user', $test_user ],
		      [ 'ssh-pubkey', $test_ssh_public_key ],
		    ],
	},

	# SSH should now work again
	{ 'command' => 'ssh -i '.$test_ssh_private_key.' '.$test_full_user.'@localhost echo OK',
	  'grep' => 'OK',
	},

	# Cleanup the key
	{ 'command' => 'rm -f '.$test_ssh_private_key.' '.$test_ssh_public_key,
	  'cleanup' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

# Alias tests
$alias_tests = [
	# Create a domain for the aliases
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mail' ], [ 'dns' ],
		      @create_args, ],
        },

	# Add a test alias
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Make sure it was created
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_alias.'@'.$test_domain,
		      'To: nobody@webmin.com',
		      'To: nobody@virtualmin.com' ],
	},

	# Create another alias
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias_two ],
		      [ 'to', 'nobody@webmin.com' ] ],
	},

	# Make sure the mail server sees it
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_alias.'@'.$test_domain ] ],
	},

	# Delete the alias
	{ 'command' => 'delete-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from' => $test_alias ] ],
	},

	# Make sure the server no longer sees it
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_alias.'@'.$test_domain ] ],
	  'fail' => 1,
	},

	# Make sure the other alias still exists
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => '^'.$test_alias_two.'@'.$test_domain,
	},

	# Create a simple autoreply alias
	{ 'command' => 'create-simple-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'autoreply', 'Test autoreply' ] ],
	},

	# Make sure it was created
	{ 'command' => 'list-simple-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Autoreply message: Test autoreply' ],
	},

	# Turn off mail
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'mail' ] ],
	},

	# Turn mail back on again
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'mail' ] ],
	},

	# Make sure aliases still exist
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => '^'.$test_alias_two.'@'.$test_domain,
	},
	{ 'command' => 'list-simple-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Autoreply message: Test autoreply' ],
	},

	# Cleanup the aliases and domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$atalias_tests = &convert_to_atmail($alias_tests);

# Reseller tests
$reseller_tests = [
	# Create a reseller
	{ 'command' => 'create-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test reseller' ],
		      [ 'email', $test_reseller.'@'.$test_domain ],
		      [ 'unix' ] ],
	},

	# Verify that he exists
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'multiline' ] ],
	  'grep' => [ '^'.$test_reseller,
		      'Description: Test reseller',
		      'Email: '.$test_reseller.'@'.$test_domain,
		    ],
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_reseller.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_reseller.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Make changes
	{ 'command' => 'modify-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'desc', 'New description' ],
		      [ 'email', 'newmail@'.$test_domain ],
		      [ 'max-doms', 66 ],
		      [ 'allow', $web ],
		      [ 'pass', 'smeg2' ],
		      [ 'logo', 'http://'.$test_domain.'/logo.gif' ],
		      [ 'link', 'http://'.$test_domain ] ],
	},

	# Check new reseller details
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'multiline' ] ],
	  'grep' => [ 'Description: New description',
		      'Email: newmail@'.$test_domain,
		      'Maximum domains: 66',
		      'Allowed features:.*'.$web,
		      'Logo URL: http://'.$test_domain.'/logo.gif',
		      'Logo link: http://'.$test_domain,
		    ],
	},

	# Check Webmin login again
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_reseller.' '.
		       '--password smeg2 '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check FTP login again
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_reseller.':smeg2@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Turn off Unix login
	{ 'command' => 'modify-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'no-unix' ] ],
	},

	# Check FTP login again, which should now fail
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_reseller.':smeg2@localhost/',
	  'grep' => 'Login incorrect',
	  'ignorefail' => 1,
	},

	# Turn on Unix login
	{ 'command' => 'modify-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'unix' ] ],
	},

	# Check FTP login again, which should now work
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_reseller.':smeg2@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Create a domain owned by the reseller
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      [ 'reseller', $test_reseller ],
		      @create_args, ],
        },

	# Make sure the domain is owned by the reseller
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Reseller: '.$test_reseller ],
	},
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Owned servers: '.$test_domain ],
	},

	# Change to no reseller
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'reseller', 'NONE' ] ],
	},

	# Verify that it worked
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'Reseller: '.$test_reseller ],
	},
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'Owned servers: '.$test_domain ],
	},

	# Switch to the reseller again
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'reseller', $test_reseller ] ],
	},

	# Verify ownership
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Reseller: '.$test_reseller ],
	},
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'name', $test_reseller ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Owned servers: '.$test_domain ],
	},

	# Create a second reseller
	{ 'command' => 'create-reseller.pl',
	  'args' => [ [ 'name', $test_reseller_two ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test reseller two' ],
		      [ 'email', $test_reseller_two.'@'.$test_domain ],
		      [ 'unix' ] ],
	},

	# Add him to the domain
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-reseller', $test_reseller_two ] ],
	},

	# Verify ownership by both
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Reseller: '.$test_reseller.' '.$test_reseller_two ],
	},
	{ 'command' => 'list-resellers.pl',
	  'args' => [ [ 'name', $test_reseller_two ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Owned servers: '.$test_domain ],
	},

	# Take away ownership
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'delete-reseller', $test_reseller_two ] ],
	},

	# Verify ownership again
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'Reseller:.*'.$test_reseller_two ],
	},

	# Backup the domain
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the reseller
	{ 'command' => 'delete-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ] ],
	},

	# Delete the domain in preparation for a restore
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Check that a restore fails
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	  'fail' => 1,
	},

	# Check that a restore with warnings skipped works
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'skip-warnings' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Delete the reseller and domain
	{ 'command' => 'delete-reseller.pl',
	  'args' => [ [ 'name', $test_reseller ] ],
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	{ 'command' => 'delete-reseller.pl',
	  'args' => [ [ 'name', $test_reseller_two ] ],
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	];

# Script tests
$script_tests = [
	# Create a domain for the scripts
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'mysql' ], [ 'dns' ],
		      @create_args, ],
        },

	# Install SugarCRM
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'sugarcrm' ],
		      [ 'path', '/' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'opt', 'demo 1' ],
		      [ 'opt', 'nowizard 1' ],
		      [ 'version', 'latest' ] ],
	  'timeout' => 300,
	  'antigrep' => 'partially complete',
	},

	# Check that it was registered
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'name-only' ] ],
	  'grep' => 'sugarcrm',
	},

	# Check that it works
	{ 'command' => $wget_command.'http://'.$test_domain.'/',
	  'grep' => 'SugarCRM|modules/Users/login.css',
	},

	# Un-install
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'sugarcrm' ] ],
	},

	# Check that it's gone
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'name-only' ] ],
	  'antigrep' => 'sugarcrm',
	},

	# Upgrade PHP version on the domain if possible
	{ 'command' => 'set-php-directory.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'dir', '.' ],
		      [ 'version', $max_php_version ] ],
	  'ignorefail' => 1,
	},

	# List all scripts
	{ 'command' => 'list-available-scripts.pl',
	  'grep' => 'WordPress',
	},

	# Install Wordpress
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ],
		      [ 'path', '/wordpress' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'version', 'latest' ] ],
	  'antigrep' => 'partially complete',
	},

	# Check that it works
	{ 'command' => $wget_command.'http://'.$test_domain.'/wordpress/',
	  'grep' => 'WordPress',
	},

	# Check script list
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: wordpress',
		      'Directory: /home/'.$test_domain_user.
			'/public_html/wordpress',
		      'Database: '.$test_domain_db.' ',
		      'URL: http(s?)://'.$test_domain.'/wordpress',
		    ],
	},

	# Un-install
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ] ],
	},

	# Install with it's own DB
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ],
		      [ 'path', '/wordpress' ],
		      [ 'db', 'mysql '.$test_domain_db.'_wp' ],
		      [ 'newdb' ],
		      [ 'version', 'latest' ] ],
	  'antigrep' => 'partially complete',
	},

	# Check that it works with it's own DB
	{ 'command' => $wget_command.'http://'.$test_domain.'/wordpress/',
	  'grep' => 'WordPress',
	},

	# Check script list
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: wordpress',
		      'Directory: /home/'.$test_domain_user.
			'/public_html/wordpress',
		      'Database: '.$test_domain_db.'_wp ',
		      'URL: http(s?)://'.$test_domain.'/wordpress',
		    ],
	},

	# Un-install
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ] ],
	},

	# Make sure the DB is gone
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_domain_db.'_wp',
	},

	# Install Wordpress
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ],
		      [ 'path', '/wordpress' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'version', 'latest' ] ],
	  'antigrep' => 'partially complete',
	},

	# Re-register it
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'wordpress' ],
		      [ 'deregister' ], ],
	},

	# Check that it's gone
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'name-only' ] ],
	  'antigrep' => 'wordpress',
	},

	# Re-detect it
	{ 'command' => 'detect-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'wordpress:', 'Newly detected' ],
	},

	# Check that it's back
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: wordpress',
		      'Database: '.$test_domain_db.' ',
		    ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# GPL Script tests
$gplscript_tests = [
	# Create a domain for the scripts
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'mysql' ], [ 'dns' ],
		      @create_args, ],
        },

	# List all scripts
	{ 'command' => 'list-available-scripts.pl',
	  'grep' => 'RoundCube',
	},

	# Install Roundcube
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ],
		      [ 'path', '/roundcube' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'atleast-version', '1.3.17' ] ],
	  'antigrep' => 'partially complete',
	},

	# Check that it works
	{ 'command' => $wget_command.'http://'.$test_domain.'/roundcube/',
	  'grep' => 'Welcome to Roundcube Webmail',
	},

	# Check script list
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: roundcube',
		      'Directory: /home/'.$test_domain_user.
			'/public_html/roundcube',
		      'Database: '.$test_domain_db.' ',
		      'URL: http(s?)://'.$test_domain.'/roundcube',
		    ],
	},

	# Un-install
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ] ],
	},

	# Install with it's own DB
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ],
		      [ 'path', '/roundcube' ],
		      [ 'db', 'mysql '.$test_domain_db.'_roundcube' ],
		      [ 'newdb' ],
		      [ 'atleast-version', '1.3.17' ] ],
	  'antigrep' => 'partially complete',
	},

	# Check that it works with it's own DB
	{ 'command' => $wget_command.'http://'.$test_domain.'/roundcube/',
	  'grep' => 'Welcome to Roundcube Webmail',
	},

	# Check script list
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: roundcube',
		      'Directory: /home/'.$test_domain_user.
			'/public_html/roundcube',
		      'Database: '.$test_domain_db.'_roundcube ',
		      'URL: http(s?)://'.$test_domain.'/roundcube',
		    ],
	},

	# Un-install
	{ 'command' => 'delete-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ] ],
	},

	# Make sure the DB is gone
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_domain_db.'_roundcube',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

if ($supports_fpm) {
	$fpmscript_tests = [ @$script_tests ];
	splice(@$fpmscript_tests, 1, 0,
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'fpm' ] ],
		});
	}
else {
	$fpmscript_tests = [];
	}

# Test that testable scripts install OK and don't 500
$allscript_tests = [
	# Create a domain for the scripts
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'mysql' ], [ 'dns' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Use fcgid PHP mode so we can switch versions
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'mode', 'fcgid' ] ],
	},
	];

# Test each script that we can
my $done_postgres = 0;
foreach my $sname (&list_scripts(1)) {
	next if (@testscripts && &indexof($sname, @testscripts) < 0);
	my $script = &get_script($sname);
	next if (!$script);
	my $tfunc = $script->{'testable_func'};
	next if (!$tfunc || !defined(&$tfunc));
	my $tpfunc = $script->{'testpath_func'};
	my $tipfunc = $script->{'testinstallpath_func'};
	my $tafunc = $script->{'testargs_func'};

	# Work out which versions to install
	my @ivers;
	if (!@testversions) {
		@ivers = @{$script->{'install_versions'}};
		}
	else {
		@ivers = @testversions;
		}

	foreach my $ver (@ivers) {
		my $testable = &$tfunc($ver);
		next if (!$testable);

		# Enable postgres if the script needs it
		my $dbfunc = $script->{'dbs_func'};
		if (defined(&$dbfunc)) {
			my @dbs = &$dbfunc(\%test_domain, $ver);
			if (&indexof("mysql", @dbs) < 0 &&
			    &indexof("postgres", @dbs) >= 0 &&
			    !$done_postgres++) {
				push(@$allscript_tests,
				     { 'command' => 'enable-feature.pl',
				       'args' => [ [ 'domain', $test_domain ],
						   [ 'postgres' ],
						 ],
				     });
				}
			}

		my $ipath = defined(&$tipfunc) ? &$tipfunc($ver) : "/";
		my $path = defined(&$tpfunc) ? &$tpfunc($ver) :
			   $ipath ? $ipath : "/";
		my @args = defined(&$tafunc) ? &$tafunc($ver) : ();
		if (&indexof($ver, @{$script->{'install_versions'}}) < 0) {
			push(@args, [ 'unsupported' ]);
			}
		push(@$allscript_tests,
			# Install it
			{ 'command' => 'install-script.pl',
			  'args' => [ [ 'domain', $test_domain ],
				      [ 'type', $script->{'name'} ],
				      [ 'path', $ipath ],
				      [ 'db', $scriptdb.' '.$test_domain_db ],
				      [ 'version', $ver ],
				      @args,
				    ],
			  'continuefail' => 1,
			  'antigrep' => 'partially complete',
			});

		if ($testable == 1) {
			push(@$allscript_tests,
				# Test that it works
				{ 'command' => $curl_command.
					       'http://'.$test_domain.$path,
				  'antigrep' => 'Test home page',
				  'quiet' => 1,
				  'continuefail' => 1,
				});
			}

		push(@$allscript_tests,
			# Un-install it
			{ 'command' => 'delete-script.pl',
			  'args' => [ [ 'domain', $test_domain ],
				      [ 'type', $script->{'name'} ] ],
			  'continuefail' => 1,
			});
		}
	}

# Cleanup the domain
push(@$allscript_tests,
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	);

# Database tests
$database_tests = [
	# Create a domain for the databases
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      @create_args, ],
        },

	# Add a extra MySQL database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_user.'_extra' ] ],
	},

	# Add an allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'add-host', '1.2.3.4' ] ],
	},

	# Check that we can login to MySQL
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_extra -e "select version()"',
	},

	# Check MySQL extra login creation
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user_mysql_extra ],
		      [ 'pass', 'smeg' ],
		      [ 'mysql', $test_domain_db ],
		      [ 'db-only' ] ],
	},

	# Check MySQL extra login
	{ 'command' => 'mysql -u '.$test_full_user_mysql_extra.' -psmeg '.$test_domain_db.' -e "select version()"',
	},
	
	# Make sure the MySQL database appears
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => '^'.$test_domain_user.'_extra',
	},

	# Check for allowed DB hosts
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Allowed mysql hosts:.*1\\.2\\.3\\.4',
	},

	# Create a mailbox user with access to the DBs
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'mysql', $test_domain_db ] ],
	},

	# Verify that mailbox user exists and has DB access
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Databases: '.$test_domain_db.' \(mysql\)' ],
	  'antigrep' => [ $test_domain_db.'_extra \(mysql\)' ],
	},

	# Drop the extra MySQL database
	{ 'command' => 'delete-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_user.'_extra' ] ],
	},

	# Check for allowed DB hosts after the drop
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Allowed mysql hosts:.*1\\.2\\.3\\.4',
	},

	# Remove the allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'remove-host', '1.2.3.4' ] ],
	},

	# Make sure the allowed DB is gone
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => 'Allowed mysql hosts:.*1\\.2\\.3\\.4',
	},

	$config{'postgres'} ?
	(
		# Create a PostgreSQL database
		{ 'command' => 'create-database.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'type', 'postgres' ],
			      [ 'name', $test_domain_user.'_extra2' ] ],
		},

		# Make sure the PostgreSQL database appears
		{ 'command' => 'list-databases.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'multiline' ] ],
		  'grep' => '^'.$test_domain_user.'_extra2',
		},

		# Check that we can login
		&postgresql_login_commands($test_domain_user, 'smeg',
					   $test_domain_user.'_extra2',
					   $test_domain_home),

		# Drop the PostgreSQL database
		{ 'command' => 'delete-database.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'type', 'postgres' ],
			      [ 'name', $test_domain_user.'_extra2' ] ],
		},
	) : ( ),

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# Proxy tests
$proxy_xfp_supported = 0;
if ($web eq 'web' && $ssl eq 'ssl') {
	&require_apache();
	$proxy_xfp_supported =
		&indexof('mod_headers', &apache::available_modules()) >= 0;
	}
$proxy_tests = [
	# Create the domain for proxies
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ],
		      $proxy_xfp_supported ?
			( [ $ssl ], [ 'no-ssl-redirect' ] ) : ( ),
		      @create_args, ],
        },

	# Create a proxy to Google
	{ 'command' => 'create-proxy.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google/' ],
		      [ 'url', 'http://www.google.com/' ] ],
	},

	# Test that it works
	{ 'command' => $wget_command.'http://'.$test_domain.'/google/',
	  'grep' => '<title>Google',
	},

	# Check the proxy list
	{ 'command' => 'list-proxies.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => [ '/google/', 'http://www.google.com/' ],
	},

	# Modify the proxy URL
	{ 'command' => 'modify-proxy.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google/' ],
		      [ 'url', 'http://www.bing.com/' ] ],
	},

	# Test that it works with the new URL
	{ 'command' => $wget_command.'http://'.$test_domain.'/google/',
	  'grep' => 'Microsoft Bing',
	},

	# Check the proxy list for the new URL
	{ 'command' => 'list-proxies.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => [ '/google/', 'http://www.bing.com/' ],
	},

	# Delete the proxy
	{ 'command' => 'delete-proxy.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google/' ] ],
	},

	# Check that it's gone from the proxy list
	{ 'command' => 'list-proxies.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'antigrep' => '/google/',
	},

	# Create a proxy to multiple URLs
	{ 'command' => 'create-proxy.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google/' ],
		      [ 'url', 'http://www.google.com/' ],
		      [ 'url', 'http://www.google.com.au/' ] ],
	},

	# Test that it works
	{ 'command' => $wget_command.'http://'.$test_domain.'/google/',
	  'grep' => '<title>Google',
	},

	# Check the proxy list
	{ 'command' => 'list-proxies.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => [ '/google/', 'http://www.google.com/',
		      'http://www.google.com.au/' ],
	},

	# Delete the proxy
	{ 'command' => 'delete-proxy.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google/' ] ],
	},

	# Check that it's gone from the proxy list
	{ 'command' => 'list-proxies.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'antigrep' => '/google/',
	},

	# Enable forwarding of proxy hostname
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'proxy-host' ] ],
	},

	# Make sure it was enabled
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Proxy hostname: Yes',
	},

	$proxy_xfp_supported ? (
		# Create a CGI that reports the headers received by the backend
		{ 'command' => '(echo "#!/bin/sh" ; '.
			       'echo "echo Content-type: text/plain" ; '.
			       'echo echo ; echo env) >~'.
			       $test_domain_user.'/cgi-bin/proxy-xfp.cgi',
		},
		{ 'command' => 'chown '.$test_domain_user.': ~'.
			       $test_domain_user.'/cgi-bin/proxy-xfp.cgi',
		},
		{ 'command' => 'chmod 755 ~'.$test_domain_user.
			       '/cgi-bin/proxy-xfp.cgi',
		},

		# Proxy to the CGI over HTTP while preserving the original host
		{ 'command' => 'create-proxy.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'path', '/proxy-xfp' ],
			      [ 'url', 'http://'.$test_ip_address.
				       '/cgi-bin/proxy-xfp.cgi' ] ],
		},

		# The backend must receive the original frontend protocol
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/proxy-xfp',
		  'grep' => '^HTTP_X_FORWARDED_PROTO=http$',
		},
		{ 'command' => $wget_command.'https://'.$test_domain.
			       '/proxy-xfp',
		  'grep' => '^HTTP_X_FORWARDED_PROTO=https$',
		},

		# Remove the local proxy
		{ 'command' => 'delete-proxy.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'path', '/proxy-xfp' ] ],
		},
	) : ( ),

	# Disable forwarding of proxy hostname
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-proxy-host' ] ],
	},

	# Make sure it was disabled
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Proxy hostname: No',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# Migration tests
$migrate_tests = [
	# Migrate a cPanel backup
	{ 'command' => 'migrate-domain.pl',
	  'args' => [ [ 'type', 'cpanel' ],
		      [ 'source', $migration_cpanel ],
		      [ 'domain', $migration_cpanel_domain ],
		      [ 'pass', 'smeg' ] ],
	  'grep' => [ 'successfully migrated\s+:\s+'.$migration_cpanel_domain,
		      'migrated\s+4\s+mail\s+users',
		      'created\s+1\s+list',
		      'created\s+1\s+database',
		      'migrated\s+1\s+aliases',
		    ],
	  'migrate' => 'cpanel',
	  'timeout' => 360,
	  'always_cleanup' => 1,
	},

	# Make sure cPanel migration worked
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $migration_cpanel_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Username: adam',
		      'Features: unix dir dns mail web webalizer logrotate mysql',
		    ],
	  'migrate' => 'cpanel',
	},

	# Cleanup the cpanel domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $migration_cpanel_domain ] ],
	  'cleanup' => 1,
	  'migrate' => 'cpanel',
	},

	# Migrate a Plesk for Linux backup
	{ 'command' => 'migrate-domain.pl',
	  'args' => [ [ 'type', 'plesk' ],
		      [ 'source', $migration_plesk ],
		      [ 'domain', $migration_plesk_domain ],
		      [ 'pass', 'smeg' ] ],
	  'grep' => [ 'successfully migrated\s+:\s+'.$migration_plesk_domain,
		      'migrated\s+22\s+users',
		      'migrated\s+1\s+alias',
		      'migrated\s+2\s+databases,\s+and\s+created\s+2\s+user',
		    ],
	  'migrate' => 'plesk',
	  'timeout' => 360,
	  'always_cleanup' => 1,
	},

	# Make sure the Plesk domain worked
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $migration_plesk_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Username: urbaman',
		      'Features: unix dir dns mail web webalizer logrotate mysql',
		    ],
	  'migrate' => 'plesk',
	},

	# Cleanup the plesk domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $migration_plesk_domain ] ],
	  'cleanup' => 1,
	  'migrate' => 'plesk',
	},

	];
if (!-d $migration_dir) {
	$migrate_tests = [ { 'command' => 'echo Migration files under '.$migration_dir.' were not found in this system' } ];
	}

# Move domain tests
$move_tests = [
	# Create a parent domain to be moved
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server under the parent
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'content' => 'Test sub-server home page' ],
		      @create_args, ],
	},

	# Create a domain to be the target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'spod' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'db', $test_target_domain_db ],
		      @create_args, ],
        },

	# Add a user to the domain being moved
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ] ],
	},

	# Add an FTP user to the domain being moved
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', 'ftp_'.$test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test FTP user' ],
		      [ 'web' ] ],
	},

	# Install a script into the domain being moved
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ],
		      [ 'path', '/roundcube' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'atleast-version', '1.3.17' ] ],
	  'antigrep' => 'partially complete',
	},

	# Place the logs under the domain to be moved's home
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'access-log', $test_domain_home.'/logs/access_log' ],
		      [ 'error-log', $test_domain_home.'/logs/error_log' ] ],
	},

	# Move under the target
	{ 'command' => 'move-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'parent', $test_target_domain ] ],
	},

	# Check parentage
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Parent domain: '.$test_target_domain,
		      'Username: '.$test_target_domain_user ],
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Parent domain: '.$test_target_domain,
		      'Username: '.$test_target_domain_user ],
	},

	# Make sure the old Unix user is gone
	{ 'command' => 'grep ^'.$test_domain_user.': /etc/passwd',
	  'fail' => 1,
	},

	# Make sure the website still works
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Make sure the sub-server website still works
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test sub-server home page',
	},

	# Check MySQL login under new owner to the moved DB
	{ 'command' => 'mysql -u '.$test_target_domain_user.' -pspod '.$test_domain_db.' -e "select version()"',
	},

	# Make sure MySQL is gone under old owner to the moved DB
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	  'fail' => 1,
	},

	# Make sure MySQL still works for the new owner's own DB
	{ 'command' => 'mysql -u '.$test_target_domain_user.' -pspod '.$test_target_domain_db.' -e "select version()"',
	},

	# Make sure the parent domain and user are correct
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'Parent domain: '.$test_target_domain,
		      'Username: '.$test_target_domain_user ],
	},

	# Make sure the mailbox still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "^$test_user",
	},

	# Make sure the FTP user still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => 'ftp_'.$test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ "^ftp_".$test_user, "Website manager" ],
	},

	# Make sure the script install was updated
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: roundcube',
		      'Directory: /home/'.$test_target_domain_user.
			'/domains/'.$test_domain.'/public_html/roundcube',
		      'Database: '.$test_domain_db.' ',
		      'URL: http(s?)://'.$test_domain.'/roundcube',
		    ],
	},

	# Make sure the Apache logs were moved
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'Access log: /home/'.$test_target_domain_user.
                        '/domains/'.$test_domain.'/.*',
		      'Error log: /home/'.$test_target_domain_user.
                        '/domains/'.$test_domain.'/.*',
		    ],
	},

	# Move back to top-level
	{ 'command' => 'move-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'newuser', $test_domain_user ],
		      [ 'newpass', 'smeg' ] ],
	},

	# Make sure the Unix user is back
	{ 'command' => 'grep ^'.$test_domain_user.': /etc/passwd',
	},

	# Make sure the website still works
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Make sure MySQL is back
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Make sure MySQL still works for the old owner's own DB
	{ 'command' => 'mysql -u '.$test_target_domain_user.' -pspod '.$test_target_domain_db.' -e "select version()"',
	},

	# Make sure the parent domain and user are correct
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => 'Username: '.$test_domain_user,
	  'antigrep' => 'Parent domain:',
	},

	# Make sure the mailbox still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "^$test_user",
	},

	# Make sure the FTP user still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => 'ftp_'.$test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ "^ftp_".$test_user, "Website manager" ],
	},

	# Cleanup the domain being moved
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },

	# Cleanup the target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1 },
	];

# Move alias domain tests
$movealias_tests = [
	# Create a parent domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'logrotate' ],
		      [ 'content' => 'Test old home page' ],
		      @create_args, ],
        },

	# Create an alias of it
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'alias', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test alias-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create a domain to be the target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'spod' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'content' => 'Test new home page' ],
		      @create_args, ],
        },

	# Test HTTP get to the alias
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test old home page',
	},

	# Move to the new target
	{ 'command' => 'move-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_target_domain ] ],
	},

	# Test HTTP get to the alias again
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test new home page',
	},

	# A sub-server can be the alias target while its parent owns the alias.
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_rename_domain ],
		      [ 'parent', $test_target_domain ], [ 'dir' ], [ 'mail' ],
		      @create_args ],
	},
	{ 'command' => 'move-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_rename_domain ] ],
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'alias', $test_rename_domain ],
		      [ 'parent', $test_target_domain ], [ 'name-only' ] ],
	  'grep' => $test_subdomain,
	},
	{ 'command' => 'move-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_target_domain ] ],
	},

	# Cleanup the original parent domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },

	# Cleanup the new target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1 },
	];

# Alias domain tests
$aliasdom_tests = [
	# Create a domain to be the alias target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test alias target page' ],
		      @create_args, ],
        },

	# Add a DNS record to the target
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'add-record', 'testing A 1.2.3.4' ] ],
	},

	# Enable webmail DNS record
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_target_domain ],
		      [ 'webmail' ] ],
	},

	# Create the alias domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'alias', $test_target_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'no-alias-redirect' ],
		      @create_args, ],
	},

	# Test DNS lookups
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},
	{ 'command' => 'host -t A testing.'.$test_domain,
	  'grep' => '1.2.3.4',
	},
	{ 'command' => 'host -t A webmail.'.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# Test HTTP get, which should not redirect
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test alias target page',
	  'antigrep' => 'http://'.$test_target_domain,
	},

	# Test HTTP get to webmail alias
	{ 'command' => $wget_command.'http://webmail.'.$test_domain,
	  'grep' => 'Usermin',
	},

	# Turn off webmail redirect for the alias
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'no-webmail' ] ],
	},

	# Test HTTP get to webmail alias, which will now fail
	{ 'command' => $wget_command.'http://webmail.'.$test_domain,
	  'fail' => 1,
	},

	# But HTTP get to the main domain webmail alias will still work
	{ 'command' => $wget_command.'http://webmail.'.$test_target_domain,
	  'grep' => 'Usermin',
	},

	# Turn back on webmail redirect for the alias
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'webmail' ] ],
	},

	# Test HTTP get to webmail alias again
	{ 'command' => $wget_command.'http://webmail.'.$test_domain,
	  'grep' => 'Usermin',
	},

	# Give alias domain it's own DNS records
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'alias-dns' ] ],
	},

	# Add a DNS record to the alias domain
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing2 A 1.2.3.4' ] ],
	},

	# Make sure it works, and so does the record copied from the target
	{ 'command' => 'host -t A testing2.'.$test_domain,
	  'grep' => '1.2.3.4',
	},
	{ 'command' => 'host -t A testing.'.$test_domain,
	  'grep' => '1.2.3.4',
	},

	# Add a DNS record to the target domain
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'add-record', 'testing3 A 1.2.3.4' ] ],
	},

	# Make sure it's not in the alias
	{ 'command' => 'host -t A testing3.'.$test_domain,
	  'antigrep' => '1.2.3.4',
	  'fail' => 1,
	},

	# Switch alias domain back to copying DNS records
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'no-alias-dns' ] ],
	},

	# Make sure the record is now in the alias
	{ 'command' => 'host -t A testing3.'.$test_domain,
	  'grep' => '1.2.3.4',
	},

	# Enable aliascopy mode
	{ 'command' => 'modify-mail.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'alias-copy' ] ],
	},

	# Create a mailbox in the target
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ] ],
	},

	# Test SMTP to him in the alias domain
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_user.'@'.$test_domain ] ],
	},

	# Test SMTP to a missing user
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', 'bogus@'.$test_domain ] ],
	  'fail' => 1,
	},

	# Try disabling a feature in the main domain used by the alias
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ $web ], [ 'logrotate' ] ],
	  'fail' => 1,
	},

	# Convert to sub-server
	{ 'command' => 'unalias-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Validate to make sure it worked
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Create a web page, and make sure it can be fetched
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'content' => 'Test un-aliased page' ] ],
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test un-aliased page',
	},

	# Make sure mail to the user no longer works
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_user.'@'.$test_domain ] ],
	  'fail' => 1,
	},

	# Delete the alias domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Re-create the alias domain, this time in redirect mode
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'alias', $test_target_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'alias-redirect' ],
		      @create_args, ],
	},

	# Validate that redirect works via HTTP
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => ['Test alias target page',
		     'http://'.$test_target_domain],
	},

	# Turn off alias redirect
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-alias-redirect' ] ],
	},

	# Validate that redirect no longer happens
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test alias target page',
	  'antigrep' => 'http://'.$test_target_domain,
	},

	# Turn on alias redirect again
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'alias-redirect' ] ],
	},

	# Validate that redirect works via HTTP, again
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => ['Test alias target page',
		     'http://'.$test_target_domain],
	},

	# Turn off alias redirect via modify-domain
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-alias-redirect' ] ],
	},

	# Validate that redirect no longer happens
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test alias target page',
	  'antigrep' => 'http://'.$test_target_domain,
	},

	# Turn on alias redirect again via modify-domain
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'alias-redirect' ] ],
	},

	# Validate that redirect works via HTTP, again
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => ['Test alias target page',
		     'http://'.$test_target_domain],
	},

	# Rename the alias domain
	{ 'command' => 'rename-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'new-domain', $test_rename_domain ] ],
	},

	# Make sure that a redirect to the target still works
	{ 'command' => $wget_command.'http://'.$test_rename_domain,
	  'grep' => ['Test alias target page',
		     'http://'.$test_target_domain],
	},

	# Cleanup the target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1 },
	];

# Backup tests
@post_restore_tests = (
	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},
	{ 'command' => 'host -t A www.'.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Test HTTP get of alias domains
	{ 'command' => $wget_command.'http://'.$test_parallel_domain1,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},
	{ 'command' => $wget_command.'http://'.$test_parallel_domain2,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_extra -e "select version()"',
	},

	$config{'postgres'} ?
		# Check PostgreSQL login
		&postgresql_login_commands($test_domain_user, 'smeg',
					   $test_domain_db,
					   $test_domain_home)
		: ( ),

	# Make sure the mailbox still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "^$test_user",
	},

	# Make sure the mailbox has the same settings
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Password: smeg',
		      'Email address: '.$test_user.'@'.$test_domain,
		      'Home quota: 777' ],
	  'antigrep' => [ 'Home quota expected:' ],
	},

	# Test DNS lookup of sub-domain
	{ 'command' => 'host -t A '.$test_subdomain,
	  'grep' => &get_default_ip(),
	},

	# Test HTTP get of sub-domain
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Check that extra database exists
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => $test_domain_db.'_extra',
	},

	# Check for allowed DB host
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Allowed mysql hosts:.*1\\.2\\.3\\.4',
	},
	);

$scheduled_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain being backed up
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Create a scheduled backup for just this domain to a file
	{ 'command' => 'create-scheduled-backup.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ],
		      [ 'schedule', '* * * * *' ] ],
	},

	# Get the ID of the scheduled backup
	{ 'command' => 'list-scheduled-backups.pl --id-only --dest '.$test_backup_file,
	  'save' => 'BACKUP_ID',
	},

	# Wait a minute for it to run
	{ 'command' => 'sleep 90'
	},

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_file },
	{ 'command' => 'ls -l '.$test_backup_file.'.info' },
	{ 'command' => 'ls -l '.$test_backup_file.'.dom' },

	# Make sure it was logged
	{ 'command' => 'list-backup-logs.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dest', $test_backup_file ],
		      [ 'start', -1 ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Domains: '.$test_domain,
		      'Final status: OK',
		      'Destination: '.$test_backup_file,
		      'Run from: sched',
		      'Differential: No' ],
	},

	# Create another scheduled backup, this time incremental based on the
	# specific full backup
	{ 'command' => 'create-scheduled-backup.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'differential-of', '$BACKUP_ID' ],
		      [ 'dest', $test_differential_backup_file ],
		      [ 'schedule', '* * * * *' ] ],
	},

	# Wait a minute for it to run
	{ 'command' => 'sleep 90'
	},

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_differential_backup_file },
	{ 'command' => 'ls -l '.$test_differential_backup_file.'.info' },
	{ 'command' => 'ls -l '.$test_differential_backup_file.'.dom' },

	# Make sure the differential is smaller than the full
	{ 'command' =>
		"full=`ls -l $test_backup_file | cut -d ' ' -f 5` ; ".
		"incr=`ls -l $test_differential_backup_file | cut -d ' ' -f 5` ; ".
		"test \$incr -lt \$full"
	},

	# Make sure it was logged
	{ 'command' => 'list-backup-logs.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dest', $test_differential_backup_file ],
		      [ 'start', -1 ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Domains: '.$test_domain,
		      'Final status: OK',
		      'Destination: '.$test_differential_backup_file,
		      'Run from: sched',
		      'Differential: Yes, from backup $BACKUP_ID' ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Re-create from backup
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Run post-restore tests
	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},
	{ 'command' => 'host -t A www.'.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_extra -e "select version()"',
	},

	$config{'postgres'} ?
		# Check PostgreSQL login
		&postgresql_login_commands($test_domain_user, 'smeg',
					   $test_domain_db,
					   $test_domain_home)
		: ( ),

	# Make sure the mailbox still exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "^$test_user",
	},

	# Make sure the mailbox has the same settings
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'user' => $test_user ] ],
	  'grep' => [ 'Password: smeg',
		      'Email address: '.$test_user.'@'.$test_domain,
		      'Home quota: 777' ],
	  'antigrep' => [ 'Home quota expected:' ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Delete the scheduled backup
	{ 'command' => 'delete-scheduled-backup.pl',
	  'args' => [ [ 'dest', $test_backup_file ] ],
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},

	# Delete the scheduled incremental backup
	{ 'command' => 'delete-scheduled-backup.pl',
	  'args' => [ [ 'dest', $test_differential_backup_file ] ],
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	];

$backup_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain being backed up
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add an allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'add-host', '1.2.3.4' ] ],
	},

	# Enable PHP error logging to a non-standard file
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'php-log', 'logs/custom-php.log' ] ],
	},

	# Create a sub-server to be included
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'logrotate' ], [ 'dns' ],
		      [ 'mail' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, with a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain with dir' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, without a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain without dir' ],
		      [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Test that everything works initially
	@post_restore_tests,

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_file },
	{ 'command' => 'ls -l '.$test_backup_file.'.info' },
	{ 'command' => 'ls -l '.$test_backup_file.'.dom' },

	# Make sure it was logged
	{ 'command' => 'list-backup-logs.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'start', -1 ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Domains: '.$test_domain.' '.$test_subdomain.' '.
		        $test_parallel_domain1.' '.$test_parallel_domain2,
		      'Final status: OK',
		      'Destination: '.$test_backup_file,
		      'Run from: api',
		      'Differential: No' ],
	},

	# Backup to a temp dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.dom' },

	# Delete web page
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Create a file that should get removed by the restore
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.
		       ' -c "touch ~/public_html/kill.txt"',
	},

	# Test that restore will work
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'option', 'dir delete 1' ],
		      [ 'source', $test_backup_file ],
		      [ 'test' ] ],
	  'grep' => [ 'The following servers will be restored',
		      '^ +'.$test_domain.'$',
		      '^ +'.$test_subdomain.'$',
		      '^ +'.$test_parallel_domain1.'$',
		      '^ +'.$test_parallel_domain2.'$',
		      'The following features will be restored',
		      '(dir)', '(unix)', '(dns)', '('.$web.')', '(mail)',
		      '(mysql)', '(webmin)' ],
	},

	# Restore with the domain still in place
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'option', 'dir delete 1' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Make sure the file that didn't exist before the backup was removed
	{ 'command' => 'ls ~'.$test_domain_user.'/public_html/kill.txt',
	  'fail' => 1,
	},

	# Test that everything still works
	@post_restore_tests,

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Intentionally create a conflicting DB
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' -e "create database '.$test_domain_db.'"',
	},

	# Test re-createfrom backup, which should fail fast
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ],
		      [ 'test' ] ],
	  'fail' => 1,
	},

	# Drop the conflict DB
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' -e "drop database '.$test_domain_db.'"'
	},

	# Re-create from backup
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Run various tests again
	@post_restore_tests,

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Try restoring only the sub-server, which will fail
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	  'fail' => 1,
	},

	# Re-create from backup dir
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Run various tests yet again
	@post_restore_tests,

	# Also check the PHP error log
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'PHP error log:.*logs/custom-php.log' ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Cleanup the conflict DB
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' -e "drop database '.$test_domain_db.'"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	];

$enc_backup_tests = &convert_to_encrypted($backup_tests);

$mysqlbackup_tests = [
	# Create a domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Create a mailbox user with access to the DBs
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'mysql', $test_domain_db ],
		      [ 'mysql', $test_domain_db.'_extra' ] ],
	},

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Restore just MySQL from the temp file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'feature', 'mysql' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Check that the user still has access
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Disconnect the databases
	{ 'command' => 'disconnect-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db ] ],
	},
	{ 'command' => 'disconnect-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Create some tables
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.' -e "create table foo (id int(4))"',
	},
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.'_extra -e "create table bar (id int(4))"',
	},

	# Create a MySQL user who would clash on restore
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' mysql -e "create user \''.$test_full_user_mysql.'\'@localhost identified by \'blah\';"',
	},
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' mysql -e "grant all on '.$test_domain_db.'.* to \''.$test_full_user_mysql.'\'@localhost;"',
	},

	# Verify that the manually created user works
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -pblah '.$test_domain_db.' -e "desc foo"',
	 'grep' => 'int\(4\)',
        },

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Attempt a restore, which should fail
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	  'ignorefail' => 1,
	  'grep' => 'Restore failed|this backup cannot be restored',
	},

	# Try the restore again with warnings disabled
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ],
		      [ 'skip-warnings' ] ],
	},

	# Verify database association
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_domain_db.'_extra$',
		      '^'.$test_domain_db.'$' ],
	},

	# Verify that DB contents still exist
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.' -e "desc foo"',
	  'grep' => 'int\(4\)',
	},
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.'_extra -e "desc bar"',
	  'grep' => 'int\(4\)',
	},

	# Verify that mailbox user exists and has DB access
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Databases: '.$test_domain_db.' \(mysql\), '.
				    $test_domain_db.'_extra \(mysql\)' ],
	},

	# Verify that mailbox user can access DBs
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -psmeg '.$test_domain_db.' -e "desc foo"',
	 'grep' => 'int\(4\)',
        },
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -psmeg '.$test_domain_db.'_extra -e "desc bar"',
	 'grep' => 'int\(4\)',
        },

	# Disconnect the main database
	{ 'command' => 'disconnect-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db ] ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Re-create, which should fail
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
	  'fail' => 1,
        },

	# Re-create with warnings skipped, which should pass
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      [ 'skip-warnings' ],
		      @create_args, ],
        },

	# Verify database association
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_domain_db.'$' ],
	},

	# Verify that DB contents still exist
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.' -e "desc foo"',
	  'grep' => 'int\(4\)',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Clean up DBs
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' mysql -e "drop database if exists '.$test_domain_db.';"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' mysql -e "drop database if exists '.$test_domain_db.'_extra;"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' mysql -e "drop user \''.$test_full_user_mysql.'\'@localhost;"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	];

$enc_mysqlbackup_tests = &convert_to_encrypted($mysqlbackup_tests);

# Check that backup, restore and clone preserve text bytes and defaults.
$mysqlcharset_tests = [ ];
{
use utf8;
require Encode;
my $source = $test_domain;
my $clone = $test_clone_domain;
my $dir = $test_backup_dir.'/charset';
my $passfile = "$dir/pass";
my $archive = "$dir/backup.tar.gz";
my $db = $test_domain_db;
my @users = ($test_domain_user, $test_clone_domain_user);
my @dbs = ($db, $test_clone_domain_db);
my @clients = ( "$dir/client0.cnf", "$dir/client1.cnf" );

# sql_command(target, sql)
# Builds a MySQL command for the source (0) or clone (1), using a password file.
my $sql_command = sub {
	my ($target, $sql) = @_;
	return 'mysql --defaults-extra-file='.&quote_path($clients[$target]).
		' --batch --skip-column-names '.&quote_path($dbs[$target]).
		' -e '.&quote_path($sql);
	};
push(@$mysqlcharset_tests,
	# Refuse existing domains before any fixture can be created or removed.
	{ 'command' => 'list-domains.pl --name-only',
	  'antigrep' => [ '^'.quotemeta($source).'$', '^'.quotemeta($clone).'$' ],
	},
	# Keep generated fixture credentials in private files on the test host.
	{ 'command' => 'umask 077; mkdir '.&quote_path($dir).
		' && openssl rand -hex 24 > '.&quote_path($passfile),
	  'label' => 'Create private MySQL charset fixture credentials',
	},
	# Create only the account, home and database needed for these tests.
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $source ], [ 'user', $users[0] ],
		      [ 'db', $db ], [ 'passfile', $passfile ],
		      [ 'unix' ], [ 'dir' ], [ 'mysql' ], [ 'no-ip6' ],
		      @create_args ],
	});
foreach my $i (0, 1) {
	# The clone inherits the source password; each client uses its own login.
	my $options = "[client]\nuser=".&mysql_username($users[$i])."\n".
		"host=".($mysql::config{'host'} || 'localhost')."\n".
		"port=".($mysql::config{'port'} || 3306)."\npassword=";
	push(@$mysqlcharset_tests,
		{ 'command' => 'umask 077; { printf %s '.&quote_path($options).
			'; cat '.&quote_path($passfile).'; } > '.&quote_path($clients[$i]),
		  'label' => "Prepare MySQL charset fixture client $i",
		});
	}
# Cover Unicode text, column overrides and UTF-8 bytes stored as latin1.
# Test every latin1, latin2 and ASCII byte to catch conversion losses.
my $unicode = 'Zażółć gęślą jaźń 😀 ГРУФФАЛО';
my @mixed = (
	[ 'unicode4', 'utf8mb4', undef, Encode::encode('UTF-8', $unicode) ],
	[ 'unicode3', 'utf8', undef, Encode::encode('UTF-8', 'Zażółć ГРУФФАЛО') ],
	[ 'polish', 'latin2', undef, Encode::encode('ISO-8859-2', 'Zażółć gęślą jaźń') ],
	[ 'column_override', 'latin1', 'utf8mb4', Encode::encode('UTF-8', $unicode) ],
	[ 'legacy_utf8', 'latin1', undef, Encode::encode('UTF-8', $unicode) ],
	[ 'latin1_bytes', 'latin1', undef, pack('C*', 0..255) ],
	[ 'latin2_bytes', 'latin2', undef, pack('C*', 0..255) ],
	[ 'ascii_bytes', 'ascii', undef, pack('C*', 0..127) ],
	[ 'unicode16', 'utf16', undef, Encode::encode('UTF-16BE', $unicode) ],
	);
foreach my $mode ('mixed', 'cp932', 'armscii8', 'binary') {
	# Unicode conversion merges some cp932 and armscii8 byte sequences.
	# Native dumps must preserve both; the mixed case uses Unicode.
	my @cases = $mode eq 'mixed' ? @mixed :
		([ 'native', $mode eq 'binary' ? 'armscii8' : $mode, undef,
		   pack('H*', $mode eq 'cp932' ? 'ED40FA5C5C27' : '29A429A4') ]);
	push(@cases, [ 'incompatible', 'utf8mb4', undef, pack('H*', 'CE95F09F9880') ])
		if $mode eq 'binary';
	# Reproduce the mismatch between database defaults and column charsets.
	my $setup = "ALTER DATABASE `$db` CHARACTER SET latin1 COLLATE latin1_general_ci; ";
	my $snapshot = 'SELECT DEFAULT_CHARACTER_SET_NAME, DEFAULT_COLLATION_NAME '.
		'FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = DATABASE(); ';
	my @expected;
	foreach my $case (@cases) {
		# Use explicit bytes to avoid conversion by the client.
		# Compare bytes and table definitions after restore and clone.
		my ($table, $charset, $column_charset, $bytes) = @$case;
		my $effective = $column_charset || $charset;
		my $column = $column_charset ? "CHARACTER SET $column_charset" : '';
		my $hex = uc(unpack('H*', $bytes));
		$setup .= "CREATE TABLE $table (id INT PRIMARY KEY, s VARCHAR(512) $column) ".
			"CHARACTER SET $charset; INSERT INTO $table VALUES (1, _$effective 0x$hex); ";
		$snapshot .= "SELECT '$table', HEX(s) FROM $table ORDER BY id; SHOW CREATE TABLE $table; ";
		push(@expected, '^'.$table.'\s+'.$hex.'$');
		}
	# A view's charset must not influence the encoding of dumped table rows.
	$setup .= 'CREATE VIEW charset_view AS SELECT CONVERT(s USING utf8mb4) AS s FROM native; '
		if $mode ne 'mixed';
	if ($mode eq 'binary') {
		# Binary dumps must still be imported over Unicode. Otherwise the
		# latin1 default changes, and MySQL also rejects the JSON text.
		$setup .= 'ALTER TABLE incompatible ADD l VARCHAR(10) CHARACTER SET latin1 '.
			'DEFAULT _utf8mb4 0xC3A9, ADD j JSON; '.
			"UPDATE incompatible SET j = JSON_OBJECT('s', s); ";
		$snapshot .= "SELECT 'json', HEX(j) FROM incompatible; ".
			"SELECT 'default', HEX(COLUMN_DEFAULT) FROM information_schema.COLUMNS ".
			"WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'incompatible' ".
			"AND COLUMN_NAME = 'l'; ";
		push(@expected, '^json\s+\S*F09F9880', '^default\s+\S*C3A9');
		}
	my $charset = $mode eq 'mixed' ? 'utf8mb4' : $mode;
	push(@$mysqlcharset_tests,
		# Check source bytes before using them as expected results.
		{ 'command' => &$sql_command(0, $setup),
		  'label' => "Create $mode charset fixtures",
		},
		{ 'command' => &$sql_command(0, $snapshot).' > '.&quote_path("$dir/before"),
		  'label' => "Record $mode bytes, table definitions and database defaults",
		},
		{ 'command' => 'cat '.&quote_path("$dir/before"),
		  'grep' => [ '^latin1\s+latin1_general_ci$', @expected ],
		},
		# Check the dump's connection charset inside the backup archive.
		{ 'command' => 'backup-domain.pl',
		  'args' => [ [ 'domain', $source ], [ 'feature', 'mysql' ],
			      [ 'compression', 'gzip' ], [ 'dest', $archive ] ],
		},
		{ 'command' => 'tar -xzOf '.&quote_path($archive).' '.
			&quote_path('./'.$source.'_mysql_'.$db),
		  'label' => "Check $mode dump encoding",
		  $mode eq 'binary' ? ( 'grep' => '0x29A429A4', 'antigrep' => 'SET NAMES' )
				    : ( 'grep' => 'SET NAMES '.$charset ),
		},
		# Restore must recreate both the data and the original Latin-1 defaults.
		{ 'command' => 'restore-domain.pl',
		  'args' => [ [ 'domain', $source ], [ 'feature', 'mysql' ],
			      [ 'source', $archive ] ],
		},
		{ 'command' => &$sql_command(0, $snapshot).' > '.&quote_path("$dir/after").
			' && cmp '.&quote_path("$dir/before").' '.&quote_path("$dir/after"),
		  'label' => "Verify $mode restore preserves bytes, definitions and defaults",
		},
		# Clones must retain source column charsets and DB defaults.
		{ 'command' => 'clone-domain.pl',
		  'args' => [ [ 'domain', $source ], [ 'newdomain', $clone ],
			      [ 'newuser', $users[1] ] ],
		},
		{ 'command' => &$sql_command(1, $snapshot).' > '.&quote_path("$dir/after").
			' && cmp '.&quote_path("$dir/before").' '.&quote_path("$dir/after"),
		  'label' => "Verify $mode clone preserves bytes, definitions and defaults",
		},
		);
	# Keep the final tables for the exclusion test.
	if ($mode ne 'binary') {
		push(@$mysqlcharset_tests,
			{ 'command' => 'delete-domain.pl', 'args' => [ [ 'domain', $clone ] ] },
			{ 'command' => &$sql_command(0,
				($mode ne 'mixed' ? 'DROP VIEW charset_view; ' : '').
				join(' ', map { 'DROP TABLE '.$_->[0].';' } @cases)),
			  'label' => "Remove $mode fixture tables",
			});
		}
	}
push(@$mysqlcharset_tests,
	# Excluding the incompatible table must allow a native-charset backup.
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $source ], [ 'add-db-exclude', "$db.incompatible" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $source ], [ 'feature', 'mysql' ],
		      [ 'compression', 'gzip' ], [ 'dest', $archive ] ],
	},
	# Check the table exclusion and the resulting dump charset.
	{ 'command' => 'tar -xzOf '.&quote_path($archive).' '.&quote_path('./'.$source.'_mysql_'.$db),
	  'label' => 'Verify the filtered dump uses armscii8 and omits the excluded table',
	  'grep' => 'SET NAMES armscii8', 'antigrep' => 'CREATE TABLE `incompatible`',
	},
	# Under normal runner settings, cleanup also runs after a test failure.
	# Either domain may be absent or only partly created at that point.
	{ 'command' => 'delete-domain.pl', 'args' => [ [ 'domain', $clone ] ],
	  'cleanup' => 1, 'ignorefail' => 1,
	},
	{ 'command' => 'delete-domain.pl', 'args' => [ [ 'domain', $source ] ],
	  'cleanup' => 1, 'ignorefail' => 1,
	},
	# Verify domain removal even when deletion errors are ignored.
	{ 'command' => 'list-domains.pl --name-only',
	  'antigrep' => [ '^'.quotemeta($source).'$', '^'.quotemeta($clone).'$' ],
	  'cleanup' => 1,
	},
	# Remove archives, SQL snapshots and private password and client files.
	{ 'command' => 'rm -rf '.&quote_path($dir), 'cleanup' => 1 },
	);
}

$postgresbackup_tests = [
	# Make sure the PostgreSQL root login works
	{ 'command' => 'psql -U '.$postgresql::postgres_login.
		       ' -c "select version()"',
	  'user' => $postgresql::postgres_sameunix ?
			$postgresql::postgres_login : undef,
	},

	# Create a domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'postgres' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'postgres' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Create some tables
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db, $test_domain_home, 0, "create table foo (id int4)"),
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db.'_extra', $test_domain_home, 0, "create table bar (id int4)"),

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the tables
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db, $test_domain_home, 0, "drop table foo"),
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db.'_extra', $test_domain_home, 0, "drop table bar"),

	# Restore just PostgreSQL from the temp file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'feature', 'postgres' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Check that the domain owner still has access
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db, $test_domain_home, 0, "select version()"),

	# Verify that DB contents exist again
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db, $test_domain_home, 0, "select count(*) from foo"),
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db.'_extra', $test_domain_home, 0, "select count(*) from bar"),

	# Disconnect the databases
	{ 'command' => 'disconnect-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'type', 'postgres' ],
		      [ 'name', $test_domain_db ] ],
	},
	{ 'command' => 'disconnect-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'type', 'postgres' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Attempt a restore, which should fail (due to the DB clash)
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	  'fail' => 1,
	  'grep' => 'Restore failed|this backup cannot be restored',
	},

	# Try the restore again with warnings disabled, which should
	# re-associate the databases
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ],
		      [ 'skip-warnings' ] ],
	},

	# Verify database association
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_domain_db.'_extra$',
		      '^'.$test_domain_db.'$' ],
	},

	# Verify that DB contents still exist
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db, $test_domain_home, 0, "select count(*) from foo"),
	&postgresql_login_commands($test_domain_user, 'smeg', $test_domain_db.'_extra', $test_domain_home, 0, "select count(*) from bar"),

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Cleanup leftover DBs and user
	{ 'command' => 'psql -U '.$postgresql::postgres_login.
		       ' -c "drop database '.$test_domain_db.'"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	  'user' => $postgresql::postgres_sameunix ?
			$postgresql::postgres_login : undef,
	},
	{ 'command' => 'psql -U '.$postgresql::postgres_login.
		       ' -c "drop database '.$test_domain_db.'_extra"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	  'user' => $postgresql::postgres_sameunix ?
			$postgresql::postgres_login : undef,
	},
	{ 'command' => 'psql -U '.$postgresql::postgres_login.
		       ' -c "drop user '.$test_domain_user.'"',
	  'cleanup' => 1,
	  'ignorefail' => 1,
	  'user' => $postgresql::postgres_sameunix ?
			$postgresql::postgres_login : undef,
	},
	];

$enc_postgresbackup_tests = &convert_to_encrypted($postgresbackup_tests);

$multibackup_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain being backed up
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add an allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'add-host', '1.2.3.4' ] ],
	},

	# Create a sub-server to be included
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, with a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain with dir' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, without a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain without dir' ],
		      [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Back them both up to a directory
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Make sure backup and all meta files exist
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.dom' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_subdomain.'.tar.gz' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_subdomain.'.tar.gz.info' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_subdomain.'.tar.gz.dom' },

	# Delete web page
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Restore with the domain still in place
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Test that everything will works
	@post_restore_tests,

	# Delete the domains, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore with domain creation
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Run various tests again
	@post_restore_tests,

	# Clean out the backup dir
	{ 'command' => 'rm -rf '.$test_backup_dir },

	# Back all domains with domain owner permissions
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'as-owner' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Make sure the backup files are owned by the domain owner
	{ 'command' => 'ls -l '.$test_backup_dir.' | awk \'{ print $3 }\'',
	  'grep' => $test_domain_user,
	  'antigrep' => 'root',
	},

	# Delete the domains, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore with domain creation
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Run various tests again
	@post_restore_tests,

	# Restore DB with domain owner permissions
	{ 'command' => 'chmod -R 755 '.$test_backup_dir,
	},
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'feature', 'mysql' ],
		      [ 'feature', 'postgres' ],
		      [ 'as-owner' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },

	];

$enc_multibackup_tests = &convert_to_encrypted($multibackup_tests);

$remote_backup_dir = "/home/$test_target_domain_user";
$ssh_backup_prefix = "ssh://$test_target_domain_user:smeg\@localhost".
		     $remote_backup_dir;
$ssh_wrong_prefix = "ssh://$test_target_domain_user:xxx\@localhost".
		    $remote_backup_dir;

$ftp_backup_prefix = "ftp://$test_target_domain_user:smeg\@localhost".
		     $remote_backup_dir;
$ftp_wrong_prefix = "ftp://$test_target_domain_user:xxx\@localhost".
		    $remote_backup_dir;

$ftps_backup_prefix = "ftps://$test_target_domain_user:smeg\@localhost".
		      $remote_backup_dir;
$ftps_wrong_prefix = "ftps://$test_target_domain_user:xxx\@localhost".
		     $remote_backup_dir;

$sftp_backup_prefix = "sftp://$test_target_domain_user:smeg\@localhost".
		      $remote_backup_dir;
$sftp_wrong_prefix = "sftp://$test_target_domain_user:xxx\@localhost".
		     $remote_backup_dir;

$remotebackup_tests = [
	# Create a domain for the backup target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      @create_args, ],
        },
	
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	#### SSH tests ####

	# Backup via SSH
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ssh_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$ssh_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Make sure all files were transferred
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.dom' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.dom' },

	# Restore via SSH
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain via SSH
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Fail a backup via SSH
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ssh_wrong_prefix/$test_domain.tar.gz" ] ],
	  'fail' => 1,
	},

	# Delete the backups file
	{ 'command' => "rm -rf $remote_backup_dir/$test_domain.tar.gz" },

	# Backup via SSH in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ssh_backup_prefix/backups" ] ],
	},

	# Restore via SSH in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/backups" ] ],
	},

	# Remove the SSH backups before SFTP reuses the directory
	{ 'command' => "rm -rf $remote_backup_dir/backups" },

	#### SFTP tests ####

	# Backup via SFTP
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$sftp_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$sftp_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Make sure all files were transferred
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.dom' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.dom' },

	# Restore via SFTP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$sftp_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain via SFTP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$sftp_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Fail a backup via SFTP
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$sftp_wrong_prefix/$test_domain.tar.gz" ] ],
	  'fail' => 1,
	},

	# Delete the backups file
	{ 'command' => "rm -rf $remote_backup_dir/$test_domain.tar.gz" },

	# Backup via SFTP in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$sftp_backup_prefix/backups" ] ],
	},

	# Restore via SFTP in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$sftp_backup_prefix/backups" ] ],
	},

	# Delete the backups file
	{ 'command' => "rm -rf $remote_backup_dir/backups" },

	#### FTP tests ####

	# Backup via FTP
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftp_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftp_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore via FTP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain via FTP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Fail a backup via FTP
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftp_wrong_prefix/$test_domain.tar.gz" ] ],
	  'fail' => 1,
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	# Backup via FTP in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ftp_backup_prefix/backups" ] ],
	},

	# Restore via FTP in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/backups" ] ],
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	#### FTPS tests ####

	# Backup via FTPS
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftps_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftps_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Make sure all files were transferred
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_domain.'.tar.gz.dom' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.info' },
	{ 'command' => 'ls '.$remote_backup_dir.'/'.$test_subdomain.'.tar.gz.dom' },

	# Restore via FTPS
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ftps_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain via FTPS
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ftps_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Fail a backup via FTPS
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$ftps_wrong_prefix/$test_domain.tar.gz" ] ],
	  'fail' => 1,
	},

	# Delete the backups file
	{ 'command' => "rm -rf $remote_backup_dir/$test_domain.tar.gz" },

	# Backup via FTPS in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ftps_backup_prefix/backups" ] ],
	},

	# Restore via FTPS in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$ftps_backup_prefix/backups" ] ],
	},

	# Delete the backups file
	{ 'command' => "rm -rf $remote_backup_dir/backups" },

	#### One-by-one backup tests

	# Backup via SSH one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', "$ssh_backup_prefix/backups" ] ],
	},

	# Restore via SSH, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/backups" ] ],
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	# Backup via SFTP one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', "$sftp_backup_prefix/backups" ] ],
	},

	# Restore via SFTP, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', "$sftp_backup_prefix/backups" ] ],
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	# Backup via FTPS one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', "$ftps_backup_prefix/backups" ] ],
	},

	# Restore via FTPS, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', "$ftps_backup_prefix/backups" ] ],
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	# Backup via FTP one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', "$ftp_backup_prefix/backups" ] ],
	},

	# Restore via FTP, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/backups" ] ],
	},

	# Delete the backups dir
	{ 'command' => "rm -rf /home/$test_target_domain_user/backups" },

	# Cleanup the target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_remotebackup_tests = &convert_to_encrypted($remotebackup_tests);

$webmin_backup_dir = "/tmp/webminbackup-test";
$webmin_backup_prefix = "webmin://$webmin_user:$webmin_pass\@localhost$webmin_backup_dir";

$webminbackup_tests = [
	# Create a domain for the backup target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Create backup dir
	{ 'command' => 'mkdir -p '.$webmin_backup_dir },

	# Backup via Webmin
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$webmin_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$webmin_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Make sure all files were transferred
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_domain.'.tar.gz.dom' },
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_subdomain.'.tar.gz' },
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_subdomain.'.tar.gz.info' },
	{ 'command' => 'ls '.$webmin_backup_dir.'/'.$test_subdomain.'.tar.gz.dom' },

	# Restore via Webmin
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$webmin_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain via Webmin
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$webmin_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup via Webmin in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$webmin_backup_prefix/backups" ] ],
	},

	# Restore via Webmin in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$webmin_backup_prefix/backups" ] ],
	},

	# Backup to Webmin subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $webmin_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from Webmin
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $webmin_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting file',
	  'sleep' => 5,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Cleanup backup dir
	{ 'command' => 'rm -rf '.$webmin_backup_dir,
	  'cleanup' => 1,
	},
	];
if (!$webmin_user || !$webmin_pass) {
	$webminbackup_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}

$enc_webminbackup_tests = &convert_to_encrypted($webminbackup_tests);

if ($s3_account = &get_default_s3_account()) {
	$s3_backup_prefix = "s3://$s3_account->{'access'}:$s3_account->{'secret'}\@virtualmin-test-backup-bucket";
	}
$s3backup_tests = [
	# Create target bucket
	{ 'command' => 'create-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-test-backup-bucket' ] ],
	},

	# Create target bucket in another region
	{ 'command' => 'create-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-test-backup-bucket-eu-west-1' ],
		      [ 'location', 'eu-west-1' ] ],
	},

	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to S3
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$s3_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$s3_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from S3
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$s3_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from S3
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$s3_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to S3 in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $s3_backup_prefix ] ],
	},

	# Restore from S3 in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $s3_backup_prefix ] ],
	},

	# Backup from S3 one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $s3_backup_prefix ] ],
	},

	# Restore from S3, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $s3_backup_prefix ] ],
	},

	# Backup to S3 subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $s3_backup_prefix."/subdir" ] ],
	},

	# Restore from S3 subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $s3_backup_prefix."/subdir" ] ],
	},

	# Backup to S3 subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $s3_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from S3
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $s3_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting file',
	  'sleep' => 5,
	},

	# Backup to S3 in the other bucket
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$s3_backup_prefix-eu-west-1/$test_domain.tar.gz" ] ],
	},

	# Restore from S3 in the other bucket
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $s3_backup_prefix."-eu-west-1" ] ],
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Delete the S3 buckets
	{ 'command' => 'delete-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-test-backup-bucket' ],
		      [ 'recursive' ] ],
	  'cleanup' => 1,
	},
	{ 'command' => 'delete-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-test-backup-bucket-eu-west-1' ],
		      [ 'recursive' ] ],
	  'cleanup' => 1,
	},
	];

$enc_s3backup_tests = &convert_to_encrypted($s3backup_tests);

$rs_backup_prefix = "rs://$config{'rs_user'}:$config{'rs_key'}\@virtualmin-test-backup-container";
$rsbackup_tests = [
	# Create target container
	{ 'command' => 'create-rs-container.pl',
	  'args' => [ [ 'container', 'virtualmin-test-backup-container' ] ],
	},

	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to Rackspace
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$rs_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$rs_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from Rackspace
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$rs_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from Rackspace
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$rs_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Rackspace in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $rs_backup_prefix ] ],
	},

	# Restore from Rackspace in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $rs_backup_prefix ] ],
	},

	# Backup from Rackspace one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $rs_backup_prefix ] ],
	},

	# Restore from Rackspace, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $rs_backup_prefix ] ],
	},

	# Backup to Rackspace subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $rs_backup_prefix."/subdir" ] ],
	},

	# Restore from Rackspace subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $rs_backup_prefix."/subdir" ] ],
	},

	# Backup to Rackspace subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $rs_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from Rackspace
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $rs_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting file',
	  'sleep' => 5,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Delete the Rackspace container
	{ 'command' => 'delete-rs-container.pl',
	  'args' => [ [ 'container', 'virtualmin-test-backup-container' ],
		      [ 'recursive' ] ],
	  'cleanup' => 1,
	},
	];

$enc_rsbackup_tests = &convert_to_encrypted($rsbackup_tests);

$gcs_backup_prefix = "gcs://virtualmin-test-backup-bucket";
$gcsbackup_tests = [
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to GCS
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$gcs_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$gcs_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from GCS
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$gcs_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from GCS
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$gcs_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to GCS in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $gcs_backup_prefix ] ],
	},

	# Restore from GCS in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $gcs_backup_prefix ] ],
	},

	# Backup from GCS one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $gcs_backup_prefix ] ],
	},

	# Restore from GCS, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $gcs_backup_prefix ] ],
	},

	# Backup to GCS subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $gcs_backup_prefix."/subdir" ] ],
	},

	# Restore from GCS subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $gcs_backup_prefix."/subdir" ] ],
	},

	# Backup to GCS subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $gcs_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from GCS
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $gcs_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting file',
	  'sleep' => 5,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_gcsbackup_tests = &convert_to_encrypted($gcsbackup_tests);

$dropbox_backup_prefix = "dropbox://virtualmin-test-backup-bucket";
$dropboxbackup_tests = [
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to Dropbox
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$dropbox_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$dropbox_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Dropbox again, to test that over-writing works
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$dropbox_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$dropbox_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from Dropbox
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$dropbox_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from Dropbox
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$dropbox_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Dropbox in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $dropbox_backup_prefix ] ],
	},

	# Backup to Dropbox in home format again, to test overwriting
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $dropbox_backup_prefix ] ],
	},

	# Restore from Dropbox in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $dropbox_backup_prefix ] ],
	},

	# Backup from Dropbox one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $dropbox_backup_prefix ] ],
	},

	# Restore from Dropbox, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $dropbox_backup_prefix ] ],
	},

	# Backup to Dropbox subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $dropbox_backup_prefix."/subdir" ] ],
	},

	# Restore from Dropbox subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $dropbox_backup_prefix."/subdir" ] ],
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_dropboxbackup_tests = &convert_to_encrypted($dropboxbackup_tests);

$azure_backup_prefix = "azure://virtualmin-test-backup-bucket";
$azurebackup_tests = [
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to Azure
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$azure_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$azure_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Azure again, to test that over-writing works
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$azure_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$azure_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from Azure
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$azure_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from Azure
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$azure_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Azure in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $azure_backup_prefix ] ],
	},

	# Backup to Azure in home format again, to test overwriting
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $azure_backup_prefix ] ],
	},

	# Restore from Azure in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $azure_backup_prefix ] ],
	},

	# Backup from Azure one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $azure_backup_prefix ] ],
	},

	# Restore from Azure, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $azure_backup_prefix ] ],
	},

	# Backup to Azure subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $azure_backup_prefix."/subdir" ] ],
	},

	# Restore from Azure subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $azure_backup_prefix."/subdir" ] ],
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_azurebackup_tests = &convert_to_encrypted($azurebackup_tests);

$drive_backup_prefix = "drive://virtualmin-test-backup-folder";
$drivebackup_tests = [
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to Google Drive
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$drive_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$drive_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Google Drive again, to test that over-writing works
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$drive_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$drive_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from Google Drive
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$drive_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from Google Drive
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$drive_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Google Drive in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $drive_backup_prefix ] ],
	},

	# Backup to Google Drive in home format again, to test overwriting
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $drive_backup_prefix ] ],
	},

	# Restore from Google Drive in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $drive_backup_prefix ] ],
	},

	# Backup from Google Drive one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $drive_backup_prefix ] ],
	},

	# Restore from Google Drive, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $drive_backup_prefix ] ],
	},

	# Backup to Google Drive subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $drive_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from Google Drive
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $drive_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting directory',
	  'sleep' => 5,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_drivebackup_tests = &convert_to_encrypted($drivebackup_tests);

$bb_backup_prefix = "bb://virtualmin-test-backup-bucket";
$bbbackup_tests = [
	# Create a simple domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Backup to Dropbox
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$bb_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$bb_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Backblaze again, to test that over-writing works
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', "$bb_backup_prefix/$test_domain.tar.gz" ] ],
	},
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', "$bb_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Restore from Backblaze
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$bb_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore sub-domain from Backblaze
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', "$bb_backup_prefix/$test_subdomain.tar.gz" ] ],
	},

	# Backup to Backblaze in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $bb_backup_prefix ] ],
	},

	# Backup to Backblaze in home format again, to test overwriting
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $bb_backup_prefix ] ],
	},

	# Restore from Backblaze in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $bb_backup_prefix ] ],
	},

	# Backup from Backblaze one-by-one
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'onebyone' ],
		      [ 'newformat' ],
		      [ 'dest', $bb_backup_prefix ] ],
	},

	# Restore from Backblaze, all domains
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $bb_backup_prefix ] ],
	},

	# Backup to Backblaze subdirectory in home format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $bb_backup_prefix."/subdir" ] ],
	},

	# Restore from Backblaze subdirectory in home format
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'source', $bb_backup_prefix."/subdir" ] ],
	},

	# Backup to Backblaze subdirectory using a date-based filename
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'dest', $bb_backup_prefix."/subdir-%d-%M-%Y" ] ],
	},

	# Purge backups from Backblaze
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'dest', $bb_backup_prefix."/subdir-%d-%M-%Y" ],
		      [ 'strftime' ],
		      [ 'purge', '0.00001' ] ],
	  'grep' => 'Deleting directory',
	  'sleep' => 5,
	},

	# Cleanup the backup domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_bbbackup_tests = &convert_to_encrypted($bbbackup_tests);

$splitbackup_tests = [
	# Create a domain for the backup target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      @create_args, ],
        },

	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain being backed up
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add an allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'add-host', '1.2.3.4' ] ],
	},

	# Create a sub-server to be included
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, with a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain with dir' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, without a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain without dir' ],
		      [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Back them both up to two directories
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_parallel_domain1 ],
		      [ 'domain', $test_parallel_domain2 ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $test_backup_dir ],
		      [ 'dest', $test_backup_dir2 ] ],
	},

	# Delete web page
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Restore with the domain still in place from the first location
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Test that everything will works
	@post_restore_tests,

	# Delete web page again
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Restore with the domain still in place from the second location
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'all-domains' ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir2 ] ],
	},

	# Test that everything will works again
	@post_restore_tests,

	# Backup to two remote locations
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $ssh_backup_prefix ],
		      [ 'dest', $ftp_backup_prefix ] ],
	  'timeout' => 300,
	},

	# Restore via SSH
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Restore via FTP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/$test_domain.tar.gz" ] ],
	},

	# Backup to a single file on two remote locations
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', $ssh_backup_prefix."/onefile.tar.gz" ],
		      [ 'dest', $ftp_backup_prefix."/onefile.tar.gz" ] ],
	  'timeout' => 300,
	},

	# Restore via SSH from a single file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ssh_backup_prefix/onefile.tar.gz" ] ],
	},

	# Restore via FTP from a single file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', "$ftp_backup_prefix/onefile.tar.gz" ] ],
	},

	# Backup to a local file and remote file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_dir.'/onefile.tar.gz' ],
		      [ 'dest', $ftp_backup_prefix."/onefile.tar.gz" ] ],
	},

	# Restore from the local file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir.'/onefile.tar.gz' ] ],
	},

	# Cleanup the target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$enc_splitbackup_tests = &convert_to_encrypted($splitbackup_tests);

$differential_tests = [
	# Create a test domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      [ 'mode', 'fcgid' ],
		      @create_args, ],
        },

	# Install Roundcube to use up some disk
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'roundcube' ],
		      [ 'path', '/roundcube' ],
		      [ 'db', 'mysql '.$test_domain_db ],
		      [ 'atleast-version', '1.3.17' ] ],
	  'antigrep' => 'partially complete',
	},

	# Test that roundcube works before the backup
	{ 'command' => $wget_command.'http://'.$test_domain.'/roundcube/',
	  'grep' => 'Welcome to Roundcube Webmail',
	},

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Apply a content style change
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'content' => 'New website content' ] ],
	},

	# Create an differential backup
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'differential' ],
		      [ 'dest', $test_differential_backup_file ] ],
	},

	# Make sure the differential is smaller than the full
	{ 'command' =>
		"full=`ls -l $test_backup_file | cut -d ' ' -f 5` ; ".
		"incr=`ls -l $test_differential_backup_file | cut -d ' ' -f 5` ; ".
		"test \$incr -lt \$full"
	},

	# Create another differential backup
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'differential' ],
		      [ 'dest', $test_differential_backup_file2 ] ],
	},

	# Make sure the second differential is smaller than the full
	{ 'command' =>
		"full=`ls -l $test_backup_file | cut -d ' ' -f 5` ; ".
		"incr=`ls -l $test_differential_backup_file2 | cut -d ' ' -f 5` ; ".
		"test \$incr -lt \$full"
	},

	# Make sure the two differentials are the same
	{ 'command' =>
		"incr=`ls -l $test_differential_backup_file | cut -d ' ' -f 5` ; ".
		"incr2=`ls -l $test_differential_backup_file2 | cut -d ' ' -f 5` ; ".
		"perl -e \"exit(abs(\$incr - \$incr2) < 100 ? 0 : 1)\""
	},

	# Delete the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore the full backup
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Restore the differential
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_differential_backup_file ] ],
	},

	# Verify that the latest files were restored
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'New website content',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/roundcube/',
	  'grep' => 'Welcome to Roundcube Webmail',
	},

	# Finally delete to clean up
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	];

$enc_differential_tests = &convert_to_encrypted($differential_tests);

$purge_tests = [
	# Create a test domain to backup
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a domain for the backup target via SSH
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      @create_args, ],
        },

	# Backup to a date-based directory that is a lie
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'mkdir' ],
		      [ 'dest', $test_backup_dir.'/1973-12-12' ] ],
	},

	# Fake the time on that directory
	{ 'command' => "perl -e 'utime(124531200, 124531200, \"$test_backup_dir/1973-12-12\")'"
	},

	# Do another strftime-format backup with purging, to remove the old dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'mkdir' ],
		      [ 'strftime' ],
		      [ 'purge', 30 ],
		      [ 'dest', $test_backup_dir.'/%Y-%m-%d' ] ],
	  'grep' => 'Deleting directory',
	},

	# Make sure the right dir got deleted
	{ 'command' => 'ls -ld '.$test_backup_dir.'/1973-12-12',
	  'fail' => 1 },
	{ 'command' => 'ls -ld '.$test_backup_dir.'/'.$nowdate },

	# Backup via SSH to a date-based directory that is a lie
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ssh_backup_prefix/1973-12-12" ] ],
	},

	# Fake the time on that directory
	{ 'command' => "perl -e 'utime(124531200, 124531200, \"$remote_backup_dir/1973-12-12\")'"
	},

	# Do another SSH strftime-format backup with purging
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'purge', 30 ],
		      [ 'dest', $ssh_backup_prefix.'/%Y-%m-%d' ] ],
	  'grep' => 'Deleting file',
	},

	# Backup via SFTP to a date-based directory that is a lie
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$sftp_backup_prefix/1973-12-12" ] ],
	},

	# Fake the time on that directory
	{ 'command' => "perl -e 'utime(124531200, 124531200,
		       \"$remote_backup_dir/1973-12-12\")'"
	},

	# Do another SFTP strftime-format backup with purging
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'purge', 30 ],
		      [ 'dest', $sftp_backup_prefix.'/%Y-%m-%d' ] ],
	  'grep' => 'Deleting file',
	},

	# Make sure the right dir got deleted
	{ 'command' => 'ls -ld '.$remote_backup_dir.'/1973-12-12',
	  'fail' => 1 },
	{ 'command' => 'ls -ld '.$remote_backup_dir.'/'.$nowdate },

	# Backup via FTP to a date-based directory that is a lie, but only
	# one day ago to exercise the different date format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ssh_backup_prefix/$yesterdaydate" ] ],
	},

	# Fake the time on that directory
	{ 'command' => "perl -e 'utime(time()-24*60*60, time()-24*60*60, \"$remote_backup_dir/$yesterdaydate\")'"
	},

	# Do another FTP strftime-format backup with purging
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'purge', '0.5' ],
		      [ 'dest', $ftp_backup_prefix.'/%Y-%m-%d' ] ],
	  'grep' => 'Deleting FTP file',
	},

	# Backup via FTPS to a date-based directory that is a lie
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', "$ftps_backup_prefix/ftps/1973-12-12" ] ],
	},

	# Fake the time on that directory
	{ 'command' => "perl -e 'utime(124531200, 124531200,
		       \"$remote_backup_dir/ftps/1973-12-12\")'"
	},

	# Do another FTPS strftime-format backup with purging
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'strftime' ],
		      [ 'purge', 30 ],
		      [ 'dest', $ftps_backup_prefix.'/ftps/%Y-%m-%d' ] ],
	  'grep' => 'Deleting FTP file',
	},

	# Make sure the right dir got deleted
	{ 'command' => 'ls -ld '.$remote_backup_dir.'/ftps/1973-12-12',
	  'fail' => 1 },

	# Finally delete to clean up
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
	},
	];

# Tests for enabling mail autoconfiguration when CGI execution is disabled
my %mailautoconfig_domain = %test_domain;
$mailautoconfig_domain{$web} = 1;
my @mailautoconfig_cgimodes = &has_cgi_support(\%mailautoconfig_domain);
my ($mailautoconfig_cgimode) =
	grep { &indexof($_, @mailautoconfig_cgimodes) >= 0 }
		('suexec', 'fcgiwrap');
if ($mailautoconfig_cgimode) {
	my $passfile = &transname("mailautoconfig-password");
	my $qpassfile = &quote_path($passfile);
	# Show only the CGI mode to keep passwords out of failure output
	my $cgimode_command = 'list-domains.pl --multiline --domain '.
		&quote_path($test_domain).' | grep '.
		&quote_path('CGI script execution mode:');
	$mailautoconfig_tests = [
		# Write a random test password to a private file
		{ 'command' => 'umask 077; openssl rand -hex 32 > '.$qpassfile,
		},
		# Create a domain with mail and a website
		{ 'command' => 'create-domain.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'desc', 'Test mail autoconfiguration' ],
			      [ 'passfile', $passfile ],
			      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
			      [ $web ], [ 'no-ip6' ], [ 'letsencrypt-never' ],
			      @create_args, ],
		},

		# Turn off PHP and CGI execution before enabling autoconfiguration
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'mode', 'none' ] ],
		},
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'disable-cgi' ] ],
		},
		{ 'command' => $cgimode_command,
		  'grep' => 'CGI script execution mode: disabled',
		},

		# Enabling autoconfiguration must select a supported CGI mode
		{ 'command' => 'modify-mail.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'autoconfig' ] ],
		},
		{ 'command' => $cgimode_command,
		  'grep' => 'CGI script execution mode: '.
			    $mailautoconfig_cgimode,
		},

		# Check that the autoconfiguration URL returns clientConfig XML
		{ 'command' => $curl_command.'--location --resolve autoconfig.'.
			       $test_domain.':80:'.$test_ip_address.' '.
			       'http://autoconfig.'.
			       $test_domain.'/mail/config-v1.1.xml?emailaddress='.
			       'foo@'.$test_domain,
		  'grep' => 'clientConfig',
		  'sleep' => 5,
		},

		# Remove the test domain and password file
		{ 'command' => 'delete-domain.pl',
		  'args' => [ [ 'domain', $test_domain ] ],
		  'cleanup' => 1,
		},
		{ 'command' => 'rm -f '.$qpassfile,
		  'cleanup' => 1,
		},
		];
	}
else {
	$mailautoconfig_tests = [
		{ 'command' => 'echo Mail autoconfiguration test skipped: suEXEC and FCGIwrap are unavailable' },
		];
	}

$mail_tests = [
	# Create a domain to get spam
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ], [ $web ],
		      [ 'spam' ], [ 'virus' ],
		      @create_args, ],
	},

	# Setup spam and virus delivery
	{ 'command' => 'modify-spam.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'virus-delete' ],
		      [ 'spam-file', 'spam' ],
		      [ 'spam-no-delete-level' ] ],
	},

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ],
		      [ 'no-creation-mail' ] ],
	},

	# If spamd is running, make it restart so that it picks up the new user
	{ 'command' => $gconfig{'os_type'} eq 'solaris' ?
			'pkill -HUP spamd' : 'killall -HUP spamd',
	  'ignorefail' => 1,
	},

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

	# Send one email to him, so his mailbox gets created and then procmail
	# runs as the right user. This is to work around a procmail bug where
	# it can drop privs too soon!
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for delivery, for at most 60 seconds
	{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
		       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	  'ignorefail' => 1,
	},

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

        # Send some reasonable mail to him
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for delivery, for at most 60 seconds
	{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
		       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	},

	# Check if the mail arrived
	{ 'command' => 'list-mailbox.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'user', $test_user ] ],
	  'grep' => [ 'Hello World', 'X-Spam-Status:' ],
	},

	# Use IMAP and POP3 to count mail - should be two or more
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'grep' => '[23] messages',
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'grep' => '[23] messages',
	},

	# Set the mailbox's quota low so that mail will be bounced by lookup-domain
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'quota' => 1 ] ],
	},

	# Add empty lines to procmail.log
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

	# Send email that should get rejected
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for quota rejection
	{ 'command' => 'while [ "`tail -6 /var/log/procmail.log |grep '.
		       '\'Disk quota for '.$test_full_user.' has been reached\'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	},

	# Set quota back again
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'quota' => 100*1024 ] ],
	},

	-r $virus_email_file ? (
		# Add empty lines to procmail.log
		{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
		},

		# Send a virus message, if we have one
		{ 'command' => 'test-smtp.pl',
		  'args' => [ [ 'from', 'virus@virus.com' ],
			      [ 'to', $test_user.'@'.$test_domain ],
			      [ 'data', $virus_email_file ] ],
		},

		# Check procmail log for virus detection
		{ 'command' => 'while [ "`tail -5 /var/log/procmail.log |grep '.
			       'To:'.$test_user.'@'.$test_domain.
			       ' | grep Mode:Virus`" = "" ]; do '.
			       'sleep 5; done',
		  'timeout' => 60,
		},

		# Make sure it was NOT delivered
		{ 'command' => 'list-mailbox.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'user', $test_user ] ],
		  'antigrep' => 'Virus test',
		},
		) : ( ),

	-r $spam_email_file ? (
		# Add the spammer's address to this domain's blacklist
		{ 'command' => 'echo blacklist_from spam@spam.com >'.
			       $module_config_directory.'/spam/'.
			       '`virtualmin list-domains.pl --domain '.$test_domain.
			       ' --id-only`/virtualmin.cf',
		},

		# Add empty lines to procmail.log
		{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
		},

		# Send a spam message, if we have one
		{ 'command' => 'test-smtp.pl',
		  'args' => [ [ 'from', 'spam@spam.com' ],
			      [ 'to', $test_user.'@'.$test_domain ],
			      [ 'data', $spam_email_file ] ],
		},

		# Check procmail log for spam detection
		{ 'command' => 'while [ "`tail -5 /var/log/procmail.log |grep '.
			       'To:'.$test_user.'@'.$test_domain.
			       ' | grep Mode:Spam`" = "" ]; do '.
			       'sleep 5; done',
		  'timeout' => 60,
		},

		# Make sure it went to the spam folder
		{ 'command' => 'grep "Spam test" ~'.$test_full_user.'/spam',
		},
		) : ( ),

        # Enable a website
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ $web ] ],
	},

	# Enable mail autoconfig URL
	{ 'command' => 'modify-mail.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'autoconfig' ] ],
	},

	# Test the URL
	{ 'command' => $wget_command.'http://autoconfig.'.$test_domain.
		       '/mail/config-v1.1.xml?emailaddress=foo@'.$test_domain,
	  'grep' => 'clientConfig',
	  'sleep' => 5,
	},

	# Disable mail autoconfig URL
	{ 'command' => 'modify-mail.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-autoconfig' ] ],
	},

	# Test the URL is gone
	{ 'command' => $wget_command.'http://autoconfig.'.$test_domain.
		       '/mail/config-v1.1.xml?emailaddress=foo@'.$test_domain,
	  'antigrep' => 'clientConfig',
	  'ignorefail' => 1,
	  'sleep' => 5,
	},

	# Test that the DNS record is gone too
	{ 'command' => 'host -t A autoconfig.'.$test_domain.' '.$dnsserver,
	  'fail' => 1,
	},

	# Test sender BCC feature
	$supports_bcc >= 1 ? (
		# Enable outgoing BCC
		{ 'command' => 'modify-mail.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'sender-bcc', 'bob@bob.com' ] ],
		},

		# Test if set in config
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'domain', $test_domain ],
                              [ 'multiline' ] ],
		  'grep' => 'BCC email to: bob@bob.com',
		},

		# Disable outgoing BCC
		{ 'command' => 'modify-mail.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'no-sender-bcc' ] ],
		},

		# Test if set gone from config
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'domain', $test_domain ],
                              [ 'multiline' ] ],
		  'antigrep' => 'BCC email to:',
		},

		) : ( ),

	# Test recipient feature
	$supports_bcc >= 2 ? (
		# Enable incoming BCC
		{ 'command' => 'modify-mail.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'recipient-bcc', 'bob@bob.com' ] ],
		},

		# Test if set in config
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'domain', $test_domain ],
                              [ 'multiline' ] ],
		  'grep' => 'BCC incoming email to: bob@bob.com',
		  'antigrep' => 'BCC email to:',
		},

		# Disable incoming BCC
		{ 'command' => 'modify-mail.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'no-recipient-bcc' ] ],
		},

		# Test if set gone from config
		{ 'command' => 'list-domains.pl',
		  'args' => [ [ 'domain', $test_domain ],
                              [ 'multiline' ] ],
		  'antigrep' => 'BCC incoming email to:',
		},

		) : ( ),

	&get_dkim_type() && ($dkim = &get_dkim_config()) &&
	    $dkim && $dkim->{'enabled'} ? (
		# Check for the DKIM DNS record
		{ 'command' => 'get-dns.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ],
			      [ 'regexp', '_domainkey' ] ],
		  'grep' => [ 'v=DKIM1' ],
		},

		# Check that it can actually be looked up
		{ 'command' => 'dig TXT default._domainkey.'.$test_domain.' ; dig SPF default._domainkey.'.$test_domain,
		  'grep' => 'v=DKIM1',
		},

		# Add empty lines to procmail.log, to prevent later false matches
		{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
		},

		# Send an email we can test the DKIM signature on
		{ 'command' => 'test-smtp.pl',
		  'args' => [ [ 'from', $test_user.'@'.$test_domain ],
			      [ 'to', $test_user.'@'.$test_domain ],
			      [ 'data', $dkim_email_file ] ],
		},

		# Check procmail log for delivery, for at most 60 seconds
		{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
			       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
			       'sleep 5; done',
		  'timeout' => 60,
		},

		# Check the resulting email for a DKIM signature
		{ 'command' => 'list-mailbox.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'user', $test_user ],
			      [ 'folder', 0 ],
			      [ 'last', 1 ] ],
		  'grep' => 'DKIM-Signature:.*d='.$test_domain,
		},
	
		# Turn off DKIM, which should remove the record
		{ 'command' => 'modify-dns.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'disable-dkim' ] ],
		},

		# Check for the DKIM DNS record no longer being there
		{ 'command' => 'get-dns.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ],
			      [ 'regexp' => '_domainkey' ] ],
		  'antigrep' => [ 'v=DKIM1' ],
		},

		# Add empty lines to procmail.log, to prevent later false matches
		{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
		},

		# Send an email we can test the lack of DKIM signature on
		{ 'command' => 'test-smtp.pl',
		  'args' => [ [ 'from', $test_user.'@'.$test_domain ],
			      [ 'to', $test_user.'@'.$test_domain ],
			      [ 'data', $dkim_email_file ] ],
		},

		# Check procmail log for delivery, for at most 60 seconds
		{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
			       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
			       'sleep 5; done',
		  'timeout' => 60,
		},

		# Check the resulting email for a lack of DKIM signature
		# XXX comment back in
		#{ 'command' => 'list-mailbox.pl',
		#  'args' => [ [ 'domain', $test_domain ],
		#	      [ 'user', $test_user ],
		#	      [ 'folder', 0 ],
		#	      [ 'last', 1 ] ],
		#  'antigrep' => 'DKIM-Signature:',
		#},
	
		# Turn on DKIM, which should add the record
		{ 'command' => 'modify-dns.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'enable-dkim' ] ],
		},
	
		# Check for the DKIM DNS record back again
		{ 'command' => 'get-dns.pl',
		  'args' => [ [ 'multiline' ],
			      [ 'domain', $test_domain ],
			      [ 'regexp' => '_domainkey' ] ],
		  'grep' => [ 'v=DKIM1' ],
		},

		) : ( ),

	# Enable webmail DNS record and redirect
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'webmail' ] ],
	},

	# Test wget to it
	{ 'command' => $wget_command.'http://webmail.'.$test_domain.'/',
	  'grep' => 'Usermin',
	},

	# Disable webmail DNS record and redirect
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'no-webmail' ] ],
	},

	# Test wget to it, which should fail now
	{ 'command' => $wget_command.'http://webmail.'.$test_domain.'/',
	  'fail' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
        },
	];

$atmail_tests = &convert_to_atmail($mail_tests);

$aliasmail_tests = [
	# Create a domain to be the alias target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'spod' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      [ 'spam' ], [ 'virus' ],
		      @create_args, ],
        },

	# Create an alias domain to get mail
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'alias-with-mail', $test_target_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'dns' ], [ 'mail' ],
		      [ 'spam' ], [ 'virus' ],
		      @create_args, ],
	},

	# Setup spam and virus delivery
	{ 'command' => 'modify-spam.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'virus-delete' ],
		      [ 'spam-file', 'spam' ],
		      [ 'spam-no-delete-level' ] ],
	},

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ],
		      [ 'no-creation-mail' ] ],
	},

	# If spamd is running, make it restart so that it picks up the new user
	{ 'command' => $gconfig{'os_type'} eq 'solaris' ?
			'pkill -HUP spamd' : 'killall -HUP spamd',
	  'ignorefail' => 1,
	},

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

	# Send one email to him, so his mailbox gets created and then procmail
	# runs as the right user. This is to work around a procmail bug where
	# it can drop privs too soon!
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for delivery, for at most 60 seconds
	{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
		       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	  'ignorefail' => 1,
	},

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

        # Send some reasonable mail to him
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for delivery, for at most 60 seconds
	{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
		       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	},

	# Check if the mail arrived
	{ 'command' => 'list-mailbox.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'user', $test_user ] ],
	  'grep' => [ 'Hello World', 'X-Spam-Status:' ],
	},

	# Use IMAP and POP3 to count mail - should be two or more
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'grep' => '[23] messages',
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	  'grep' => '[23] messages',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
        },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
        },
	];

$exclude_tests = [
	# Create a domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-directory and file to exclude
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.' -c "mkdir ~/xxx"',
	},
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.' -c "touch ~/xxx/yyy.txt"',
	},

	# Create a sub-directory and file to keep
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.' -c "mkdir ~/aaa"',
	},
	{ 'command' => 'su -s /bin/sh '.$test_domain_user.' -c "touch ~/aaa/yyy.txt"',
	},

	# Add an extra MySQL database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_user.'_extra' ] ],
	},

	# Set exclude path
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-exclude', 'zzz' ],
		      [ 'add-exclude', 'xxx' ],
		      [ 'add-exclude', 'vvv' ] ],
	},

	# Set exclude DB
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-db-exclude', $test_domain_user.'_extra' ] ],
	},

	# Check exclude list
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Backup exclusion: xxx',
		      'Backup exclusion: vvv',
		      'Backup exclusion: zzz',
		      'Backup DB exclusion: '.$test_domain_user.'_extra' ],
	},

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore to re-create
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Make sure the dir is gone
	{ 'command' => 'ls -ld '.$test_domain_home.'/xxx',
	  'fail' => 1,
	},

	# Make sure the other dir still exists
	{ 'command' => 'ls -ld '.$test_domain_home.'/aaa',
	},

	# Make sure the removed DB is gone
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_domain_user.'_extra',
	},

	# Remove path exclude
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-exclude', 'zzz' ] ],
	},

	# Remove DB exclude
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-db-exclude', $test_domain_user.'_extra' ] ],
	},

	# Re-check exclude list
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Backup exclusion: xxx',
		      'Backup exclusion: vvv' ],
	  'antigrep' => [ 'Backup exclusion: zzz',
			  'Backup DB exclusion: '.$test_domain_user.'_extra' ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$prepost_tests = [
	# Create a domain just to see if scripts run
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ],
		      [ 'logrotate' ],
		      [ 'pre-command' => 'echo BEFORE $VIRTUALSERVER_DOM $VIRTUALSERVER_USER >/tmp/prepost-test.out' ],
		      [ 'post-command' => 'echo AFTER $VIRTUALSERVER_DOM $VIRTUALSERVER_USER $VIRTUALSERVER_UID $VIRTUALSERVER_GID >>/tmp/prepost-test.out' ],
		      @create_args, ],
	},

	# Make sure pre and post creation scripts run
	{ 'command' => 'cat /tmp/prepost-test.out',
	  'grep' => [ 'BEFORE '.$test_domain.' '.$test_domain_user,
		      'AFTER '.$test_domain.' '.$test_domain_user.' [0-9]+ [0-9]+' ],
	},
	{ 'command' => 'rm -f /tmp/prepost-test.out' },

	# Change the password
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'pass', 'quux' ],
		      [ 'pre-command' => 'echo BEFORE $VIRTUALSERVER_PASS $VIRTUALSERVER_NEWSERVER_PASS >/tmp/prepost-test.out' ],
		      [ 'post-command' => 'echo AFTER $VIRTUALSERVER_PASS $VIRTUALSERVER_OLDSERVER_PASS >>/tmp/prepost-test.out' ],
		    ],
	},

	# Make sure the pre and post change scripts run
	{ 'command' => 'cat /tmp/prepost-test.out',
	  'grep' => [ 'BEFORE smeg quux',
		      'AFTER quux smeg' ],
	},
	{ 'command' => 'rm -f /tmp/prepost-test.out' },

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'pre-command' => 'echo BEFORE $VIRTUALSERVER_DOM >/tmp/prepost-test.out' ],
		      [ 'post-command' => 'echo AFTER $VIRTUALSERVER_DOM >>/tmp/prepost-test.out' ],
		    ],
        },

	# Check the pre and post deletion scripts for the deletion
	{ 'command' => 'cat /tmp/prepost-test.out',
	  'grep' => [ 'BEFORE '.$test_domain,
		      'AFTER '.$test_domain ],
	},
	{ 'command' => 'rm -f /tmp/prepost-test.out' },

	$virtualmin_pro ? 
		(
		# Create a reseller for the new domain
		{ 'command' => 'create-reseller.pl',
		  'args' => [ [ 'name', $test_reseller ],
			      [ 'pass', 'smeg' ],
			      [ 'desc', 'Test reseller' ],
			      [ 'email', $test_reseller.'@'.$test_domain ] ],
		},
		) : ( ),

	# Re-create the domain, capturing all variables
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      $virtualmin_pro ? ( [ 'reseller', $test_reseller ] )
				      : ( ),
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ],
		      [ 'logrotate' ],
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( [ 'virtualmin-awstats' ] ) : ( ),
		      [ 'post-command' => 'env >/tmp/prepost-test.out' ],
		      @create_args, ],
	},

	# Make sure all important variables were set
	{ 'command' => 'cat /tmp/prepost-test.out',
	  'grep' => [ 'VIRTUALSERVER_ACTION=CREATE_DOMAIN',
		      'VIRTUALSERVER_DOM='.$test_domain,
		      'VIRTUALSERVER_USER='.$test_domain_user,
		      'VIRTUALSERVER_OWNER=Test domain',
		      'VIRTUALSERVER_UID=\d+',
		      'VIRTUALSERVER_GID=\d+',
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( 'VIRTUALSERVER_VIRTUALMIN_AWSTATS=1' ) : ( ),
		      $virtualmin_pro ? (
			      'RESELLER_NAME='.$test_reseller,
			      'RESELLER_DESC=Test reseller',
			      'RESELLER_EMAIL='.$test_reseller.'@'.$test_domain,
			      ) : ( ),
		    ]
	},

	# Set a custom field
	{ 'command' => 'modify-custom.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'allow-missing' ],
		      [ 'set', 'myfield foo' ] ],
	},

	# Create a sub-server, capturing all variables
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'post-command' => 'env >/tmp/prepost-test.out' ],
		      @create_args, ],
	},

	# Make sure parent variables work
	{ 'command' => 'cat /tmp/prepost-test.out',
	  'grep' => [ 'VIRTUALSERVER_ACTION=CREATE_DOMAIN',
		      'VIRTUALSERVER_DOM='.$test_subdomain,
		      'VIRTUALSERVER_OWNER=Test sub-domain',
		      'PARENT_VIRTUALSERVER_USER='.$test_domain_user,
		      'PARENT_VIRTUALSERVER_DOM='.$test_domain,
		      'PARENT_VIRTUALSERVER_OWNER=Test domain',
		      'PARENT_VIRTUALSERVER_FIELD_MYFIELD=foo',
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( 'PARENT_VIRTUALSERVER_VIRTUALMIN_AWSTATS=1' ) : ( ),
		      $virtualmin_pro ? (
			      'RESELLER_NAME='.$test_reseller,
			      'RESELLER_DESC=Test reseller',
			      'RESELLER_EMAIL='.$test_reseller.'@'.$test_domain,
			      ) : ( ),
		    ]
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
        },

	$virtualmin_pro ? (
		# Cleanup the reseller
		{ 'command' => 'delete-reseller.pl',
		  'args' => [ [ 'name', $test_reseller ] ],
		  'cleanup' => 1 },
		) : ( ),
	];

$webmin_tests = [
	# Make sure the main Virtualmin page can be displayed
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/",
	  'grep' => [ 'Virtualmin Virtual Servers',
		      $virtualmin_pro ? ( 'Delete Selected' ) : ( ) ],
	},

	# Check left and right frames (if using the framed theme)
	$webmin_user_theme eq "virtual-server-theme" ? (
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/",
	  'grep' => [ '<frameset', '</frameset>', 'left.cgi', 'right.cgi' ],
	},
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/left.cgi",
	  'grep' => [ '<body', '</body>', '<select' ],
	},
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/right.cgi",
	  'grep' => [ '<body', '</body>', 'System hostname',
		      $virtualmin_pro ? ( 'Virtualmin License' ) : ( ) ],
	},
	) : ( ),

	# Create a test domain
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/domain_setup.cgi?dom=$test_domain&vpass=smeg&template=0&plan=0&dns_ip_def=1&vuser_def=1&email_def=1&mgroup_def=1&group_def=1&prefix_def=1&db_def=1&quota=100&quota_units=1048576&uquota=120&uquota_units=1048576&bwlimit_def=0&bwlimit=100&bwlimit_units=MB&mailboxlimit_def=1&aliaslimit_def=0&aliaslimit=34&dbslimit_def=0&dbslimit=10&domslimit_def=0&domslimit=3&nodbname=0&field_purpose=&field_amicool=&unix=1&dir=1&logrotate=1&mail=1&dns=1&$web=1&webalizer=1&mysql=1&webmin=1&proxy_def=1&fwdto_def=1&virt=0&ip=&content_def=1'",
	  'grep' => [ 'Adding new virtual website|Creating Nginx virtual host',
		      'Saving server details' ],
	},

	# Make sure the domain was created
	{ 'command' => 'list-domains.pl',
	  'grep' => "^$test_domain",
	},

	# Get the domain ID
	{ 'command' => 'list-domains.pl --id-only --domain '.$test_domain,
	  'save' => 'DOMAIN_ID',
	},

	# Check Webmin login as domain owner
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	},

	# List users in the domain
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_users.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Edit Users',
		      '<b>'.$test_domain_user.'</b>' ],
	},

	# Add a user to the domain
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&new=1\\&mailuser=bob\\&real=Bob+Smeg\\&mailpass=smeg\\&quota_def=1\\&home_def=1\\&mailbox=1\\&tome=1\\&newmail_def=1\\&shell=/dev/null\\&recovery_def=1",
	  'antigrep' => 'Failed to save user',
	},

	# Verify the new user exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "bob",
	},

	# Open the page to edit the user
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_user.cgi?dom=\$DOMAIN_ID\\&user=bob\\&unix=1",
	  'grep' => [ '<body', '</body>', 'Edit User', 'Save', 'Delete' ],
	},

	# Modify the user to enable forwarding
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&old=bob\\&unix=1\\&mailuser=bob\\&oldpop3=bob\\&real=Bob+Smeg\\&mailpass_def=1\\&quota_def=1\\&home_def=1\\&mailbox=1\\&forward=1\\&forwardto=nobody\@virtualmin.com\\&shell=/dev/null\\&remail_def=1\\&simplemode=simple\\&recovery_def=1",
	  'antigrep' => 'Failed to save user',
	},

	# Check that forwarding is set
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'simple-aliases' ] ],
	  'grep' => 'Forward: nobody@virtualmin.com',
	},

	# Delete the user
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&old=bob\\&unix=1\\&delete=1\\&confirm=1",
	  'antigrep' => 'Failed to save user',
	},

	# List mail aliases in the domain
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_aliases.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Mail Aliases',
		      'Delete Selected Aliases' ],
	},

	# Create a new alias
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&new=1\\&simplename=sales\\&simplemode=simple\\&forward=1\\&forwardto=nobody\@virtualmin.com",
	  'antigrep' => 'Failed to save alias',
	},

	# Verify that the new alias exists
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^sales@'.$test_domain,
		      'To: nobody@virtualmin.com' ],
	},

	# Open the page to edit the alias
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_alias.cgi?dom=\$DOMAIN_ID\\&from=sales\@${test_domain}",
	  'grep' => [ '<body', '</body>', 'Edit Mail Alias', 'Save', 'Delete' ],
	},

	# Re-save the alias
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&old=sales\@${test_domain}\\&simplename=sales\\&simplemode=simple\\&forward=1\\&forwardto=nobody\@webmin.com",
	  'antigrep' => 'Failed to save alias',
	},

	# Verify that the change happened
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^sales@'.$test_domain,
		      'To: nobody@webmin.com' ],
	},

	# Delete the alias
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&old=sales\@${test_domain}\\&delete=1",
	  'antigrep' => 'Failed to save alias',
	},

	# List databases in the domain
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_databases.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Edit Databases',
		      'Delete Selected' ],
	},

	# Create a new database
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_database.cgi?dom=\$DOMAIN_ID\\&new=1\\&name=${test_domain_db}_junk\\&type=mysql",
	  'antigrep' => 'Failed to create database',
	},

	# Verify that it was created
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => '^'.$test_domain_db.'_junk',
	},

	# Check MySQL login to the database
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_junk -e "select version()"',
	},

	# Edit that same database
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_database.cgi?dom=\$DOMAIN_ID\\&type=mysql\\&name=${test_domain_db}_junk",
	  'grep' => [ '<body', '</body>', 'Delete This Database',
		      'Edit Database' ],
	},

	# Delete the database
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_database.cgi?dom=\$DOMAIN_ID\\&delete=1\\&confirm=1\\&name=${test_domain_db}_junk\\&type=mysql",
	},

	# Verify that it is gone
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_domain_db.'_junk',
	},

	# Verify that list of scripts works
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_scripts.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Manage Web Apps',
		      'phpMyAdmin', 'Installed Web Apps','Available Web Apps' ],
	},

	# Install a script via the web UI
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/script_install.cgi?dom=\$DOMAIN_ID\\&script=roundcube\\&version=1.3.17\\&dir_def=0\\&dir=roundcube\\&passmode=\\&db=mysql_${test_domain_db}",
	  'grep' => [ '<body', '</body>', 'Install Web App', 
		      'Now installing RoundCube' ],
	  'antigrep' => [ 'Failed to install' ],
	},

	# Make sure it worked
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: roundcube',
		      'Database: '.$test_domain_db.' ',
		      'URL: http(s?)://'.$test_domain.'/roundcube',
		    ],
	},

	# Verify that list of scripts contains roundcube
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_scripts.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '/roundcube' ],
	},

	# Get the script ID
	{ 'command' => 'list-scripts.pl --id-only --domain '.$test_domain,
	  'save' => 'SCRIPT_ID',
	},

	# Un-install the script
	{ 'command' => $webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/unscript_install.cgi?dom=\$DOMAIN_ID\\&confirm=1\\&script=\$SCRIPT_ID",
	  'grep' => [ '<body', '</body>', 'RoundCube directory and tables deleted' ],
	  'antigrep' => [ 'Failed to uninstall script' ],
	},

	# Test other per-domain pages
	(map {
		my $page = $_.".cgi";
		{ 'command' => $webmin_wget_command.
			       "${webmin_proto}://localhost:${webmin_port}/virtual-server/${page}?dom=\$DOMAIN_ID",
		  'antigrep' => [ '>Failed to' ],
		}
		} @other_webmin_pages),

	# Delete the domain
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/virtual-server/delete_domain.cgi\\?dom=\$DOMAIN_ID\\&confirm=1",
	  'grep' => [ 'Deleting virtual website|Removing Nginx virtual host',
		      'Deleting server details' ],
	  'cleanup' => 1,
	},
	];
if (!$webmin_user || !$webmin_pass) {
	$webmin_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}

$remote_tests = [
	# Test domain creation via remote API
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=create-domain&domain=$test_domain&pass=smeg&dir=&unix=&$web=&dns=&mail=&webalizer=&mysql=&logrotate=&webmin=&".join("&", map { $_->[0]."=" } @create_args)."'",
	  'grep' => 'Exit status: 0',
	},

	# Make sure it was created
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=list-domains'",
	  'grep' => [ "^$test_domain", 'Exit status: 0' ],
	},

	# Check Webmin login as domain owner
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	},

	# Get the domain in JSON format
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=list-domains&domain=$test_domain&multiline=&json=1'",
	  'grep' => [ "\"name\" : \"$test_domain\"" ],
	},

	# Get the domain in XML format
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=list-domains&domain=$test_domain&multiline=&xml=1'",
	  'grep' => [ "name=\"$test_domain\"" ],
	},

	# Get the domain in Perl format
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=list-domains&domain=$test_domain&multiline=&perl=1'",
	  'grep' => [ "'name' => '$test_domain'" ],
	},

	# Delete the domain
	{ 'command' => $webmin_wget_command.
		       "'${webmin_proto}://localhost:${webmin_port}/virtual-server/remote.cgi?program=delete-domain&domain=$test_domain'",
	  'grep' => [ 'Exit status: 0' ],
	  'cleanup' => 1,
	},
	];
if (!$webmin_user || !$webmin_pass) {
	$remote_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}

$ownerremote_tests = [
	# Create two test domains with different owners
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Remote API owner test' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mail' ], [ 'mysql' ],
		      [ 'webmin' ],
		      @create_args, ],
	},
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Remote API foreign domain test' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ], [ 'webmin' ],
		      @create_args, ],
	},

	# Remote API access is denied to the domain owner by default
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_domain"),
	  'grep' => 'ERROR: You are not allowed to run the command list-databases',
	  'ignorefail' => 1,
	},

	# Grant remote API access, but not the database capability yet
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'cannot-edit', 'dbs' ],
		      [ 'can-edit', 'remote_api' ], ],
	},

	# Each API command still requires its matching owner capability
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_domain"),
	  'grep' => 'You are not allowed to run this command for virtual server '.
		    $test_domain,
	  'ignorefail' => 1,
	},

	# Commands outside the audited registry remain unavailable
	{ 'command' => &owner_remote_api_command(
		       "program=modify-limits&domain=$test_domain&can-edit=dbs"),
	  'grep' => 'ERROR: You are not allowed to run the command modify-limits',
	  'ignorefail' => 1,
	},

	# Grant the capabilities and limits needed by the remaining tests
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'can-edit', 'dbs' ],
		      [ 'can-edit', 'users' ],
		      [ 'can-edit', 'delete' ],
		      [ 'cannot-edit', 'forward' ],
		      [ 'cannot-edit', 'html' ],
		      [ 'cannot-edit', 'dnsip' ],
		      [ 'cannot-edit', 'catchall' ],
		      [ 'max-dbs', 'UNLIMITED' ],
		      [ 'max-mailboxes', 'UNLIMITED' ],
		      [ 'max-doms', 'UNLIMITED' ],
		      [ 'max-realdoms', 'UNLIMITED' ], ],
	},

	# An all-domain listing only returns domains owned by the caller
	{ 'command' => &owner_remote_api_command(
		       "program=list-domains&name-only="),
	  'grep' => '^'.quotemeta($test_domain).'$',
	  'antigrep' => '^'.quotemeta($test_target_domain).'$',
	  'ignorefail' => 1,
	},

	# Detailed domain output does not expose stored passwords
	{ 'command' => &owner_remote_api_command(
		       "program=list-domains&domain=$test_domain&multiline="),
	  'grep' => [ '^'.quotemeta($test_domain).'$',
		      '^    Username: '.quotemeta($test_domain_user).'$' ],
	  'antigrep' => [ '^    Password:', '^    Hashed password:',
			  '^    Password for ' ],
	  'ignorefail' => 1,
	},

	# The domain owner can call an allowed API command for their own domain
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_domain"),
	  'grep' => [ '^'.$test_domain_db.'\\s+mysql', 'Exit status: 0' ],
	  'ignorefail' => 1,
	},

	# The same command cannot access another owner's domain
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_target_domain"),
	  'grep' => 'Virtual server '.$test_target_domain.' does not exist',
	  'ignorefail' => 1,
	},

	# Create, list and delete a database through the owner API
	{ 'command' => &owner_remote_api_command(
		       "program=create-database&domain=$test_domain&".
		       "name=${test_domain_db}_remote&type=mysql"),
	  'grep' => 'Database '.$test_domain_db.'_remote created successfully',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_domain&name-only="),
	  'grep' => '^'.quotemeta($test_domain_db.'_remote').'$',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=delete-database&domain=$test_domain&".
		       "name=${test_domain_db}_remote&type=mysql"),
	  'grep' => 'Database '.$test_domain_db.'_remote deleted successfully',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-databases&domain=$test_domain&name-only="),
	  'grep' => 'Exit status: 0',
	  'antigrep' => '^'.quotemeta($test_domain_db.'_remote').'$',
	  'ignorefail' => 1,
	},

	# Server-side password files remain restricted to the master administrator
	{ 'command' => &owner_remote_api_command(
		       "program=create-user&domain=$test_domain&user=$test_user&".
		       "passfile=/etc/shadow&real=Remote+API+User"),
	  'grep' => '--passfile is only available to the master administrator',
	  'ignorefail' => 1,
	},

	# Create and inspect a mailbox without exposing password or SSH key data
	{ 'command' => &owner_remote_api_command(
		       "program=create-user&domain=$test_domain&user=$test_user&".
		       "pass=smeg&real=Remote+API+User&no-creation-mail="),
	  'grep' => 'created successfully',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-users&domain=$test_domain&user=$test_user&".
		       "multiline="),
	  'grep' => [ '^    User: '.quotemeta($test_user).'$',
		      '^    Real name: Remote API User$', 'Exit status: 0' ],
	  'antigrep' => [ '^    Password:', '^    Encrypted password:',
			  '^    SSH public key:' ],
	  'ignorefail' => 1,
	},

	# Modify the mailbox and verify the persisted result
	{ 'command' => &owner_remote_api_command(
		       "program=modify-user&domain=$test_domain&user=$test_user&".
		       "real=Updated+Remote+API+User"),
	  'grep' => 'updated successfully',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-users&domain=$test_domain&user=$test_user&".
		       "multiline="),
	  'grep' => '^    Real name: Updated Remote API User$',
	  'ignorefail' => 1,
	},

	# Delete the mailbox and verify that it is no longer returned
	{ 'command' => &owner_remote_api_command(
		       "program=delete-user&domain=$test_domain&user=$test_user"),
	  'grep' => 'deleted successfully',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-users&domain=$test_domain&user=$test_user&".
		       "multiline="),
	  'grep' => 'Exit status: 0',
	  'antigrep' => '^    User: '.quotemeta($test_user).'$',
	  'ignorefail' => 1,
	},

	# Domain owners cannot create top-level servers or use a foreign parent
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=api.$test_domain&dir="),
	  'grep' => 'Only sub-servers can be created',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=api.$test_target_domain&".
		       "parent=$test_target_domain&dir="),
	  'grep' => 'Virtual server '.$test_target_domain.' does not exist',
	  'ignorefail' => 1,
	},

	# Warning overrides cannot bypass hard validation for domain owners
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=invalid..$test_domain&".
		       "parent=$test_domain&dir=&skip-warnings="),
	  'grep' => 'Domain names cannot contain consecutive dots',
	  'ignorefail' => 1,
	},

	# Creation options retain the permissions and master-only boundaries
	# enforced by their corresponding user interface settings
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=dbhost.$test_domain&".
		       "parent=$test_domain&dir=&mysql-server=remote.test"),
	  'grep' => '--mysql-server and --postgres-server are only available',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=jail.$test_domain&".
		       "parent=$test_domain&dir=&disable-jail="),
	  'grep' => '--enable-jail and --disable-jail are only available',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=proxy.$test_domain&".
		       "parent=$test_domain&dir=&proxy=http%3A%2F%2F127.0.0.1"),
	  'grep' => 'You are not allowed to configure proxying',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=content.$test_domain&".
		       "parent=$test_domain&dir=&content=Owner+content"),
	  'grep' => 'You are not allowed to set website content',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=dnsip.$test_domain&".
		       "parent=$test_domain&dir=&dns-ip=192.0.2.10"),
	  'grep' => 'You are not allowed to change the DNS IP address',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=forward.$test_domain&".
		       "parent=$test_domain&dir=&fwdto=test%40example.test"),
	  'grep' => 'You are not allowed to configure catch-all forwarding',
	  'ignorefail' => 1,
	},

	# Create and delete a permitted sub-server under the owned domain
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=api.$test_domain&".
		       "parent=$test_domain&dir="),
	  'grep' => [ 'All done!', 'Exit status: 0' ],
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=list-domains&domain=api.$test_domain&name-only="),
	  'grep' => '^api.'.quotemeta($test_domain).'$',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=delete-domain&domain=api.$test_domain"),
	  'grep' => [ 'Deleting virtual server api.'.quotemeta($test_domain),
		      'Exit status: 0' ],
	  'ignorefail' => 1,
	  'cleanup' => 1,
	},

	# Commands that would run as root are never accepted from an owner
	{ 'command' => &owner_remote_api_command(
		       "program=create-domain&domain=rce.$test_domain".
		       "&parent=$test_domain&dir=&web=".
		       "&pre-command=touch+/tmp/virtualmin-api-test"),
	  'grep' => '--pre-command is only available to the master administrator',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=delete-domain&domain=$test_domain".
		       "&post-command=touch+/tmp/virtualmin-api-test"),
	  'grep' => '--post-command is only available to the master administrator',
	  'ignorefail' => 1,
	},
	{ 'command' => 'ls /tmp/virtualmin-api-test',
	  'fail' => 1,
	},

	# Reading a server-side file through a certificate flag is blocked
	{ 'command' => &owner_remote_api_command(
		       "program=install-cert&domain=$test_domain".
		       "&cert=/etc/shadow&key=/etc/shadow"),
	  'grep' => 'only available to the master administrator',
	  'antigrep' => '^root:',
	  'ignorefail' => 1,
	},

	# Owners cannot raise their own quota or bandwidth limits
	{ 'command' => &owner_remote_api_command(
		       "program=modify-domain&domain=$test_domain&quota=99999999"),
	  'grep' => 'not allowed to change quotas',
	  'ignorefail' => 1,
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ], [ 'multiline' ] ],
	  'antigrep' => '^    Server quota: 99999999',
	},

	# Grant access to general domain settings, but not backups yet
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'can-edit', 'domain' ], ],
	},

	# Backup exclusions require the backup capability
	{ 'command' => &owner_remote_api_command(
		       "program=modify-domain&domain=$test_domain".
		       "&add-exclude=logs"),
	  'grep' => 'not allowed to edit backup exclusions',
	  'ignorefail' => 1,
	},

	# Grant the backup capabilities needed by the checks below, so that the
	# limits being tested are the destination and feature ones
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'can-edit', 'backup' ],
		      [ 'can-edit', 'sched' ],
		      [ 'can-edit', 'restore' ], ],
	},

	# Backup exclusions use the same validation as the owner UI
	{ 'command' => &owner_remote_api_command(
		       "program=modify-domain&domain=$test_domain".
		       "&add-exclude=../etc"),
	  'grep' => "Directory '../etc' cannot contain ..",
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=modify-domain&domain=$test_domain".
		       "&add-exclude=logs"),
	  'grep' => 'Exit status: 0',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=modify-domain&domain=$test_domain".
		       "&remove-exclude=logs"),
	  'grep' => 'Exit status: 0',
	  'ignorefail' => 1,
	},

	# Backups can only be written under the owner's own backup directory
	{ 'command' => &owner_remote_api_command(
		       "program=backup-domain&domain=$test_domain".
		       "&dest=/etc/cron.d/virtualmin-api-test&all-features="),
	  'antigrep' => 'completed',
	  'ignorefail' => 1,
	},
	{ 'command' => 'ls /etc/cron.d/virtualmin-api-test',
	  'fail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=backup-domain&domain=$test_domain".
		       "&dest=apitest.tar.gz&all-features="),
	  'grep' => 'Exit status: 0',
	  'ignorefail' => 1,
	},

	# Restores are limited to features that cannot change the server setup
	{ 'command' => &owner_remote_api_command(
		       "program=restore-domain&domain=$test_domain".
		       "&source=apitest.tar.gz&feature=virtualmin"),
	  'grep' => 'cannot be restored by anyone other than the master',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=restore-domain&domain=$test_domain".
		       "&source=apitest.tar.gz&feature=dir"),
	  'grep' => 'Exit status: 0',
	  'ignorefail' => 1,
	},

	# Scheduled backups are recorded against their owner, so they never
	# run with master privileges, and other schedules stay out of reach
	{ 'command' => &owner_remote_api_command(
		       "program=create-scheduled-backup&domain=$test_domain".
		       "&dest=apisched.tar.gz&all-features=&schedule=0+3+*+*+*"),
	  'grep' => 'Exit status: 0',
	  'ignorefail' => 1,
	},
	{ 'command' => 'list-scheduled-backups.pl --multiline',
	  'grep' => 'apisched.tar.gz',
	},
	{ 'command' => &owner_remote_api_command(
		       "program=modify-scheduled-backup&id=1&disable="),
	  'grep' => 'No scheduled backup with ID',
	  'ignorefail' => 1,
	},
	{ 'command' => &owner_remote_api_command(
		       "program=delete-backup&dest=/etc/passwd"),
	  'grep' => '--dest is only available to the master administrator',
	  'ignorefail' => 1,
	},
	{ 'command' => 'ls /etc/passwd',
	},
	{ 'command' => 'delete-scheduled-backup.pl',
	  'args' => [ [ 'dest', $test_domain_home.
			        '/virtualmin-backup/apisched.tar.gz' ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1,
	},

	# Cleanup both domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
	},
	];

$owner_tests = [
	# Create a test domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( [ 'virtualmin-awstats' ] ) : ( ),
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Increase owner limits
	{ 'command' => 'modify-limits.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ 'max-dbs', 'UNLIMITED' ],
		      [ 'can-edit', 'scripts' ],
		      [ 'can-edit', 'phpmode' ],
		    ],
	},

	# Get the domain ID
	{ 'command' => 'list-domains.pl --id-only --domain '.$test_domain,
	  'save' => 'DOMAIN_ID',
	},

	# Check Webmin login as domain owner
	{ 'command' => $owner_webmin_wget_command.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# List users in the domain
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_users.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Edit Users',
		      '<b>'.$test_domain_user.'</b>' ],
	},

	# Add a user to the domain
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&new=1\\&mailuser=bob\\&real=Bob+Smeg\\&mailpass=smeg\\&quota_def=1\\&home_def=1\\&mailbox=1\\&tome=1\\&newmail_def=1\\&shell=/dev/null\\&recovery_def=1",
	  'antigrep' => 'Failed to save user',
	},

	# Verify the new user exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => "bob",
	},

	# Open the page to edit the user
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_user.cgi?dom=\$DOMAIN_ID\\&user=bob\\&unix=1",
	  'grep' => [ '<body', '</body>', 'Edit User', 'Save', 'Delete' ],
	},

	# Modify the user to enable forwarding
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&old=bob\\&unix=1\\&mailuser=bob\\&oldpop3=bob\\&real=Bob+Smeg\\&mailpass_def=1\\&quota_def=1\\&home_def=1\\&mailbox=1\\&forward=1\\&forwardto=nobody\@$test_domain\\&shell=/dev/null\\&remail_def=1\\&simplemode=simple\\&recovery_def=1",
	  'antigrep' => 'Failed to save user',
	},

	# Check that forwarding is set
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'multiline' ],
		      [ 'simple-aliases' ] ],
	  'grep' => 'Forward: nobody@'.$test_domain,
	},

	# Delete the user
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_user.cgi?dom=\$DOMAIN_ID\\&old=bob\\&unix=1\\&delete=1\\&confirm=1",
	  'antigrep' => 'Failed to save user',
	},

	# List mail aliases in the domain
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_aliases.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Mail Aliases',
		      'Delete Selected Aliases' ],
	},

	# Create a new alias
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&new=1\\&simplename=sales\\&simplemode=simple\\&forward=1\\&forwardto=nobody\@$test_domain",
	  'antigrep' => 'Failed to save alias',
	},

	# Verify that the new alias exists
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^sales@'.$test_domain,
		      'To: nobody@'.$test_domain ],
	},

	# Open the page to edit the alias
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_alias.cgi?dom=\$DOMAIN_ID\\&from=sales\@${test_domain}",
	  'grep' => [ '<body', '</body>', 'Edit Mail Alias', 'Save', 'Delete' ],
	},

	# Re-save the alias
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&old=sales\@${test_domain}\\&simplename=sales\\&simplemode=simple\\&forward=1\\&forwardto=nobody2\@$test_domain",
	  'antigrep' => 'Failed to save alias',
	},

	# Verify that the change happened
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^sales@'.$test_domain,
		      'To: nobody2@'.$test_domain ],
	},

	# Delete the alias
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_alias.cgi?dom=\$DOMAIN_ID\\&old=sales\@${test_domain}\\&delete=1",
	  'antigrep' => 'Failed to save alias',
	},

	# List databases in the domain
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_databases.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Edit Databases',
		      'Delete Selected' ],
	},

	# Create a new database
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_database.cgi?dom=\$DOMAIN_ID\\&new=1\\&name=${test_domain_db}_junk\\&type=mysql",
	  'antigrep' => 'Failed to create database',
	},

	# Verify that it was created
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => '^'.$test_domain_db.'_junk',
	},

	# Check MySQL login to the database
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_junk -e "select version()"',
	},

	# Edit that same database
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/edit_database.cgi?dom=\$DOMAIN_ID\\&type=mysql\\&name=${test_domain_db}_junk",
	  'grep' => [ '<body', '</body>', 'Delete This Database',
		      'Edit Database' ],
	},

	# Delete the database
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/save_database.cgi?dom=\$DOMAIN_ID\\&delete=1\\&confirm=1\\&name=${test_domain_db}_junk\\&type=mysql",
	},

	# Verify that it is gone
	{ 'command' => 'list-databases.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_domain_db.'_junk',
	},

	# Verify that list of scripts works
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_scripts.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '<body', '</body>', 'Manage Web Apps',
		      'phpMyAdmin', 'Installed Web Apps','Available Web Apps' ],
	},

	# Install a script via the web UI
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/script_install.cgi?dom=\$DOMAIN_ID\\&script=roundcube\\&version=1.3.17\\&dir_def=0\\&dir=roundcube\\&passmode=\\&db=mysql_${test_domain_db}",
	  'grep' => [ '<body', '</body>', 'Install Web App', 
		      'Now installing RoundCube' ],
	  'antigrep' => [ 'Failed to install' ],
	},

	# Make sure it worked
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: roundcube',
		      'Database: '.$test_domain_db.' ',
		      'URL: http(s?)://'.$test_domain.'/roundcube',
		    ],
	},

	# Verify that list of scripts contains roundcube
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/list_scripts.cgi?dom=\$DOMAIN_ID",
	  'grep' => [ '/roundcube' ],
	},

	# Get the script ID
	{ 'command' => 'list-scripts.pl --id-only --domain '.$test_domain,
	  'save' => 'SCRIPT_ID',
	},

	# Un-install the script
	{ 'command' => $owner_webmin_wget_command.
                       "${webmin_proto}://localhost:${webmin_port}/virtual-server/unscript_install.cgi?dom=\$DOMAIN_ID\\&confirm=1\\&script=\$SCRIPT_ID",
	  'grep' => [ '<body', '</body>', 'RoundCube directory and tables deleted' ],
	  'antigrep' => [ 'Failed to uninstall script' ],
	},

	# Test other per-domain pages
	(map {
		my $page = $_.".cgi";
		{ 'command' => $owner_webmin_wget_command.
			       "${webmin_proto}://localhost:${webmin_port}/virtual-server/${page}?dom=\$DOMAIN_ID",
		  'antigrep' => [ '>Failed to' ],
		}
		} @other_webmin_pages),

	# Test other modules that the domain owner should have access to
	(map {
		my $page = $_;
		{ 'command' => $owner_webmin_wget_command.
			       "${webmin_proto}://localhost:${webmin_port}/${page}/",
		  'antigrep' => [ '>Failed to|is not allowed' ],
		}
		} @other_webmin_modules),

	# Per-domain Webmin module access can be revoked and restored without
	# changing the server template
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-webmin-module', 'proc' ] ],
	},
	{ 'command' => $owner_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/proc/",
	  'grep' => [ '>Failed to|is not allowed' ],
	},
	{ 'command' => 'modify-limits.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-webmin-module', 'proc=2' ] ],
	},
	{ 'command' => $owner_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/proc/",
	  'antigrep' => [ '>Failed to|is not allowed' ],
	},

	# Check a module that they should not have access to ever
	{ 'command' => $owner_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/acl/",
	  'grep' => [ '>Failed to|is not allowed' ],
	},

	# Turn off a feature, and validate that the corresponding module can no longer
	# be accessed
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'mysql' ] ],
	},
	{ 'command' => $owner_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/mysql/",
	  'grep' => [ '>Failed to|is not allowed' ],
	},

	# Delete the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$letsencrypt_tests = [
	# Create a domain with SSL enabled, on the external IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_letsencrypt_domain ],
		      [ 'desc', 'Test SSL domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test SSL home page' ],
		      [ 'shared-ip', $test_letsencrypt_ip ],
		      [ 'acme-never' ],
		      [ 'no-ssl-redirect' ],
		      @create_args, ],
        },

	# Check external connectivity
	{ 'command' => 'check-connectivity.pl',
	  'args' => [ [ 'domain', $test_letsencrypt_domain ] ],
	  'failmsg' => 'Let\'s Encrypt tests cannot be run unless '.
		       $test_letsencrypt_domain.' resolves to this domain, '.
		       'or is changed with the --letsencrypt-domain flag.'
	},

	# Request a LE cert for it
	{ 'command' => 'generate-acme-cert.pl',
	  'args' => [ [ 'domain', $test_letsencrypt_domain ],
		      [ 'acme', 'letsencrypt' ],
		      [ 'allow-subset' ] ],
	},

	# Make sure it worked
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_letsencrypt_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: '.$test_letsencrypt_domain,
		      'issuer_o: Let\'s Encrypt' ],
	},

	# Test SSL connection
	{ 'command' => 'openssl s_client -host '.$test_letsencrypt_domain.
		       ' -servername '.$test_letsencrypt_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'issuer=/C=US/O=Let\'s Encrypt',
		      'CN='.$test_letsencrypt_domain ],
	},

	# Delete the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_letsencrypt_domain ] ],
	  'cleanup' => 1 },
	];
if (!$test_letsencrypt_ip) {
	$letsencrypt_tests = [ { 'command' => 'echo Missing --letsencrypt-address flag ; false' } ];
	}

$ssl_tests = [
	# Create a domain with SSL and a private IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test SSL domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'allocate-ip' ],
		      [ 'content' => 'Test SSL home page' ],
		      [ 'no-ssl-redirect' ],
		      @create_args, ],
        },

	# Save the ID used by template-based certificate paths
	{ 'command' => 'list-domains.pl --id-only --domain '.$test_domain,
	  'save' => 'DOMAIN_ID',
	},

	# Create a sub-domain with SSL on the same IP
	{ 'command' => 'create-domain.pl',
          'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'desc', 'Test SSL subdomain' ],
		      [ 'parent', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'parent-ip' ],
		      [ 'content' => 'Test SSL subdomain home page' ],
		      @create_args, ],
	},

	# Save the child ID used by template-based certificate paths
	{ 'command' => 'list-domains.pl --id-only --domain '.
		       $test_ssl_subdomain,
	  'save' => 'SSL_SUBDOMAIN_ID',
	},

	# Create a second sub-domain with SSL on the same IP, but with no
	# linked cert, but with redirect to SSL
	{ 'command' => 'create-domain.pl',
          'args' => [ [ 'domain', $test_ssl2_subdomain ],
		      [ 'desc', 'Test SSL 2 subdomain' ],
		      [ 'parent', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'parent-ip' ],
		      [ 'break-ssl-cert' ],
		      [ 'ssl-redirect' ],
		      [ 'content' => 'Test SSL subdomain home page' ],
		      @create_args, ],
	},

	# Save the second child ID used by template-based certificate paths
	{ 'command' => 'list-domains.pl --id-only --domain '.
		       $test_ssl2_subdomain,
	  'save' => 'SSL2_SUBDOMAIN_ID',
	},

	# Create an alias domain for the second sub-domain
	{ 'command' => 'create-domain.pl',
          'args' => [ [ 'domain', $test_target_domain ],
		      [ 'alias', $test_ssl2_subdomain ],
		      [ 'desc', 'Test SSL 2 alias' ],
		      [ 'dir' ], [ $web ], [ 'dns' ],
		      [ 'parent-ip' ],
		      @create_args, ],
	},

	# Make sure TLSA records are enabled
	{ 'command' => 'modify-dns.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ 'enable-tlsa' ] ],
	},

	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_domain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Test HTTP get (which should not redirect)
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test SSL home page',
	  'antigrep' => 'https://'.$test_domain,
	},

	# Test HTTPS get
	{ 'command' => $wget_command.'https://'.$test_domain,
	  'grep' => 'Test SSL home page',
	},

	# Test SSL cert
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Test HTTP get to subdomain, which should not redirect
	{ 'command' => $wget_command.'http://'.$test_ssl_subdomain,
	  'grep' => 'Test SSL subdomain home page',
	  'antigrep' => 'https://'.$test_ssl_subdomain,
	},

	# Test HTTP get to second subdomain, which should redirect
	{ 'command' => $wget_command.'http://'.$test_ssl2_subdomain,
	  'grep' => ['Test SSL subdomain home page',
		     'https://'.$test_ssl2_subdomain],
	},

	# Test HTTP get to alias, which should redirect to itself
	{ 'command' => $wget_command.'http://'.$test_target_domain,
	  'grep' => ['Test SSL subdomain home page',
		     'https://'.$test_target_domain],
	},

	# Check for SSL linkage
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'SSL shared with: '.$test_domain ],
	  'antigrep' => [ 'SSL key file: '.$test_ssl_subdomain_key,
		          'SSL cert file: '.$test_ssl_subdomain_cert ],
	},

	# Check for SSL expiry, and save it
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'SSL cert expiry:' ],
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'ssl-expiry-only' ] ],
	  'save' => 'SSL_EXPIRY',
	},

	# Test HTTPS get to subdomain
	{ 'command' => $wget_command.'https://'.$test_ssl_subdomain,
	  'grep' => 'Test SSL subdomain home page',
	},

	# Test SSL cert to subdomain (should be the same)
	{ 'command' => 'openssl s_client -host '.$test_ssl_subdomain.
		       ' -servername '.$test_ssl_subdomain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},
	
	# Check for no SSL linkage on the second domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl2_subdomain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'SSL shared with: '.$test_domain ],
	  'grep' => [ 'SSL key file: '.$test_ssl2_subdomain_key,
		      'SSL cert file: '.$test_ssl2_subdomain_cert ],
	},

	# Check for TLSA records
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'TLSA' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^_443._tcp.www.'.$test_domain,
		      '^_443._tcp.'.$test_domain,
		      $webmin_proto eq 'https' ?
			( '^_'.$webmin_port.'._tcp.'.$test_domain ) : ( ),
		      $usermin_proto eq 'https' ?
			( '^_'.$usermin_port.'._tcp.'.$test_domain ) : ( ),
		    ],
	},

	# Re-link SSL on the second domain
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_ssl2_subdomain ],
		      [ 'link-ssl-cert' ] ],
	},

	# Check for SSL linkage on the second domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl2_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'SSL shared with: '.$test_domain ],
	  'antigrep' => [ 'SSL key file: '.$test_ssl2_subdomain_key,
		          'SSL cert file: '.$test_ssl2_subdomain_cert ],
	},
	
	# Test HTTPS get to the second subdomain
	{ 'command' => $wget_command.'https://'.$test_ssl2_subdomain,
	  'grep' => 'Test SSL subdomain home page',
	},

	# Test SSL cert to the second subdomain (should be the same)
	{ 'command' => 'openssl s_client -host '.$test_ssl2_subdomain.
		       ' -servername '.$test_ssl2_subdomain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Check PHP execution via HTTPS
	{ 'command' => 'echo "<?php phpinfo(); ?>" >~'.
		       $test_domain_user.'/public_html/test.php',
	},
	{ 'command' => $wget_command.'https://'.$test_domain.'/test.php',
	  'grep' => 'PHP Version',
	},

	$supports_cgi ? (
		# Switch PHP mode to CGI
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'cgi' ] ],
		},

		# Check PHP running via CGI via HTTPS
		{ 'command' => 'echo "<?php system(\'id -a\'); ?>" >~'.
			       $test_domain_user.'/public_html/test.php',
		},
		{ 'command' => $wget_command.
			       'https://'.$test_domain.'/test.php',
		  'grep' => 'uid=[0-9]+\\('.$test_domain_user.'\\)',
		},
		) : ( ),

	# Test generation of a new self-signed cert
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'size', 2048 ],
		      [ 'days', 365 ],
		      [ 'cn', $test_domain ],
		      [ 'c', 'US' ],
		      [ 'st', 'California' ],
		      [ 'l', 'Santa Clara' ],
		      [ 'o', 'Virtualmin' ],
		      [ 'ou', 'Testing' ],
		      [ 'email', 'example@'.$test_domain ],
		      [ 'alt', 'test_subdomain' ] ],
	},

	# Test generated SSL cert
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'C=US', 'ST=California', 'L=Santa Clara',
		      'O=Virtualmin', 'OU=Testing', 'CN='.$test_domain ],
	},

	# Test SSL cert info
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: '.$test_domain, 'o: Virtualmin',
		      'alt: test_subdomain' ],
	},

	# Test if expiry was updated
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'ssl-expiry-only' ] ],
	  'antigrep' => '$SSL_EXPIRY',
	},

	# Test new SSL cert via HTTP
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Virtualmin', 'CN='.$test_domain ],
	},

	# Make sure SSL linkage is broken
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'multiline' ] ],
	  'antigrep' => 'SSL shared with:',
	  'grep' => [ 'SSL key file: '.$test_ssl_subdomain_key,
		      'SSL cert file: '.$test_ssl_subdomain_cert ],
	},

	# Test generation of a CSR
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'csr' ],
		      [ 'size', 2048 ],
		      [ 'days', 365 ],
		      [ 'cn', $test_domain ],
		      [ 'c', 'US' ],
		      [ 'st', 'California' ],
		      [ 'l', 'Santa Clara' ],
		      [ 'o', 'Virtualmin' ],
		      [ 'ou', 'Testing' ],
		      [ 'email', 'example@'.$test_domain ],
		      [ 'alt', 'test_subdomain' ] ],
	},

	# Testing listing of keys, certs and CSR
	{ 'command' => 'list-certs.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => [ 'BEGIN CERTIFICATE', 'END CERTIFICATE',
		      'BEGIN (RSA )?PRIVATE KEY', 'END (RSA )?PRIVATE KEY',
		      'BEGIN CERTIFICATE REQUEST', 'END CERTIFICATE REQUEST' ],
	},

	# Test re-installation of the cert and key
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'cert', $test_domain_cert ],
		      [ 'key', $test_domain_key ] ],
	},

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Re-create from backup
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Test DNS lookup after the restore
	{ 'command' => 'host -t A '.$test_domain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Test HTTPS get after the restore
	{ 'command' => $wget_command.'https://'.$test_domain,
	  'grep' => 'Test SSL home page',
	},

	# Get a shared IP address
	{ 'command' => 'list-shared-addresses.pl --name-only | tail -1',
	  'save' => 'SHARED_IP',
	},

	# Re-create the main domain with a shared IP
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test SSL domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL home page' ],
		      @create_args, ],
        },

	# Save the new ID used by template-based certificate paths
	{ 'command' => 'list-domains.pl --id-only --domain '.$test_domain,
	  'save' => 'DOMAIN_ID',
	},

	# Re-create the sub-domain with a different owner
	{ 'command' => 'create-domain.pl',
          'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'desc', 'Test SSL subdomain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'break-ssl-cert' ],
		      [ 'content' => 'Test SSL subdomain home page' ],
		      @create_args, ],
	},

	# Check that there is no SSL linkage
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'multiline' ] ],
	  'antigrep' => 'SSL shared with:',
	},

	# Test SSL cert to main domain
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Test SSL cert to subdomain
	{ 'command' => 'openssl s_client -host '.$test_ssl_subdomain.
		       ' -servername '.$test_ssl_subdomain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL subdomain', 'CN=(\\*\\.)?'.$test_ssl_subdomain ],
	},

	# Delete the subdomain and re-create with forced linkage
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ] ],
	},
	{ 'command' => 'create-domain.pl',
          'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'desc', 'Test SSL subdomain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'always-link-ssl-cert' ],
		      [ 'content' => 'Test SSL subdomain home page' ],
		      @create_args, ],
	},

	# Save the re-created server ID before checking its private paths
	{ 'command' => 'list-domains.pl --id-only --domain '.
		       $test_ssl_subdomain,
	  'save' => 'SSL_SUBDOMAIN_ID',
	},

	# Check that there is an SSL linkage now
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => 'SSL shared with: '.$test_domain,
	},

	# Test SSL cert to subdomain with linkage
	{ 'command' => 'openssl s_client -host '.$test_ssl_subdomain.
		       ' -servername '.$test_ssl_subdomain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Break the linkage, which should copy in the cert
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'break-ssl-cert' ] ],
	},

	# Check that there is no longer an SSL linkage
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'multiline' ] ],
	  'antigrep' => 'SSL shared with: '.$test_domain,
	  'grep' => [ 'SSL key file: '.$test_ssl_independent_key,
		      'SSL cert file: '.$test_ssl_independent_cert, ],
	},

	# Test SSL cert to subdomain with copied cert
	{ 'command' => 'openssl s_client -host '.$test_ssl_subdomain.
		       ' -servername '.$test_ssl_subdomain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Move the cert and key files to a custom location
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'ssl-cert', $test_domain_home.'/ssl.cert' ],
		      [ 'ssl-key', $test_domain_home.'/ssl.key' ] ],
	},

	# Make sure it worked
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'SSL cert file: '.$test_domain_home.'/ssl.cert',
		      'SSL key file: '.$test_domain_home.'/ssl.key' ],
	},

	# Also check that HTTPS still works
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# And re-run validation
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ] ],
	},

	# Move back to default paths
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'default-ssl-paths' ] ],
	},

	# Make sure it worked too
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'SSL cert file: '.$test_domain_cert,
		      'SSL key file: '.$test_domain_key ],
	},

	# Check for TLSA records again after all these changes
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'TLSA' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^_443._tcp.www.'.$test_domain,
		      '^_443._tcp.'.$test_domain,
		      $webmin_proto eq 'https' ?
			( '^_'.$webmin_port.'._tcp.'.$test_domain ) : ( ),
		      $usermin_proto eq 'https' ?
			( '^_'.$usermin_port.'._tcp.'.$test_domain ) : ( ),
		    ],
	},

	# Install an EC cert and make sure 3 1 1 TLSA records hash the
	# public key rather than an empty stream
	{ 'command' => 'rm -f /tmp/functional-test-ec.key /tmp/functional-test-ec.cert' },
	{ 'command' => 'openssl ecparam -genkey -name prime256v1 -out /tmp/functional-test-ec.key' },
	{ 'command' => 'openssl req -new -x509 -key /tmp/functional-test-ec.key '.
		       '-out /tmp/functional-test-ec.cert -days 1 '.
		       '-subj "/CN='.$test_domain.'/O=Test SSL domain EC"' },
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'key', '/tmp/functional-test-ec.key' ],
		      [ 'cert', '/tmp/functional-test-ec.cert' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'sync-tlsa' ],
		      [ 'tlsa-pubkey' ] ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'TLSA' ] ],
	  'grep' => [ 'TLSA\\s+3 1 1 [0-9a-f]{32}' ],
	  'antigrep' => [
		'e3b0c44298fc1c149afbf4c8996fb924'
		],
	},
	{ 'command' => 'rm -f /tmp/functional-test-ec.key /tmp/functional-test-ec.cert' },

	# Turn off TLSA
	{ 'command' => 'modify-dns.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ 'disable-tlsa' ] ],
	},

	# Make sure TLSA records are gone
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'TLSA' ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'TLSA' ],
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1 },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$sslserv_tests = [
	# Create a domain with SSL and a private IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test SSL domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ $ssl ], [ 'logrotate' ], [ 'webmin' ],
		      [ 'allocate-ip' ],
		      [ 'content' => 'Test SSL home page' ],
		      @create_args, ],
        },

	# Create an alias with mail and SSL as well
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'alias', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test alias-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Install a dummy CA cert
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'ca', $module_root_directory.'/lets-encrypt-*.pem.txt' ] ],
	},

	# Get the IP address
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'ip-only' ],
		      [ 'domain', $test_domain ] ],
	  'save' => 'PRIVATE_IP',
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'IP address: $PRIVATE_IP ' ],
	  'antigrep' => [ 'IP address: $PRIVATE_IP \\(Shared\\)' ],
	},

	# Check that malformed IP identifiers fail before domain validation.
	{ 'command' => 'generate-acme-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '2600:3c06::2000:f2ff:fea8:03ax' ] ],
	  'grep' => 'IP address 2600:3c06::2000:f2ff:fea8:03ax is not valid',
	  'fail' => 1,
	},

	# Check that IP identifiers cannot be requested with wildcard names.
	{ 'command' => 'generate-acme-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '$PRIVATE_IP' ],
		      [ 'host', '\\*.'.$test_domain ] ],
	  'grep' => 'IP address certificates cannot include wildcard names',
	  'fail' => 1,
	},

	# Force enable private SSL cert for Webmin, Usermin, etc
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},

	# Check that they show up in list-domains
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'SSL cert used by: dovecot \\($PRIVATE_IP\\)',
		      'SSL cert used by: postfix \\($PRIVATE_IP\\)',
		      'SSL cert used by: webmin \\('.$test_domain.'\\)',
		      'SSL cert used by: usermin \\('.$test_domain.'\\)',
		    ],
	},

	# Check that cert is in the Dovecot config for the IP
	{ 'command' => 'cat '.&dovecot::get_config_file().' '.
			      &dovecot::get_add_config_file(),
	  'grep' => [ 'local $PRIVATE_IP', ],
	},

	# Validate that Webmin cert works
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://'.$test_domain.':'.
		       $webmin_port.'/',
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -servername '.$test_domain.
		       ' -port '.$webmin_port.' </dev/null',
	  'grep' => [ 'O\s*=\s*Test SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Validate that Usermin cert works
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -servername '.$test_domain.
		       ' -port '.$usermin_port.' </dev/null',
	  'grep' => [ 'O\s*=\s*Test SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Validate that Dovecot cert works on the private IP.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', '$PRIVATE_IP' ],
		      [ 'ssl' ],
		      [ 'sni', 'mail.'.$test_domain ],
		      [ 'cert-host', 'mail.'.$test_domain ],
		      [ 'cert-org', 'Test SSL domain' ] ],
	},

	# Validate that Postfix cert works
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_domain_user.'@'.$test_domain ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ] ],
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -servername mail.'.$test_domain.
		       ' -port 465 </dev/null',
	  'grep' => [ 'O\s*=\s*Test SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Install a SAN-only cert with an IP identifier. This catches regressions
	# in cert parsing and miniserv IP-key generation without calling ACME.
	{ 'command' => 'rm -f '.$test_ipcert_files },
	{ 'command' => 'openssl genrsa -out '.$test_ipcert_ca_key.' 2048' },
	{ 'command' => 'openssl req -new -x509 -key '.$test_ipcert_ca_key.
		       ' -sha256 -days 30 '.
		       '-subj "/O=Virtualmin/CN=Functional Test CA"'.
		       ' -out '.$test_ipcert_ca_cert },
	{ 'command' => 'openssl genrsa -out '.$test_ipcert_key.' 2048' },
	{ 'command' => 'openssl req -new -key '.$test_ipcert_key.
		       ' -subj / -out '.$test_ipcert_csr },
	{ 'command' => 'printf "[v3]\nsubjectAltName=critical,DNS:'.
		       $test_domain.',DNS:mail.'.$test_domain.
		       ',IP:$PRIVATE_IP\nkeyUsage=critical,digitalSignature,'.
		       'keyEncipherment\nextendedKeyUsage=serverAuth\n" > '.
		       $test_ipcert_ext },
	{ 'command' => 'openssl x509 -req -in '.$test_ipcert_csr.
		       ' -CA '.$test_ipcert_ca_cert.
		       ' -CAkey '.$test_ipcert_ca_key.
		       ' -CAcreateserial -out '.$test_ipcert_cert.
		       ' -days 6 -sha256 -extfile '.$test_ipcert_ext.
		       ' -extensions v3' },
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'key', $test_ipcert_key ],
		      [ 'cert', $test_ipcert_cert ],
		      [ 'ca', $test_ipcert_ca_cert ] ],
	},

	# Check that the SAN-only cert is parsed as a valid CA-signed cert.
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'issuer_cn: Functional Test CA',
		      'issuer_o: Virtualmin',
		      'notafter:',
		      'type: Signed by CA',
		      'alt: '.$test_domain,
		      'alt: mail.'.$test_domain,
		      'alt: $PRIVATE_IP',
		    ],
	  'antigrep' => [ '^cn:' ],
	},

	# Check that Webmin maps the IP identifier to this domain's cert.
	{ 'command' => 'grep "^ipcert_.*$PRIVATE_IP" '.
		       $config_directory.'/miniserv.conf',
	  'grep' => [ 'ssl.cert' ],
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -servername $PRIVATE_IP'.
		       ' -port '.$webmin_port.' </dev/null',
	  'grep' => [ 'Functional Test CA' ],
	  'sleep' => 1,
	},

	# Re-generate the cert with a different org
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'o', 'Test 2 SSL domain' ] ],
	},

	# Validate that new Dovecot cert works on the private IP.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', '$PRIVATE_IP' ],
		      [ 'ssl' ],
		      [ 'sni', 'mail.'.$test_domain ],
		      [ 'cert-host', 'mail.'.$test_domain ],
		      [ 'cert-org', 'Test 2 SSL domain' ] ],
	},

	# Validate that new Postfix cert works
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -servername mail.'.$test_domain.
		       ' -port 465 </dev/null',
	  'grep' => [ 'O\s*=\s*Test 2 SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Re-generate the cert with original org
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'o', 'Test SSL domain' ] ],
	},

	# Turn off private IP for the domain
	{ 'command' => 'modify-domain.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ 'default-ip' ] ],
	},

	# Check that they show up in list-domains, but by domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'SSL cert used by: dovecot \\('.$test_domain.'\\)',
		      'SSL cert used by: webmin \\('.$test_domain.'\\)',
		      'SSL cert used by: usermin \\('.$test_domain.'\\)',
		    ],
	  'antigrep' => [ 'SSL cert used by: postfix' ],
	},

	# Check that cert is in the Dovecot config, but by hostname
	{ 'command' => 'cat '.&dovecot::get_config_file().' '.
			      &dovecot::get_add_config_file(),
	  'grep' => [ 'local_name '.$test_domain,
		      'local_name \\*\\.'.$test_domain,
		      'local_name '.$test_subdomain,
		      'local_name \\*\\.'.$test_subdomain,
		    ],
	},

	# Check that cert is not in the Dovecot config for the IP anymore
	{ 'command' => 'cat '.&dovecot::get_config_file().' '.
			      &dovecot::get_add_config_file(),
	  'antigrep' => [ 'local $PRIVATE_IP', ],
	},

	# Validate that Webmin cert still works with SNI
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://'.$test_domain.':'.
		       $webmin_port.'/',
	},
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port '.$webmin_port.' </dev/null',
	  'grep' => [ 'O\s*=\s*Test SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Validate that Usermin cert still works with SNI
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port '.$usermin_port.' </dev/null',
	  'grep' => [ 'O\s*=\s*Test SSL domain',
		      'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Validate that Dovecot cert still works with SNI on a name
	# covered by the generated wildcard certificate.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ],
		      [ 'sni', 'mail.'.$test_domain ],
		      [ 'cert-host', 'mail.'.$test_domain ],
		      [ 'cert-org', 'Test SSL domain' ] ],
	},

	# Validate that Dovecot cert selection still works with alias SNI.
	# Connect via the known local mail host, as the alias domain name may
	# otherwise resolve outside the test system.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ],
		      [ 'sni', $test_subdomain ],
		      [ 'cert-org', 'Test SSL domain' ] ],
	},

	# Re-check that Postfix still works. The list-domains check above
	# verifies that the per-IP cert mapping was removed; the presented cert
	# here can still match the domain if Postfix uses it as the default.
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_domain_user.'@'.$test_domain ],
		      [ 'server', $test_domain ],
		      [ 'ssl' ] ],
	},
	{ 'command' => 'openssl s_client -host mail.'.$test_domain.
		       ' -servername mail.'.$test_domain.
		       ' -port 465 </dev/null',
	},
	
	# Re-generate the cert with a different org
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'o', 'Test 2 SSL domain' ] ],
	},

	# Validate that new Dovecot cert still works with SNI on a name
	# covered by the generated wildcard certificate.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ],
		      [ 'sni', 'mail.'.$test_domain ],
		      [ 'cert-host', 'mail.'.$test_domain ],
		      [ 'cert-org', 'Test 2 SSL domain' ] ],
	},

	# Re-check that Postfix still accepts SSL connections
	{ 'command' => 'openssl s_client -host mail.'.$test_domain.
		       ' -servername mail.'.$test_domain.
		       ' -port 465 </dev/null',
	},

	# Create a child domain on the shared IP with a different cert
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'desc', 'Test SSL subdomain' ],
		      [ 'pass', 'smeg' ],
		      [ 'parent', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ $ssl ],
		      [ 'parent-ip' ],
		      [ 'break-ssl-cert' ],
		      [ 'content' => 'Test SSL subdomain home page' ],
		      @create_args, ],
	},

	# Give the child its own distinct SSL cert
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_ssl_subdomain ],
		      [ 'self' ],
		      [ 'o', 'Test 3 SSL subdomain' ] ],
	},

	# Install a Dovecot cert for the child domain too
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ],
		      [ 'add-domain' ],
		      [ 'service', 'dovecot' ] ],
	},

	# Validate that child Dovecot SNI prefers the specific host cert on
	# a name covered by the generated wildcard certificate.
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', $test_ssl_subdomain ],
		      [ 'ssl' ],
		      [ 'sni', 'mail.'.$test_ssl_subdomain ],
		      [ 'cert-host', 'mail.'.$test_ssl_subdomain ],
		      [ 'cert-org', 'Test 3 SSL subdomain' ] ],
	},

	# Remove the child domain again before the remaining service-cert tests
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_ssl_subdomain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1,
	},

	# Turn off per-service certs
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},

	# Check that cert is no longer in the Dovecot config
	{ 'command' => 'cat '.&dovecot::get_config_file().' '.
			      &dovecot::get_add_config_file(),
	  'antigrep' => [ 'local_name '.$test_domain,
		          'local_name \\*\\.'.$test_domain,
		          'local_name '.$test_subdomain,
		          'local_name \\*\\.'.$test_subdomain,
		        ],
	},

	# Re-check that per-domain cert is no longer being used
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -port '.$webmin_port.' </dev/null',
	  'antigrep' => [ 'O\s*=\s*Test SSL domain',
			  'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	  'sleep' => 1,
	},
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -port '.$usermin_port.' </dev/null',
	  'antigrep' => [ 'O\s*=\s*Test SSL domain',
			  'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	  'sleep' => 5,
	},
	{ 'command' => 'openssl s_client -host mail.'.$test_domain.
		       ' -port 993 </dev/null',
	  'antigrep' => [ 'O\s*=\s*Test SSL domain',
			  'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},
	{ 'command' => 'openssl s_client -host mail.'.$test_domain.
		       ' -port 465 </dev/null',
	  'antigrep' => [ 'O\s*=\s*Test SSL domain',
			  'CN\s*=\s*(\\*\\.)?'.$test_domain ],
	},

	# Turn per-service certs back on again, so we can test deletion
	{ 'command' => 'modify-domain.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ 'allocate-ip' ] ],
	},
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},
	{ 'command' => 'rm -f '.$test_ipcert_files,
	  'cleanup' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$nossl_tests = [
	# Create a domain without SSL, but with a private IP and a cert
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test SSL domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ], [ 'webmin' ], [ 'mail' ],
		      [ 'allocate-ip' ],
		      [ 'generate-ssl-cert' ],
		      [ 'content' => 'Test SSL home page' ],
		      @create_args, ],
        },

	# Save the ID used by template-based certificate paths
	{ 'command' => 'list-domains.pl --id-only --domain '.$test_domain,
	  'save' => 'DOMAIN_ID',
	},

	# Get the IP address
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'ip-only' ],
		      [ 'domain', $test_domain ] ],
	  'save' => 'PRIVATE_IP',
	},

	# Test SSL cert info
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: \*.'.$test_domain ],
	},
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'SSL cert file:', 'SSL key file:' ],
	},

	# Remove from other services before removing the cert
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},

	# Try removing the cert
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-cert' ] ],
	},

	# Test that it's gone
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'antigrep' => [ 'SSL cert file:', 'SSL key file:' ],
	},

	# Bring it back
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'o' => 'Test SSL domain' ],
		      [ 'self' ] ],
	},

	# Force enable private SSL cert for Webmin, Usermin, etc
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},

	# Validate that Webmin cert works
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://'.$test_domain.':'.
		       $webmin_port.'/',
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -port '.$webmin_port.' </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Validate that Usermin cert works
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -port '.$usermin_port.' </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Validate that Dovecot cert works
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ] ],
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -port 993 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Validate that Postfix cert works
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_domain_user.'@'.$test_domain ],
		      [ 'server', 'mail.'.$test_domain ],
		      [ 'ssl' ] ],
	},
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -port 465 </dev/null',
	  'grep' => [ 'O=Test SSL domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Test generation of a new self-signed cert
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'size', 2048 ],
		      [ 'days', 365 ],
		      [ 'cn', $test_domain ],
		      [ 'c', 'US' ],
		      [ 'st', 'California' ],
		      [ 'l', 'Santa Clara' ],
		      [ 'o', 'Virtualmin' ],
		      [ 'ou', 'Testing' ],
		      [ 'email', 'example@'.$test_domain ],
		      [ 'alt', 'test_subdomain' ] ],
	},

	# Test SSL cert info
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: '.$test_domain, 'o: Virtualmin' ],
	},

	# Test generation of a CSR
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'csr' ],
		      [ 'size', 2048 ],
		      [ 'days', 365 ],
		      [ 'cn', $test_domain ],
		      [ 'c', 'US' ],
		      [ 'st', 'California' ],
		      [ 'l', 'Santa Clara' ],
		      [ 'o', 'Virtualmin' ],
		      [ 'ou', 'Testing' ],
		      [ 'email', 'example@'.$test_domain ],
		      [ 'alt', 'test_subdomain' ] ],
	},

	# Testing listing of keys, certs and CSR
	{ 'command' => 'list-certs.pl',
	  'args' => [ [ 'domain' => $test_domain ] ],
	  'grep' => [ 'BEGIN CERTIFICATE', 'END CERTIFICATE',
		      'BEGIN (RSA )?PRIVATE KEY', 'END (RSA )?PRIVATE KEY',
		      'BEGIN CERTIFICATE REQUEST', 'END CERTIFICATE REQUEST' ],
	},

	# Test re-installation of the cert and key
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'cert', $test_domain_cert ],
		      [ 'key', $test_domain_key ] ],
	},

	# Enable SSL, which should use the generated cert
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ $ssl ] ],
	},

	# Try removing the cert, which will fail
	{ 'command' => 'install-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-cert' ] ],
	  'fail' => 1,
	},

	# Test generated SSL cert
	{ 'command' => 'openssl s_client -host $PRIVATE_IP'.
		       ' -port 443 </dev/null',
	  'grep' => [ 'C=US', 'ST=California', 'L=Santa Clara',
		      'O=Virtualmin', 'OU=Testing', 'CN='.$test_domain ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# Shared IP address tests
$shared_tests = [
	# Allocate a shared IP
	{ 'command' => 'create-shared-address.pl',
	  'args' => [ [ 'allocate-ip' ], [ 'activate' ] ],
	},

	# Get the IP
	{ 'command' => 'list-shared-addresses.pl --name-only | tail -1',
	  'save' => 'SHARED_IP',
	},

	# Allocate a shared IPv6
	{ 'command' => 'create-shared-address.pl',
	  'args' => [ [ 'allocate-ip6' ], [ 'activate' ] ],
	},

	# Get the IPv6
	{ 'command' => 'list-shared-addresses.pl --ipv6 --no-ipv4 --name-only | tail -1',
	  'save' => 'SHARED_IP6',
	},

	# Create a domain on the shared IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test shared domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test shared home page' ],
		      @create_args, ],
        },

	# Test DNS and website
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => '$SHARED_IP',
	},
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test shared home page',
	},
	
	# Change to the default IP
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'shared-ip', &get_default_ip() ] ],
	},

	# Test DNS and website again
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test shared home page',
	},

	# Remove the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Create a domain on the shared IPv6
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test shared domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'shared-ip6', '$SHARED_IP6' ],
		      [ 'content' => 'Test shared home page' ],
		      @create_args, ],
        },

	# Test DNS and website
	{ 'command' => 'host -t AAAA '.$test_domain,
	  'grep' => '$SHARED_IP6',
	},
	{ 'command' => $wget_command.' -6 http://'.$test_domain,
	  'grep' => 'Test shared home page',
	},

	# Remove the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },

	# Remove the shared IP
	{ 'command' => 'delete-shared-address.pl',
	  'args' => [ [ 'ip', '$SHARED_IP' ], [ 'deactivate' ] ],
	  'cleanup' => 1,
	},

	# Remove the shared IPv6
	{ 'command' => 'delete-shared-address.pl',
	  'args' => [ [ 'ip6', '$SHARED_IP6' ], [ 'deactivate' ] ],
	  'cleanup' => 1,
	},
	];

# Tests with SSL on shared IP
$wildcard_tests = [
	# Allocate a shared IP
	{ 'command' => 'create-shared-address.pl',
	  'args' => [ [ 'allocate-ip' ], [ 'activate' ] ],
	},

	# Get the IP
	{ 'command' => 'list-shared-addresses.pl --name-only | tail -1',
	  'save' => 'SHARED_IP',
	},

	# Create a domain with SSL on the shared IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test SSL shared domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL shared home page' ],
		      @create_args, ],
        },

	# Test DNS and website
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => '$SHARED_IP',
	},
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test SSL shared home page',
	},

	# Test SSL cert
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL shared domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Create a sub-domain with SSL on the shared IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', "sslsub.".$test_domain ],
		      [ 'desc', 'Test SSL shared sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ $ssl ],
	 	      [ 'logrotate' ],
		      [ 'parent', $test_domain ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL shared sub-domain home page' ],
		      @create_args, ],
        },

	# Test DNS and website for the sub-domain
	{ 'command' => 'host -t A '.'sslsub.'.$test_domain,
	  'grep' => '$SHARED_IP',
	},
	{ 'command' => $wget_command.'http://sslsub.'.$test_domain,
	  'grep' => 'Test SSL shared sub-domain home page',
	},

	# Test sub-domain SSL cert
	{ 'command' => 'openssl s_client -host '.'sslsub.'.$test_domain.
		       ' -servername sslsub.'.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test SSL shared domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Try to create a domain on the same IP with a conflicting name, which should
	# be allowed by SNI
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'desc', 'Test SSL shared clash' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'parent', $test_domain ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL shared clash' ],
		      [ 'skip-warnings' ],
		      @create_args, ],
        },

	# Test a wget which should return the new site thanks to SNI
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test SSL shared clash',
	},
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test SSL shared home page',
	},

	# Remove the test subdomain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ] ],
	},


	# Create a domain without SSL on the same IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', "sslsub2.".$test_domain ],
		      [ 'desc', 'Test SSL shared clash' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'logrotate' ],
		      [ 'parent', $test_domain ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL shared sub-domain 2' ],
		      @create_args, ],
        },

	# Enable SSL on that domain, which should work
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain', "sslsub2.".$test_domain ],
		      [ $ssl ] ],
	},

	# Try to create a domain on the same IP with a conflicting name,
	# but without SSL yet
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'desc', 'Test SSL shared clash' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'logrotate' ],
		      [ 'parent', $test_domain ],
		      [ 'shared-ip', '$SHARED_IP' ],
		      [ 'content' => 'Test SSL shared clash' ],
		      @create_args, ],
        },

	# Enable SSL on that conflicting domain, which should by allowed by SNI
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'skip-warnings' ],
		      [ $ssl ] ],
	},

	# Test a wget which should return the new site thanks to SNI
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test SSL shared clash',
	},
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test SSL shared home page',
	},

	# Remove the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},

	# Remove the shared IP
	{ 'command' => 'delete-shared-address.pl',
	  'args' => [ [ 'ip', '$SHARED_IP' ], [ 'deactivate' ] ],
	  'cleanup' => 1,
	},
	];
if ($web ne 'web') {
	# Assume only Apache supports
	$wildcard_tests = [
		{ 'command' => 'echo Skipping SSL wildcard tests for non-Apache webserver' },
		];
	}

# Tests for concurrent domain creation
$parallel_tests = [
	# Create a domain not in parallel
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test serial domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'mail' ], [ 'mysql' ], [ 'logrotate' ],
		      [ 'content' => 'Test serial home page' ],
		      @create_args, ],
        },

	# Create two domains in background processes
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ],
		      [ 'desc', 'Test parallel domain 1' ],
		      [ 'parent', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ],
		      [ 'mail' ], [ 'mysql' ], [ 'logrotate' ],
		      [ 'content' => 'Test parallel 1 home page' ],
		      @create_args, ],
	  'background' => 1,
        },
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ],
		      [ 'desc', 'Test parallel domain 2' ],
		      [ 'parent', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ],
		      [ 'mail' ], [ 'mysql' ], [ 'logrotate' ],
		      [ 'content' => 'Test parallel 2 home page' ],
		      @create_args, ],
	  'background' => 2,
        },

	# Wait for background processes to complete
	{ 'wait' => [ 1, 2 ] },

	# Make sure the domains were created
	{ 'command' => 'list-domains.pl',
	  'grep' => [ "^$test_parallel_domain1", "^$test_parallel_domain2" ],
	},

	# Validate all the domains
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain' => $test_parallel_domain1 ],
		      [ 'domain' => $test_parallel_domain2 ],
		      [ 'all-features' ] ],
	},

	# Delete the two domains in background processes
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ] ],
	  'background' => 3,
	},
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ] ],
	  'background' => 4,
	},

	# Wait for background processes to complete
	{ 'wait' => [ 3, 4 ] },

	# Make sure the domains were deleted
	{ 'command' => 'list-domains.pl',
	  'antigrep' => [ "^$test_parallel_domain1",
			  "^$test_parallel_domain2" ],
	},

	# Validate the parent domain
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Remove the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$plans_tests = [
	# Create a test plan
	{ 'command' => 'create-plan.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'quota', 7777 ],
		      [ 'admin-quota', 8888 ],
		      [ 'max-doms', 7 ],
		      [ 'max-bw', 77777777 ],
		      [ 'features', 'dns mail web' ],
		      [ 'capabilities', 'users aliases scripts' ],
		      [ 'nodbname' ] ],
	},

	# Make sure it worked
	{ 'command' => 'list-plans.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Server block quota: 7777',
		      'Administrator block quota: 8888',
		      'Maximum doms: 7',
		      'Maximum bw: 77777777',
		      'Allowed features: dns mail web',
		      'Edit capabilities: users aliases scripts',
		      'Can choose database names: No' ],
	},

	# Modify the plan
	{ 'command' => 'modify-plan.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'quota', 8888 ],
		      [ 'no-admin-quota' ],
		      [ 'max-doms', 8 ],
		      [ 'auto-features' ],
		      [ 'auto-capabilities' ],
		      [ 'no-nodbname' ] ],
	},

	# Make sure the modification worked
	{ 'command' => 'list-plans.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Server block quota: 8888',
		      'Administrator block quota: Unlimited',
		      'Maximum doms: 8',
		      'Maximum bw: 77777777',
		      'Allowed features: Automatic',
		      'Edit capabilities: Automatic',
		      'Can choose database names: Yes' ],
	},

	# Delete the plan
	{ 'command' => 'delete-plan.pl',
	  'args' => [ [ 'name', $test_plan ] ],
	},

	# Make sure it is gone
	{ 'command' => 'list-plans.pl',
	  'antigrep' => $plan_name,
	},

	# Re-create it
	{ 'command' => 'create-plan.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'quota', 7777 ],
		      [ 'admin-quota', 8888 ],
		      [ 'max-doms', 7 ],
		      [ 'max-bw', 77777777 ],
		      [ 'features', 'dns mail web' ],
		      [ 'capabilities', 'users aliases scripts' ],
		      [ 'nodbname' ] ],
	},
	
	# Create a domain on the plan
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      [ 'plan', $test_plan ],
		      @create_args, ],
        },

	# Make sure the plan limits were applied
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Plan: '.$test_plan,
		      'Server block quota: 7777',
		      'User block quota: 8888',
		      'Maximum sub-servers: 7',
		      'Bandwidth limit: 74.17',
		      'Allowed features: dns mail web',
		      'Edit capabilities: users aliases scripts',
		      'Can choose database names: No' ],
	},

	# Modify the plan and apply
	{ 'command' => 'modify-plan.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'quota', 8888 ],
		      [ 'no-admin-quota' ],
		      [ 'max-doms', 8 ],
		      [ 'max-bw', 88888888 ],
		      [ 'features', 'dns mail web webalizer' ],
		      [ 'no-nodbname' ],
		      [ 'apply' ] ],
	},

	# Verify the new limits on the domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Server block quota: 8888',
		      'User block quota: Unlimited',
		      'Maximum sub-servers: 8',
		      'Bandwidth limit: 84.77',
		      'Allowed features: dns mail web webalizer',
		      'Can choose database names: Yes' ],
	},

	# Remove the domain and plan
	{ 'command' => 'delete-plan.pl',
	  'args' => [ [ 'name', $test_plan ] ],
	  'cleanup' => 1 },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$plugin_tests = [
	# Create a domain on the plan
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Test Mailman plugin enable
	&indexof('virtualmin-mailman', @plugins) >= 0 ? (
		# Turn on mailman feature
		{ 'command' => 'enable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-mailman' ] ]
		},

		# Test mailman URL
		{ 'command' => $wget_command.'http://'.$test_domain.'/mailman/listinfo',
		  'grep' => 'Mailing Lists',
		},

		# Turn off mailman feature
		{ 'command' => 'disable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-mailman' ] ]
		},
		) :
		( { 'command' => 'echo Mailman plugin not enabled' }
		),

	# Test AWstats plugin
	&indexof('virtualmin-awstats', @plugins) >= 0 ? (
		# Turn on awstats feature
		{ 'command' => 'enable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-awstats' ] ]
		},

		# Test AWstats web UI
		{ 'command' => $wget_command.'http://'.$test_domain_user.':smeg@'.$test_domain.'/cgi-bin/awstats.pl',
		  'grep' => 'AWStats',
		},

		# Check for Cron job
		{ 'command' => 'crontab -l',
		  'grep' => 'awstats.pl '.$test_domain
		},

		# Turn off AWstats feature
		{ 'command' => 'disable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-awstats' ] ]
		},
		) :
		( { 'command' => 'echo AWstats plugin not enabled' }
		),

	# Test SVN plugin
	&indexof('virtualmin-svn', @plugins) >= 0 ? (
		# Turn on SVN feature
		{ 'command' => 'enable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-svn' ] ]
		},

		# Test SVN URL
		{ 'command' => $wget_command.'-S http://'.$test_domain.'/svn',
		  'ignorefail' => 1,
		  'grep' => 'Authorization Required|Forbidden',
		},

		# Check for SVN config files
		{ 'command' => 'cat ~'.$test_domain_user.'/etc/svn-access.conf',
		},
		{ 'command' => 'cat ~'.$test_domain_user.'/etc/svn.*.passwd',
		},

		# Turn off SVN feature
		{ 'command' => 'disable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-svn' ] ]
		},
		) :
		( { 'command' => 'echo SVN plugin not enabled' }
		),

	# Test DAV plugin
	&indexof('virtualmin-dav', @plugins) >= 0 ? (
		# Turn on SVN feature
		{ 'command' => 'enable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-dav' ] ]
		},

		# Test DAV URL
		{ 'command' => $wget_command.'-S http://'.$test_domain_user.':smeg@'.$test_domain.'/dav/',
		},

		# Turn off SVN feature
		{ 'command' => 'disable-feature.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'virtualmin-dav' ] ]
		},
		) :
		( { 'command' => 'echo DAV plugin not enabled' }
		),

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

# Website API tests
$web_tests = [
	# Create a domain on the shared IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test shared domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test web page' ],
		      @create_args, ],
	},

	# Enable matchall
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'matchall' ] ],
	},

	# Test foo.domain wget
	{ 'command' => $wget_command.'http://foo.'.$test_domain,
	  'grep' => 'Test web page',
	  'sleep' => 5,		# Wait for BIND update
	},

	# Disable matchall
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'no-matchall' ] ],
	},

	# Test foo.domain wget, which should fail now
	{ 'command' => $wget_command.'http://foo.'.$test_domain,
	  'fail' => 1,
	  'sleep' => 5,		# Wait for BIND update
	},

	# Disable web feature
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ $web ],
		      [ 'logrotate' ] ],
	},

	# Test wget, which should fail
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'antigrep' => 'Test web page',
	  'ignorefail' => 1,
	},

	# Re-enable web feature
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ $web ],
		      [ 'logrotate' ] ],
	},

	# Test wget, which should work again
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	&supports_ssi() ? (
		# Enable use of server-side includes
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'includes', '.shtml' ] ],
		},

		# Create a test file and get it
		{ 'command' => 'echo "<!--#echo var="REQUEST_METHOD" -->" >~'.$test_domain_user.'/public_html/test.shtml',
		},
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.shtml',
		  'grep' => 'GET',
		},

		# Disable use of server-side includes
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'no-includes' ] ],
		},

		# Get the file again, and make sure includes are disabled
		{ 'command' => $wget_command.'http://'.$test_domain.'/test.shtml',
		  'antigrep' => 'GET',
		},
	) : ( ),

	# Make this the default website
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'default-website' ] ],
	},

	# Test request to IP
	{ 'command' => $wget_command.'http://'.$test_ip_address,
	  'grep' => 'Test web page',
	},

	# Create sub-directory
	{ 'command' => 'mkdir /home/'.$test_domain_user.'/public_html/subby' },
	{ 'command' => 'echo foo >>/home/'.$test_domain_user.'/public_html/subby/index.html' },
	{ 'command' => 'chown -R '.$test_domain_user.' /home/'.$test_domain_user.'/public_html/subby' },

	# Change HTML directory to sub-directory
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'document-dir', 'public_html/subby' ] ],
	},

	# Test wget for sub-directory
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'foo',
	},

	# Change HTML directory back
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'document-dir', 'public_html' ] ],
	},

	# Test wget to make sure sub-directory is gone
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Change listen port to 8888
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'port', 8888 ] ],
	},

	# Test wget on new port
	{ 'command' => $wget_command.'http://'.$test_domain.':8888',
	  'grep' => 'Test web page',
	},

	# Test wget to make sure port 80 now fails
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'ignorefail' => 1,
	  'antigrep' => 'Test web page',
	},

	# Change listen port back to 80
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'port', 80 ] ],
	},

	# Test wget to make sure port 80 works
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Change access and error logs to a new location
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'access-log' => '/var/log/'.$test_domain.'_access_log' ],
		      [ 'error-log' => '/var/log/'.$test_domain.'_error_log' ] ],
	},

	# Verify the move
	{ 'command' => 'ls -l /var/log/'.$test_domain.'_access_log' },
	{ 'command' => 'ls -l /var/log/'.$test_domain.'_error_log' },

	# Make another request
	{ 'command' => $wget_command.'http://'.$test_domain.'/smeg',
	  'ignorefail' => 1,
	},

	# Verify that it was logged
	{ 'command' => 'grep smeg /var/log/'.$test_domain.'_access_log' },

	# Create a test CGI script
	{ 'command' => '(echo "#!/bin/sh" ; echo "echo Content-type: text/plain" ; echo echo ; echo uptime ; echo env) >~'.$test_domain_user.'/cgi-bin/test.cgi',
	},
	{ 'command' => 'chown '.$test_domain_user.': ~'.$test_domain_user.'/cgi-bin/test.cgi',
	},
	{ 'command' => 'chmod 755 ~'.$test_domain_user.'/cgi-bin/test.cgi',
	},

	# Run the test CGI script
	{ 'command' => $wget_command.'http://'.$test_domain.'/cgi-bin/test.cgi',
	  'grep' => 'load average',
	},

	# Test with CGI scripts off
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'disable-cgi' ] ],
	},

	{ 'command' => $wget_command.
		       'http://'.$test_domain.'/cgi-bin/test.cgi',
	  'fail' => 1,
	},

	# Test in fcgiwrap mode
	&supports_fcgiwrap() ? (
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'enable-fcgiwrap' ] ],
		},

		{ 'command' => $wget_command.
			       'http://'.$test_domain.'/cgi-bin/test.cgi',
		  'grep' => 'load average',
		},
	) : ( ),

	# Test in suexec mode
	&supports_suexec() ? (
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'enable-suexec' ] ],
		},

		{ 'command' => $wget_command.
			       'http://'.$test_domain.'/cgi-bin/test.cgi',
		  'grep' => 'load average',
		},
	) : ( ),

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

$ip6_tests = [
	# Create a domain with an IPv6 address
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test IPv6 domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'allocate-ip6' ],
		      [ 'content' => 'Test IPv6 home page' ],
		      @create_args, ],
	},

	# Create an alias for it
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test alias domain' ],
		      [ 'alias', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Delay needed for v6 address to become routable
	{ 'command' => 'sleep 10' },

	# Test DNS lookup for v6 entry
	{ 'command' => 'host -t AAAA '.$test_domain,
	  'grep' => 'IPv6 address',
	},
	{ 'command' => 'host -t AAAA '.$test_target_domain,
	  'grep' => 'IPv6 address',
	},

	# Test HTTP get to v6 address
	{ 'command' => $wget_command.' --inet6 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},
	{ 'command' => $wget_command.' --inet6 http://'.$test_target_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# Test removal of v6 address
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-ip6' ] ],
	},

	# Make sure DNS entries are gone
	{ 'command' => 'host -t AAAA '.$test_domain,
	  'antigrep' => 'IPv6 address',
	},

	# Make sure HTTP get to v6 address no longer works
	{ 'command' => $wget_command.' --inet6 http://'.$test_domain,
	  'fail' => 1,
	},
	{ 'command' => $wget_command.' --inet6 http://'.$test_target_domain,
	  'fail' => 1,
	},

	# But v4 address should still work
	{ 'command' => $wget_command.' --inet4 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# Re-allocate an address
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'allocate-ip6' ] ],
	},

	# Delay needed for v6 address to become routable
	{ 'command' => 'sleep 10' },

	# Re-check HTTP get
	{ 'command' => $wget_command.' --inet6 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# Create a sub-domain on the shared IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'desc', 'Test IPv6 sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'logrotate' ],
		      [ 'default-ip6' ],
		      [ 'content' => 'Test IPv6 sub-domain home page' ],
		      @create_args, ],
	},

	# Test DNS lookup for v6 entry
	{ 'command' => 'host -t AAAA '.$test_subdomain,
	  'grep' => [ 'IPv6 address', &get_default_ip6() ],
	},

	# Test HTTP get to v6 address
	{ 'command' => $wget_command.' --inet6 http://'.$test_subdomain,
	  'grep' => 'Test IPv6 sub-domain home page',
	},

	# Validate the domain
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_subdomain ],
		      [ 'all-features' ] ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];
if (!&supports_ip6()) {
	$ip6_tests = [ { 'command' => 'echo IPv6 is not supported ; false' } ];
	}

# Test for domain with IPv6 but not IPv4
$noip4_tests = [
	# Create a domain with an IPv6 address only
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test IPv6 domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ $ssl ], [ 'logrotate' ],
		      [ 'allocate-ip6' ],
		      [ 'no-ip' ],
		      [ 'content' => 'Test IPv6 home page' ],
		      @create_args, ],
	},

	# Create an alias for it
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test alias domain' ],
		      [ 'alias', $test_domain ],
		      [ 'dir' ], [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Check that there is an IPv6 address but not v4
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Also check IPs on the alias domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_target_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Validate all features in v6-only mode
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Delay needed for v6 address to become routable
	{ 'command' => 'sleep 10' },

	# Test DNS lookup for v6 entry
	{ 'command' => 'host -t AAAA '.$test_domain,
	  'grep' => 'IPv6 address',
	},
	{ 'command' => 'host -t AAAA '.$test_target_domain,
	  'grep' => 'IPv6 address',
	},

	# Test DNS lookup for v4 entry, which should fail
	{ 'command' => 'host -t A '.$test_domain,
	  'antigrep' => 'IP address',
	},
	{ 'command' => 'host -t A '.$test_target_domain,
	  'antigrep' => 'IP address',
	},

	# Test HTTP get to v6 address
	{ 'command' => $wget_command.' --inet6 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},
	{ 'command' => $wget_command.' --inet6 http://'.$test_target_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# Make sure there are no v4 DNS addresses
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ], 
		      [ 'skip-name', 'localhost' ],
		      [ 'type', 'A' ] ],
	  'antigrep' => 'Type: A',
	},

	# Also check the alias domain
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_target_domain ], 
		      [ 'skip-name', 'localhost' ],
		      [ 'type', 'A' ] ],
	  'antigrep' => 'Type: A',
	},

	# Test adding an IPv4 address
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'default-ip' ] ],
	},

	# Validate all features with the v4 address back
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Check that there is now an IPv4 and IPv6 address
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ '^\s+IP address:',
		      '^\s+IPv6 address:' ],
	},

	# Also check the alias domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_target_domain ] ],
	  'grep' => [ '^\s+IP address:',
		      '^\s+IPv6 address:' ],
	},

	# Test DNS lookup to the new IPv4 address
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# V4 address should work now
	{ 'command' => $wget_command.' --inet4 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# V6 address should still work
	{ 'command' => $wget_command.' --inet6 http://'.$test_domain,
	  'grep' => 'Test IPv6 home page',
	},

	# Validate all features in v6-only mode again
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Make sure there are v4 DNS addresses now
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ], 
		      [ 'skip-name', 'localhost' ],
		      [ 'type', 'A' ] ],
	  'grep' => 'Type: A',
	},

	# Also check the alias domain
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_target_domain ], 
		      [ 'skip-name', 'localhost' ],
		      [ 'type', 'A' ] ],
	  'grep' => 'Type: A',
	},

	# Turn off the IPv4 address again
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'no-ip' ] ],
	},

	# Check again that there is an IPv6 address but not v4
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Also check IPs on the alias domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_target_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Clone the domain, which should also not get an IPv4 address
	{ 'command' => 'clone-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'newdomain', $test_clone_domain ],
		      [ 'newuser', $test_clone_domain_user ],
		      [ 'newpass', 'foo' ] ],
	},

	# Check that the clone has an IPv6 address but not v4
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_clone_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Test DNS lookup for v6 entry of the clone
	{ 'command' => 'host -t AAAA '.$test_clone_domain,
	  'grep' => 'IPv6 address',
	},

	# Test DNS lookup for v4 entry of the clone, which should fail
	{ 'command' => 'host -t A '.$test_clone_domain,
	  'antigrep' => 'IP address',
	},

	# Backup the domain with no IPv4 address
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the domain in preparation for restore
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
        },

	# Restore the domain, which should come back with no IPv4 address
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Check that the restored domain has no IPv4
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => '^\s+IPv6 address:',
	  'antigrep' => '^\s+IP address:',
	},

	# Delete the domain in preparation for restore again
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
        },

	# Restore the domain, which should come back with an IPv4 but not v6
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_file ],
		      [ 'default-ip' ],
		      [ 'no-ip6' ] ],
	},

	# Check that the restored domain has no IPv6
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => '^\s+IP address:',
	  'antigrep' => '^\s+IPv6 address:',
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_clone_domain ] ],
	  'cleanup' => 1
        },
	];
if (!&supports_ip6()) {
	$noip4_tests = [ { 'command' => 'echo IPv6 is not supported ; false' } ];
	}

# Tests for Nginx wildcard listen directives
if ($web eq 'virtualmin-nginx' &&
    $ssl eq 'virtualmin-nginx-ssl' &&
    &supports_ip6()) {
	my $nginx_config =
		($ENV{'WEBMIN_CONFIG'} || "/etc/webmin").
		"/virtualmin-nginx/config";
	my $nginx_config_backup =
		&transname("functional-test-virtualmin-nginx-config");
	my $q_nginx_config = &quote_path($nginx_config);
	my $q_nginx_config_backup = &quote_path($nginx_config_backup);
	$nginxlisten_tests = [
		# Use wildcard listeners for this test
		{ 'command' => 'cp -p '.$q_nginx_config.' '.
			       $q_nginx_config_backup,
		},
		{ 'command' => "perl -pi -e ".
			       "'s/^listen_mode=.*/listen_mode=0/' ".
			       $q_nginx_config,
		},
		{ 'command' => 'grep "^listen_mode=0$" '.$q_nginx_config,
		},

		# Create an IPv6-only domain with HTTP and HTTPS listeners
		{ 'command' => 'create-domain.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'desc', 'Test Nginx wildcard listeners' ],
			      [ 'pass', 'smeg' ],
			      [ 'dir' ], [ 'unix' ], [ $web ], [ $ssl ],
			      [ 'default-ip6' ], [ 'no-ip' ],
			      [ 'content' => 'Test Nginx wildcard page' ],
			      @create_args, ],
		},

		# A port-only listener must remain a valid port-only listener
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'port', 8888 ] ],
		},

		# Adding IPv4 in wildcard mode must not add an IP-specific listener
		{ 'command' => 'modify-domain.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'default-ip' ] ],
		},

		# Validate the domain after changing its listeners
		{ 'command' => 'validate-domains.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'all-features' ] ],
		},

		# Check that the website is actually reachable
		{ 'command' => $wget_command.
			       '--header="Host: '.$test_domain.'" '.
			       'http://127.0.0.1:8888',
		  'grep' => 'Test Nginx wildcard page',
		},
		{ 'command' => $wget_command.
			       '--inet6 --header="Host: '.$test_domain.'" '.
			       '"http://[::1]:8888"',
		  'grep' => 'Test Nginx wildcard page',
		},

		# Cleanup the domain and restore the original module config
		{ 'command' => 'delete-domain.pl',
		  'args' => [ [ 'domain', $test_domain ] ],
		  'cleanup' => 1,
		  'ignorefail' => 1,
		},
		{ 'command' => 'cp -p '.$q_nginx_config_backup.' '.
			       $q_nginx_config.' && rm -f '.
			       $q_nginx_config_backup,
		  'cleanup' => 1,
		},
		];
	}
else {
	$nginxlisten_tests = [
		{ 'command' => 'echo Nginx wildcard listener tests skipped' },
		];
	}

# Tests for replacing unsupported CGI modes in standard templates
my @template_cgimodes = &has_cgi_support();
if (@template_cgimodes) {
	my ($unsupported_cgimode) =
		grep { &indexof($_, @template_cgimodes) < 0 }
			('suexec', 'fcgiwrap');
	$unsupported_cgimode ||= 'unsupported-functional-test-mode';
	my $template_cgimode = $template_cgimodes[0];
	my $config_backup = &transname("functional-test-virtualmin-config");
	my $q_config = &quote_path($module_config_file);
	my $q_config_backup = &quote_path($config_backup);
	$cgitemplate_tests = [
		# Preserve the module configuration before changing the default
		{ 'command' => 'cp -p '.$q_config.' '.$q_config_backup,
		},

		# Store a CGI mode that the active web stack cannot use
		{ 'command' => 'modify-template.pl',
		  'args' => [ [ 'id', 0 ],
			      [ 'setting', 'web_cgimode' ],
			      [ 'value', $unsupported_cgimode ] ],
		},
		{ 'command' => 'grep "^cgimode='.
			       $unsupported_cgimode.'$" '.$q_config,
		},

		# Reading the standard template must return the supported fallback
		{ 'command' => 'get-template.pl',
		  'args' => [ [ 'id', 0 ],
			      [ 'setting', 'web_cgimode' ] ],
		  'grep' => '^'.$template_cgimode.'$',
		},

		# Restore the original module configuration
		{ 'command' => 'cp -p '.$q_config_backup.' '.$q_config.' && '.
			       'rm -f '.$q_config_backup,
		  'cleanup' => 1,
		},
		];
	}
else {
	$cgitemplate_tests = [
		{ 'command' => 'echo Standard template CGI test skipped' },
		];
	}

# Tests for renaming a virtual server via the web UI
$webrename_tests = [
	# Create a domain that will get renamed
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test rename domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      [ 'logrotate' ],
		      $virtualmin_pro ? ( [ 'status' ] ) : ( ),
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( [ 'virtualmin-awstats' ] ) : ( ),
		      [ 'content' => 'Test rename page' ],
		      @create_args, ],
	},

	# Create a mailbox
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create an alias
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Get the domain ID
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'id-only' ] ],
	  'save' => 'DOMID',
	},

	# Validate the domain before
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Call the rename CGI
	{ 'command' => $webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}/virtual-server/rename.cgi\\?dom=\$DOMID\\&new=$test_rename_domain\\&user_mode=1\\&home_mode=1\\&prefix_mode=1",
	   'grep' => 'Saving server details',
	},

	# Validate the domain
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_rename_domain ],
		      [ 'all-features' ] ],
	},

	# Make sure DNS works
	{ 'command' => 'host -t A '.$test_rename_domain,
	  'grep' => &get_default_ip(),
	},

	# Make sure website works
	{ 'command' => $wget_command.'http://'.$test_rename_domain,
	  'grep' => 'Test rename page',
	},

	# Make sure MySQL login works
	{ 'command' => 'mysql -u '.$test_rename_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Validate renamed mailbox
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_rename_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Unix username: '.$test_rename_full_user ],
	},
	
	# Validate renamed alias
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_rename_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_alias.'@'.$test_rename_domain ],
	},

	# Check that log file was renamed
	-d "/var/log/virtualmin" ? (
	{ 'command' => 'ls /var/log/virtualmin/'.$test_rename_domain.'_access_log' },
	{ 'command' => 'ls /var/log/virtualmin/'.$test_rename_domain.'_error_log' },
	{ 'command' => 'ls /var/log/virtualmin/'.$test_domain.'_access_log',
	  'fail' => 1 },
	{ 'command' => 'ls /var/log/virtualmin/'.$test_domain.'_error_log',
	  'fail' => 1 },
	) : ( ),

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_rename_domain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1
        },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1
        },
	];
if (!$webmin_user || !$webmin_pass) {
	$webrename_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}

# Tests for renaming a virtual server via the API
$rename_log_dir = $web eq 'web' ? '/var/log' : '/var/log/virtualmin';
$rename_tests = [
	# Create a domain that will get renamed
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test rename domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ $ssl ], [ 'dns' ],
		      [ 'mail' ], [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      [ 'logrotate' ], [ 'allocate-ip' ],
		      $virtualmin_pro ? ( [ 'status' ] ) : ( ),
		      &indexof('virtualmin-awstats', @plugins) >= 0 ?
			( [ 'virtualmin-awstats' ] ) : ( ),
		      [ 'content' => 'Test rename page' ],
		      @create_args, ],
	},

	# Get the IP address
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'ip-only' ],
		      [ 'domain', $test_domain ] ],
	  'save' => 'PRIVATE_IP',
	},

	# Check that the SSL cert is for the test hostname
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: \\*.'.$test_domain ],
	},

	# Force enable private SSL cert for Webmin, Usermin, etc
	{ 'command' => 'install-service-cert.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-domain' ],
		      [ 'service', 'webmin' ],
		      [ 'service', 'usermin' ],
		      [ 'service', 'dovecot' ],
		      [ 'service', 'postfix' ] ],
	},

	# Create a mailbox
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create an alias
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ $ssl ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ],
		      [ 'spam' ], [ 'virus' ],
		      @create_args, ],
	},

	# Validate the domains before
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain' => $test_subdomain ],
		      [ 'all-features' ] ],
	},

	# Give Apache logs predictable paths regardless of the server template
	$web eq 'web' ? (
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'access-log' => $rename_log_dir.'/'.$test_domain.'_access_log' ],
		      [ 'error-log' => $rename_log_dir.'/'.$test_domain.'_error_log' ] ],
	},
	) : ( ),

	# Seed numbered and dated archives for the Apache log rename
	$web eq 'web' ? (
	{ 'command' => 'echo rotated-log-test > '.
			&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.1').
		      ' && gzip -c '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.1').
		      ' > '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.2.gz').
		      ' && gzip -c '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.1').
		      ' > '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log-20260101.gz'),
	},
	{ 'command' => 'echo rotated-log-test > '.
			&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.1').
		      ' && gzip -c '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.1').
		      ' > '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.2.gz').
		      ' && gzip -c '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.1').
		      ' > '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log-20260101.gz'),
	},
	) : ( ),

	# Rename the domain
	{ 'command' => 'rename-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'new-domain' => $test_rename_domain ],
		      [ 'auto-user' ],
		      [ 'auto-home' ],
		      [ 'auto-prefix' ] ],
	},

	# Validate the domains after
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_rename_domain ],
		      [ 'domain' => $test_subdomain ],
		      [ 'all-features' ] ],
	},

	# Make sure DNS works
	{ 'command' => 'host -t A '.$test_rename_domain,
	  'grep' => '$PRIVATE_IP',
	},
	{ 'command' => 'host -t A www.'.$test_rename_domain,
	  'grep' => '$PRIVATE_IP',
	},

	# Make sure website works
	{ 'command' => $wget_command.'http://'.$test_rename_domain,
	  'grep' => 'Test rename page',
	},

	# Make sure MySQL login works
	{ 'command' => 'mysql -u '.$test_rename_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Validate renamed mailbox
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_rename_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Unix username: '.$test_rename_full_user ],
	},
	
	# Validate renamed alias
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_rename_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_alias.'@'.$test_rename_domain ],
	},

	# Check that log files were renamed
	$web eq 'web' || -d $rename_log_dir ? (
	{ 'command' => 'ls '.$rename_log_dir.'/'.$test_rename_domain.'_access_log' },
	{ 'command' => 'ls '.$rename_log_dir.'/'.$test_rename_domain.'_error_log' },
	{ 'command' => 'ls '.$rename_log_dir.'/'.$test_domain.'_access_log',
	  'fail' => 1 },
	{ 'command' => 'ls '.$rename_log_dir.'/'.$test_domain.'_error_log',
	  'fail' => 1 },
	) : ( ),

	# Check archive contents and ensure the old names are gone
	$web eq 'web' ? (
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.1').
		      ' && cat '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_access_log.1'),
	  'grep' => '^rotated-log-test$',
	},
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log.2.gz').
		      ' && gzip -cd '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_access_log.2.gz'),
	  'grep' => '^rotated-log-test$',
	},
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_access_log-20260101.gz').
		      ' && gzip -cd '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_access_log-20260101.gz'),
	  'grep' => '^rotated-log-test$',
	},
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.1').
		      ' && cat '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_error_log.1'),
	  'grep' => '^rotated-log-test$',
	},
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log.2.gz').
		      ' && gzip -cd '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_error_log.2.gz'),
	  'grep' => '^rotated-log-test$',
	},
	{ 'command' => 'test ! -e '.&quote_path($rename_log_dir.'/'.$test_domain.'_error_log-20260101.gz').
		      ' && gzip -cd '.&quote_path($rename_log_dir.'/'.$test_rename_domain.'_error_log-20260101.gz'),
	  'grep' => '^rotated-log-test$',
	},
	) : ( ),

	# Check that the SSL cert is for the new hostname
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_rename_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: \\*.'.$test_rename_domain ],
	},

	# Check that service certs still show up
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_rename_domain ] ],
	  'grep' => [ 'SSL cert used by: dovecot \\($PRIVATE_IP\\)',
		      'SSL cert used by: postfix \\($PRIVATE_IP\\)',
		      'SSL cert used by: webmin \\('.$test_rename_domain.'\\)',
		      'SSL cert used by: usermin \\('.$test_rename_domain.'\\)',
		    ],
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_rename_domain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1
        },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'ignorefail' => 1,
	  'cleanup' => 1
        },
	];
if (!$webmin_user || !$webmin_pass) {
	$webrename_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}



# Tests for web, mail and FTP bandwidth accounting.
# Uses a different domain to prevent re-reading of old mail logs.
$test_bw_domain = 'bw'.time().$test_domain;
$test_bw_domain_user = 'bw'.time().$test_domain_user;
$bw_tests = [
	# Create a domain for bandwidth logging
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'user', $test_bw_domain_user ],
		      [ 'prefix', $prefix ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test bandwidth page' ],
		      @create_args, ],
	},

	# Run bw.pl once to skip to the end of logs
	{ 'command' => $module_config_directory.'/bw.pl '.$test_bw_domain,
	},

	# Create a 1M file in the domain's directory
	{ 'command' => 'dd if=/dev/zero of=/home/'.$test_bw_domain_user.'/public_html/huge bs=1024 count=1024 && chown '.$test_bw_domain_user.': /home/'.$test_bw_domain_user.'/public_html/huge',
	},

	# Fetch the file 5 times with wget
	{ 'command' => join(" ; ", map { $wget_command.'http://'.$test_bw_domain.'/huge >/dev/null' } (0..4)),
	},

	# Fetch 1 time with FTP
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_bw_domain_user.':smeg@localhost/public_html/huge >/dev/null',
	},

	# Create a 1M test file
	{ 'command' => '(cat '.$ok_email_file.' ; head -c250000 /dev/zero | od -c -v) >/tmp/random.txt',
	},

	# Send email to the domain's user
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_bw_domain_user.'@'.$test_bw_domain ],
		      [ 'data', '/tmp/random.txt' ] ],
	},

	# Check IMAP for admin mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_bw_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check POP3 for admin mailbox
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_bw_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Run bw.pl on this domain
	{ 'command' => $module_config_directory.'/bw.pl '.$test_bw_domain,
	},

	# Check separate web, FTP and mail usage
	{ 'command' => 'list-bandwidth.pl',
	  'args' => [ [ 'domain', $test_bw_domain ] ],
	  'grep' => [ 'web:5[0-9]{6}',
		      'ftp:1[0-9]{6}',
		      'mail:1[0-9]{6}', ],
	},

	# Get usage from list-domains
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Bandwidth usage: 7(\\.[0-9]+)?\s+Mi?B',
	},

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_bw_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'logrotate' ],
		      @create_args, ],
	},

	# Create a 1M file in the sub-domain's directory
	{ 'command' => 'dd if=/dev/zero of=/home/'.$test_bw_domain_user.'/domains/'.$test_subdomain.'/public_html/huge bs=1024 count=1024 && chown '.$test_bw_domain_user.': /home/'.$test_bw_domain_user.'/domains/'.$test_subdomain.'/public_html/huge',
	},

	# Fetch the file 5 times with wget
	{ 'command' => join(" ; ", map { $wget_command.'http://'.$test_subdomain.'/huge >/dev/null' } (0..4)),
	},

	# Run bw.pl on the parent domain
	{ 'command' => $module_config_directory.'/bw.pl '.$test_bw_domain,
	  'sleep' => 5,
	},

	# Check web usage in sub-domain
	{ 'command' => 'list-bandwidth.pl',
	  'args' => [ [ 'domain', $test_subdomain ] ],
	  'grep' => [ 'web:5[0-9]{6}' ],
	},

	# Get usage from list-domains again
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Bandwidth usage: 12(\\.[0-9]+)?\s+Mi?B',
	},

	# Check separate usage in parent domain
	{ 'command' => 'list-bandwidth.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'include-subservers' ] ],
	  'grep' => [ 'web:10[0-9]{6}',
		      'ftp:1[0-9]{6}',
		      'mail:1[0-9]{6}', ],
	},

	# Create a mailbox with FTP access
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Send a 1M email to it
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_bw_domain ],
		      [ 'data', '/tmp/random.txt' ] ],
	},

	# Check IMAP for mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check POP3 for mailbox
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Create a 1M file in the user's directory
	{ 'command' => 'dd if=/dev/zero of=/home/'.$test_bw_domain_user.'/homes/'.$test_user.'/huge bs=1024 count=1024 && chown '.$test_full_user.': /home/'.$test_bw_domain_user.'/homes/'.$test_user.'/huge',
	},

	# Fetch 1 time with FTP
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_full_user.':smeg@localhost/huge >/dev/null',
	},

	# Re-run bw.pl to pick up that email
	{ 'command' => $module_config_directory.'/bw.pl '.$test_bw_domain,
	  'sleep' => 5,
	},

	# Check that the email was counted
	{ 'command' => 'list-bandwidth.pl',
	  'args' => [ [ 'domain', $test_bw_domain ] ],
	  'grep' => [ 'mail:2[0-9]{6}',
		      'ftp:2[0-9]{6}' ],
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_bw_domain ] ],
	  'cleanup' => 1
        },
	];

$datestr = &make_date(time(), 1);
$lastlogin_tests = [
	# Create domain for logins
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_bw_domain ],
		      [ 'user', $test_bw_domain_user ],
		      [ 'prefix', $prefix ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test bandwidth page' ],
		      @create_args, ],
	},

	# Create a 1M test file
	{ 'command' => '(cat '.$ok_email_file.' ; head -c250000 /dev/zero | od -c -v) >/tmp/random.txt',
	},

	# Send email with SMTP authentication
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_bw_domain_user.'@'.$test_bw_domain ],
		      [ 'user', $test_bw_domain_user ],
                      [ 'pass', 'smeg' ],
		      [ 'data', '/tmp/random.txt' ] ],
	},

	# Check IMAP for admin mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_bw_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check POP3 for admin mailbox
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_bw_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Send email to the domain user
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_bw_domain_user.'@'.$test_bw_domain ],
		      [ 'data', '/tmp/random.txt' ] ],
	},

	# Do a status collection run
	{ 'command' => $module_config_directory."/collectinfo.pl",
	  'antigrep' => 'Already running',
	  'sleep' => 5,
	  'tries' => 5,
	},

	# Check for various recent logins
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_bw_domain ],
		      [ 'include-owner' ],
		      [ 'multiline' ] ],
	  'grep' => 'Last logins: imap '.$datestr.' \d+:\d+, '.
		    'pop3 '.$datestr.' \d+:\d+, '.
		    'smtp '.$datestr.' \d+:\d+',
	},

	# Check that the most recent login for the domain was collected
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain' => $test_bw_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'Last login: '.$datestr.' \d+:\d+',
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_bw_domain ] ],
	  'cleanup' => 1
        },
	];

$blocks_per_mb = int(1024*1024 / &quota_bsize("home"));
$quota_tests = [
	# Create a domain with a 10M quota
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test quota domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'quota', 10*$blocks_per_mb ],
		      [ 'uquota', 10*$blocks_per_mb ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test quota page' ],
		      (grep { $_->[0] ne 'limits-from-plan' } @create_args), ],
	},

	# Make sure 20M file creation fails
	{ 'command' => "su $test_domain_user -c 'dd if=/dev/zero of=/home/$test_domain_user/junk bs=1024 count=20480'",
	  'fail' => 1,
	},
	{ 'command' => "rm -f /home/$test_domain_user/junk" },

	# Give quota system a few seconds to detect the deletion
	{ 'command' => 'sleep 10' },

	# Make sure 5M file creation works
	{ 'command' => "su $test_domain_user -c 'dd if=/dev/zero of=/home/$test_domain_user/junk bs=1024 count=5120'",
	},
	{ 'command' => "rm -f /home/$test_domain_user/junk" },

	# Up quota to 30M
	{ 'command' => 'modify-domain.pl',
 	  'args' => [ [ 'domain', $test_domain ],
		      [ 'quota', 30*$blocks_per_mb ],
		      [ 'uquota', 30*$blocks_per_mb ],
		    ],
	},

	# Make sure 20M file creation now works
	{ 'command' => "su $test_domain_user -c 'dd if=/dev/zero of=/home/$test_domain_user/junk bs=1024 count=20480'",
	},
	{ 'command' => "rm -f /home/$test_domain_user/junk" },

	# Create a mailbox with 5M quota
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 5*$blocks_per_mb ] ],
	},

	# Make sure 20M file creation fails
	{ 'command' => &command_as_user($test_full_user, 0, "dd if=/dev/zero of=/home/$test_domain_user/homes/$test_user/junk bs=1024 count=20480"),
	  'fail' => 1,
	},
	{ 'command' => "rm -f /home/$test_domain_user/homes/$test_user/junk" },

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

	# Send one email to him, so his mailbox gets created and then procmail
	# runs as the right user. This is to work around a procmail bug where
	# it can drop privs too soon!
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', $ok_email_file ] ],
	},

	# Check procmail log for delivery, for at most 60 seconds
	{ 'command' => 'while [ "`tail -5 /var/log/procmail.log | grep '.
		       'To:'.$test_user.'@'.$test_domain.'`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	  'ignorefail' => 1,
	},

	# Create a large test email
	{ 'command' => '(cat '.$ok_email_file.' ; head -c2000000 /dev/zero | od -c -v) >/tmp/random.txt',
	},

	# Add empty lines to procmail.log, to prevent later false matches
	{ 'command' => '(echo ; echo ; echo ; echo ; echo) >>/var/log/procmail.log',
	},

	# Send email to the new mailbox, which won't get delivered
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'from', 'nobody@webmin.com' ],
		      [ 'to', $test_user.'@'.$test_domain ],
		      [ 'data', '/tmp/random.txt' ] ],
	},

	# Wait for delivery to fail due to lack of quota
	{ 'command' => 'while [ "`tail -10 /var/log/mail*log | grep -i '.
		       'can.t.create`" = "" ]; do '.
		       'sleep 5; done',
	  'timeout' => 60,
	},

	# Remove the user
	{ 'command' => 'delete-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ] ],
	},

	# Enable some more features for backing up
	{ 'command' => 'enable-feature.pl',
          'args' => [ [ 'domain', $test_domain ],
		      [ $web ], [ 'dns' ], [ 'mail' ],
                      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
                      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
                      [ 'spam' ], [ 'virus' ], [ 'webmin' ] ],
	},

	# Fill up quota for the domain again
	{ 'command' => &command_as_user($test_full_user, 0, "dd if=/dev/zero of=/home/$test_domain_user/homes/$test_user/junk bs=1024 count=20480"),
	  'fail' => 1,
	},

	# Test a backup to a single file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Backup to a temp dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Backup to a temp dir (old format)
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'separate' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Backup to a file under the home dir, as the user - which will fail
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'asowner' ],
		      [ 'dest', $test_domain_home.'/backup.tar.gz' ] ],
	  'fail' => 1,
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

# Btrfs quota tests
$btrfs_quota_fs = $config{'home_quotas'} || $home_base;
$btrfs_qgroup_command = 'btrfs qgroup show --sync --raw -repc '.
			  $btrfs_quota_fs;
$btrfsquota_tests = [
	# Create a domain whose aggregate quota is lower than its owner quota.
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test Btrfs quota domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'quota', 12*$blocks_per_mb ],
		      [ 'uquota', 32*$blocks_per_mb ],
		      [ 'dir' ], [ 'unix' ], [ 'mail' ],
		      (grep { $_->[0] ne 'limits-from-plan' } @create_args), ],
	},

	# The domain home must be a subvolume with a level-0 qgroup.
	{ 'command' => 'btrfs subvolume show '.$test_domain_home,
	  'grep' => 'Subvolume ID:',
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_DOMAIN_ID',
	},

	# Create a mailbox whose quota allows the aggregate-limit test write.
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test Btrfs quota user' ],
		      [ 'quota', 12*$blocks_per_mb ] ],
	},
	{ 'command' => 'btrfs subvolume show '.$test_full_user_home,
	  'grep' => 'Subvolume ID:',
	},
	{ 'command' => 'btrfs subvolume show '.$test_full_user_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_MAILBOX_ID',
	},

	# A write below the owner limit succeeds.
	{ 'command' => &command_as_user($test_domain_user, 0,
		"dd if=/dev/urandom of=$test_domain_home/btrfs-owner-test ".
		"bs=1M count=5 conv=fsync"),
	},

	# A second write exceeds the shared domain limit and must fail even though
	# the mailbox's individual limit is higher.
	{ 'command' => &command_as_user($test_full_user, 0,
		"dd if=/dev/urandom of=$test_full_user_home/btrfs-aggregate-test ".
		"bs=1M count=10 conv=fsync"),
	  'fail' => 1,
	},
	{ 'command' => 'rm -f '.$test_domain_home.'/btrfs-owner-test '.
		       $test_full_user_home.'/btrfs-aggregate-test && '.
		       'btrfs filesystem sync '.$btrfs_quota_fs,
	},

	# Raise the aggregate limit and lower only the mailbox limit.
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'quota', 64*$blocks_per_mb ],
		      [ 'uquota', 32*$blocks_per_mb ] ],
	},
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'quota', 5*$blocks_per_mb ] ],
	},

	# Verify the individual and aggregate limits and their relationship.
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^0/$BTRFS_DOMAIN_ID[[:space:]]"',
	  'grep' => '^0/$BTRFS_DOMAIN_ID\s+\d+\s+\d+\s+'.
		    (32*1024*1024).'\s+none\s+1/$BTRFS_DOMAIN_ID',
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^0/$BTRFS_MAILBOX_ID[[:space:]]"',
	  'grep' => '^0/$BTRFS_MAILBOX_ID\s+\d+\s+\d+\s+'.
		    (5*1024*1024).'\s+none\s+1/$BTRFS_DOMAIN_ID',
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^1/$BTRFS_DOMAIN_ID[[:space:]]"',
	  'grep' => '^1/$BTRFS_DOMAIN_ID\s+\d+\s+\d+\s+'.
		    (64*1024*1024).'\s+none',
	},

	# The lower mailbox limit must now stop a larger write by that user.
	{ 'command' => &command_as_user($test_full_user, 0,
		"dd if=/dev/urandom of=$test_full_user_home/btrfs-user-test ".
		"bs=1M count=10 conv=fsync"),
	  'fail' => 1,
	},
	{ 'command' => 'rm -f '.$test_full_user_home.'/btrfs-user-test && '.
		       'btrfs filesystem sync '.$btrfs_quota_fs,
	},

	# User deletion must remove both the subvolume and its qgroup.
	{ 'command' => 'delete-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ] ],
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^0/$BTRFS_MAILBOX_ID[[:space:]]"',
	  'fail' => 1,
	},

	# Domain deletion must remove its level-0 and aggregate qgroups.
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^[01]/$BTRFS_DOMAIN_ID[[:space:]]"',
	  'fail' => 1,
	},
	{ 'command' => 'btrfs quota status '.$btrfs_quota_fs,
	  'grep' => 'Inconsistent:\s+no',
	},
	];
# Skip on systems not using Btrfs quotas
$btrfsquota_tests = [ { 'command' => 'true' } ]
	if (!&has_btrfs_quotas());

# Btrfs migration tests for homes created before quotas were enabled
$btrfs_legacy_home = $test_domain_home.'.legacy';
$btrfsmigrate_tests = [
	# Create a domain and mailbox with limits, so their subvolumes exist.
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test Btrfs migration domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'quota', 64*$blocks_per_mb ],
		      [ 'uquota', 32*$blocks_per_mb ],
		      [ 'dir' ], [ 'unix' ], [ 'mail' ],
		      (grep { $_->[0] ne 'limits-from-plan' } @create_args), ],
	},
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test Btrfs migration user' ],
		      [ 'quota', 5*$blocks_per_mb ] ],
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_OLD_DOMAIN_ID',
	},
	{ 'command' => 'btrfs subvolume show '.$test_full_user_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_OLD_MAILBOX_ID',
	},
	{ 'command' => &command_as_user($test_full_user, 0,
		"echo migrated-mail > $test_full_user_home/marker"),
	},

	# Turn the domain into a pre-quota layout: plain directories with no
	# subvolumes or qgroups, exactly as an upgraded installation would have.
	{ 'command' => 'mv '.$test_domain_home.' '.$btrfs_legacy_home.' && '.
		       'mkdir '.$test_domain_home.' && '.
		       'cp -a --reflink=always '.$btrfs_legacy_home.'/. '.
		       $test_domain_home.'/ && '.
		       'chown --reference='.$btrfs_legacy_home.' '.
		       $test_domain_home.' && '.
		       'chmod --reference='.$btrfs_legacy_home.' '.
		       $test_domain_home,
	},
	{ 'command' => 'btrfs qgroup remove 0/$BTRFS_OLD_MAILBOX_ID '.
		       '1/$BTRFS_OLD_DOMAIN_ID '.$btrfs_quota_fs.' ; '.
		       'btrfs qgroup remove 0/$BTRFS_OLD_DOMAIN_ID '.
		       '1/$BTRFS_OLD_DOMAIN_ID '.$btrfs_quota_fs.' ; '.
		       'btrfs subvolume delete '.$btrfs_legacy_home.'/homes/'.
		       $test_user.' && '.
		       'btrfs subvolume delete '.$btrfs_legacy_home.' && '.
		       'btrfs qgroup destroy 1/$BTRFS_OLD_DOMAIN_ID '.
		       $btrfs_quota_fs.' ; '.
		       'btrfs qgroup destroy 0/$BTRFS_OLD_DOMAIN_ID '.
		       $btrfs_quota_fs.' ; '.
		       'btrfs qgroup destroy 0/$BTRFS_OLD_MAILBOX_ID '.
		       $btrfs_quota_fs.' ; '.
		       'btrfs quota rescan -w '.$btrfs_quota_fs,
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home,
	  'fail' => 1,
	},

	# The pre-quota layout must still allow ordinary operations.
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user_extra ],
		      [ 'pass', 'smeg' ],
		      [ 'quota', 5*$blocks_per_mb ] ],
	},
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'quota', 96*$blocks_per_mb ] ],
	},

	# Test mode only reports the directories that need conversion.
	{ 'command' => 'fix-btrfs-homes.pl',
	  'args' => [ [ 'domain', $test_domain ], [ 'test' ] ],
	  'grep' => 'has 3 home directories to convert',
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home,
	  'fail' => 1,
	},

	# Convert the domain, then verify subvolumes, data, and quotas.
	{ 'command' => 'fix-btrfs-homes.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_DOMAIN_ID',
	},
	{ 'command' => 'btrfs subvolume show '.$test_full_user_home.
		       q! | awk '/Subvolume ID:/ { print $3 }'!,
	  'save' => 'BTRFS_MAILBOX_ID',
	},
	{ 'command' => 'btrfs subvolume show '.$test_domain_home.'/homes/'.
		       $test_user_extra,
	  'grep' => 'Subvolume ID:',
	},
	{ 'command' => 'cat '.$test_full_user_home.'/marker',
	  'grep' => 'migrated-mail',
	},
	{ 'command' => 'stat -c %U '.$test_full_user_home,
	  'grep' => '^'.$test_full_user.'$',
	},
	{ 'command' => 'ls -d '.$test_domain_home.'.virtualmin-btrfs-*',
	  'fail' => 1,
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^0/$BTRFS_DOMAIN_ID[[:space:]]"',
	  'grep' => '^0/$BTRFS_DOMAIN_ID\s+\d+\s+\d+\s+'.
		    (32*1024*1024).'\s+none\s+1/$BTRFS_DOMAIN_ID',
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^0/$BTRFS_MAILBOX_ID[[:space:]]"',
	  'grep' => '^0/$BTRFS_MAILBOX_ID\s+\d+\s+\d+\s+'.
		    (5*1024*1024).'\s+none\s+1/$BTRFS_DOMAIN_ID',
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^1/$BTRFS_DOMAIN_ID[[:space:]]"',
	  'grep' => '^1/$BTRFS_DOMAIN_ID\s+\d+\s+\d+\s+'.
		    (96*1024*1024).'\s+none',
	},

	# Limits are enforced again after conversion.
	{ 'command' => &command_as_user($test_full_user, 0,
		"dd if=/dev/urandom of=$test_full_user_home/btrfs-migrate-test ".
		"bs=1M count=10 conv=fsync"),
	  'fail' => 1,
	},
	{ 'command' => 'rm -f '.$test_full_user_home.'/btrfs-migrate-test && '.
		       'btrfs filesystem sync '.$btrfs_quota_fs,
	},

	# A second run finds nothing left to convert.
	{ 'command' => 'fix-btrfs-homes.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => 'already uses Btrfs subvolumes',
	},

	# Cleanup leaves no qgroups behind.
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1,
	},
	{ 'command' => 'rm -rf '.$btrfs_legacy_home,
	  'cleanup' => 1,
	  'ignorefail' => 1,
	},
	{ 'command' => $btrfs_qgroup_command.
		       ' | grep -E "^[01]/($BTRFS_DOMAIN_ID|$BTRFS_OLD_DOMAIN_ID)[[:space:]]"',
	  'fail' => 1,
	},
	{ 'command' => 'btrfs quota status '.$btrfs_quota_fs,
	  'grep' => 'Inconsistent:\s+no',
	},
	];
$btrfsmigrate_tests = [ { 'command' => 'true' } ]
	if (!&has_btrfs_quotas());

# Test deletion of domains when entries in virtual file overlap
$overlap_tests = [
	# Create first domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain one' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create user A in first domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', 'a'.$test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user A' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create alias A in first domain
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', 'a'.$test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Create second domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'desc', 'Test domain two' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create user A in second domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', 'a'.$test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user A' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create alias A in second domain
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'from', 'a'.$test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Create user B in first domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', 'b'.$test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user B' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create alias B in first domain
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', 'b'.$test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Create user B in second domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', 'b'.$test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user B' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Create alias B in second domain
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'from', 'b'.$test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Delete first domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Validate second domain
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_subdomain ],
		      [ 'all-features' ] ],
	},

	# Make sure user A in second domain still has email
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', 'a'.$test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Email address: a'.$test_user.'@'.$test_subdomain ],
	},

	# Make sure alias A in second domain still exists
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^a'.$test_alias.'@'.$test_subdomain ],
	},

	# Make sure user B in second domain still has email
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', 'b'.$test_user ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Email address: b'.$test_user.'@'.$test_subdomain ],
	},

	# Make sure alias B in second domain still exists
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^b'.$test_alias.'@'.$test_subdomain ],
	},

	# Delete second domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ] ],
	  'cleanup' => 1,
	},
	];

$redirect_tests = [
	# Create a domain for the redirects
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test redirect domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ $ssl ],
		      [ 'dns' ], [ 'mail' ], [ 'logrotate' ],
		      [ 'content' => 'Non-redirected web page' ],
		      @create_args, ],
	},

	# Create a redirect for /google
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Make sure the redirect appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/google', 'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Test wget gets the external redirect without following it
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/google/',
	  'grep' => 'Location: http://www.google.com/',
	  'fail' => 1,
	},

	# Test wget to a sub-url, which should be kept in the Location
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.
		       '/google/imghp',
	  'grep' => 'Location: http://www.google.com/imghp',
	  'fail' => 1,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/google' ] ],
	},

	# Make sure the redirect is gone
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ '^/google' ],
	},

	# Test wget, which should fail
	{ 'command' => $wget_command.'http://'.$test_domain.'/google/',
	  'fail' => 1,
	},

	# Create a redirect for /google again, but with sub-path matching
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google' ],
		      [ 'redirect', 'http://www.google.com' ],
		      [ 'regexp' ] ],
	},

	# Make sure the redirect appears correctly
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/google', 'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Sub-path handling: Ignore sub-paths' ],
	},

	# Test wget gets the external redirect without following it
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/google/',
	  'grep' => 'Location: http://www.google.com',
	  'fail' => 1,
	},

	# Test wget to a sub-url, should go to the same place
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.
		       '/google/imghp',
	  'grep' => 'Location: http://www.google.com',
	  'antigrep' => 'Location: http://www.google.com/imghp',
	  'fail' => 1,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/google' ] ],
	},

	# Create a redirect whose destination should gain a trailing slash
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/slash/' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Make sure the trailing slash was normalized
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/slash/' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/slash/',
		      'Destination: http://www.google.com/' ],
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/slash/' ] ],
	},

	# Create a redirect whose destination should lose a trailing slash
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/noslash' ],
		      [ 'redirect', 'http://www.google.com/maps/' ] ],
	},

	# Make sure the trailing slash was normalized
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/noslash' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/noslash',
		      'Destination: http://www.google.com/maps$' ],
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/noslash' ] ],
	},

	# Create a redirect that strips filename and query string
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/strip' ],
		      [ 'redirect', 'http://www.google.com' ],
		      [ 'strip-file' ],
		      [ 'strip-query' ] ],
	},

	# Make sure the redirect appears correctly
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/strip' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/strip', 'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths',
		      'Strip filename: Yes',
		      'Strip query string: Yes',
		      # Only Apache reports the generated directives
		      $web eq 'web' ? ( 'Directives: RewriteRule' ) : ( ) ],
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/strip' ] ],
	},

	# Create a redirect with its own destination query string
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/stripq' ],
		      [ 'redirect', 'http://www.google.com/search?q=1' ],
		      [ 'strip-file' ],
		      [ 'strip-query' ] ],
	},

	# Make sure the destination query string round-trips correctly
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/stripq' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/stripq',
		      'Destination: http://www[.]google[.]com/search[?]q=1',
		      'Strip filename: Yes',
		      'Strip query string: Yes' ],
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/stripq' ] ],
	},

	# Create the directory and a file in it
	{ 'command' => 'mkdir -p '.$test_domain_home.'/public_html/blah' },
	{ 'command' => 'echo foo >'.$test_domain_home.'/public_html/blah/bar.txt' },

	# Create a directory alias for /tmp
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/somedir' ],
		      [ 'alias', $test_domain_home.'/public_html/blah' ] ],
	},

	# Make sure the alias appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/somedir',
		      'Destination: '.$test_domain_home.'/public_html/blah',
		      'Type: Alias',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Validate that the file can be fetched
	{ 'command' => $wget_command.'http://'.$test_domain.'/somedir/bar.txt',
	  'grep' => 'foo',
	},

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/somedir' ] ],
	},

	# Validate that the file can no longer be fetched
	{ 'command' => $wget_command.'http://'.$test_domain.'/somedir/bar.txt',
	  'fail' => 1,
	  'sleep' => 2,
	},

	# Create an application layout whose public files live in a public_html
	# directory nested under the alias path, like Roundcube 1.7
	{ 'command' => 'mkdir -p '.$test_domain_html.'/app/public_html/sub' },
	{ 'command' => 'echo "Nested alias index" >'.
		       $test_domain_html.'/app/public_html/index.html' },
	{ 'command' => 'echo nested >'.
		       $test_domain_html.'/app/public_html/sub/file.txt' },
	{ 'command' => 'echo \'<?php echo "PATH_INFO=[".'.
		       '(isset($_SERVER["PATH_INFO"]) ? '.
		       '$_SERVER["PATH_INFO"] : "unset")."]";\' >'.
		       $test_domain_html.'/app/public_html/pi.php' },

	# Create a directory alias to the nested public_html directory
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/app' ],
		      [ 'alias', $test_domain_html.'/app/public_html' ] ],
	},

	# Make sure the alias appears with its filesystem destination
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/app' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/app$',
		      'Destination: '.$test_domain_html.'/app/public_html$',
		      'Type: Alias',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Validate that the alias directory index and sub-paths are served
	{ 'command' => $wget_command.'http://'.$test_domain.'/app/',
	  'grep' => 'Nested alias index',
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/app/sub/file.txt',
	  'grep' => '^nested$',
	},

	# Validate that PHP does not receive an empty PATH_INFO via the alias
	$max_php_version ?
		( { 'command' => $wget_command.'http://'.$test_domain.
				 '/app/pi.php',
		    'grep' => 'PATH_INFO=\[unset\]',
		  } ) : ( ),

	$web eq 'virtualmin-nginx' ? (
		# Validate that the real path under the alias destination is
		# not rewritten a second time
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/app/public_html/sub/file.txt',
		  'grep' => '^nested$',
		},

		# Validate that alias directories outside the document root
		# are rejected
		{ 'command' => 'create-redirect.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'path', '/outside' ],
			      [ 'alias', '/tmp' ] ],
		  'fail' => 1,
		},
		) : ( ),

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/app' ] ],
	},

	# Make sure the alias is gone
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ '^/app$' ],
	},

	# Validate that the aliased sub-path can no longer be fetched
	{ 'command' => $wget_command.'http://'.$test_domain.'/app/sub/file.txt',
	  'fail' => 1,
	  'sleep' => 2,
	},

	# Create a directory for a root alias
	{ 'command' => 'mkdir -p '.$test_domain_html.'/pub/dir' },
	{ 'command' => 'echo "Root alias index" >'.
		       $test_domain_html.'/pub/index.html' },
	{ 'command' => 'echo hello >'.$test_domain_html.'/pub/dir/hello.txt' },
	{ 'command' => 'mkdir -p '.$test_domain_html.'/.well-known' },
	{ 'command' => 'echo wellknown >'.
		       $test_domain_html.'/.well-known/alias.txt' },

	# Create a directory alias for the whole website
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/' ],
		      [ 'alias', $test_domain_html.'/pub/' ] ],
	},

	# Make sure the root alias appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/$',
		      'Destination: '.$test_domain_html.'/pub/$',
		      'Type: Alias',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Validate that the root alias serves the index and sub-paths
	{ 'command' => $wget_command.'http://'.$test_domain.'/',
	  'grep' => 'Root alias index',
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/dir/hello.txt',
	  'grep' => '^hello$',
	},

	$web eq 'virtualmin-nginx' ? (
		# Validate that the alias destination itself is not rewritten
		# again, and that .well-known is excluded from the alias
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/pub/dir/hello.txt',
		  'grep' => '^hello$',
		},
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/.well-known/alias.txt',
		  'grep' => '^wellknown$',
		},
		) : ( ),

	# Create a regular redirect while the root alias exists
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Make sure both the redirect and the root alias appear
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/google$', '^/$' ],
	},

	# Validate that the redirect is still processed before the alias
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/google/imghp',
	  'grep' => 'Location: http://www.google.com/imghp',
	  'fail' => 1,
	  'sleep' => 2,
	},

	# Validate that the root alias still works alongside the redirect
	{ 'command' => $wget_command.'http://'.$test_domain.'/dir/hello.txt',
	  'grep' => '^hello$',
	},

	# Delete the redirect and the root alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/google' ] ],
	},
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/' ] ],
	},

	# Make sure both are gone
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ '^/google$', '^/$' ],
	},

	# Validate that the original web page is served again
	{ 'command' => $wget_command.'http://'.$test_domain.'/',
	  'grep' => 'Non-redirected web page',
	  'sleep' => 2,
	},

	# Create an alias that ignores sub-paths
	{ 'command' => 'echo "Alias directory index" >'.
		       $test_domain_html.'/blah/index.html' },
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/ignore' ],
		      [ 'alias', $test_domain_html.'/blah' ],
		      [ 'regexp' ] ],
	},

	# Make sure the alias appears correctly
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/ignore' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/ignore$',
		      'Destination: '.$test_domain_html.'/blah$',
		      'Type: Alias',
		      'Sub-path handling: Ignore sub-paths' ],
	},

	$web eq 'virtualmin-nginx' ? (
		# Validate that any sub-path goes to the alias directory
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/ignore/any/sub/path',
		  'grep' => 'Alias directory index',
		  'sleep' => 2,
		},
		) : ( ),

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/ignore' ] ],
	},

	# Create an alias that only matches the exact path
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/exactonly' ],
		      [ 'alias', $test_domain_html.'/blah' ],
		      [ 'exact' ] ],
	},

	# Make sure the alias appears correctly
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/exactonly' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/exactonly$',
		      'Destination: '.$test_domain_html.'/blah$',
		      'Type: Alias',
		      'Sub-path handling: Exact path only' ],
	},

	$web eq 'virtualmin-nginx' ? (
		# Validate that the exact path is served
		{ 'command' => $wget_command.'http://'.$test_domain.
			       '/exactonly',
		  'grep' => 'Alias directory index',
		  'sleep' => 2,
		},
		) : ( ),

	# Validate that sub-paths are not aliased
	{ 'command' => $wget_command.'http://'.$test_domain.'/exactonly/bar.txt',
	  'fail' => 1,
	  'sleep' => 2,
	},

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/exactonly' ] ],
	},

	# Create an alias with a trailing slash in the path and destination
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/slashdir/' ],
		      [ 'alias', $test_domain_html.'/blah/' ] ],
	},

	# Make sure the alias appears with its trailing slashes
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/slashdir/' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/slashdir/$',
		      'Destination: '.$test_domain_html.'/blah/$',
		      'Type: Alias',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Validate that the file can be fetched via the alias
	{ 'command' => $wget_command.'http://'.$test_domain.'/slashdir/bar.txt',
	  'grep' => '^foo$',
	  'sleep' => 2,
	},

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/slashdir/' ] ],
	},

	# Create an HTTP-only alias
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httponly' ],
		      [ 'alias', $test_domain_html.'/blah' ],
		      [ 'http' ] ],
	},

	# Make sure the alias appears with only the HTTP protocol
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httponly' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/httponly$',
		      'Type: Alias',
		      'Protocols: http$' ],
	},

	# Validate that it works for HTTP but not HTTPS
	{ 'command' => $wget_command.'http://'.$test_domain.'/httponly/bar.txt',
	  'grep' => '^foo$',
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'https://'.$test_domain.'/httponly/bar.txt',
	  'fail' => 1,
	},

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/httponly' ] ],
	},

	# Create an HTTPS-only alias
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httpsonly' ],
		      [ 'alias', $test_domain_html.'/blah' ],
		      [ 'https' ] ],
	},

	# Make sure the alias appears with only the HTTPS protocol
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httpsonly' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/httpsonly$',
		      'Type: Alias',
		      'Protocols: https$' ],
	},

	# Validate that it works for HTTPS but not HTTP
	{ 'command' => $wget_command.'https://'.$test_domain.'/httpsonly/bar.txt',
	  'grep' => '^foo$',
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/httpsonly/bar.txt',
	  'fail' => 1,
	},

	# Delete the alias
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/httpsonly' ] ],
	},

	# Make sure no aliases remain
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => [ 'Type: Alias' ],
	},

	# Create a redirect from www.domain to just the domain
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/' ],
		      [ 'host', 'www.'.$test_domain ],
		      [ 'code', 301 ],
		      [ 'redirect', 'http://'.$test_domain ] ],
	},

	# Make sure the redirect appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/$', 'Destination: http://'.$test_domain,
		      'Limit to hostname: www.'.$test_domain,
		      'Regexp hostname: No',
		      'Code: 301',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Check that it works
	{ 'command' => $wget_command.'http://www.'.$test_domain,
	  'grep' => 'http://'.$test_domain,
	  'sleep' => 2,
	},

	# Check that it works for SSL
	{ 'command' => $wget_command.'https://www.'.$test_domain,
	  'grep' => 'http://'.$test_domain,
	},

	# Check that there is no redirect for another domain
	{ 'command' => $wget_command.'http://mail.'.$test_domain,
	  'antigrep' => 'http://'.$test_domain,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/' ],
		      [ 'host', 'www.'.$test_domain ] ],
	},

	# Check that it no longer works
	{ 'command' => $wget_command.'http://www.'.$test_domain,
	  'antigrep' => 'http://'.$test_domain,
	  'sleep' => 2,
	},

	# Create a redirect using a regexp
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/' ],
		      [ 'host-regexp', '"(ftp|www).'.$test_domain.'"' ],
		      [ 'redirect', 'http://'.$test_domain ] ],
	},

	# Make sure the redirect appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/$', 'Destination: http://'.$test_domain,
		      'Limit to hostname: \(ftp\|www\).'.$test_domain,
		      'Regexp hostname: Yes',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths' ],
	},

	# Check that it works
	{ 'command' => $wget_command.'http://www.'.$test_domain,
	  'grep' => 'http://'.$test_domain,
	  'sleep' => 2,
	},

	# Check that there is no redirect for another domain
	{ 'command' => $wget_command.'http://mail.'.$test_domain,
	  'antigrep' => 'http://'.$test_domain,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/' ],
		      [ 'host', '"(ftp|www).'.$test_domain.'"' ] ],
	},

	# Nginx host-based redirects use return inside an if block on $host,
	# which cannot also be limited by scheme, so scheme-limited host
	# redirects are only tested on Apache
	$web eq 'web' ? (
		# Create an HTTP-only redirect
		{ 'command' => 'create-redirect.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'path', '/' ],
			      [ 'host', 'www.'.$test_domain ],
			      [ 'http' ],
			      [ 'redirect', 'http://'.$test_domain ] ],
		},

		# Check that it works
		{ 'command' => $wget_command.'http://www.'.$test_domain,
		  'grep' => 'http://'.$test_domain,
		  'sleep' => 2,
		},

		# Check that it doesn't work for SSL
		{ 'command' => $wget_command.'https://www.'.$test_domain,
		  'antigrep' => 'http://'.$test_domain,
		},

		# Delete the redirect
		{ 'command' => 'delete-redirect.pl',
	          'args' => [ [ 'domain', $test_domain ],
	                      [ 'path', '/' ],
			      [ 'host', 'www.'.$test_domain ] ],
		},

		# Check that it no longer works
		{ 'command' => $wget_command.'http://www.'.$test_domain,
		  'antigrep' => 'http://'.$test_domain,
		  'sleep' => 2,
		},

		# Create an HTTPS-only redirect
		{ 'command' => 'create-redirect.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'path', '/' ],
			      [ 'host', 'www.'.$test_domain ],
			      [ 'https' ],
			      [ 'redirect', 'http://'.$test_domain ] ],
		},

		# Check that it works
		{ 'command' => $wget_command.'https://www.'.$test_domain,
		  'grep' => 'http://'.$test_domain,
		  'sleep' => 2,
		},

		# Check that it doesn't work for SSL
		{ 'command' => $wget_command.'http://www.'.$test_domain,
		  'antigrep' => 'http://'.$test_domain,
		},

		# Delete the redirect
		{ 'command' => 'delete-redirect.pl',
	          'args' => [ [ 'domain', $test_domain ],
	                      [ 'path', '/' ],
			      [ 'host', 'www.'.$test_domain ] ],
		},

		# Check that it no longer works
		{ 'command' => $wget_command.'https://www.'.$test_domain,
		  'antigrep' => 'http://'.$test_domain,
		  'sleep' => 2,
		},
		) : ( ),

	# Create an HTTP-only redirect for a path
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httponly' ],
		      [ 'http' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Make sure the redirect appears with only the HTTP protocol
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httponly' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/httponly$',
		      'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Protocols: http$' ],
	},

	# Check that it works for HTTP but not HTTPS
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/httponly/',
	  'grep' => 'Location: http://www.google.com',
	  'fail' => 1,
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'--max-redirect=0 -S https://'.
		       $test_domain.'/httponly/',
	  'antigrep' => 'Location: http://www.google.com',
	  'fail' => 1,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/httponly' ] ],
	},

	# Create an HTTPS-only redirect for a path
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httpsonly' ],
		      [ 'https' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Make sure the redirect appears with only the HTTPS protocol
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/httpsonly' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/httpsonly$',
		      'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Protocols: https$' ],
	},

	# Check that it works for HTTPS but not HTTP
	{ 'command' => $wget_command.'--max-redirect=0 -S https://'.
		       $test_domain.'/httpsonly/',
	  'grep' => 'Location: http://www.google.com',
	  'fail' => 1,
	  'sleep' => 2,
	},
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/httpsonly/',
	  'antigrep' => 'Location: http://www.google.com',
	  'fail' => 1,
	},

	# Delete the redirect
	{ 'command' => 'delete-redirect.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'path', '/httpsonly' ] ],
	},

	# Create a redirect that excludes well-known
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/' ],
		      [ 'redirect', 'http://www.google.com' ],
		      [ 'fix-wellknown' ] ],
	},

	# Test wget to detect the redirect without relying on Google's content
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/',
	  'grep' => 'Location: http://www.google.com',
	  'fail' => 1,
	  'sleep' => 2,
	},

	# Test wget doesn't redirect .well-known
	{ 'command' => $wget_command.'--max-redirect=0 -S http://'.
		       $test_domain.'/.well-known/',
	  'antigrep' => 'Location: http://www.google.com',
	  'fail' => 1,
	},

	# Make sure the redirect appears
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '' ],
		      [ 'multiline' ],
		      [ 'fix-wellknown' ] ],
	  'grep' => [ '^/$', ],
	},
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '' ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.quotemeta('^/(?!\.well-known)').'$', ],
	},

	# Enable webmail and admin redirects
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'webmail' ] ],
	},

	# Make sure they show up. Nginx keeps webmail and admin redirects in
	# host-specific if blocks that are not listed as redirects, so this is
	# only checked on Apache
	$web eq 'web' ? (
		{ 'command' => 'list-redirects.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'host', 'webmail.'.$test_domain ],
			      [ 'fix-wellknown' ],
			      [ 'multiline' ] ],
		  'grep' => [ '^/$',
			      'Limit to hostname: webmail.'.$test_domain,
			      'Last rule: Yes',
			      'Destination: '.$usermin_proto.'://'.$test_domain.':'.$usermin_port ],
		},
		{ 'command' => 'list-redirects.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'host', 'admin.'.$test_domain ],
			      [ 'fix-wellknown' ],
			      [ 'multiline' ] ],
		  'grep' => [ '^/$',
			      'Limit to hostname: admin.'.$test_domain,
			      'Last rule: Yes',
			      'Destination: '.$webmin_proto.'://'.$test_domain.':'.$webmin_port ],
		},
		) : ( ),

	# Test HTTP and HTTPS get to webmail alias
	{ 'command' => $wget_command.'http://webmail.'.$test_domain,
	  'grep' => 'Usermin',
	},
	{ 'command' => $wget_command.'https://webmail.'.$test_domain,
	  'grep' => 'Usermin',
	},

	# Test HTTP and HTTPS get to admin alias
	{ 'command' => $wget_command.'http://admin.'.$test_domain,
	  'grep' => 'Webmin',
	},
	{ 'command' => $wget_command.'https://admin.'.$test_domain,
	  'grep' => 'Webmin',
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

$admin_tests = [
	# Create a domain for the admins
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test admins domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'webmin' ], [ 'mail' ], [ 'logrotate' ],
		      [ 'content' => 'Test web page' ],
		      @create_args, ],
	},

	# Create an extra admin
	{ 'command' => 'create-admin.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'name', $test_admin ],
		      [ 'no-append' ],
		      [ 'desc', 'Test extra admin' ],
		      [ 'email', 'admin@'.$test_domain ],
		      [ 'pass', 'smeg' ],
		      [ 'edit', 'users' ],
		      [ 'edit', 'aliases' ],
		      [ 'edit', 'dbs' ],
		      [ 'allowed-domain', $test_domain ] ],
	},

	# Make sure he was created
	{ 'command' => 'list-admins.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_admin,
		      'Description: Test extra admin',
		      'Password: smeg',
		      'Email: admin@'.$test_domain,
		      'Create servers: No',
		      'Rename servers: No',
		      'Allowed virtual servers: '.$test_domain,
		      'Edit capabilities: users aliases dbs', ],
	},

	# Check his login to Virtualmin
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/",
	  'grep' => [ 'Virtualmin Virtual Servers|Virtual Email', $test_domain ],
	},

	# Check he can list aliases
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/list_aliases.cgi\\?dom=".
		       "`virtualmin list-domains.pl --domain $test_domain --id-only`",
	  'grep' => [ $test_domain, 'Mail Aliases' ],
	},

	# Check he can list users
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/list_users.cgi\\?dom=".
		       "`virtualmin list-domains.pl --domain $test_domain --id-only`",
	  'grep' => [ $test_domain, 'Edit Users' ],
	},

	# Take away access to aliases and users
	{ 'command' => 'modify-admin.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'name', $test_admin ],
		      [ 'cannot-edit', 'aliases' ],
		      [ 'cannot-edit', 'users' ] ],
	},

	# Check he can no longer list aliases
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/list_aliases.cgi\\?dom=".
		       "`virtualmin list-domains.pl --domain $test_domain --id-only`",
	  'antigrep' => 'Mail Aliases',
	  'grep' => 'You are not allowed to edit mail aliases in this domain',
	},

	# Check he can no longer list users
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/list_users.cgi\\?dom=".
		       "`virtualmin list-domains.pl --domain $test_domain --id-only`",
	  'antigrep' => 'Edit Users',
	  'grep' => 'You are not allowed to edit users in this domain',
	},

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'logrotate' ],
		      @create_args, ],
	},

	# Grant the admin access to it
	{ 'command' => 'modify-admin.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'name', $test_admin ],
		      [ 'add-domain', $test_subdomain ] ],
	},

	# Make sure he can see it too
	{ 'command' => $admin_webmin_wget_command.
		       "${webmin_proto}://localhost:${webmin_port}".
		       "/virtual-server/",
	  'grep' => [ 'Virtualmin Virtual Servers', $test_domain,
		      $test_subdomain ],
	},

	# Delete the admin
	{ 'command' => 'delete-admin.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'name', $test_admin ] ],
	},

	# Make sure he is gone
	{ 'command' => 'list-admins.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'antigrep' => '^'.$test_admin,
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

$configbackup_tests = [
	# Create a test plan
	{ 'command' => 'create-plan.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'quota', 7777 ],
		      [ 'admin-quota', 8888 ],
		      [ 'max-doms', 7 ],
		      [ 'max-bw', 77777777 ],
		      [ 'features', 'dns mail web' ],
		      [ 'capabilities', 'users aliases scripts' ],
		      [ 'nodbname' ] ],
	},

	# Backup all config settings locally
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'all-virtualmin' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the plan
	{ 'command' => 'delete-plan.pl',
	  'args' => [ [ 'name', $test_plan ] ],
	},

	# Restore plan from local file
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'virtualmin', 'templates' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Make sure it worked
	{ 'command' => 'list-plans.pl',
	  'args' => [ [ 'name', $test_plan ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Server block quota: 7777',
		      'Administrator block quota: 8888',
		      'Maximum doms: 7',
		      'Maximum bw: 77777777',
		      'Allowed features: dns mail web',
		      'Edit capabilities: users aliases scripts',
		      'Can choose database names: No' ],
	},

	# Backup all config settings to a local dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'all-virtualmin' ],
		      [ 'separate' ],
		      [ 'dest', $test_backup_dir ] ],
	},

	# Restore plan from local dir
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'virtualmin', 'templates' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Create a domain for the backup target
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ],
		      [ 'desc', 'Test target domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ],
		      @create_args, ],
        },

	# Backup all config settings via SSH
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'all-virtualmin' ],
		      [ 'dest', "$ssh_backup_prefix/virtualmin.tar.gz" ] ],
	},

	# Restore plans via SSH
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'virtualmin', 'templates' ],
		      [ 'source', "$ssh_backup_prefix/virtualmin.tar.gz" ] ],
	},

	# Delete the backups file
	{ 'command' => "rm -rf /home/$test_target_domain_user/virtualmin.tar.gz" },

	# Backup all config settings via SSH to a dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'all-virtualmin' ],
		      [ 'separate' ],
		      [ 'dest', "$ssh_backup_prefix/backups" ] ],
	},

	# Restore plans via SSH from a dir
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'virtualmin', 'templates' ],
		      [ 'source', "$ssh_backup_prefix/backups" ] ],
	},

	# Cleanup the target domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_target_domain ] ],
	  'cleanup' => 1,
	},

	# Delete the plan
	{ 'command' => 'delete-plan.pl',
	  'args' => [ [ 'name', $test_plan ] ],
	  'cleanup' => 1 },
	];

$enc_configbackup_tests = &convert_to_encrypted($configbackup_tests);

# Check that a cloned Apache website still works after its source is deleted
$apacheclone_tests = [ ];
if ($web eq 'web' && $ssl eq 'ssl') {
	# Keep public DNS records out of the website validator's IPv6 checks
	my $source = $test_domain.'.invalid';
	my $clone = $test_clone_domain.'.invalid';
	push(@$apacheclone_tests,
		{ 'command' => 'create-domain.pl',
		  'args' => [ [ 'domain', $source ],
			      [ 'user', $test_domain_user ],
			      [ 'desc', 'Test Apache clone source' ],
			      [ 'pass', 'smeg' ],
			      [ 'unix' ], [ 'dir' ], [ $web ], [ $ssl ],
			      [ 'no-ip6' ], [ 'acme-never' ], [ 'break-ssl-cert' ],
			      [ 'generate-ssl-cert' ], [ 'no-ssl-redirect' ],
			      [ 'content', 'Test Apache clone page' ],
			      @create_args ],
		  'antigrep' => 'Call Stack Trace',
		},
		# Prefer FPM so validation checks the cloned handler and pool
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain', $source ],
			      [ 'mode', $supports_fpm ? 'fpm' : 'none' ] ],
		},
		# External certificates are copied when cloning, so cover both names
		{ 'command' => 'generate-cert.pl',
		  'args' => [ [ 'domain', $source ], [ 'self' ],
			      [ 'cn', $source ],
			      [ 'alt', $source ], [ 'alt', $clone ] ],
		},
		{ 'command' => 'clone-domain.pl',
		  'args' => [ [ 'domain', $source ],
			      [ 'newdomain', $clone ],
			      [ 'newuser', $test_clone_domain_user ],
			      [ 'newpass', 'foo' ] ],
		  'antigrep' => 'Call Stack Trace',
		});

	# Check and delete the source first. The clone must still validate and
	# serve its copied page after the source's files and FPM pool are removed.
	foreach my $domain ($source, $clone) {
		push(@$apacheclone_tests,
			{ 'command' => 'validate-domains.pl',
			  'args' => [ [ 'domain', $domain ],
				      [ 'feature', $web ], [ 'feature', $ssl ] ],
			  'antigrep' => 'Call Stack Trace',
			});
		foreach my $proto ('http', 'https') {
			my $port = $proto eq 'https' ? 443 : 80;
			my $url = "$proto://$domain/";
			push(@$apacheclone_tests,
				{ 'command' => 'curl --fail --silent --show-error --insecure '.
					       '--noproxy "*" --max-time 30 --resolve '.
					       &quote_path("$domain:$port:$test_ip_address").' '.
					       &quote_path($url),
				  'label' => "Apache clone page over $proto for $domain",
				  'grep' => 'Test Apache clone page',
				});
			}
		push(@$apacheclone_tests,
			{ 'command' => 'delete-domain.pl',
			  'args' => [ [ 'domain', $domain ] ],
			  'cleanup' => 1,
			  'ignorefail' => $domain eq $clone,
			});
		}

	# Confirm cleanup removed both test domains
	push(@$apacheclone_tests,
		{ 'command' => 'list-domains.pl --name-only',
		  'antigrep' => [ '^'.quotemeta($source).'$',
				 '^'.quotemeta($clone).'$' ],
		});
	}
else {
	$apacheclone_tests = [
		{ 'command' => 'echo Apache clone tests skipped for non-Apache webserver' },
		];
	}

my (undef, undef, undef, $clone_maildir) =
	$config{'mail'} ? &get_mail_style() : ();
my $clone_user_home = "$test_clone_domain_home/$config{'homes_dir'}/$test_user";
my $clone_local_user = $config{'mail'} &&
	&need_extra_user({ 'user' => $test_full_clone_user })
	? &replace_atsign($test_full_clone_user)
	: &escape_user($test_full_clone_user);
$clone_tests = [
	# Create a parent domain to be cloned
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'logrotate' ], [ 'webmin' ], [ 'spam' ],
		      [ 'virus' ], [ $ssl ],
		      [ 'allocate-ip' ], [ 'allocate-ip6' ],
		      [ 'content' => 'Test source page' ],
		      @create_args, ],
        },

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add some aliases
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# Add a mailbox
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'spod' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ],
		      [ 'extra', 'bob@'.$test_domain ],
		      [ 'extra', 'fred@'.$test_domain ],
		      [ 'mysql', $test_domain_db ],
		      [ 'mysql', $test_domain_db.'_extra' ] ],
	},
	{ 'command' => 'create-simple-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias.'2' ],
		      [ 'local', $test_full_user ],
		      [ 'forward', $test_domain_user.'@'.$test_domain ],
		      [ 'autoreply', 'Test autoreply' ] ],
	},
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'add-forward', 'jack@'.$test_domain ],
		      [ 'add-forward', 'jill@'.$test_domain ],
		      [ 'autoreply', 'User autoreply' ] ],
	},

	$supports_cgi ? (
		# Switch PHP mode to CGI
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_domain ],
			      [ 'mode', 'cgi' ] ],
		},
		) : ( ),

	# Install phpMyAdmin
	{ 'command' => 'install-script.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'phpmyadmin' ],
		      [ 'path', '/phpmyadmin' ],
		      [ 'atleast-version', '4.9.7' ] ],
	  'antigrep' => 'partially complete',
	},

	# Create a dummy .htaccess file with a path
	{ 'command' => 'echo AuthUserFile '.$test_domain_home.'/users.txt >'.
		       $test_domain_home.'/.htaccess',
	},
	{ 'command' => 'chown '.$test_domain_user.': '.
		       $test_domain_home.'/.htaccess',
	},

	# Add a DNS record
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing A 1.2.3.4' ] ],
	},

	# Validate before cloning
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Clone it
	{ 'command' => 'clone-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'newdomain', $test_clone_domain ],
		      [ 'newuser', $test_clone_domain_user ],
		      [ 'newpass', 'foo' ] ],
	},

	# Make sure the domain was created
	{ 'command' => 'list-domains.pl',
	  'grep' => "^$test_clone_domain",
	},

	# Check the new .htaccess file has been fixed
	{ 'command' => 'cat ~'.$test_clone_domain_user.'/.htaccess',
	  'antigrep' => [ $test_domain_home.'/' ],
	},

	# Validate new ownership
	{ 'command' => 'find ~'.$test_clone_domain_user.
		       ' -type f -user '.$test_domain_user,
	  'antigrep' => [ $test_domain_user ],
	},

	# Force change web content
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'content' => 'Test clone page' ] ],
	},

	# Validate everything
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain' => $test_clone_domain ],
		      [ 'all-features' ] ],
	},

	# Check mail aliases
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_alias.'@'.$test_clone_domain,
		      'To: nobody@virtualmin.com' ],
	},
	{ 'command' => 'list-simple-aliases.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Autoreply message: Test autoreply',
		      'Forward: '.quotemeta($test_clone_domain_user.'@'.
					    $test_clone_domain).'$',
		      'Local user: '.quotemeta($clone_local_user).'$' ],
	},

	# Check mailboxes
	$clone_maildir ? (
		{ 'command' => 'test -w '.
			       quotemeta("$clone_user_home/$clone_maildir/new"),
		  'user' => $test_full_clone_user },
		) : ( ),
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_clone_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ],
		      [ 'simple-aliases' ] ],
	  'grep' => [ 'Password: spod',
		      'Home quota: 100',
		      'Databases: '.$test_clone_domain_db.' \\(mysql\\), '.
				    $test_clone_domain_db.'_extra \\(mysql\\)',
		      'Email address: '.$test_user.'@'.$test_clone_domain,
		      'Extra addresses: bob@'.$test_clone_domain.
		      		     ' fred@'.$test_clone_domain,
		      'Deliver to user: Yes',
		      'Forward: jack@'.$test_clone_domain,
		      'Forward: jill@'.$test_clone_domain,
		      'Autoreply message: User autoreply',
	            ],
	},

	# Check script list
	{ 'command' => 'list-scripts.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Type: phpmyadmin',
		      'Directory: /home/'.$test_clone_domain_user.
			'/public_html/phpmyadmin',
		      'URL: http(s?)://'.$test_clone_domain.'/phpmyadmin',
		    ],
	},

	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_clone_domain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTPS get
	{ 'command' => $wget_command.'https://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTP get to v6 address
	{ 'command' => $wget_command.' --inet6 http://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTP get to original domain
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test source page',
	},

	# Test new domain SSL cert
	{ 'command' => 'openssl s_client -host '.$test_clone_domain.
		       ' -servername '.$test_clone_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Clone of Test domain', 'CN=(\\*\\.)?'.$test_clone_domain ],
	},

	# Test old domain SSL cert
	{ 'command' => 'openssl s_client -host '.$test_domain.
		       ' -servername '.$test_domain.
		       ' -port 443 </dev/null',
	  'grep' => [ 'O=Test domain', 'CN=(\\*\\.)?'.$test_domain ],
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_clone_domain_user.':foo@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check SMTP to admin mailbox
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_clone_domain_user.'@'.$test_clone_domain ]],
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_clone_domain_user.' '.
		       '--password foo '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_clone_domain_user.' -pfoo '.$test_clone_domain_db.' -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_clone_domain_user.' -pfoo '.$test_clone_domain_db.'_extra -e "select version()"',
	},

	# Check MySQL login to old DB as old user
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.' -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg '.$test_domain_db.'_extra -e "select version()"',
	},

	# Check MySQL login by mailbox user
	{ 'command' => 'mysql -u '.$test_full_clone_user_mysql.' -pspod '.$test_clone_domain_db.' -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_full_clone_user_mysql.' -pspod '.$test_clone_domain_db.'_extra -e "select version()"',
	},

	# Check PHP running via CGI
	{ 'command' => 'echo "<?php system(\'id -a\'); ?>" >~'.
		       $test_clone_domain_user.'/public_html/test.php',
	},
	{ 'command' => $wget_command.'http://'.$test_clone_domain.'/test.php',
	  'grep' => 'uid=[0-9]+\\('.$test_clone_domain_user.'\\)',
	},

	# Check for basic DNS records
	{ 'command' => 'host -t A www.'.$test_clone_domain,
	},
	{ 'command' => 'host -t A mail.'.$test_clone_domain,
	},

	# Check the extra DNS record
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_clone_domain ] ],
	  'grep' => [ 'testing' ],
	},
	{ 'command' => 'host -t A testing.'.$test_clone_domain,
	  'grep' => '1.2.3.4',
	},

	# Cleanup the domain being cloned
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },

	# Cleanup the clone
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_clone_domain ] ],
	  'cleanup' => 1 },
	];

$clonesub_tests = [
	# Create a parent domain to hold the clone
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server to clone
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'db', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      [ 'spam' ], [ 'virus' ], [ $ssl ],
		      [ 'allocate-ip' ], [ 'allocate-ip6' ],
                      [ 'content' => 'Test source page' ],
		      @create_args, ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'type', 'mysql' ],
		      [ 'name', 'example2_extra' ] ],
	},

	# Check MySQL login to DBs before cloning
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg example2 -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg example2_extra -e "select version()"',
	},

	# Add some aliases
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},
	{ 'command' => 'create-simple-alias.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'from', $test_alias.'2' ],
		      [ 'autoreply', 'Test autoreply' ] ],
	},

	# Add a mailbox
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'spod' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ],
		      [ 'extra', 'bob@'.$test_subdomain ],
		      [ 'extra', 'fred@'.$test_subdomain ],
		      [ 'mysql', 'example2' ],
		      [ 'mysql', 'example2_extra' ] ],
	},
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', $test_user ],
		      [ 'add-forward', 'jack@'.$test_subdomain ],
		      [ 'add-forward', 'jill@'.$test_subdomain ],
		      [ 'autoreply', 'User autoreply' ] ],
	},

	$supports_cgi ? (
		# Switch PHP mode to CGI
		{ 'command' => 'modify-web.pl',
		  'args' => [ [ 'domain' => $test_subdomain ],
			      [ 'mode', 'cgi' ] ],
		},
		) : ( ),

	# Clone it
	{ 'command' => 'clone-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'newdomain', $test_clone_domain ] ],
	},

	# Make sure the domain was created
	{ 'command' => 'list-domains.pl',
	  'grep' => "^$test_clone_domain",
	},

	# Force change web content
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'content' => 'Test clone page' ] ],
	},

	# Validate everything
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain' => $test_subdomain ],
		      [ 'domain' => $test_clone_domain ],
		      [ 'all-features' ] ],
	},

	# Check mail aliases
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^'.$test_alias.'@'.$test_clone_domain,
		      'To: nobody@virtualmin.com' ],
	},
	{ 'command' => 'list-simple-aliases.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Autoreply message: Test autoreply' ],
	},

	# Check mailboxes
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_clone_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ],
		      [ 'simple-aliases' ] ],
	  'grep' => [ 'Password: spod',
		      'Home quota: 100',
		      'Databases: exampleclone \\(mysql\\), '.
				 'exampleclone_extra \\(mysql\\)',
		      'Email address: '.$test_user.'@'.$test_clone_domain,
		      'Extra addresses: bob@'.$test_clone_domain.
		      		     ' fred@'.$test_clone_domain,
		      'Forward: jack@'.$test_clone_domain,
		      'Forward: jill@'.$test_clone_domain,
		      'Autoreply message: User autoreply',
	            ],
	},

	# Test DNS lookup
	{ 'command' => 'host -t A '.$test_clone_domain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Test HTTP get
	{ 'command' => $wget_command.'http://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTPS get
	{ 'command' => $wget_command.'https://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTP get to v6 address
	{ 'command' => $wget_command.' --inet6 http://'.$test_clone_domain,
	  'grep' => 'Test clone page',
	},

	# Test HTTP get of old page
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test source page',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg exampleclone -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg exampleclone_extra -e "select version()"',
	},

	# Check MySQL login to old DB
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg example2 -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_domain_user.' -psmeg example2_extra -e "select version()"',
	},

	# Check MySQL login by mailbox user
	{ 'command' => 'mysql -u '.$test_full_clone_user_mysql.' -pspod exampleclone -e "select version()"',
	},
	{ 'command' => 'mysql -u '.$test_full_clone_user_mysql.' -pspod exampleclone_extra -e "select version()"',
	},

	# Cleanup all the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$hashpass_tests = [
	# Make sure domain creation works
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'hashpass' ],
		      [ 'mysql-pass', 'spod' ],
		      [ 'postgres-pass', 'spam' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Make sure the domain was created
	{ 'command' => 'list-domains.pl',
	  'grep' => "^$test_domain",
	},

	# Check for hashed password
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Hashed password:', 'Password for mysql:',
		      'Password storage: Hashed' ],
	  'antigrep' => [ 'Password:' ],
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check SMTP to admin mailbox
	{ 'command' => 'test-smtp.pl',
	  'args' => [ [ 'to', $test_domain_user.'@'.$test_domain ] ],
	},

	# Check IMAP and POP3 for admin mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},
	{ 'command' => 'test-pop3.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check Webmin login
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password smeg '.
		       $webmin_proto.'://localhost:'.
		       $webmin_port.'/',
	},

	# Check MySQL login
	{ 'command' => 'mysql -u '.$test_domain_user.' -pspod '.$test_domain_db.' -e "select version()"',
	},

	$config{'postgres'} ?
		&postgresql_login_commands($test_domain_user, 'spam',
                                           $test_domain_db, $test_domain_home)
		: ( ),

	# Change password
	{ 'command' => 'modify-domain.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'pass' => 'newpass' ] ],
	},

	# Check new Webmin password
	{ 'command' => $wget_command.'--user-agent=Webmin '.
		       ($webmin_proto eq "https" ? '--no-check-certificate '
						 : '').
		       '--user '.$test_domain_user.' '.
		       '--password newpass '.
		       $webmin_proto.'://localhost:'.$webmin_port.'/',
	},

	# Check FTP login with new password
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':newpass@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check IMAP and POP3 for admin mailbox with new password
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_domain_user ],
		      [ 'pass', 'newpass' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check MySQL login again (password should be un-changed)
	{ 'command' => 'mysql -u '.$test_domain_user.' -pspod '.$test_domain_db.' -e "select version()"',
	},

	# Check PostgreSQL login again (password should be un-changed)
	$config{'postgres'} ?
		&postgresql_login_commands($test_domain_user, 'spam',
					   $test_domain_db, $test_domain_home)
		: ( ),

	# Add a mailbox to the domain
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ],
		      [ 'mysql', $test_domain_user ] ],
	},

	# Make sure the mailbox exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'antigrep' => 'Password:',
	},

	# Check FTP login
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_full_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check IMAP and POP3 for mailbox
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'smeg' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check MySQL login for the mailbox
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -psmeg '.$test_domain_db.' -e "select version()"',
	},

	# Change password
	{ 'command' => 'modify-user.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'user' => $test_user ],
		      [ 'pass' => 'newpass' ] ],
	},

	# Check FTP login with new password
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_full_user.':newpass@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Check IMAP and POP3 for mailbox with new password
	{ 'command' => 'test-imap.pl',
	  'args' => [ [ 'user', $test_full_user ],
		      [ 'pass', 'newpass' ],
		      [ 'server', &get_system_hostname() ] ],
	},

	# Check MySQL login for the mailbox with new password
	{ 'command' => 'mysql -u '.$test_full_user_mysql.' -pnewpass '.$test_domain_db.' -e "select version()"',
	},

	# Create a sub-server
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ 'mail' ],
		      @create_args, ],
	},

	# Check for hashed password
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Hashed password:',
		      'Password storage: Hashed' ],
	  'antigrep' => [ 'Password:' ],
	},

	# Create a mailbox in it
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 100*1024 ],
		      [ 'ftp' ] ],
	},

	# Make sure the mailbox exists
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain' => $test_subdomain ],
		      [ 'user' => $test_user ],
		      [ 'multiline' ] ],
	  'antigrep' => 'Password:',
	},

	# Create another domain with a random MySQL pass
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_clone_domain ],
		      [ 'desc', 'Test domain two' ],
		      [ 'pass', 'smeg' ],
		      [ 'hashpass' ],
		      [ 'dir' ], [ 'unix' ], [ 'mysql' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Get the MySQL password
	{ 'command' => 'list-domains.pl --multiline '.
		       '--domain '.$test_clone_domain.
		       ' | grep "Password for mysql" | awk \'{ print $4 }\'',
	  'save' => 'MYSQL_PASS',
	  'antigrep' => 'smeg',
	},

	# Check MySQL login with random pass
	{ 'command' => 'mysql -u '.$test_clone_domain_user.' -p$MYSQL_PASS '.$test_clone_domain_db.' -e "select version()"',
	},

	$config{'postgres'} ? (
		# Get the PostgreSQL password
		{ 'command' => 'list-domains.pl --multiline '.
			       '--domain '.$test_clone_domain.
			       ' | grep "Password for postgres" | awk \'{ print $4 }\'',
		  'save' => 'POSTGRES_PASS',
		  'antigrep' => 'smeg',
		},

		# Test login
		&postgresql_login_commands($test_clone_domain_user,
					   '$POSTGRES_PASS',
					    $test_clone_domain_db,
					    $test_clone_domain_home),
		) : ( ),

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
	},
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_clone_domain ] ],
	  'cleanup' => 1
	},
	];

$ipbackup_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-server to be included, with a private IP
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'logrotate' ], [ 'dns' ],
		      [ 'mail' ], [ $ssl ],
		      [ 'allocate-ip' ],
		      [ 'content' => 'Test sub-home page' ],
		      @create_args, ],
	},

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore from backup, with IP re-allocation
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'all-features' ],
		      [ 'original-ip' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Make sure the main domain is on the shared IP
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => 'IP address: '.&get_default_ip(),
	},

	# Check that the main domain IP resolves OK
	{ 'command' => 'host -t A '.$test_domain,
	  'grep' => &get_default_ip(),
	},

	# Check main domain website
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Make sure the sub-server is on a private IP
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'multiline' ] ],
	  'antigrep' => 'IP address: '.quotemeta(&get_default_ip()).'(?:\s|$)',
	  'grep' => 'IP address:.*On',
	},

	# Check that the sub-server IP resolves OK
	{ 'command' => 'host -t A '.$test_subdomain,
	  'antigrep' => '(?:^|\s)'.quotemeta(&get_default_ip()).'(?:\s|$)',
	},

	# Check sub-server website
	{ 'command' => $wget_command.'http://'.$test_subdomain,
	  'grep' => 'Test sub-home page',
	},
	{ 'command' => $wget_command.'https://'.$test_subdomain,
	  'grep' => 'Test sub-home page',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$s3_tests = [
	# Create a random file
	{ 'command' => 'dd if=/dev/random of=/tmp/s3.dat count=10 bs=1024',
	},

	# Create a bucket
	{ 'command' => 'create-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ] ],
	},

	# List buckets
	{ 'command' => 'list-s3-buckets.pl',
	  'grep' => 'virtualmin-s3-test-bucket',
	},

	# Upload the file
	{ 'command' => 'upload-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'source', '/tmp/s3.dat' ] ],
	},

	# List files
	{ 'command' => 'list-s3-files.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ] ],
	  'grep' => 's3.dat',
	},

	# Download the file
	{ 'command' => 'download-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'file', 's3.dat' ],
		      [ 'dest', '/tmp/s3.dat.2' ] ],
	},

	# Make sure they are the same
	{ 'command' => 'diff /tmp/s3.dat /tmp/s3.dat.2 >/dev/null' },

	# Delete the file on S3
	{ 'command' => 'delete-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'file', 's3.dat' ] ],
	},

	# List files, to make sure it is gone
	{ 'command' => 'list-s3-files.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ] ],
	  'antigrep' => 's3.dat',
	},

	# Try a download, which should fail
	{ 'command' => 'download-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'file', 's3.dat' ],
		      [ 'dest', '/tmp/s3.dat.2' ] ],
	  'fail' => 1,
	},

	# Re-upload multipart
	{ 'command' => 'upload-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'source', '/tmp/s3.dat' ],
		      [ 'multipart' ] ],
	},

	# Download the file again
	{ 'command' => 'download-s3-file.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'file', 's3.dat' ],
		      [ 'dest', '/tmp/s3.dat.2' ] ],
	},

	# Make sure they are the same again
	{ 'command' => 'diff /tmp/s3.dat /tmp/s3.dat.2 >/dev/null' },

	# Delete the bucket
	{ 'command' => 'delete-s3-bucket.pl',
	  'args' => [ [ 'bucket', 'virtualmin-s3-test-bucket' ],
		      [ 'recursive' ] ],
	  'cleanup' => 1,
	},
	];
if (!$s3_account) {
	$s3_tests = [ { 'command' => 'echo No default S3 access or secret key defined on this system' } ];
	}
else {
	$s3_eu_tests = &convert_to_location($s3_tests, "eu-west-1");
	}

$rs_tests = [
	# Create a random file
	{ 'command' => 'dd if=/dev/urandom of=/tmp/rs.dat count=2048 bs=1024',
	},

	# Create a container
	{ 'command' => 'create-rs-container.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ] ],
	},

	# List containers
	{ 'command' => 'list-rs-containers.pl',
	  'grep' => 'virtualmin-rs-test-container',
	},

	# Upload the file
	{ 'command' => 'upload-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'source', '/tmp/rs.dat' ] ],
	},

	# List files
	{ 'command' => 'list-rs-files.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ] ],
	  'grep' => 'rs.dat',
	},

	# Download the file
	{ 'command' => 'download-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'file', 'rs.dat' ],
		      [ 'dest', '/tmp/rs.dat.2' ] ],
	},

	# Make sure they are the same
	{ 'command' => 'diff /tmp/rs.dat /tmp/rs.dat.2 >/dev/null' },

	# Delete the file on Rackspace
	{ 'command' => 'delete-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'file', 'rs.dat' ] ],
	},

	# List files to ensure it is gone
	{ 'command' => 'list-rs-files.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'name-only' ] ],
	  'antigrep' => 'rs.dat',
	},

	# Upload the file in multipart mode
	{ 'command' => 'upload-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'source', '/tmp/rs.dat' ],
		      [ 'multipart' ],
		      [ 'chunk-size', 1048576 ] ],
	},

	# List files to make sure the part exists
	{ 'command' => 'list-rs-files.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'name-only' ] ],
	  'grep' => [ 'rs.dat.0000', 'rs.dat$' ],
	},

	# Download the file again
	{ 'command' => 'download-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'file', 'rs.dat' ],
		      [ 'dest', '/tmp/rs.dat.2' ] ],
	},

	# Make sure they are the same
	{ 'command' => 'diff /tmp/rs.dat /tmp/rs.dat.2 >/dev/null' },

	# Delete the file on Rackspace
	{ 'command' => 'delete-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'file', 'rs.dat' ] ],
	},

	# List files to ensure it is gone, and all parts
	{ 'command' => 'list-rs-files.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'name-only' ] ],
	  'antigrep' => [ 'rs.dat$', 'rs.dat.0000' ],
	},

	# Try a download, which should fail
	{ 'command' => 'download-rs-file.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'file', 'rs.dat' ],
		      [ 'dest', '/tmp/rs.dat.2' ] ],
	  'fail' => 1,
	},

	# Delete the container
	{ 'command' => 'delete-rs-container.pl',
	  'args' => [ [ 'container', 'virtualmin-rs-test-container' ],
		      [ 'recursive' ] ],
	  'cleanup' => 1,
	},
	];
if (!$config{'rs_user'} || !$config{'rs_key'}) {
	$rs_tests = [ { 'command' => 'echo No default Rackspace access or secret key defined on this system' } ];
	}

$dns_tests = [
	# Create a domain with DNS
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-domain that should share the DNS zone
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'desc', 'Test subdomain' ],
		      [ 'dir' ], [ 'dns' ],
		      [ 'content' => 'Test home page' ],
		      [ 'parent' => $test_domain ],
		      @create_args, ],
        },

	# Create an alias that should get a copy of records
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'alias', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test alias-domain' ],
		      [ 'dir' ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Validate DNS sub-domain was created
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate standard records
	{ 'command' => 'host -t A '.$test_domain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A www.'.$test_domain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A mail.'.$test_domain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A '.$test_dns_subdomain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A www.'.$test_dns_subdomain.' '.$dnsserver,
	},

	# Validate alias domain records
	{ 'command' => 'host -t A '.$test_subdomain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A www.'.$test_subdomain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A mail.'.$test_subdomain.' '.$dnsserver,
	},

	# Check for MX and NS records
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'grep' => [ $test_domain.'\\.\\s+MX\\s+',
		      'mail\\s+A\\s+',
		      $test_domain.'\\.\\s+NS\\s+',
		    ],
	},

	# Turn off email and make sure mail-related records are gone
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain' => $test_subdomain ],
		      [ 'mail' ] ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'antigrep' => [ $test_domain.'\\.\\s+MX\\s+',
		          'mail\\s+A\\s+',
		        ],
	},

	# Add a record to both domains
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing1 A 1.2.3.4' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'add-record', 'testing2 A 1.2.3.4' ] ],
	},

	# Validate that they were created
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_subdomain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},
	{ 'command' => 'host -t A testing1.'.$test_domain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A testing1.'.$test_subdomain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A testing2.'.$test_dns_subdomain.' '.$dnsserver,
	},

	# Add some different types of records
	{ 'command' => 'modify-dns.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'add-record', 'cname1 CNAME www.google.com.' ] ],
        },
	{ 'command' => 'modify-dns.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'add-record', 'txt1 TXT hello world' ] ],
        },
	{ 'command' => 'modify-dns.pl',
          'args' => [ [ 'domain', $test_domain ],
                      [ 'add-record', 'mx1 MX 5 mail.google.com.' ] ],
        },

	# Validate that they can be looked up
	{ 'command' => 'dig CNAME cname1.'.$test_domain,
	  'grep' => 'www.google.com.',
	},
	{ 'command' => 'dig TXT txt1.'.$test_domain,
	  'grep' => 'hello world',
	},
	{ 'command' => 'dig MX mx1.'.$test_domain,
	  'grep' => '5 mail.google.com.',
	},

	# Backup and restore the DNS feature for all domains
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_dns_subdomain ],
		      [ 'feature', 'dns' ],
		      [ 'dest', $test_backup_file ] ],
	},
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_subdomain ],
		      [ 'domain', $test_dns_subdomain ],
		      [ 'feature', 'dns' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Split the sub-domain into it's own zone
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'disable-subdomain' ] ],
	},

	# Validate the split
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'antigrep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Move the sub-domain back into the parent zone
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'enable-subdomain' ] ],
	},

	# Validate the move
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Rename the parent domain so that the sub-domain no longer matches
	{ 'command' => 'rename-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'new-domain', $test_rename_domain ] ],
	},

	# Check that the sub-domain is now separate
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'antigrep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_rename_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'user', $test_domain_user ] ],
	  'cleanup' => 1 },
	];

$dnssub_tests = [
	# Create a domain with DNS
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-domain with it's own owner that should share the DNS zone
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'desc', 'Test subdomain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ],
		      [ 'content' => 'Test home page' ],
		      [ 'any-dns-subdomain' ],
		      @create_args, ],
        },

	# Validate DNS sub-domain was created
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Add a record to both domains
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing1 A 1.2.3.4' ] ],
	},
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'add-record', 'testing2 A 1.2.3.4' ] ],
	},

	# Validate that they were created
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},
	{ 'command' => 'host -t A testing1.'.$test_domain.' '.$dnsserver,
	},
	{ 'command' => 'host -t A testing2.'.$test_dns_subdomain.' '.$dnsserver,
	},

	# Split the sub-domain into it's own zone
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'disable-subdomain' ] ],
	},

	# Validate the split
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'antigrep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Move the sub-domain back into the parent zone
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'enable-subdomain' ] ],
	},

	# Validate the move
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'Parent DNS virtual server: '.$test_domain ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_dns_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ] ],
	  'cleanup' => 1 },
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$dnssec_tests = [
	# Create a domain with DNS
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ 'mail' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Create a sub-domain with its one zone file
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'desc', 'Test subdomain' ],
		      [ 'dir' ], [ 'dns' ],
		      [ 'content' => 'Test home page' ],
		      [ 'parent' => $test_domain ],
		      [ 'separate-dns-subdomain' ],
		      @create_args, ],
        },

	# Enable DNSSEC for both
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_dns_subdomain ],
		      [ 'enable-dnssec' ] ],
	},

	# Validate everything
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'domain', $test_dns_subdomain ],
		      [ 'all-features' ] ],
	},

	# Check for DNSSEC records
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dnssec-records' ] ],
	  'grep' => [ 'NSEC', 'DS' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'dnssec-records' ] ],
	  'grep' => [ 'NSEC' ],
	},

	# Check that a DNS lookup shows it is enabled
	{ 'command' => 'dig '.$test_domain.' +dnssec',
	  'grep' => $test_domain.'\.\s+\d+\s+IN\s+RRSIG',
	},

	# Disable DNSSEC for both
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'domain', $test_dns_subdomain ],
		      [ 'disable-dnssec' ] ],
	},

	# Check DNSSEC records are gone
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dnssec-records' ] ],
	  'antigrep' => [ 'NSEC', 'DS' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'domain', $test_dns_subdomain ],
		      [ 'dnssec-records' ] ],
	  'antigrep' => [ 'NSEC' ],
	},

	# Check that a DNS lookup shows it is disabled
	{ 'command' => 'dig '.$test_domain.' +dnssec',
	  'antigrep' => $test_domain.'\.\s+\d+\s+IN\s+RRSIG',
	},

	# Cleanup the domains
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'user', $test_domain_user ] ],
	  'cleanup' => 1 },
	];

$googledns_tests = [
	# Create a domain using Google DNS
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      [ 'cloud-dns' => 'google' ],
		      [ 'content' => 'Test home page' ],
		      [ 'user' => $test_domain_user ],
		      @create_args, ],
        },

	# Validate all features
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_cloud_domain ],
		      [ 'all-features' ] ],
	},

	# Validate that it has regular records
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'www', 'mail' ],
	},

	# Add a DNS record
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'add-record', 'testing1 A 1.2.3.4' ] ],
	},

	# Validate that it was created
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'testing1' ],
	},

	# Create a sub-domain
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_subdomain ],
		      [ 'parent', $test_cloud_domain ],
		      [ 'desc', 'Test subdomain' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
        },

	# Validate that it's a DNS sub-domain
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_subdomain ] ],
	  'grep' => [ 'Parent DNS virtual server: '.$test_cloud_domain ],
	},

	# Validate that it has regular records
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_subdomain ] ],
	  'grep' => [ 'www', 'mail' ],
	},

	# Add a sub-domain record
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_cloud_subdomain ],
		      [ 'add-record', 'testing2 A 1.2.3.4' ] ],
	},

	# Validate that it was created
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Backup and restore both domains
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'domain', $test_cloud_subdomain ],
		      [ 'feature', 'dns' ],
		      [ 'dest', $test_backup_file ] ],
	},
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'domain', $test_cloud_subdomain ],
		      [ 'feature', 'dns' ],
		      [ 'source', $test_backup_file ] ],
	},

	# Re-check that expected records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_subdomain ] ],
	  'grep' => [ 'testing2' ],
	},

	# Delete the sub-domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_subdomain ] ],
	},

	# Validate that the record is gone from the parent
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'antigrep' => [ 'testing2' ],
	},

	# Disable and re-enable the DNS feature
	{ 'command' => 'disable-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ] ],
	},
	{ 'command' => 'enable-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ] ],
	},

	# Validate that the record stil exists
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'testing1' ],
	},

	# Move to local hosting
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'cloud-dns' => 'local' ] ],
	},

	# Validate that the record still exists
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'testing1' ],
	},

	# Move back to the cloud
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'cloud-dns' => 'google' ] ],
	},

	# Validate that the record still exists
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_domain ] ],
	  'grep' => [ 'testing1' ],
	},

	# Rename the domain
	{ 'command' => 'rename-domain.pl',
	  'args' => [ [ 'domain', $test_cloud_domain ],
		      [ 'new-domain', $test_cloud_rename_domain ] ],
	},

	# Validate that records still exist
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_cloud_rename_domain ] ],
	  'grep' => [ 'testing1' ],
	},

	# Validate all features after the rename
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_cloud_rename_domain ],
		      [ 'all-features' ] ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'user', $test_domain_user ] ],
	  'cleanup' => 1 },
	];

$route53_tests = &convert_to_dnscloud($googledns_tests, "route53");
$bunny_tests = &convert_to_dnscloud($googledns_tests, "bunny");

$htpasswd_tests = [
	# Create a domain with a website
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test web page' ],
		      @create_args, ],
	},

	# Test wget without protection
	{ 'command' => $wget_command.' http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Setup protected directory
	{ 'command' => 'virtualmin create-protected-directory',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Protection test' ],
		      [ 'path', $test_domain_html ] ],
	  'grep' => 'Added protection for '.$test_domain_html,
	},

	# Check the directory was created
	{ 'command' => 'virtualmin list-protected-directories',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dir-only' ] ],
	  'grep' => $test_domain_html,
	},

	# Test wget with protection, which should now fail
	{ 'command' => $wget_command.' http://'.$test_domain,
	  'fail' => 1,
	},

	# Add a user
	{ 'command' => 'virtualmin create-protected-user',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', $test_domain_html ],
		      [ 'user', 'testy' ],
		      [ 'pass', 'smeg' ] ],
	},

	# Check the user was created
	{ 'command' => 'virtualmin list-protected-users',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', $test_domain_html ],
		      [ 'name-only' ] ],
	  'grep' => 'testy',
	},

	# Test wget as the new user
	{ 'command' => $wget_command.' http://testy:smeg@'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Delete the user
	{ 'command' => 'virtualmin delete-protected-user',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', $test_domain_html ],
		      [ 'user', 'testy' ] ],
	},

	# Test wget as the user, which should fail now
	{ 'command' => $wget_command.' http://testy:smeg@'.$test_domain,
	  'fail' => 1,
	},

	# Delete the directory protection
	{ 'command' => 'virtualmin delete-protected-directory',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', $test_domain_html ] ],
	},

	# Test wget works again
	{ 'command' => $wget_command.' http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

$htpasswd_tests_extra = [
	# Create a domain with a website
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test web page' ],
		      @create_args, ],
	},

	# Test wget without protection
	{ 'command' => $wget_command.' http://'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Setup protected directory
	{ 'command' => 'virtualmin create-protected-directory',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Protection test' ],
		      [ 'path', $test_domain_html ] ],
	  'grep' => 'Added protection for '.$test_domain_html,
	},

	# Check the directory was created
	{ 'command' => 'virtualmin list-protected-directories',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dir-only' ] ],
	  'grep' => $test_domain_html,
	},

	# Test wget with protection, which should now fail
	{ 'command' => $wget_command.' http://'.$test_domain,
	  'fail' => 1,
	},

	# Create webserver extra user
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user_extra ],
		      [ 'pass', 'smeg' ],
		      [ 'webserver-dir', $test_domain_html ],
		      [ 'webserver-only' ] ],
	},

	# Check the user was created
	{ 'command' => 'virtualmin list-protected-users',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', $test_domain_html ],
		      [ 'name-only' ] ],
	  'grep' => $test_user_extra,
	},

	# Test wget as the new user
	{ 'command' => $wget_command.' http://'.&urlize($test_full_user_extra).':smeg@'.$test_domain,
	  'grep' => 'Test web page',
	},

	# Delete extra user
	{ 'command' => 'virtualmin delete-user',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user_extra ] ],
	},

	# Test wget as the user, which should fail now
	{ 'command' => $wget_command.' http://'.&urlize($test_full_user_extra).':smeg@'.$test_domain,
	  'fail' => 1,
	},

	# Get rid of the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1
        },
	];

$reset_tests = [
	# Create a domain with all the features
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ $ssl ], [ 'dns' ],
		      [ 'mail' ], [ 'webalizer' ], [ 'mysql' ], [ 'logrotate' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'spam' ], [ 'virus' ], [ 'webmin' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Switch PHP mode to fCGId
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'mode', 'fcgid' ] ],
	},

	# Create a redirect for /google
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/google' ],
		      [ 'redirect', 'http://www.google.com' ] ],
	},

	# Create a redirect for SSL only
	{ 'command' => 'create-redirect.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'path', '/ssl' ],
		      [ 'redirect', 'http://www.example.com' ],
		      [ 'https' ], ],
	},

	# Change PHP version on one directory
	{ 'command' => 'set-php-directory.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'dir', 'foo' ],
		      [ 'version', $max_php_version ] ],
	},

	# Add a bogus Apache directive
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-directive', 'Smeg spod' ] ],
	},

	# Reset the website feature
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ $web ] ],
	},

	# Validate to ensure that the config is now OK
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'feature', $web ],
		      [ 'feature', $ssl ], ],
	},

	# Check that the first redirect still exists
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '^/google',
		      'Destination: http://www.google.com',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths',
		      'Protocols: http https$', ],
	},

	# Check that the second SSL-only redirect still exists
	{ 'command' => 'list-redirects.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ],
		      [ 'path', '/ssl' ] ],
	  'grep' => [ '^/ssl',
		      'Destination: http://www.example.com',
		      'Type: Redirect',
		      'Sub-path handling: Keep sub-paths',
		      'Protocols: https$', ],
	},

	# Check that the PHP mode is correct
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'PHP execution mode: fcgid' ],
	},

	# Check for the custom PHP version
	{ 'command' => 'list-php-directories.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ '/foo$',
		      'PHP version: '.$max_php_version ],
	},

	# Check PHP execution
	{ 'command' => 'echo "<?php phpinfo(); ?>" >~'.
		       $test_domain_user.'/public_html/test.php',
	},
	{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
	  'grep' => 'PHP Version',
	},

	# Add a DNS record that will be lost
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'add-record', 'testing A 1.2.3.4' ] ],
	},

	# Remove a DNS record that will be re-created
	{ 'command' => 'modify-dns.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'remove-record', 'www A' ] ],
	},

	# Try a DNS reset that should fail
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'dns' ] ],
	  'fail' => 1,
	},

	# Try again, this time skipping warnings
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'skip-warnings' ],
		      [ 'dns' ] ],
	  'grep' => 'testing \\(A\\)',
	},

	# Check that the record is gone, and that a regular record is back
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'antigrep' => [ 'testing1' ],
	},
	{ 'command' => 'get-dns.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'www' ],
	},

	# Attempt a MySQL reset, which should be OK since there are no tables
	# or extra DBs yet
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'mysql' ] ],
	},

	# Create one table
	{ 'command' => 'mysql -u '.$mysql::mysql_login.' -p'.$mysql::mysql_pass.' '.$test_domain_db.' -e "create table foo (id int(4))"',
	},

	# MySQL reset should now fail
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'mysql' ] ],
	  'fail' => 1,
	},

	# Attempt a Postgres reset, which should be OK since there are no tables
	# or extra DBs yet
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'postgres' ] ],
	},

	# Add a new Postgres DB to block the reset
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'postgres' ],
		      [ 'name', $test_domain_user.'_extra2' ] ],
	},

	# Postgres reset should now fail
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'postgres' ] ],
	  'fail' => 1,
	},

	# Break the Unix user's password
	{ 'command' => 'echo pog | passwd --stdin '.$test_domain_user,
	},

	# Check FTP login fails
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'grep' => 'Login incorrect',
	  'ignorefail' => 1,
	},

	# Reset the Unix user
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'unix' ] ],
	},

	# Check FTP login works now
	{ 'command' => $wget_command.' --inet4 '.
		       'ftp://'.$test_domain_user.':smeg@localhost/',
	  'antigrep' => 'Login incorrect',
	},

	# Validate all features one final time
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Switch PHP mode to FPM
	{ 'command' => 'modify-web.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'mode', 'fpm' ] ],
	},

	# Reset the website feature again
	{ 'command' => 'reset-feature.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ $web ] ],
	},

	# Validate to ensure that the config is now OK
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'feature', $web ],
		      [ 'feature', $ssl ], ],
	},

	# Check that the PHP mode is correct
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'multiline' ],
		      [ 'domain', $test_domain ] ],
	  'grep' => [ 'PHP execution mode: fpm' ],
	},

	# Check PHP execution again
	{ 'command' => $wget_command.'http://'.$test_domain.'/test.php',
	  'grep' => 'PHP Version',
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$compression_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Backup to a temp file in ZIP format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_zip_backup_file ],
		      [ 'compression', 'zip' ] ],
	},

	# Check that it's actually a ZIP
	{ 'command' => 'file '.$test_zip_backup_file,
	  'grep' => ['Zip archive data'],
	},

	# Backup to a temp file in tar.gz format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ],
		      [ 'compression', 'gzip' ] ],
	},

	# Check that it's actually a tar.gz
	{ 'command' => 'file '.$test_backup_file,
	  'grep' => ['gzip compressed data'],
	},

	# Backup to a temp file in tar format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_tar_backup_file ],
		      [ 'compression', 'tar' ] ],
	},

	# Check that it's actually a tar
	{ 'command' => 'file '.$test_tar_backup_file,
	  'grep' => ['tar archive'],
	},

	# Backup to a temp file in tar.bz2 format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_bzip2_backup_file ],
		      [ 'compression', 'bzip2' ] ],
	},

	# Check that it's actually a tar.bz2
	{ 'command' => 'file '.$test_bzip2_backup_file,
	  'grep' => ['bzip2 compressed data'],
	},

	# Backup to a temp file in tar.zst format, if zstd is installed
	&has_command("zstd") ? (
		{ 'command' => 'backup-domain.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'all-features' ],
			      [ 'dest', $test_zstd_backup_file ],
			      [ 'compression', 'zstd' ] ],
		},

		# Check that it's actually a tar.zst
		{ 'command' => 'zstd -l '.$test_zstd_backup_file,
		  'grep' => ['Frames'],
		},

		# Remove the .info and .dom files, so that the restore has to read the
		# archive itself to find its contents
		{ 'command' => 'rm -f '.$test_zstd_backup_file.'.info '.
				      $test_zstd_backup_file.'.dom',
		},

		# Delete web page
		{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
		},

		# Restore from the tar.zst
		{ 'command' => 'restore-domain.pl',
		  'args' => [ [ 'domain', $test_domain ],
			      [ 'all-features' ],
			      [ 'source', $test_zstd_backup_file ] ],
		},

		# Test HTTP get on restored file
		{ 'command' => $wget_command.'http://'.$test_domain,
		  'grep' => 'Test home page',
		  'quiet' => 1,
		},
	) : ( ),

	# Backup to a ZIP file, but without specifying a compression format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_zip_backup_file ] ],
	},

	# Check that it's actually a ZIP
	{ 'command' => 'file '.$test_zip_backup_file,
	  'grep' => ['Zip archive data'],
	},

	# Delete web page
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Restore from the ZIP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_zip_backup_file ] ],
	},

	# Test HTTP get on restored file
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Backup to a directory in ZIP format
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'dest', $test_backup_dir ],
		      [ 'compression', 'zip' ] ],
	},

	# Check that it's actually a ZIP
	{ 'command' => 'file '.$test_backup_dir.'/'.$test_domain.'.zip',
	  'grep' => ['Zip archive data'],
	},

	# Delete web page
	{ 'command' => 'rm -f ~'.$test_domain_user.'/public_html/index.*',
	},

	# Restore from the ZIP
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Test HTTP get on restored file
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	  'quiet' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$parallel_backup_tests = [
	# Create a parent domain to be backed up
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Cleanup backup destinations
	{ 'command' => 'rm -rf '.$test_backup_dir },
	{ 'command' => 'rm -rf '.$test_backup_dir2 },

	# Backup to a temp dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'mkdir' ],
		      [ 'dest', $test_backup_dir ] ],
	  'background' => 1,
	},

	# Backup to another temp dir
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'newformat' ],
		      [ 'mkdir' ],
		      [ 'dest', $test_backup_dir2 ] ],
	  'background' => 2,
	},

	# Wait for background processes to complete
	{ 'wait' => [ 1, 2 ] },

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls -l '.$test_backup_dir.'/'.$test_domain.'.tar.gz.dom' },

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_dir2.'/'.$test_domain.'.tar.gz' },
	{ 'command' => 'ls -l '.$test_backup_dir2.'/'.$test_domain.'.tar.gz.info' },
	{ 'command' => 'ls -l '.$test_backup_dir2.'/'.$test_domain.'.tar.gz.dom' },

	# Make sure both were logged
	{ 'command' => 'list-backup-logs.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'start', -1 ],
		      [ 'multiline' ] ],
	  'grep' => [ 'Domains: '.$test_domain,
		      'Final status: OK',
		      'Destination: '.$test_backup_dir,
		      'Destination: '.$test_backup_dir2 ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore from backup 1
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir ] ],
	},

	# Delete the domain, in preparation for re-creation
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	},

	# Restore from backup 2
	{ 'command' => 'restore-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'source', $test_backup_dir2 ] ],
	},

	# Cleanup backup destination
	{ 'command' => 'rm -f '.$test_backup_file },
	{ 'command' => 'rm -f '.$test_backup_file.'.info' },
	{ 'command' => 'rm -f '.$test_backup_file.'.dom' },

	# Backup to a temp file
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	  'background' => 1,
	},

	# Backup to the same temp file, which should fail
	{ 'command' => 'backup-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'all-features' ],
		      [ 'dest', $test_backup_file ] ],
	  'background' => 2,
	  'sleep' => 1,
	},

	# Wait for background processes to complete
	{ 'wait' => [ 2 ],
	  'fail' => 1 },
	{ 'wait' => [ 1 ] },

	# Make sure the file and meta-files exist
	{ 'command' => 'ls -l '.$test_backup_file },
	{ 'command' => 'ls -l '.$test_backup_file.'.info' },
	{ 'command' => 'ls -l '.$test_backup_file.'.dom' },

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$transfer_tests = [
	# Create a parent domain to be transferred
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ], [ 'spam' ], [ 'virus' ],
		      $config{'postgres'} ? ( [ 'postgres' ] ) : ( ),
		      [ 'webmin' ], [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain being backed up
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add an allowed database host
	{ 'command' => 'modify-database-hosts.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'add-host', '1.2.3.4' ] ],
	},

	# Create a sub-server to be included
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_subdomain ],
		      [ 'parent', $test_domain ],
		      [ 'prefix', 'example2' ],
		      [ 'desc', 'Test sub-domain' ],
		      [ 'dir' ], [ $web ], [ 'logrotate' ], [ 'dns' ],
		      [ 'mail' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, with a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain1 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain with dir' ],
		      [ 'dir' ], [ $web ], [ 'dns' ], [ 'mail' ],
		      @create_args, ],
	},

	# Create an alias domain to be included, without a dir
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_parallel_domain2 ],
		      [ 'alias', $test_domain ],
		      [ 'desc', 'Test alias domain without dir' ],
		      [ $web ], [ 'dns' ],
		      @create_args, ],
	},

	# Test that everything works initially
	@post_restore_tests,

	# Transfer locally
	{ 'command' => 'transfer-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '127.0.0.1' ],
		      [ 'webmin' ],
		      [ 'pass', $webmin_pass ],
		      [ 'overwrite' ] ],
	},

	# Test that everything still works
	@post_restore_tests,

	# Transfer locally
	{ 'command' => 'transfer-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'host', '127.0.0.1' ],
		      [ 'webmin' ],
		      [ 'pass', $webmin_pass ],
		      [ 'overwrite' ],
		      [ 'delete' ] ],
	},

	# Test that everything still works
	@post_restore_tests,

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];
if (!$webmin_pass) {
	$transfer_tests = [ { 'command' => 'echo Missing user or password ; false' } ];
	}


$xml_tests = [
	# Create a domain to run API commands on
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ 'dns' ], [ $web ], [ 'mail' ],
		      [ 'mysql' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Add a user to the domain to list
	{ 'command' => 'create-user.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'user', $test_user ],
		      [ 'pass', 'smeg' ],
		      [ 'desc', 'Test user' ],
		      [ 'quota', 777*1024 ] ],
	},

	# Add an extra database to list
	{ 'command' => 'create-database.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'type', 'mysql' ],
		      [ 'name', $test_domain_db.'_extra' ] ],
	},

	# Add a test alias
	{ 'command' => 'create-alias.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'from', $test_alias ],
		      [ 'to', 'nobody@webmin.com' ],
		      [ 'to', 'nobody@virtualmin.com' ] ],
	},

	# List the domain in XML mode
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'xml' ] ],
	  'grep' => [ '<data name="'.$test_domain.'">',
		      '<username>'.$test_domain_user.'</username>',
		      '<features>unix dir dns mail '.$web.' logrotate mysql</features>',
		    ],
	},

	# List the domain in JSON mode
	{ 'command' => 'list-domains.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'json' ] ],
	  'grep' => [ '"name" : "'.$test_domain.'"',
		      '"username"\\s+:\\s+\\[\\s+"'.$test_domain_user.'"\\s+\]',
		      '"features"\\s+:\\s+\\[\\s+"unix dir dns mail '.$web.' logrotate mysql"\\s+\]',
		    ],
	  'grepall' => 1,
	},

	# List the users in XML mode
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'xml' ] ],
	  'grep' => [ '<data name="'.$test_full_user.'">',
		      '<domain>'.$test_domain.'</domain>',
		      '<real_name>Test user</real_name>',
		      '<user>'.$test_user.'</user>',
		      '<home_byte_quota>'.(777*1024*&quota_bsize("home")).
			'</home_byte_quota>',
		    ],
	},

	# List the users in JSON mode
	{ 'command' => 'list-users.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'json' ] ],
	  'grep' => [ '"name" : "'.$test_full_user.'"',
		      '"domain"\\s+:\\s+\\[\\s+"'.$test_domain.'"\\s+\]',
		      '"real_name"\\s+:\\s+\\[\\s+"Test user"\\s+\]',
		      '"user"\\s+:\\s+\\[\\s+"'.$test_user.'"\\s+\]',
		      '"home_byte_quota"\\s+:\\s+\\[\\s+"'.(777*1024*&quota_bsize("home")).'"\\s+\]',
		    ],
	  'grepall' => 1,
	},

	# List the aliases in XML mode
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'xml' ] ],
	  'grep' => [ '<data name="'.$test_alias.'@'.$test_domain.'">',
		      '<to>nobody@webmin.com</to>',
		      '<to>nobody@virtualmin.com</to>',
		    ],
	},

	# List the aliases in JSON
	{ 'command' => 'list-aliases.pl',
	  'args' => [ [ 'domain', $test_domain ],
                      [ 'json' ] ],
	  'grep' => [ '"name"\\s+:\\s+"'.$test_alias.'@'.$test_domain.'"',
		      '"to"\\s+:\\s+\\[\\s+"nobody@webmin.com",\\s+"nobody@virtualmin.com"\\s+\\]',
		    ],
	  'grepall' => 1,
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$assoc_tests = [
	# Create a domain with a website and SSL
	{ 'command' => 'create-domain.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'desc', 'Test domain' ],
		      [ 'pass', 'smeg' ],
		      [ 'dir' ], [ 'unix' ], [ $web ], [ 'dns' ], [ $ssl ],
		      [ 'logrotate' ],
		      [ 'content' => 'Test home page' ],
		      @create_args, ],
        },

	# Generate a new self-signed cert
	{ 'command' => 'generate-cert.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'self' ],
		      [ 'size', 2048 ],
		      [ 'days', 365 ],
		      [ 'cn', $test_domain ],
		      [ 'c', 'US' ],
		      [ 'st', 'California' ],
		      [ 'l', 'Santa Clara' ],
		      [ 'o', 'Virtualmin' ],
		      [ 'ou', 'Testing' ],
		      [ 'email', 'example@'.$test_domain ] ],
	},

	# Disassociate the website and SSL
	{ 'command' => 'disable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'disassociate' ],
		      [ $ssl ],
		      [ $web ] ],
	},

	# Make sure validation passes
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Make sure the website still works
	{ 'command' => $wget_command.'http://'.$test_domain,
	  'grep' => 'Test home page',
	},
	{ 'command' => $wget_command.'https://'.$test_domain,
	  'grep' => 'Test home page',
	},

	# Re-associate the features, with validation
	{ 'command' => 'enable-feature.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'associate' ],
		      [ 'validate' ],
		      [ $web ],
		      [ $ssl ] ],
	},

	# Make sure validation passes
	{ 'command' => 'validate-domains.pl',
	  'args' => [ [ 'domain' => $test_domain ],
		      [ 'all-features' ] ],
	},

	# Make sure the SSL cert is valid
	{ 'command' => 'get-ssl.pl',
	  'args' => [ [ 'domain', $test_domain ],
		      [ 'multiline' ] ],
	  'grep' => [ 'cn: '.$test_domain, 'o: Virtualmin' ],
	},

	# Cleanup the domain
	{ 'command' => 'delete-domain.pl',
	  'args' => [ [ 'domain', $test_domain ] ],
	  'cleanup' => 1 },
	];

$alltests = { '_config' => $_config_tests,
	      'domains' => $domains_tests,
	      'hashpass' => $hashpass_tests,
	      'disable' => $disable_tests,
	      'web' => $web_tests,
	      'mailbox' => $mailbox_tests,
	      'sshuser' => $sshuser_tests,
	      'alias' => $alias_tests,
	      'atalias' => $atalias_tests,
	      'aliasdom' => $aliasdom_tests,
	      'reseller' => $reseller_tests,
	      'script' => $script_tests,
	      'gplscript' => $gplscript_tests,
	      'fpmscript' => $fpmscript_tests,
	      'database' => $database_tests,
	      'proxy' => $proxy_tests,
	      'migrate' => $migrate_tests,
	      'move' => $move_tests,
	      'movealias' => $movealias_tests,
	      'backup' => $backup_tests,
	      'enc_backup' => $enc_backup_tests,
	      'mysqlbackup' => $mysqlbackup_tests,
	      'mysqlcharset' => $mysqlcharset_tests,
	      'enc_mysqlbackup' => $enc_mysqlbackup_tests,
	      'postgresbackup' => $postgresbackup_tests,
	      'enc_postgresbackup' => $enc_postgresbackup_tests,
	      'multibackup' => $multibackup_tests,
	      'enc_multibackup' => $enc_multibackup_tests,
	      'splitbackup' => $splitbackup_tests,
	      'enc_splitbackup' => $enc_splitbackup_tests,
	      'remotebackup' => $remotebackup_tests,
	      'enc_remotebackup' => $enc_remotebackup_tests,
	      's3backup' => $s3backup_tests,
	      'enc_s3backup' => $enc_s3backup_tests,
	      'gcsbackup' => $gcsbackup_tests,
	      'enc_gcsbackup' => $enc_gcsbackup_tests,
	      'dropboxbackup' => $dropboxbackup_tests,
	      'enc_dropboxbackup' => $enc_dropboxbackup_tests,
	      'azurebackup' => $azurebackup_tests,
	      'enc_azurebackup' => $enc_azurebackup_tests,
	      'drivebackup' => $drivebackup_tests,
	      'enc_drivebackup' => $enc_drivebackup_tests,
	      'bbbackup' => $bbbackup_tests,
	      'enc_bbbackup' => $enc_bbbackup_tests,
	      'rsbackup' => $rsbackup_tests,
	      'enc_rsbackup' => $enc_rsbackup_tests,
	      'configbackup' => $configbackup_tests,
	      'enc_configbackup' => $enc_configbackup_tests,
	      'webminbackup' => $webminbackup_tests,
	      'enc_webminbackup' => $enc_webminbackup_tests,
	      'ipbackup' => $ipbackup_tests,
	      'purge' => $purge_tests,
	      'differential' => $differential_tests,
	      'enc_differential' => $enc_differential_tests,
	      'mailautoconfig' => $mailautoconfig_tests,
              'mail' => $mail_tests,
              'atmail' => $atmail_tests,
              'aliasmail' => $aliasmail_tests,
	      'prepost' => $prepost_tests,
	      'webmin' => $webmin_tests,
	      'remote' => $remote_tests,
	      'ssl' => $ssl_tests,
	      'nossl' => $nossl_tests,
	      'letsencrypt' => $letsencrypt_tests,
	      'sslserv' => $sslserv_tests,
	      'shared' => $shared_tests,
	      'wildcard' => $wildcard_tests,
	      'parallel' => $parallel_tests,
	      'plans' => $plans_tests,
	      'plugin' => $plugin_tests,
	      'ip6' => $ip6_tests,
	      'noip4' => $noip4_tests,
	      'nginxlisten' => $nginxlisten_tests,
	      'cgitemplate' => $cgitemplate_tests,
	      'webrename' => $webrename_tests,
	      'rename' => $rename_tests,
	      'bw' => $bw_tests,
	      'lastlogin' => $lastlogin_tests,
	      'quota' => $quota_tests,
	      'btrfsquota' => $btrfsquota_tests,
	      'btrfsmigrate' => $btrfsmigrate_tests,
	      'overlap' => $overlap_tests,
	      'redirect' => $redirect_tests,
	      'admin' => $admin_tests,
	      'clone' => $clone_tests,
	      'apacheclone' => $apacheclone_tests,
	      'clonesub' => $clonesub_tests,
	      's3' => $s3_tests,
	      's3_eu' => $s3_eu_tests,
	      'exclude' => $exclude_tests,
	      'rs' => $rs_tests,
	      'jail' => $jail_tests,
	      'dns' => $dns_tests,
	      'dnssec' => $dnssec_tests,
	      'dnssub' => $dnssub_tests,
	      'googledns' => $googledns_tests,
	      'route53' => $route53_tests,
	      'bunny' => $bunny_tests,
	      'htpasswd' => $htpasswd_tests,
	      'htpasswd_extra' => $htpasswd_tests_extra,
	      'reset' => $reset_tests,
	      'compression' => $compression_tests,
	      'allscript' => $allscript_tests,
	      'parallel_backup' => $parallel_backup_tests,
	      'transfer' => $transfer_tests,
	      'scheduled' => $scheduled_tests,
	      'xml' => $xml_tests,
	      'assoc' => $assoc_tests,
	      'owner' => $owner_tests,
	      'ownerremote' => $ownerremote_tests,
	    };
if (!$virtualmin_pro) {
	# Some tests don't work on GPL
	delete($alltests->{'admin'});
	delete($alltests->{'reseller'});
	delete($alltests->{'proxy'});
	delete($alltests->{'script'});
	}
# Find tests to run
if (!@tests) {
	@tests = sort { $a cmp $b }
		      grep { !$skip_by_default{$_} } (keys %$alltests);
	}
else {
	for($i=0; $i<@tests; $i++) {
		@match = grep { /^$tests[$i]$/ } (keys %$alltests);
		@match || die "No test named or matching $tests[$i]";
		splice(@tests, $i, 1, @match);
		}
	@tests = sort { $a cmp $b } @tests;
	}
@tests = grep { &indexof($_, @skips) < 0 } @tests;

# Just show tests that would be run
if ($list_tests) {
	foreach my $t (@tests) {
		print $t,"\n";
		}
	exit(0);
	}

# Run selected tests
$total_failed = 0;
@failed_tests = ( );
@press = grep { $_->{'status'} } &get_startstop_links();
TESTS: foreach $tt (@tests) {
	next if ($done_test{$tt}++);

	# Cleanup backups first
	&unlink_file($test_backup_file);
	&unlink_file($test_differential_backup_file);
	&unlink_file($test_backup_dir);
	system("mkdir -p $test_backup_dir");
	&unlink_file($test_backup_dir2);
	system("mkdir -p $test_backup_dir2");

	print "Running $tt tests ..\n";
	@tts = @{$alltests->{$tt}};
	$allok = 1;
	$count = 0;
	$failed = 0;
	$total = 0;
	my $i = 0;
	foreach $t (@tts) {
		$t->{'index'} = $i++;
		}
	if ($migrate) {
		# Limit migration tests to one type
		@tts = grep { !$_->{'migrate'} ||
			      $_->{'migrate'} eq $migrate } @tts;
		}
	$lastt = undef;
	foreach $t (@tts) {
		next if ($no_cleanup == 2 && $t->{'cleanup'});
		$lastt = $t;
		$total++;
		$ok = &run_test($t);
		if (!$ok) {
			$allok = 0;
			$failed++;
			if (!$t->{'continuefail'}) {
				last;
				}
			}
		$count++;
		}
	if (!$allok && ($count || $lastt->{'always_cleanup'}) && !$no_cleanup) {
		# Run cleanups
		@cleaners = grep { $_->{'cleanup'} &&
				    $_->{'index'} >= $lastt->{'index'} } @tts;
		foreach $cleaner (@cleaners) {
			if ($cleaner ne $lastt) {
				$total++;
				&run_test($cleaner);
				}
			}
		}
	$skip = @tts - $total;
	print ".. $count OK, $failed FAILED, $skip SKIPPED\n\n";
	$total_failed += $failed;
	if ($failed) {
		push(@failed_tests, $tt);
		}

	# Fail hard if the test broke any servers
	foreach my $ss (&get_startstop_links()) {
		my ($oldss) = grep { $ss->{'feature'} eq $_->{'feature'} &&
				     $ss->{'id'} eq $_->{'id'} } @press;
		if (!$ss->{'status'} && $oldss) {
			print "ABORT: $ss->{'name'} no longer running!\n";
			if (!$failed) {
				push(@failed_tests, $tt);
				}
			last TESTS;
			}
		}
	}

if ($total_failed) {
	print "!!!!!!!!!!!!! $total_failed TESTS FAILED !!!!!!!!!!!!!!\n";
	print "!!!!!!!!!!!!! FAILURES : ",join(" ", @failed_tests,),"\n";
	}
exit($total_failed);

# owner_remote_api_command(query-string)
# Returns a bounded remote API request authenticated as the test domain owner.
sub owner_remote_api_command
{
my ($query) = @_;
return $owner_webmin_wget_command.'--tries=1 --timeout=30 '.
	"'${webmin_proto}://localhost:${webmin_port}".
	"/virtual-server/remote.cgi?$query'";
}

sub run_test
{
my ($t) = @_;
if ($t->{'wait'}) {
	# Wait for a background process to exit
	my @waits = ref($t->{'wait'}) ? @{$t->{'wait'}} : ( $t->{'wait'} );
	my $ok = 1;
	foreach my $w (@waits) {
		print "    Waiting for background process $w ..\n";
		my $pid = $backgrounds{$w};
		if (!$pid) {
			print "    .. already exited, or never started!\n";
			$ok = 0;
			}
		waitpid($pid, 0);
		if ($t->{'ignorefail'}) {
			print "    .. PID $pid status ignored\n";
			}
		elsif ($?) {
			if ($t->{'fail'}) {
				print "    .. PID $pid successfully failed\n";
				}
			else {
				print "    .. PID $pid failed : $?\n";
				$ok = 0;
				}
			}
		else {
			if ($t->{'fail'}) {
				print "    .. PID $pid failed to fail\n";
				$ok = 0;
				}
			else {
				print "    .. PID $pid done\n";
				}
			}
		delete($backgrounds{$w});
		}
	return $ok;
	}
elsif ($t->{'background'}) {
	# Run a test, but in the background
	print "    Backgrounding test ..\n";
	my $pid = fork();
	if ($pid < 0) {
		print "    .. fork failed : $!\n";
		return 0;
		}
	if (!$pid) {
		my $rv = &run_test_command($t);
		exit($rv ? 0 : 1);
		}
	$backgrounds{$t->{'background'}} = $pid;
	print "    .. backgrounded as $pid\n";
	return 1;
	}
else {
	# Run a regular test command
	return &run_test_command($t);
	}
}

sub run_test_command
{
my ($t) = @_;
my $cmd = $t->{'command'};
foreach my $a (@{$t->{'args'}}) {
	my ($flag, @vals) = @$a;
	$cmd .= " --".$flag;
	foreach my $v (@vals) {
		if ($v =~ /\s/ || $v eq '') {
			$cmd .= " '".$v."'";
			}
		else {
			$cmd .= " ".$v;
			}
		}
	}
foreach my $e (keys %{$t->{'envs'}}) {
	$cmd = $e."=".quotemeta($t->{'envs'}->{$e})." ".$cmd;
	}
if ($cmd =~ /^wget/) {
	# Wget needs to write to current dir sometimes
	$cmd = "cd / ; $cmd";
	}
if ($t->{'user'}) {
	$cmd = &command_as_user($t->{'user'}, 0, $cmd);
	}
# Use a short label when supplied for a test command
my $label = $t->{'label'} || $cmd;
print "    Running $label ..\n";
sleep($t->{'sleep'});
if ($gconfig{'os_type'} !~ /-linux$/ && &has_command("bash")) {
	# Force use of bash
	$cmd = "bash -c ".quotemeta($cmd);
	}
my $to = $t->{'timeout'} || $timeout;
my ($out, $timed_out) = &backquote_with_timeout(
				"($cmd) 2>&1 </dev/null", $to);
my @lout = split(/\r?\n/, $out);
my $shortout = $out;
if (length($shortout) > $max_output) {
	$shortout = substr($shortout, 0, $max_output);
	$shortout .= "\n" if ($shortout !~ /\n$/);
	$shortout .= "(Plus ".(length($out) - $max_output)." more bytes...)\n";
	}
if (!$t->{'ignorefail'}) {
	if ($timed_out || ($? && !$t->{'fail'}) || (!$? && $t->{'fail'})) {
		print $shortout if ($output || !$t->{'quiet'});
		if ($timed_out) {
			print "    .. timeout after $to seconds\n";
			}
		elsif ($t->{'fail'}) {
			print "    .. failed to fail\n";
			}
		else {
			print "    .. failed : $?\n";
			}
		print "    .. $t->{'failmsg'}\n" if ($t->{'failmsg'});
		return 0;
		}
	}
if ($t->{'grep'}) {
	# One line must match all regexps
	my @greps = ref($t->{'grep'}) ? @{$t->{'grep'}} : ( $t->{'grep'} );
	foreach my $grep (@greps) {
		$grep = &substitute_template($grep, \%saved_vars);
		my $match = 0;
		if ($t->{'grepall'}) {
			$match = ($out =~ /$grep/);
			}
		else {
			foreach my $l (split(/\r?\n/, $out)) {
				if ($l =~ /$grep/) {
					$match = 1;
					}
				}
			}
		if (!$match) {
			print $shortout if ($output || !$t->{'quiet'});
			print "    .. no match on $grep\n";
			print "    .. $t->{'failmsg'}\n" if ($t->{'failmsg'});
			return 0;
			}
		}
	}
if ($t->{'antigrep'}) {
	# No line must match all regexps
	my @greps = ref($t->{'antigrep'}) ? @{$t->{'antigrep'}}
					     : ( $t->{'antigrep'} );
	foreach my $grep (@greps) {
		$grep = &substitute_template($grep, \%saved_vars);
		my $match = 0;
		foreach my $l (split(/\r?\n/, $out)) {
			if ($l =~ /$grep/) {
				$match = 1;
				}
			}
		if ($match) {
			print $shortout if ($output || !$t->{'quiet'});
			print "    .. unexpected match on $grep\n";
			print "    .. $t->{'failmsg'}\n" if ($t->{'failmsg'});
			return 0;
			}
		}
	}
print $shortout if ($output);
if ($t->{'save'}) {
	# Save output to variable
	$out =~ s/^\s*//;
	$out =~ s/\s*$//;
	$ENV{$t->{'save'}} = $out;
	$saved_vars{$t->{'save'}} = $out;
	print "    .. saved $t->{'save'} value $out\n";
	}
print $t->{'fail'} ?             "    .. successfully failed\n" :
      $t->{'ignorefail'} && $? ? "    .. failed but ignored\n" :
		                 "    .. success\n";
return 1;
}

sub usage
{
print "$_[0]\n\n" if ($_[0]);
my $mig = join("|", @migration_types);
print "Runs some or all Virtualmin functional tests.\n";
print "\n";
print "usage: functional-tests.pl [--domain test.domain]\n";
print "                           [--test type]*\n";
print "                           [--skip-test type]*\n";
print "                           [--no-cleanup | --skip-cleanup]\n";
print "                           [--output]\n";
print "                           [--max-output bytes]\n";
print "                           [--timeout seconds]\n";
print "                           [--migrate $mig]\n";
print "                           [--user webmin-login --pass password]\n";
print "                           [--letsencrypt-domain test.domain.com]\n";
print "                           [--letsencrypt-address ip]\n";
print "                           [--script name]*\n";
exit(1);
}

# postgresql_login_commands(user, pass, db, home, failmode, [sql])
# Returns test commands to test a login to PostgreSQL
sub postgresql_login_commands
{
my ($user, $pass, $db, $home, $failmode, $sql) = @_;
return (
	# Create a .pgpass file for the user
	{ 'command' => 'echo "*:*:*:'.$user.':'.$pass.'" > '.
		       $home.'/.pgpass',
	},
	{ 'command' => 'chown '.$user.' '.$home.'/.pgpass',
	},
	{ 'command' => 'chmod 600 '.$home.'/.pgpass',
	},

	# Check PostgreSQL login
	{ 'command' => 'su - '.$user.' -c '.
		quotemeta('psql -U '.$user.' '.
			  '-c "'.($sql || 'select 666').'" '.$db),
	  $sql ? ( ) : $failmode ? ( 'antigrep' => 666 ) : ( 'grep' => 666 ),
	  'ignorefail' => $failmode,
	},
	);
}

# convert_to_encrypted(&tests)
# Returns a list of tests with backup and restore commands modified to use
# a key
sub convert_to_encrypted
{
my ($tests) = @_;
if (!defined(&list_backup_keys)) {
	return [ ];
	}
my ($key) = &list_backup_keys();
if (!$key) {
	return [ { 'command' => 'echo No backup encryption keys defined ; false ' } ];
	}
my $rv = [ ];
foreach my $t (@$tests) {
	my $nt = { %$t };
	if ($nt->{'command'} eq 'backup-domain.pl' ||
	    $nt->{'command'} eq 'restore-domain.pl') {
		$nt->{'args'} = [ @{$nt->{'args'}},
				  [ 'key' => $key->{'id'} ] ];
		}
	push(@$rv, $nt);
	}
return $rv;
}

# convert_to_dnscloud(&tests, cloud)
sub convert_to_dnscloud
{
my ($tests, $cloud) = @_;
my $rv = [ ];
foreach my $t (@$tests) {
        my $nt = { %$t };
	my @a;
	foreach my $a (@{$nt->{'args'}}) {
		if ($a->[0] eq 'cloud-dns' && $a->[1] ne 'local') {
			push(@a, [ $a->[0], $cloud ]);
			}
		else {
			push(@a, $a);
			}
		}
	$nt->{'args'} = \@a;
	push(@$rv, $nt);
	}
return $rv;
}

# convert_to_location(&tests, location)
# Returns a list of tests with bucket creation commands modified to use the
# EU S3 location
sub convert_to_location
{
my ($tests, $location) = @_;
my $rv = [ ];
foreach my $t (@$tests) {
	my $nt = { %$t };
	my @na;
	foreach my $a (@{$t->{'args'}}) {
		push(@na, [ @$a ]);
		}
	$nt->{'args'} = \@na;
	if ($nt->{'command'} eq 'create-s3-bucket.pl') {
		push(@{$nt->{'args'}}, [ 'location' => $location ]);
		}
	foreach my $a (@{$nt->{'args'}}) {
		if ($a->[0] eq 'bucket') {
			$a->[1] .= "-".lc($location);
			}
		}
	push(@$rv, $nt);
	}
return $rv;
}

# convert_to_atmail(&tests)
# Change any domain creation calls to use @-format usernames
sub convert_to_atmail
{
my ($tests) = @_;
my $rv = [ ];
foreach my $t (@$tests) {
	my $nt = { %$t };
	my @nargs;
	if ($nt->{'command'} eq 'create-domain.pl') {
		push(@nargs, [ 'append-style' => 'username@domain' ]);
		}
	$nt->{'command'} =~ s/\Q$test_full_user\E/$test_full_atuser/g;
	foreach my $a (@{$nt->{'args'}}) {
		my $na = [ @$a ];
		if ($na->[1] eq $test_full_user) {
			$na->[1] = $test_full_atuser;
			}
		push(@nargs, $na);
		}
	$nt->{'command'} =~ s/\~\Q$test_full_user\E/~$test_full_atuser/g;
	$nt->{'args'} = \@nargs;
	push(@$rv, $nt);
	}
return $rv;
}
