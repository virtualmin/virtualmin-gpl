sub require_mysql
{
return if ($require_mysql++);
$mysql::use_global_login = 1;
&foreign_require("mysql");
if (!$mysql::config{'login'}) {
	$mysql::config{'login'} = 'root';
	$mysql::mysql_login ||= 'root';
	$mysql::authstr = &mysql::make_authstr();
	}
%mconfig = &foreign_config("mysql");
$mysql_user_size = $config{'mysql_user_size'} || 32;

# Only probe a server when the MySQL feature is enabled
$mysql_user_size = &get_mysql_user_size() if ($config{'mysql'});
}

# get_mysql_user_size()
# Returns the maximum MySQL user name length, cached by server version
sub get_mysql_user_size
{
my $mapfile = "$module_config_directory/mysql-family-user-size-map";
my %sizemap;
my $have_map = &read_file($mapfile, \%sizemap);
my $verkey;
my $vererr;
eval {
	local $main::error_must_die = 1;
	($verkey, undef, $vererr) = &get_dom_remote_mysql_version();
	};
my $evalerr = $@;
&error_stderr("Failed to get MySQL/MariaDB version for user size map : ".
	      ($evalerr || $vererr)) if ($evalerr || $vererr);
$verkey = undef if ($evalerr || !defined($verkey) || $verkey eq "" ||
		    $verkey eq "-1");
my $size;
my $known;
if ($have_map && $verkey && $sizemap{$verkey} =~ /^\d+$/) {
	$size = $sizemap{$verkey};
	$known = 1;
	}
else {
	$size = &detect_mysql_user_size();
	if ($size) {
		$known = 1;
		if ($verkey) {
			$sizemap{$verkey} = $size;
			my $locked = &lock_file($mapfile);
			&write_file($mapfile, \%sizemap, "=");
			&unlock_file($mapfile) if ($locked);
			}
		}
	}
if ($known && $config{'mysql_user_size'} ne $size) {
	&save_module_config_keys({ 'mysql_user_size' => $size });
	}
return $size || $config{'mysql_user_size'} || 32;
}

# detect_mysql_user_size()
# Detects the maximum MySQL user name length from the mysql.user table
sub detect_mysql_user_size
{
my $size;
eval {
	local $main::error_must_die = 1;
	my @str = &mysql::table_structure($mysql::master_db, "user");
	my ($ufield) = grep { lc($_->{'field'}) eq 'user' } @str;
	$size = $ufield && $ufield->{'type'} =~ /\((\d+)\)/ ? $1 : undef;
	};
&error_stderr("Failed to detect MySQL/MariaDB user name length : $@") if ($@);
return $size;
}

sub check_module_mysql
{
return &foreign_available("mysql");
}

# check_depends_mysql(&dom)
# Ensure that a sub-server has a parent server with MySQL enabled
sub check_depends_mysql
{
return undef if (!$_[0]->{'parent'});
my $parent = &get_domain($_[0]->{'parent'});
return $text{'setup_edepmysql'} if (!$parent->{'mysql'});
return undef;
}

# check_anti_depends_mysql(&dom)
# Ensure that a parent server without MySQL does not have any children with it
sub check_anti_depends_mysql
{
if (!$_[0]->{'mysql'}) {
	my @subs = &get_domain_by("parent", $_[0]->{'id'});
	foreach my $s (@subs) {
		return $text{'setup_edepmysqlsub'} if ($s->{'mysql'});
		}
	}
return undef;
}

# obtain_lock_mysql(&domain)
# Lock the MySQL config for a domain
sub obtain_lock_mysql
{
my ($d) = @_;
return if (!$config{'mysql'});
&obtain_lock_anything($d);
}

# release_lock_mysql(&domain)
# Un-lock the MySQL config file for some domain
sub release_lock_mysql
{
my ($d) = @_;
return if (!$config{'mysql'});
&release_lock_anything($d);
}

# check_mysql_clash(&domain, [field], [replication-mode])
# Returns 1 if some MySQL user or database is used by another domain
sub check_mysql_clash
{
my ($d, $field, $repl) = @_;
my @doms = grep { $_->{'mysql'} && $_->{'id'} ne $d->{'id'} }
		   &list_domains();

# Check for DB clash
if (!$field || $field eq 'db') {
	foreach my $od (@doms) {
		foreach my $db (split(/\s+/, $od->{'db_mysql'})) {
			if ($db eq $d->{'db'}) {
				return &text('setup_emysqldbdom', $d->{'db'},
						&show_domain_name($od));
				}
			}
		}
	}

# Check for user clash
if (!$d->{'parent'} && (!$field || $field eq 'user')) {
	foreach my $od (@doms) {
		if (!$od->{'parent'} && &mysql_user($d) eq &mysql_user($od)) {
			return &text('setup_emysqluserdom', &mysql_user($d),
					&show_domain_name($od));
			}
		}
	}

return undef;
}

# setup_mysql(&domain, [no-db])
# Create a new MySQL database, user and permissions
sub setup_mysql
{
my ($d, $nodb) = @_;
my $tmpl = &get_template($d->{'template'});
if (!$d->{'mysql_module'}) {
	# Use the default module for this system
	$d->{'mysql_module'} = &get_default_mysql_module();
	}
&require_mysql();
$d->{'mysql_user'} = &mysql_user($d);
my $user = $d->{'mysql_user'};

if (!$d->{'parent'}) {
	if ($d->{'provision_mysql'}) {
		# Create the user on provisioning server
		&$first_print($text{'setup_mysqluser_provision'});
		my $info = { 'user' => $user,
			     'any-host' => '',
			     'domain-owner' => '' };
		if ($d->{'mysql_enc_pass'}) {
			$info->{'encpass'} = $d->{'mysql_enc_pass'};
			}
		else {
			$info->{'pass'} = &mysql_pass($d);
			}
		my @hosts = &unique(map { &to_ipaddress($_) }
				  	   &get_mysql_hosts($d, 2));
		$info->{'remote'} = \@hosts;
		my $conns = &get_mysql_user_connections($d, 0);
		$info->{'conns'} = $conns if ($conns);
		my ($ok, $msg) = &provision_api_call(
			"provision-mysql-login", $info, 0);
		if (!$ok) {
			&$second_print(
				&text('setup_emysqluser_provision', $msg));
			return 0;
			}

		# Find or create a MySQL module for that system
		my $mysql_host = $msg =~ /host=(\S+)/ ? $1 : undef;
		my $mysql_user = $msg =~ /owner_user=(\S+)/ ? $1 : undef;
		my $mysql_pass = $msg =~ /owner_pass=(\S+)/ ? $1 : undef;
		my @mymods = &list_remote_mysql_modules();
		my ($mymod) = grep { $_->{'config'}->{'host'} eq $mysql_host &&
				     $_->{'config'}->{'login'} eq $mysql_user &&
				     $_->{'config'}->{'pass'} eq $mysql_pass }
				   @mymods;
		if (!$mymod) {
			# Need to set one up
			$mymod = { 'minfo' => { },
				   'config' => {
					'host' => $mysql_host,
					'login' => $mysql_user,
					'pass' => $mysql_pass,
					'virtualmin_provision' => $d->{'id'},
					},
				 };
			&create_remote_mysql_module($mymod);
			}
		$d->{'mysql_module'} = $mymod->{'minfo'}->{'dir'};

		&$second_print(&text('setup_mysqluser_provisioned',
				     $mysql_host));
		}
	else {
		# Create the user
		my @hosts = &get_mysql_hosts($d, &remote_mysql($d) ? 2 : 1);
		if (&indexof("%", @hosts) >= 0 &&
		    &indexof("localhost", @hosts) < 0 &&
		    &indexof("127.0.0.1", @hosts) < 0) {
			# Always add localhost if % was allowed
			push(@hosts, "localhost");
			}
		my $wild = &substitute_domain_template(
			$tmpl->{'mysql_wild'}, $d);
		if (&remote_mysql($d)) {
			my $host = &get_database_host_mysql($d);
			&$first_print(&text('setup_mysqluser2', $host));
			}
		else {
			&$first_print($text{'setup_mysqluser'});
			}
		my $encpass = &encrypted_mysql_pass($d);
		foreach my $h (@hosts) {
			# Create the user with access from each of the hosts
			# from the template
			&execute_user_deletion_sql($d, $h, $user);
			&execute_user_creation_sql($d, $h, $user,
					   $encpass, &mysql_pass($d));
			if ($wild && $wild ne $d->{'db'}) {
				&create_mysql_db_grant($d, $h, $wild, $user);
				}
			&set_mysql_user_connections($d, $h, $user, 0);
			}
		my @olddbs = &list_mysql_db_grants($d, $user);
		foreach my $h (@hosts) {
			# If some databases were already granted to the user,
			# such as for a restore onto a new system that is using
			# the same MySQL replica, grant them to the new host
			foreach my $db (@olddbs) {
				next if (&indexof($h, @{$db->[1]}) >= 0);
				&create_mysql_db_grant($d, $h, $db->[0], $user);
				}
			}
		&$second_print($text{'setup_done'});
		}
	}

# Create the initial DB (if requested)
my $ok;
if (!$nodb && $tmpl->{'mysql_mkdb'} && !$d->{'no_mysql_db'}) {
	# Create the one initial DB
	my $opts = &default_mysql_creation_opts($d);
	$ok = &create_mysql_database($d, $d->{'db'}, $opts);
	if (!$ok) {
		# Failed, but instread of marking this whole feature as failed,
		# just record that there was no DB
		$d->{'db_mysql'} = "";
		$ok = 1;
		}
	}
elsif (@olddbs) {
	# Databases already exist for this user, so record that we already have
	# them when in replication mode
	$ok = 1;
	$d->{'db_mysql'} = join(" ", map { $_->[0] } @olddbs);
	}
else {
	# No DBs can exist
	$ok = 1;
	$d->{'db_mysql'} = "";
	}

# Save the initial password
if ($tmpl->{'mysql_nopass'}) {
	&set_mysql_pass($d, &mysql_pass($d, 1));
	}

return $ok;
}

# create_mysql_db_grant(&domain, host, db, user)
# Adds an entry to the db table, with all permission columns set to Y
sub create_mysql_db_grant
{
my ($d, $host, $db, $user) = @_;
my $mod = &require_dom_mysql($d);
my @str = &foreign_call($mod, "table_structure", $mysql::master_db, 'db');
my ($s, @fields, @yeses);
foreach $s (@str) {
	if ($s->{'field'} =~ /_priv$/i) {
		push(@fields, $s->{'field'});
		push(@yeses, "'Y'");
		}
	}
my $qdb = &quote_mysql_database($db);
if (&mysql_supports_grants($d)) {
	# Use the grant command
	&execute_dom_sql($d, $mysql::master_db, "grant all privileges on `$qdb`.* to '$user'\@'$host'");
	}
else {
	# Can update the DB table directly
	&execute_dom_sql($d, $mysql::master_db, "delete from db where host = '$host' and db = '$qdb' and user = '$user'");
	&execute_dom_sql($d, $mysql::master_db, "insert ignore into db (host, db, user, ".join(", ", @fields).") values ('$host', '$qdb', '$user', ".join(", ", @yeses).")");
	&execute_dom_sql($d, $mysql::master_db, 'flush privileges');
	}
}

# delete_mysql_db_grant(&domain, db, user, [host])
# Removes a grant to a specific MySQL DB for a user, for all hosts
sub delete_mysql_db_grant
{
my ($d, $db, $user, $host) = @_;
my $qdb = &quote_mysql_database($db);

# Get all the hosts this user or DB has access from
my @hosts;
if ($host) {
	@hosts = ($host);
	}
else {
	my $rv = &execute_dom_sql($d, $mysql::master_db,
		"select host from user where user = ?", $user);
	push(@hosts, map { $_->[0] } @{$rv->{'data'}});
	}

if (&mysql_supports_grants($d)) {
	# Use the revoke command
	my @dbs;
	if ($db) {
		# Specific database that was passed
		@dbs = ("`$qdb`.*");
		}
	else {
		# All databases belonging to the given user because
		# *.* simply won't work without deleting the user
		# XXX when is this needed?
		@dbs = ();
		my @user_dbs = &list_domain_users($d, 1, 1, 1, 0);
		my ($dbuser) = grep { $_->{'user'} eq $user } @user_dbs;
		if ($dbuser && $dbuser->{'dbs'} && ref($dbuser->{'dbs'}) eq 'ARRAY' && scalar(@{$dbuser->{'dbs'}}) > 0) {
			my @user_db_names = map { $_->{'name'} } grep { $_->{'type'} eq 'mysql' } @{$dbuser->{'dbs'}};
			@user_db_names = map { "`$_`.*" } @user_db_names;
			@dbs = @user_db_names if (@user_db_names);
			}
		}
	foreach my $dbs (@dbs) {
		foreach my $h (@hosts) {
			# Use eval here because the revoke function may fail
			# if there are no permissions to revoke
			eval {
				local $main::error_must_die = 1;
				&execute_dom_sql($d, $mysql::master_db, "revoke all privileges on $dbs from '$user'\@'$h'");
				};
			eval {
				local $main::error_must_die = 1;
				&execute_dom_sql($d, $mysql::master_db, "revoke grant option on $dbs from '$user'\@'$h'");
				};
			}
		}
	}
else {
	# Directly update DB table
	my @c;
	push(@c, "(db = '$db' or db = '$qdb')") if ($db);
	push(@c, "user = '$user'") if ($user);
	push(@c, "(".join(" or ", map { "host='$_'" } @hosts).")") if (@hosts);
	@c || &error("delete_mysql_db_grant called with no db or user");
	&execute_dom_sql($d, $mysql::master_db, "delete from db where ".join(" and ", @c));
	&execute_dom_sql($d, $mysql::master_db, 'flush privileges');
	}
}

# list_mysql_db_grants(&domain, user)
# Returns a list of databases and hosts granted to the given user
sub list_mysql_db_grants
{
my ($db, $user) = @_;
my $rv = &execute_dom_sql($d, $mysql::master_db,
	"select db,host from db where user = ?", $user);
my %dbs;
foreach my $r (@{$rv->{'data'}}) {
	my $dbname = &mysql::unquote_mysql_database($r->[0]);
	$dbs{$dbname} ||= [ ];
	push(@{$dbs{$dbname}}, $r->[1]);
	}
return map { [ $_, $dbs{$_} ] } sort { $a cmp $b } keys %dbs;
}

# delete_mysql(&domain, [preserve-remote])
# Delete mysql databases, the domain's mysql user and all permissions for both
sub delete_mysql
{
my ($d, $preserve) = @_;
&require_mysql();
my @dblist = &unique(split(/\s+/, $d->{'db_mysql'}));
my $mymod = &get_domain_mysql_module($d);

# If MySQL is hosted remotely, don't delete the DB on the assumption that
# other servers sharing the DB will still be using it
if ($preserve && &remote_mysql($d)) {
	&$first_print(&text('delete_mysqldb', join(" ", @dblist)));
	&$second_print(&text('delete_mysqlpreserve',
			     $mymod->{'config'}->{'host'}));
	return 1;
	}

# Get the domain's users, so we can remove their MySQL logins
my @users = &list_domain_users($d, 1, 1, 1, 0);

# First remove the databases
if (@dblist) {
	&delete_mysql_database($d, @dblist);
	}

if ($d->{'provision_mysql'}) {
	# Remove the main user on the provisioning server
	if (!$d->{'parent'}) {
		&$first_print($text{'delete_mysqluser_provision'});
		my $info = { 'user' => &mysql_user($d),
			     'host' => $mymod->{'config'}->{'host'} };
		my ($ok, $msg) = &provision_api_call(
			"unprovision-mysql-login", $info, 0);
		if ($ok) {
			&$second_print($text{'setup_done'});
			}
		else {
			&$second_print(&text('delete_emysqluser_provision',
					     $msg));
			return 0;
			}
		}

	# Take away access from mailbox users
	foreach my $u (@users) {
		my @mydbs = grep { $_->{'type'} eq 'mysql' } @{$u->{'dbs'}};
		if (@mydbs) {
			&delete_mysql_database_user($d, $u->{'user'});
			}
		}

	my @mdoms = grep { $_->{'mysql'} &&
			   $_->{'id'} ne $d->{'id'} &&
			   ($_->{'mysql_module'} || 'mysql') eq
				$mymod->{'minfo'}->{'dir'} }
			 &list_domains();
	if ($mymod->{'minfo'}->{'dir'} eq 'mysql') {
		# If this was the last domain with MySQL enabled on the system,
		# turn off use of the remote host that if it gets enabled
		# again, new host and login are used
		if (!@mdoms && $mysql::config{'host'}) {
			delete($mysql::config{'host'});
			$mysql::authstr = &mysql::make_authstr();
			&mysql::save_module_config(\%mysql::config, 'mysql');
			}
		}
	else {
		# If this was the last domain that used the remote module,
		# remove it
		if (!@mdoms && $mymod->{'config'}->{'virtualmin_provision'}) {
			&delete_remote_mysql_module($mymod);
			}
		}

	# Remove record of remote MySQL host, so that it isn't re-used if
	# setup without Cloudmin Services later
	delete($d->{'mysql_module'});
	if (!$d->{'parent'}) {
		foreach my $sd (&get_domain_by("parent", $d->{'id'})) {
			delete($sd->{'mysql_module'});
			&save_domain($sd);
			}
		}
	}
else {
	# Remove the main user locally
	&$first_print($text{'delete_mysqluser'}) if (!$d->{'parent'});
	my $user = &mysql_user($d);
	my $tmpl = &get_template($d->{'template'});
	my $wild = &substitute_domain_template(
			$tmpl->{'mysql_wild'}, $d);
	if (!$d->{'parent'}) {
		# Delete the user and any database permissions
		&execute_user_deletion_sql($d, undef, $user, 1);
		}
	if ($wild && $wild ne $d->{'db'}) {
		# Remove any wildcard entry for the user
		# XXX doesn't work on MariaDB 10.4
		&delete_mysql_db_grant($d, $wild, undef);
		}
	# Remove any other users. This has to be done here, as when
	# users in the domain are deleted they won't be able to find
	# their database privileges anymore.
	foreach my $u (@users) {
		foreach my $udb (@{$u->{'dbs'}}) {
			if ($udb->{'type'} eq 'mysql') {
				my $myuser =
					&mysql_username($u->{'user'});
				&execute_user_deletion_sql(
					$d, undef, $myuser, 1);
				}
			}
		}
	&execute_dom_sql($d, $mysql::master_db, 'flush privileges');
	&$second_print($text{'setup_done'}) if (!$d->{'parent'});
	}
return 1;
}

# modify_mysql(&domain, &olddomain)
# Changes the mysql user's password if needed
sub modify_mysql
{
my ($d, $oldd) = @_;
my $tmpl = &get_template($d->{'template'});
&require_mysql();
my $mymod = &get_domain_mysql_module($d);
my $rv = 0;
my $changeduser = $d->{'user'} ne $oldd->{'user'} &&
		     !$tmpl->{'mysql_nouser'} ? 1 : 0;
my $olduser = &mysql_user($oldd);
my $user = &mysql_user($d, $changeduser);
my $oldencpass = &encrypted_mysql_pass($oldd);
my $encpass = &encrypted_mysql_pass($d);
my @dbnames = map { $_->{'name'} } &domain_databases($d, [ "mysql" ]);

if ($encpass ne $oldencpass && !$d->{'parent'} && !$oldd->{'parent'} &&
    (!$tmpl->{'mysql_nopass'} || $d->{'mysql_pass'})) {
	# Change MySQL password, for a top-level server that isn't being
	# converted from a sub-server
	if ($d->{'provision_mysql'}) {
		# Change on provisioning server
		&$first_print($text{'save_mysqlpass_provision'});
		my $info = { 'user' => &mysql_user($d),
			     'host' => $mymod->{'config'}->{'host'} };
		if ($d->{'mysql_enc_pass'}) {
			$info->{'encpass'} = $d->{'mysql_enc_pass'};
			}
		else {
			$info->{'pass'} = &mysql_pass($d);
			}
		my ($ok, $msg) = &provision_api_call("modify-mysql-login",
						     $info, 0);
		if (!$ok) {
			&$second_print(&text('save_emysqlpass_provision',$msg));
			}
		else {
			&$second_print($text{'setup_done'});

			# Update all installed scripts database password which are using MySQL
			&update_scripts_creds($d, $oldd, 'dbpass', &mysql_pass($d), 'mysql');
			}
		$rv++;
		}
	else {
		# Change locally
		&$first_print($text{'save_mysqlpass'});
		if (&mysql_user_exists($d)) {
			&execute_password_change_sql(
				$d, $olduser, $encpass, &mysql_pass($d));
			&$second_print($text{'setup_done'});

			# Update all installed scripts database password which
			# are using MySQL
			&update_scripts_creds(
				$d, $oldd, 'dbpass', &mysql_pass($d), 'mysql');

			$rv++;
			}
		else {
			&$second_print($text{'save_nomysql'});
			}
		}
	}
if (!$d->{'parent'} && $oldd->{'parent'}) {
	# Server has been converted to a parent .. need to create user, and
	# change access to old DBs
	$d->{'mysql_user'} = &mysql_user($d, 1);
	my $user = $d->{'mysql_user'};
	my @hosts = &get_mysql_hosts($d);

	# If hashed passwords are in use, generate a random MySQL password
	# for the new MySQL user
	if ($tmpl->{'hashpass'}) {
		$d->{'mysql_pass'} = &random_password(8);
		delete($d->{'mysql_enc_pass'});
		}

	if ($d->{'provision_mysql'}) {
		# Change on provisioning server .. first create new user
		&$first_print($text{'setup_mysqluser_provision'});
		my $info = { 'user' => $user,
			     'domain-owner' => '' };
		if ($d->{'mysql_enc_pass'}) {
			$info->{'encpass'} = $d->{'mysql_enc_pass'};
			}
		else {
			$info->{'pass'} = &mysql_pass($d);
			}
		my @hosts = map { &to_ipaddress($_) } @hosts;
		$info->{'remote'} = \@hosts;
		my $conns = &get_mysql_user_connections($d, 0);
		$info->{'conns'} = $conns if ($conns);
		my ($ok, $msg) = &provision_api_call(
			"provision-mysql-login", $info, 0);
		if (!$ok) {
			&$second_print(
				&text('setup_emysqluser_provision', $msg));
			}

		# Then take away DBs from old user
		if ($ok && @dbnames) {
			my $info = { 'user' => $olduser,
				     'host' => $mymod->{'config'}->{'host'},
				     'remove-database' => \@dbnames };
			($ok, $msg) = &provision_api_call(
				"modify-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser2_provision', $msg));
				}
			}

		# Grant to new user
		if ($ok && @dbnames) {
			my $info = { 'user' => $user,
				     'host' => $mymod->{'config'}->{'host'},
				     'add-database' => \@dbnames };
			($ok, $msg) = &provision_api_call(
				"modify-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser2_provision2', $msg));
				}
			}

		if ($ok) {
			&$second_print($text{'setup_done'});
			}
		}
	else {
		# Change locally
		&$first_print($text{'setup_mysqluser'});
		my $wild = &substitute_domain_template(
				$tmpl->{'mysql_wild'}, $d);
		my $encpass = &encrypted_mysql_pass($d);
		foreach my $h (@hosts) {
			&execute_user_creation_sql($d, $h, $user,
					   $encpass, &mysql_pass($d));
			if ($wild && $wild ne $d->{'db'}) {
				&create_mysql_db_grant($d, $h, $wild, $user);
				}
			&set_mysql_user_connections($d, $h, $user, 0);
			}
		foreach my $db (@dbnames) {
			&execute_database_reassign_sql(
				$d, $db, $olduser, $user);
			}
		&$second_print($text{'setup_done'});
		}
	$rv++;
	}
elsif ($d->{'parent'} && !$oldd->{'parent'}) {
	# Server has changed from parent to sub-server .. need to remove the
	# old user and update all DB permissions
	if ($d->{'provision_mysql'}) {
		# Update on provisioning server .. first remove ownership
		# of all DBs
		&$first_print($text{'save_mysqluser_provision'});
		my ($ok, $msg) = (1, undef);
		if (@dbnames) {
			my $info = { 'user' => $olduser,
				     'host' => $mymod->{'config'}->{'host'},
				     'remove-database' => \@dbnames };
			($ok, $msg) = &provision_api_call(
				"modify-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser2_provision', $msg));
				}
			}

		# Then remove the user
		if ($ok && $mysql::config{'host'}) {
			my $info = { 'user' => $olduser,
				     'host' => $mymod->{'config'}->{'host'} };
			($ok, $msg) = &provision_api_call(
				"unprovision-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser_provision',$msg));
				}
			}

		# Then grant DBs to new user
		if ($ok && @dbnames) {
			my $info = { 'user' => $user,
				     'host' => $mymod->{'config'}->{'host'},
				     'add-database' => \@dbnames };
			($ok, $msg) = &provision_api_call(
				"modify-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser2_provision2', $msg));
				}
			}

		if ($ok) {
			&$second_print($text{'setup_done'});
			}
		}
	else {
		# Update locally
		&$first_print($text{'save_mysqluser'});
		my $rv = &execute_dom_sql($d, $mysql::master_db,
		    "select host,db from db where user = ?", $olduser);
		&execute_user_deletion_sql($d, undef, $olduser);
		foreach my $r (@{$rv->{'data'}}) {
			&create_mysql_db_grant($d, $r->[0], &unquote_mysql_database($r->[1]), $user);
			}
		&$second_print($text{'setup_done'});
		$rv++;
		}
	}
elsif ($user ne $olduser && !$d->{'parent'}) {
	# MySQL user in a parent domain has changed, perhaps due to username
	# change. Need to update user in DB and all db entries
	if ($d->{'provision_mysql'}) {
		# Rename on provisioning server
		&$first_print($text{'save_mysqluser_provision'});
		my $info = { 'user' => $olduser,
			     'host' => $mymod->{'config'}->{'host'},
			     'new-user' => $user };
		my ($ok, $msg) = &provision_api_call(
			"modify-mysql-login", $info, 0);
		if (!$ok) {
			&$second_print(&text('save_emysqluser_provision',$msg));
			}
		else {
			&$second_print($text{'setup_done'});

			# Update all installed scripts database username which are using MySQL
			&update_scripts_creds($d, $oldd, 'dbuser', $user, 'mysql');
			}
		$rv++;
		}
	else {
		# Rename locally
		&$first_print($text{'save_mysqluser'});
		if (&mysql_user_exists($oldd)) {
			$d->{'mysql_user'} = $user;
			&execute_user_rename_sql($d, $olduser, $user);
			&$second_print($text{'setup_done'});

			# Update all installed scripts database username which are using MySQL
			&update_scripts_creds($d, $oldd, 'dbuser', $user, 'mysql');

			$rv++;
			}
		else {
			&$second_print($text{'save_nomysql'});
			}
		}
	}
elsif ($user ne $olduser && $d->{'parent'} && @dbnames) {
	# Sub-server has moved to a new user .. change ownership of DBs
	if ($d->{'provision_mysql'}) {
		# Change on provisioning server, by removing DBs from the old
		# owner's list, and added to new owner's list
		&$first_print($text{'save_mysqluser2_provision'});
		my $info = { 'user' => $olduser,
			     'host' => $mymod->{'config'}->{'host'},
			     'remove-database' => \@dbnames };
		my ($ok, $msg) = &provision_api_call(
			"modify-mysql-login", $info, 0);
		if (!$ok) {
			&$second_print(
				&text('save_emysqluser2_provision', $msg));
			}
		else {
			# Add databases back to the new owner
			my $info = { 'user' => $user,
				     'host' => $mymod->{'config'}->{'host'},
				     'add-database' => \@dbnames };
			my ($ok, $msg) = &provision_api_call(
				"modify-mysql-login", $info, 0);
			if (!$ok) {
				&$second_print(
				    &text('save_emysqluser2_provision2', $msg));
				}
			else {
				&$second_print($text{'setup_done'});
				}
			}
		$rv++;
		}
	else {
		# Change locally
		&$first_print($text{'save_mysqluser2'});
		foreach my $db (@dbnames) {
			&execute_database_reassign_sql(
				$d, $db, $olduser, $user);
			}
		$rv++;
		&$second_print($text{'setup_done'});
		}
	}

if ($d->{'group'} ne $oldd->{'group'} && $tmpl->{'mysql_chgrp'}) {
	# Unix group has changed - fix permissions on all DB files
	&$first_print($text{'save_mysqlgroup'});
	foreach my $db (&domain_databases($d, [ "mysql" ])) {
		my $dd = &get_mysql_database_dir($db->{'name'});
		if ($dd) {
			&system_logged("chgrp -R $d->{'group'} ".
				       quotemeta($dd));
			}
		}
	&$second_print($text{'setup_done'});
	}
return $rv;
}

# clone_mysql(&domain, &old-domain)
# Copy all databases and their contents to a new domain
sub clone_mysql
{
my ($d, $oldd) = @_;
&$first_print($text{'clone_mysql'});

# Re-create each DB with a new name
my %dbmap;
my $ok = 1;
my @dbs = &domain_databases($oldd, [ 'mysql' ]);
foreach my $db (@dbs) {
	my $newname = $db->{'name'};
	my $newprefix = &fix_database_name($d->{'prefix'}, 'mysql');
	my $oldprefix = &fix_database_name($oldd->{'prefix'}, 'mysql');
	if ($newname eq $oldd->{'db'} &&
	    $oldd->{'db'} eq &database_name($oldd)) {
		# If the DB name was the primary database for the old domain,
		# set the new DB name to be the primary database for the new
		# domain
		$newname = $d->{'db'};
		}
	elsif ($newname !~ s/\Q$oldprefix\E/$newprefix/) {
		# Otherwise, just replace the DB name prefix. If that isn't
		# possible, prepend the new prefix as a last resort or just
		# use the new prefix if this is the only database in the domain
		&$second_print(&text('clone_mysqlprefix', $newname,
				     $oldprefix, $newprefix));
		if (@dbs == 1 && !&check_mysql_database_clash($d, $newprefix)) {
			# This domain has only one database, so we can just use
			# the new prefix directly (as long as it doesn't clash)
			$newname = $newprefix;
			}
		else {
			# Prepend new prefix
			$newname = $newprefix.$newname;
			}
		&$second_print(&text('clone_mysqlprefix2', $newname));
		}
	if (&check_mysql_database_clash($d, $newname)) {
		&$second_print(&text('clone_mysqlclash', $newname));
		$ok = 0;
		next;
		}
	&push_all_print();
	&set_all_null_print();
	my $opts = &get_mysql_creation_opts($oldd, $db->{'name'});
	my $created = &create_mysql_database($d, $newname, $opts);
	&pop_all_print();
	if (!$created) {
		&$second_print(&text('clone_mysqlcreate', $newname));
		$ok = 0;
		}
	else {
		$dbmap{$newname} = $db->{'name'};
		}
	}
&$second_print(&text('clone_mysqldone', scalar(keys %dbmap)));

# Copy across contents
if (%dbmap) {
	&require_mysql();
	&$first_print($text{'clone_mysqlcopy'});
	foreach my $db (&domain_databases($d, [ 'mysql' ])) {
		my $oldname = $dbmap{$db->{'name'}};
		my $temp = &transname();
		my $mymod = &require_dom_mysql($oldd);
		# Select the dump charset from the source database's columns
		my ($cs, $err) = &get_mysql_backup_charset($oldd, $oldname);
		if (!defined($err)) {
			# Use hex output to avoid losing text bytes.
			my $parameters = $cs eq 'binary' ?
				&get_mysql_binary_dump_options(
					&get_domain_mysql_module($oldd)->{'config'}->{'mysqldump'}) : undef;
			# Use the source domain's configured MySQL module.
			$err = &foreign_call(
				$mymod, "backup_database", $oldname, $temp, 0, 1,
				undef, $cs, undef, undef, undef,
				&mysql_single_transaction($d, $db), 0, 0, $parameters);
			}
		if (defined($err)) {
			# Record this failure and try the remaining databases.
			&$second_print(&text('clone_mysqlbackup',
					     $oldname, $err));
			$ok = 0;
			next;
			}
		# Binary dumps need Unicode for table definitions and JSON.
		my ($ex, $out) = &restore_mysql_dump($d, $db->{'name'},
						   $temp, $cs);
		&unlink_file($temp);
		if ($ex) {
			# Record the import failure and try the remaining DBs.
			&$second_print(&text('clone_mysqlrestore',
					     $db->{'name'}, $out));
			$ok = 0;
			next;
			}
		}
	&$second_print($text{'setup_done'});
	}

if (!$d->{'parent'}) {
	# Duplicate allowed hosts
	my @allowed = &get_mysql_allowed_hosts($oldd);
	my $err = &save_mysql_allowed_hosts($d, \@allowed);
	if (defined($err)) {
		&$second_print(&text('dbhosts_failed', $err));
		$ok = 0;
		}
	}

# No databases is a successful clone; retain any database or host-copy failure.
return $ok;
}

# validate_mysql(&domain)
# Make sure all MySQL databases exist, and that the admin user exists
sub validate_mysql
{
my ($d) = @_;
my $mymod = &get_domain_mysql_module($d);
&require_mysql();
if ($d->{'provision_mysql'}) {
	# Check login on provisioning server
	my ($ok, $msg) = &provision_api_call(
		"check-mysql-login", { 'user' => &mysql_user($d) });
	if (!$ok) {
		return &text('validate_emysqlcheck', $msg);
		}
	elsif ($msg !~ /host=(\S+)/) {
		return &text('validate_emysqluser', &mysql_user($d));
		}
	elsif ($1 ne $mymod->{'config'}->{'host'}) {
		return &text('validate_emysqluserhost',
			     $1, $mymod->{'config'}->{'host'});
		}

	# Check DBs on provisioning server
	foreach my $db (&domain_databases($d, [ "mysql" ])) {
		my ($ok, $msg) = &provision_api_call(
		    "check-mysql-database", { 'database' => $db->{'name'} });
		if (!$ok) {
			return &text('validate_emysqlcheck',
				     $db->{'name'}, $msg);
			}
		elsif ($msg !~ /host=(\S+)/) {
			return &text('validate_emysql', $db->{'name'});
			}
		}
	}
else {
	# Check locally
	my $mod = $d->{'mysql_module'} || 'mysql';
	if (!&foreign_check($mod)) {
		return &text('validate_emysqlmod', $mod);
		}
	my %got = map { $_, 1 } &list_dom_mysql_databases($d);
	foreach my $db (&domain_databases($d, [ "mysql" ])) {
		$got{$db->{'name'}} ||
			return &text('validate_emysql', $db->{'name'});
		}
	if (!&mysql_user_exists($d)) {
		return &text('validate_emysqluser', &mysql_user($d));
		}
	}
return undef;
}

# disable_mysql(&domain)
# Modifies the mysql user for this domain so that he cannot login
sub disable_mysql
{
my ($d) = @_;
&require_mysql();
if ($d->{'parent'}) {
	&$second_print($text{'save_nomysqlpar'});
	}
elsif ($d->{'provision_mysql'}) {
	# Lock on provisioning server
	&$first_print($text{'disable_mysqluser_provision'});
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => &mysql_user($d),
		     'host' => $mymod->{'config'}->{'host'},
		     'lock' => '' };
	my ($ok, $msg) = &provision_api_call("modify-mysql-login", $info, 0);
	if (!$ok) {
		&$second_print(&text('disable_emysqluser_provision', $msg));
		return 0;
		}
	else {
		&$second_print($text{'setup_done'});
		return 1;
		}
	}
else {
	# Lock locally by setting hashed password to an invalid string (or real
	# password to a random string, only mysql 8)
	&$first_print($text{'disable_mysqluser'});
	my $user = &mysql_user($d);
	if ($oldpass = &mysql_user_exists($d)) {
		&execute_password_change_sql(
			$d, $user, "'".("0" x 41)."'", &random_password(16));
		$d->{'disabled_oldmysql'} = $oldpass;
		&$second_print($text{'setup_done'});
		return 1;
		}
	else {
		&$second_print($text{'save_nomysql'});
		return 0;
		}
	}
}

# enable_mysql(&domain)
# Puts back the original password for the mysql user so that he can login again
sub enable_mysql
{
my ($d) = @_;
&require_mysql();
if ($d->{'parent'}) {
	&$second_print($text{'save_nomysqlpar'});
	return 0;
	}
elsif ($d->{'provision_mysql'}) {
	# Unlock on provisioning server
	&$first_print($text{'enable_mysql_provision'});
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => &mysql_user($d),
		     'host' => $mymod->{'config'}->{'host'},
		     'unlock' => '' };
	my ($ok, $msg) = &provision_api_call(
		"modify-mysql-login", $info, 0);
	if (!$ok) {
		&$second_print(&text('enable_emysql_provision', $msg));
		return 0;
		}
	else {
		&$second_print($text{'setup_done'});
		return 1;
		}
	}
else {
	# Un-lock locally
	&$first_print($text{'enable_mysql'});
	my $user = &mysql_user($d);
	if (&mysql_user_exists($d)) {
		my $pass = &mysql_pass($d);
		if ($pass) {
			# Need to re-set plaintext password
			&execute_password_change_sql(
				$d, $user, undef, &mysql_pass($d));
			}
		else {
			# Can put back old hashed password
			my $qpass = &mysql_escape(
				$d->{'disabled_oldmysql'});
			&execute_password_change_sql(
				$d, $user, "'$qpass'");
			}
		delete($d->{'disabled_oldmysql'});
		&$second_print($text{'setup_done'});
		return 1;
		}
	else {
		&$second_print($text{'save_nomysql'});
		return 0;
		}
	}
}

# mysql_user_exists(&domain)
# Returns his password if a mysql user exists for the domain's user, or undef
sub mysql_user_exists
{
my ($d) = @_;
&require_mysql();
my $user = &mysql_user($d);
my $u;
eval {
	# Try old password column first
	local $main::error_must_die = 1;
	$u = &execute_dom_sql($d, $mysql::master_db,
		"select password from user where user = ?", $user);
	};
if ($@ || @{$u->{'data'}} && $u->{'data'}->[0]->[0] eq '') {
	# Try new mysql user table format if the password query failed, or
	# if there was no password
	eval {
		local $main::error_must_die = 1;
		$u = &execute_dom_sql($d, $mysql::master_db,
			"select authentication_string from user where user = ?", $user);
		};
	}
foreach my $r (@{$u->{'data'}}) {
	return $r->[0] if ($r->[0]);
	}
return undef;
}

# check_warnings_mysql(&dom, &old-domain, [replication-mode])
# Return warning if a MySQL database or user with a clashing name exists.
# This can be overridden to allow a takeover of the DB.
sub check_warnings_mysql
{
my ($d, $oldd) = @_;
$d->{'mysql'} && (!$oldd || !$oldd->{'mysql'}) || return undef;
return undef if ($repl);	# Clashes are expected in MySQL is shared
if ($d->{'provision_mysql'}) {
	# DB clash on provisioning server
	my ($ok, $msg) = &provision_api_call(
		"check-mysql-database", { 'database' => $d->{'db'} });
	return &text('provision_emysqldbcheck', $msg) if (!$ok);
	if ($msg =~ /host=/) {
		return &text('provision_emysqldb', $d->{'db'});
		}

	# User clash on provisioning server
	if (!$d->{'parent'}) {
		my ($ok, $msg) = &provision_api_call(
			"check-mysql-login", { 'user' => &mysql_user($d) });
		return &text('provision_emysqlcheck', $msg) if (!$ok);
		if ($msg =~ /host=/) {
			return &text('provision_emysql', &mysql_user($d));
			}
		}
	}
else {
	# DB clash on local
	&require_mysql();
	my @dblist = &list_dom_mysql_databases($d);
	return &text('setup_emysqldb', $d->{'db'})
		if (&indexof($d->{'db'}, @dblist) >= 0);

	# User clash on local
	if (!$d->{'parent'}) {
		return &text('setup_emysqluser', &mysql_user($d))
			if (&mysql_user_exists($d));
		}
	}
return undef;
}

# get_mysql_binlog_coords_flag(&domain, [dump-command])
# Returns the binary log coordinate option for Webmin's MySQL backup function,
# if binary logging is enabled and the dump client supports the server.
sub get_mysql_binlog_coords_flag
{
my ($d, $dumpcmd) = @_;

# Without a single-transaction dump the coordinates option would force
# locking all tables, which is too invasive to enable automatically
return undef if (!&mysql_single_transaction($d));

# Coordinates only exist when the server has binary logging enabled,
# checked once per MySQL module
my $mod = &require_dom_mysql($d);
if (!defined($mysql_binlog_enabled_cache{$mod})) {
	my $rv = eval {
		local $main::error_must_die = 1;
		&execute_dom_sql($d, $mysql::master_db,
			"show variables like 'log_bin'");
		};
	$mysql_binlog_enabled_cache{$mod} =
		$rv && @{$rv->{'data'}} &&
		uc($rv->{'data'}->[0]->[1]) eq 'ON' ? 1 : 0;
	}
return undef if (!$mysql_binlog_enabled_cache{$mod});

# MySQL 8.4 removed SHOW MASTER STATUS. Do not let optional coordinates
# break a backup when the client still uses it or the server is unknown.
my ($ver, $variant, $err) = &get_dom_remote_mysql_version($d);
return undef if ($err || !$ver);
my $needs_binary_status = $variant eq "mysql" &&
	&compare_versions($ver, "8.4") >= 0;
return $needs_binary_status ? undef : "--master-data=2" if (!$dumpcmd);

# Cache capabilities per dump command, since remote servers can share a client.
if (!defined($mysql_source_data_support_cache{$dumpcmd})) {
	my $help = &backquote_command("$dumpcmd --help 2>&1 </dev/null");
	$mysql_source_data_support_cache{$dumpcmd} =
		$help =~ /^\s*--source-data(?:\[|=|\s|$)/m ? 1 : 0;
	# MySQL 8.0 supports --source-data but still uses SHOW MASTER STATUS.
	# MySQL clients gained the replacement statement in 8.2. Prefer
	# Distrib over Ver, which is a separate tool version in older banners.
	my ($dumpver) = $help =~ /\bDistrib\s+([0-9.]+)/i;
	($dumpver) = $help =~ /\bVer\s+([0-9.]+)/i if (!$dumpver);
	$mysql_binary_log_status_support_cache{$dumpcmd} =
		$dumpver && $help !~ /mariadb/i &&
		&compare_versions($dumpver, "8.2") >= 0 ? 1 : 0;
	}
return undef if ($needs_binary_status &&
	!$mysql_binary_log_status_support_cache{$dumpcmd});

# Select the spelling accepted by the compatible dump client.
return $mysql_source_data_support_cache{$dumpcmd} ?
	"--source-data=2" : "--master-data=2";
}

# get_mysql_dump_coordinates(file)
# Returns the binary log file and position recorded in a dump file, if any
sub get_mysql_dump_coordinates
{
my ($file) = @_;
my ($logfile, $logpos);
my $lnum = 0;
if ($file =~ /\.gz$/) {
	# Read via gunzip for still-compressed dumps
	open(DUMP, &get_gunzip_command()." -c ".quotemeta($file).
		   " 2>/dev/null |") || return ( );
	}
else {
	open(DUMP, "<".$file) || return ( );
	}
while(my $line = <DUMP>) {
	# Coordinates always appear near the top of the dump
	last if ($lnum++ > 100);
	if ($line =~ /CHANGE\s+(?:MASTER\s+TO\s+MASTER_LOG_FILE|REPLICATION\s+SOURCE\s+TO\s+SOURCE_LOG_FILE)\s*=\s*'([^']+)'\s*,\s*(?:MASTER_LOG_POS|SOURCE_LOG_POS)\s*=\s*(\d+)/i) {
		($logfile, $logpos) = ($1, $2);
		last;
		}
	}
close(DUMP);
return $logfile ? ($logfile, $logpos) : ( );
}

# get_mysql_binlog_files(&domain, start-file, [stop-file])
# Returns a list of full paths to the server's binary log files starting with
# the given one, or an error message if they cannot be found
sub get_mysql_binlog_files
{
my ($d, $startfile, $stopfile) = @_;
my ($logs, $base);
eval {
	local $main::error_must_die = 1;
	$logs = &execute_dom_sql($d, $mysql::master_db, "show binary logs");
	$base = &execute_dom_sql($d, $mysql::master_db,
		"show variables like 'log_bin_basename'");
	};
return (undef, $@) if ($@);
my $basefile = @{$base->{'data'}} ? $base->{'data'}->[0]->[1] : undef;
$basefile || return (undef, $text{'restore_mysqlreplaybase'});
my $dir = $basefile;
$dir =~ s/\/[^\/]+$//;

# Take all logs from the one named in the dump onwards, up to the log
# that was current when the replay boundary was captured
my @files;
my $found = 0;
my $stopfound = !$stopfile;
foreach my $l (@{$logs->{'data'}}) {
	$found++ if ($l->[0] eq $startfile);
	push(@files, $dir."/".$l->[0]) if ($found);
	if ($found && $stopfile && $l->[0] eq $stopfile) {
		$stopfound = 1;
		last;
		}
	}
$found || return (undef, &text('restore_mysqlreplaygone', $startfile));
$stopfound || return (undef, &text('restore_mysqlreplaygone', $stopfile));
return (\@files, undef);
}

# get_mysql_binlog_position(&domain)
# Returns the binary log file and position currently being written
sub get_mysql_binlog_position
{
my ($d) = @_;
# The statement name varies between MySQL and MariaDB releases
foreach my $sql ("show master status", "show binary log status",
		 "show binlog status") {
	my $rv = eval {
		local $main::error_must_die = 1;
		&execute_dom_sql($d, $mysql::master_db, $sql);
		};
	next if ($@ || !$rv);
	return ( ) if (!@{$rv->{'data'}});
	return ($rv->{'data'}->[0]->[0], $rv->{'data'}->[0]->[1]);
	}
return ( );
}

# get_mysql_server_identity(&domain)
# Returns a hash of attributes identifying the domain's MySQL server and
# its binary logging setup
sub get_mysql_server_identity
{
my ($d) = @_;
my %id;
foreach my $v ('hostname', 'server_uuid', 'server_id', 'binlog_format') {
	my $rv = eval {
		local $main::error_must_die = 1;
		&execute_dom_sql($d, $mysql::master_db,
			"show variables like '".$v."'");
		};
	$id{$v} = !$@ && $rv && @{$rv->{'data'}} ?
		$rv->{'data'}->[0]->[1] : undef;
	}
return %id;
}

# check_mysql_replay_safety(&domain, &info, [as-owner])
# Checks if binary logs can be safely replayed for a restore from the backup
# described by the info hash, returning an error message if not
sub check_mysql_replay_safety
{
my ($d, $info, $asd) = @_;

# Disabling binary logging for a session requires administrative database
# privileges, which a domain owner's login deliberately does not have
return $text{'restore_mysqlreplayowner'} if ($asd);

# Binary log files can only be read on the local system, using the same
# locality test as the Webmin module itself
my $mod = &require_dom_mysql($d);
if (!&foreign_call($mod, "is_mysql_local")) {
	return $text{'restore_mysqlreplayremote'};
	}

# Replay restores require companion support in the Webmin database module,
# otherwise the restore's own SQL would contaminate later retries
if (!&foreign_defined($mod, "supports_disable_session_binlog") ||
    !&foreign_call($mod, "supports_disable_session_binlog")) {
	return $text{'restore_mysqlreplaymodule'};
	}

# The backup must have been taken from this same server, as binary log
# file names alone are not unique across servers
return $text{'restore_mysqlreplaynoid'}
	if (!defined($info->{'binlog_hostname'}));
my %id = &get_mysql_server_identity($d);
foreach my $k ('hostname', 'server_uuid', 'server_id') {
	my $want = $info->{'binlog_'.$k};
	next if (!defined($want));
	if (!defined($id{$k}) || $id{$k} ne $want) {
		return &text('restore_mysqlreplayid',
			     $k, $want, $id{$k} // "");
		}
	}

# Only row-based logs can be safely filtered by database, both when the
# backup was taken and since then
my $wasfmt = uc($info->{'binlog_format'} // '');
my $curfmt = uc($id{'binlog_format'} // '');
if ($wasfmt ne 'ROW' || $curfmt ne 'ROW') {
	return &text('restore_mysqlreplayformat', $wasfmt, $curfmt);
	}
return undef;
}

# replay_mysql_binlogs(&domain, db, log-file, log-pos, [stop-time],
#		       [stop-file], [stop-pos])
# Re-applies transactions for one database from the server's binary logs,
# starting at the given coordinates and never past the given stop position.
# Returns an error message on failure.
sub replay_mysql_binlogs
{
my ($d, $db, $logfile, $logpos, $stoptime, $stopfile, $stoppos) = @_;
my $mymod = &get_domain_mysql_module($d);

# Binary log files can only be read on the local system, using the same
# locality test as the Webmin module itself
if (!&foreign_call(&require_dom_mysql($d), "is_mysql_local")) {
	return $text{'restore_mysqlreplayremote'};
	}

# Find the binary log files to replay
my ($files, $err) = &get_mysql_binlog_files($d, $logfile, $stopfile);
return $err if (!$files);

# Find the binlog client, preferring one alongside the dump command
my $binlogcmd = $mymod->{'config'}->{'mysqldump'};
$binlogcmd =~ s/mysqldump$/mysqlbinlog/ ||
	$binlogcmd =~ s/mariadb-dump$/mariadb-binlog/ if ($binlogcmd);
if (!$binlogcmd || !&has_command($binlogcmd)) {
	$binlogcmd = &has_command("mysqlbinlog") ||
		     &has_command("mariadb-binlog");
	}
$binlogcmd || return $text{'restore_mysqlreplaycmd'};

# On MySQL with GTIDs enabled, transaction IDs must be stripped so that
# replaying them on the same server is not silently skipped
my $help = &backquote_command(
	quotemeta($binlogcmd)." --help 2>&1 </dev/null");
my $skipgtids = $help =~ /^\s*--skip-gtids/m ? " --skip-gtids" : "";

# Decode the events for this database into a temporary file first, so
# that a decoder failure cannot be mistaken for a successful replay
my $temp = &transname();
my $cmd = quotemeta($binlogcmd).$skipgtids.
	  " --database=".quotemeta($db).
	  " --start-position=".quotemeta($logpos).
	  ($stoppos ? " --stop-position=".quotemeta($stoppos) : "").
	  ($stoptime ? " --stop-datetime=".quotemeta($stoptime) : "").
	  " ".join(" ", map { quotemeta($_) } @$files);
my $out = &backquote_logged("$cmd 2>&1 >".quotemeta($temp));
if ($?) {
	unlink($temp);
	return $out || "$binlogcmd failed";
	}

# Feed the decoded events back through the module so the restore's session
# logging policy and normal authentication handling both apply
my $mod = &require_dom_mysql($d);
my ($ex, $sqlout) = &foreign_call($mod, "execute_sql_file", $db, $temp);
unlink($temp);
return $ex ? $sqlout : undef;
}

# get_mysql_backup_charset(&domain, db, [&tables])
# Selects a dump charset from the selected tables' text columns.
# domain selects the MySQL connection; db is the database name.
# An omitted or empty table list means all tables, as in backup_database.
# Returns (charset, undef) on success or (undef, error) on failure.
# A binary result needs --hex-blob --skip-set-charset and a Unicode import.
sub get_mysql_backup_charset
{
my ($d, $db, $tables) = @_;
my $charset;
# Return query and charset errors to the backup or clone caller.
eval {
	local $main::error_must_die = 1;
	# Views have no rows to dump. The subquery limits both metadata lookups
	# to this schema, avoiding a join that can scan tables in other schemas.
	# Keep SQL NULL out of charset names when the CLI returns it as text.
	my $data = &execute_dom_sql($d, $db,
		"select distinct TABLE_NAME, ".
		"COALESCE(CHARACTER_SET_NAME, '') AS CHARACTER_SET_NAME, ".
		"DATA_TYPE from information_schema.COLUMNS ".
		"where TABLE_SCHEMA = ? and TABLE_NAME in ".
		"(select TABLE_NAME from information_schema.TABLES ".
		"where TABLE_SCHEMA = ? and TABLE_TYPE <> 'VIEW')", $db, $db);
	# Collect text charsets only from tables included in the dump.
	my %include = map { $_, 1 } @{$tables || [ ]};
	my %charsets;
	foreach my $row (@{$data->{'data'}}) {
		# Ignore tables excluded by the caller.
		next if ($tables && @$tables && !$include{$row->[0]});
		# Native MySQL JSON uses utf8mb4 but reports no column charset.
		my $cs = $row->[2] eq 'json' ? 'utf8mb4' : $row->[1];
		# Binary and non-text values need no text conversion.
		$charsets{lc($cs)} = 1 if ($cs && $cs ne 'binary');
		}
	my @cs = sort(keys %charsets);
	if (@cs == 1 && $cs[0] !~ /^(ucs2|utf16|utf16le|utf32)$/) {
		# Avoid conversion when all text columns share a client charset
		$charset = $cs[0];
		}
	else {
		# Select a shared encoding for mixtures and non-client charsets.
		# Unlisted charsets may lose bytes when converted to Unicode.
		my @unsafe = grep {
			! /^(ascii|latin1|latin2|utf8|utf8mb3|utf8mb4|ucs2|utf16|utf16le|utf32)$/
			} @cs;
		if (@unsafe) {
			# Let the caller dump text as hex to preserve its bytes.
			$charset = 'binary';
			}
		else {
			# UCS-2, UTF-16 and UTF-32 cannot be client charsets.
			# Prefer utf8mb4, with utf8 for servers that lack it.
			$charset = &get_mysql_unicode_charset($d, $db);
			}
		}
	};
return ($charset, $@ || undef);
}

# get_mysql_binary_dump_options(dump-command, [parameters])
# Returns parameters for a binary dump, adding --hex-blob and
# --skip-set-charset only when needed. Parameters default to an empty string.
# Checks explicit flags in the configured dump command and extra parameters.
sub get_mysql_binary_dump_options
{
my ($dumpcmd, $parameters) = @_;
my ($hex, $skip_charset);
# Webmin appends parameters after the configured command; later flags win.
foreach my $opt (&split_quoted_string(join(" ", $dumpcmd || "",
					      $parameters || ""))) {
	# MySQL accepts underscores in long option names as well as hyphens.
	$opt =~ tr/_/-/;
	if ($opt =~ /^--(?:(skip|disable|enable)-)?(hex-blob|set-charset)(?:=(.*))?$/) {
		# Handle boolean values and inverted forms such as --skip-...=0.
		my ($prefix, $name, $value) = ($1, $2, $3);
		# Webmin leaves quotes around values after an equals sign.
		$value =~ s/^(['"])(.*)\1$/$2/ if (defined($value));
		my $enabled = !defined($value) || $value !~ /^(0|false|off)$/i;
		# A false value on a skip or disable option enables the setting.
		$enabled = !$enabled if (($prefix || '') =~ /^(skip|disable)$/);
		$name eq 'hex-blob' ? ($hex = $enabled) :
				  ($skip_charset = !$enabled);
		}
	elsif ($opt =~ /^--(no-set-names|compact|skip-opt)$/) {
		# These aliases and option groups also omit charset statements.
		$skip_charset = 1;
		}
	elsif ($opt =~ /^--(?:enable-)?opt$/) {
		# The option group can re-enable charset statements.
		$skip_charset = 0;
		}
	}
# Keep other parameters and append only options not already in effect.
return join(" ", $parameters ? ($parameters) : (),
	$hex ? () : ('--hex-blob'),
	$skip_charset ? () : ('--skip-set-charset'));
}

# get_mysql_unicode_charset(&domain, db)
# Uses the domain's connection to db to check for utf8mb4 support.
# Returns utf8mb4 if supported, otherwise utf8.
sub get_mysql_unicode_charset
{
my ($d, $db) = @_;
my $supported = &execute_dom_sql($d, $db, "show character set like 'utf8mb4'");
return @{$supported->{'data'}} ? 'utf8mb4' : 'utf8';
}

# restore_mysql_dump(&domain, db, file, [dump-charset], [user], [password])
# Imports a dump into db and returns (exit-status, output). Pass 'binary' only
# for dumps made with --hex-blob --skip-set-charset; omit it for older backups.
# Optional user and password select the database login for an owner restore.
sub restore_mysql_dump
{
my ($d, $db, $file, $charset, @params) = @_;
# Find the package holding this domain's MySQL client settings.
my $mod = &require_dom_mysql($d);
my $pkg = $mod;
$pkg =~ s/[^A-Za-z0-9]/_/g;
# Hex values preserve text bytes; table definitions and MySQL JSON need
# Unicode. Limit the override to this import. Without the binary marker,
# keep the module's configured charset and let the dump's SET NAMES apply.
local ${$pkg."::sql_charset"} = ($charset || '') eq 'binary' ?
	&get_mysql_unicode_charset($d, $db) : ${$pkg."::sql_charset"};
return &execute_dom_sql_file($d, $db, $file, @params);
}

# backup_mysql(&domain, file, &options, home-format, differential, [&as-domain],
#              &all-options, &key)
# Writes per-database dumps beside file, which holds restore metadata.
# Returns false if any dump, validation or compression fails.
sub backup_mysql
{
my ($d, $file, $opts, $homefmt, $increment, $asd, $allopts, $key) = @_;
&require_mysql();
my $compression = $allopts->{'dir'}->{'compression'};

# Find all domain's databases
my $tmpl = &get_template($d->{'template'});
my $wild = &substitute_domain_template($tmpl->{'mysql_wild'}, $d);
my @alldbs = &list_all_mysql_databases($d);
my @dbs;
if ($wild) {
	$wild =~ s/\%/\.\*/g;
	$wild =~ s/_/\./g;
	@dbs = grep { /^$wild$/i } @alldbs;
	}
push(@dbs, split(/\s+/, $d->{'db_mysql'}));
@dbs = &unique(@dbs);

# Filter out any excluded DBs
my @exclude = &get_backup_db_excludes($d);
my %exclude = map { $_, 1 } @exclude;
@dbs = grep { !$exclude{$_} } @dbs;

# Create base backup file with meta-information
&$first_print($text{'backup_mysqlinfo'});
my @hosts = &get_mysql_allowed_hosts($d);
my $mymod = &get_domain_mysql_module($d);
my $mod = &require_dom_mysql($d);
my %info = ( 'hosts' => join(' ', @hosts),
		'remote' => $mymod->{'config'}->{'host'} );
my $parameters = &get_mysql_binlog_coords_flag(
	$d, $mymod->{'config'}->{'mysqldump'});
foreach $db (@dbs) {
	if (&foreign_defined($mod, "get_character_set")) {
		$info{'charset_'.$db} = &foreign_call(
			$mod, "get_character_set", $db);
		}
	if (&foreign_defined($mod, "get_collation_order")) {
		$info{'collate_'.$db} = &foreign_call(
			$mod, "get_collation_order", $db);
		}
	}
if ($parameters) {
	# Record which server the binary log coordinates belong to and the
	# log format, so that a restore can validate replay safety
	my %id = &get_mysql_server_identity($d);
	foreach my $k (keys %id) {
		next if (!defined($id{$k}));
		my $ik = $k =~ /^binlog_/ ? $k : 'binlog_'.$k;
		$info{$ik} = $id{$k};
		}
	}
&write_as_domain_user($d, sub { &write_file($file, \%info) });
&$second_print($text{'setup_done'});

# Back them all up
my $db;
my $ok = 1;
foreach $db (@dbs) {
	&$first_print(&text('backup_mysqldump', $db));
	my $dbfile = $file."_".$db;

	# Limit tables to those that aren't excluded
	my %texclude = map { $_, 1 }
			 map { (split(/\./, $_))[1] }
			   grep { /^\Q$db\E\./ || /^\*\./ } @exclude;
	my $tables;
	if (%texclude) {
		$tables = [ grep { !$texclude{$_} }
				 &list_dom_mysql_tables($d, $db) ];
		}

	# Keep the dump charset separate from the saved database defaults
	my ($cs, $err) = &get_mysql_backup_charset($d, $db, $tables);
	if (!defined($err)) {
		# Add native hex options only after charset selection succeeds.
		my $dbparameters = $cs eq 'binary' ?
			&get_mysql_binary_dump_options(
				$mymod->{'config'}->{'mysqldump'},
				$parameters) : $parameters;
		# Keep table filters and binary log options in the dump.
		$err = &foreign_call(
			$mod, "backup_database", $db, $dbfile, 0, 1, undef,
			$cs, undef, $tables, $d->{'user'},
			&mysql_single_transaction($d, $db), 0, $allopts->{'skip'},
			$dbparameters);
		# Mark binary dumps for Unicode import; keep DB defaults.
		$info{'dump_charset_'.$db} = $cs if ($cs eq 'binary');
		}
	if (!$err) {
		# Validate dumps before compression or success reporting.
		$err = &validate_mysql_backup($dbfile);
		}
	if ($err) {
		# Record the failed database in the overall backup result.
		&$second_print(&text('backup_mysqldumpfailed',
				     "<pre>$err</pre>"));
		$ok = 0;
		}
	elsif ($config{'gzip_mysql'} && $compression == 2) {
		# Backup worked .. gzip the file
		unlink($dbfile.".gz");	# Prevent malicious symlink
		my $out = &run_as_domain_user($d, 
			&get_gzip_command()." ".quotemeta($dbfile)." 2>&1");
		if ($?) {
			&$second_print(&text('backup_mysqlgzipfailed',
					     "<pre>$out</pre>"));
			$ok = 0;
			}
		else {
			&$second_print($text{'setup_done'});
			}
		}
	else {
		# No need to compress
		&$second_print($text{'setup_done'});
		}
	}
# Save the binary format markers collected while dumping each database.
&write_as_domain_user($d, sub { &write_file($file, \%info) });
return $ok;
}

# restore_mysql(&domain, file, &opts, &allopts, home-format,
#               &old-domain, as-owner)
# Restores the domain's database dumps and recreates its MySQL login.
sub restore_mysql
{
my ($d, $file, $opts, $allopts, $homefmt, $oldd, $asd) = @_;
my %info;
&read_file($file, \%info);
&require_mysql();

# Fail fast if MySQL is down
my $mysqlmod = &require_dom_mysql($d);
if (!&foreign_call($mysqlmod, "is_mysql_running")) {
	&$first_print($text{'restore_mysqlerunning'});
	return 0;
	}

# Keep every SQL session used by a point-in-time restore out of the binary
# log, so the restore itself cannot contaminate a later replay or retry
my $mysqlpkg = $mysqlmod;
$mysqlpkg =~ s/[^A-Za-z0-9]/_/g;
local ${$mysqlpkg."::disable_session_binlog"} =
	$opts->{'replay_binlogs'} ? 1 : 0;

# Track allowed hosts for restoration after replay preflight succeeds
my @lhosts;

# Work out which databases are in backup
my @dbs;
foreach my $dbfile (glob($file."_*")) {
	if (-r $dbfile) {
		$dbfile =~ /\Q$file\E_(.*)\.gz$/ ||
			$dbfile =~ /\Q$file\E_(.*)$/;
		push(@dbs, [ $1, $dbfile ]);
		}
	}

# When replaying binary logs, check that it is safe and possible for every
# database in the backup, and capture the exact position to stop at, all
# before any destructive changes so that a hopeless replay never leaves a
# half-restored domain and the restore's own statements are never re-applied
my ($replay_stopfile, $replay_stoppos, %replay_coords);
if ($opts->{'replay_binlogs'}) {
	&$first_print($text{'restore_mysqlreplaycheck'});
	my $err = &check_mysql_replay_safety($d, \%info, $asd);
	if (!$err) {
		($replay_stopfile, $replay_stoppos) =
			&get_mysql_binlog_position($d);
		$err = $text{'restore_mysqlreplayoff'}
			if (!$replay_stopfile);
		}
	if (!$err) {
		# All dumps must have coordinates pointing to binary logs
		# that still exist on the server
		foreach my $db (@dbs) {
			my ($logfile, $logpos) =
				&get_mysql_dump_coordinates($db->[1]);
			if (!$logfile) {
				$err = &text('restore_mysqlreplaynone2',
					     $db->[0]);
				last;
				}
			my ($files, $ferr) = &get_mysql_binlog_files(
				$d, $logfile, $replay_stopfile);
			if (!$files) {
				$err = $ferr;
				last;
				}
			$replay_coords{$db->[0]} = [ $logfile, $logpos ];
			}
		}
	if ($err) {
		&$second_print(&text('restore_mysqlreplayerr', $err));
		return 0;
		}
	&$second_print($text{'setup_done'});
	}

# Restore allowed hosts only after all replay checks have passed, so an
# unsupported restore mode cannot change database grants before failing
if (!$d->{'parent'} && $info{'hosts'}) {
	&$first_print($text{'restore_mysqlgrant'});
	@lhosts = &get_mysql_allowed_hosts($d);
	push(@lhosts, split(/\s+/, $info{'hosts'}));
	if (&indexof("%", @lhosts) >= 0 &&
	    &indexof("localhost", @lhosts) < 0 &&
	    &indexof("127.0.0.1", @lhosts) < 0) {
		# If all hosts were allowed previously via % but localhost was
		# not, add it now. This is needed because some MySQL versions
		# (such as the one seen on Ubuntu 12.04) do not allow localhost
		# connections even if % is granted
		push(@lhosts, "localhost");
		}
	@lhosts = &unique(@lhosts);
	my $err = &save_mysql_allowed_hosts($d, \@lhosts);
	if ($err) {
		&$second_print(&text('restore_emysqlgrant', $err));
		return 0;
		}
	else {
		&$second_print($text{'setup_done'});
		}
	}

# If in replication mode, AND the remote MySQL system is the same on both
# systems, do nothing
my $mymod = &get_domain_mysql_module($d);
if ($allopts->{'repl'} && $mymod->{'config'}->{'host'} && $info{'remote'} &&
    $mymod->{'config'}->{'host'} eq $info{'remote'}) {
	&$first_print($text{'restore_mysqldummy'});
	&$second_print(&text('restore_mysqlsameremote', $info{'remote'}));
	if ($d->{'wasmissing'}) {
		# Re-creating in replication mode, so the DBs can be assumed
		# to exist
		$d->{'db_mysql'} = join(" ", map { $_->[0] } @dbs);
		}
	return 1;
	}

# For DBs that exist already, save their user lists for later restore
my (%userdbs, %userpasses, %userplugins);
foreach my $db (&domain_databases($d, [ 'mysql' ])) {
	foreach my $u (&list_mysql_database_users($d, $db->{'name'})) {
		if ($u->[0] ne $d->{'user'} &&
		    $u->[0] ne 'root' &&
		    $u->[0] ne $mymod->{'config'}->{'login'}) {
			push(@{$userdbs{$u->[0]}}, $db->{'name'});
			$userpasses{$u->[0]} = $u->[1];
			$userplugins{$u->[0]} ||= &get_mysql_user_plugin(
				$d, $u->[0]);
			}
		}
	}

if (!$d->{'wasmissing'}) {
	# Only delete and re-create databases if this domain was not created
	# as part of the restore process.
	&$first_print($text{'restore_mysqldrop'});
		{
		local $first_print = \&null_print;	# supress messages
		local $second_print = \&null_print;

		# First clear out all current databases and the MySQL login
		&delete_mysql($d);

		# Now re-set up the login only
		&setup_mysql($d, 1);
		}
	&$second_print($text{'setup_done'});
	}

# Turn off quotas for the domain, to prevent the import failing
&disable_quotas($d);

# Finally, import the data
my $rv = 1;
my %created;
foreach my $db (@dbs) {
	my $clash = &check_mysql_database_clash($d, $db->[0]);
	if ($clash && $d->{'wasmissing'}) {
		# DB already exists, silently ignore it if not empty.
		# This can happen during a restore when MySQL is on a remote
		# system.
		my @tables = &list_dom_mysql_tables($d, $db->[0], 1);
		if (@tables) {
			next;
			}
		}
	&$first_print(&text('restore_mysqlload', $db->[0]));
	if ($clash && !$d->{'wasmissing'}) {
		# DB already exists, and this isn't a newly created domain
		&$second_print($text{'restore_mysqlclash'});
		$rv = 0;
		last;
		}
	&$indent_print();
	if (!$clash) {
		# Recreate the database with its saved charset and collation.
		my $opts = { 'charset' => $info{'charset_'.$db->[0]},
			     'collate' => $info{'collate_'.$db->[0]},
			   };
		&create_mysql_database($d, $db->[0], $opts);
		$created{$db->[0]} = 1;
		}
	&$outdent_print();
	if ($db->[1] =~ /(.*)\.gz$/) {
		# Need to uncompress first
		my $basefile = $1;
		unlink($basefile);	# To prevent malicious link overwrite
		&uncat_file($basefile, "");
		&set_ownership_permissions(
			$d->{'user'}, undef, 0755, $basefile);
		my $out = &run_as_domain_user($d, 
			&get_gunzip_command()." -c ".quotemeta($db->[1]).
			" 2>&1 >".quotemeta($basefile));
		if ($?) {
			&$second_print(&text('restore_mysqlgunzipfailed',
					     "<pre>$out</pre>"));
			$rv = 0;
			last;
			}
		$db->[1] = $basefile;
		}
	# The saved dump format selects the import charset for either login.
	my ($ex, $out);
	if ($asd) {
		# Supply the domain owner's database credentials.
		($ex, $out) = &restore_mysql_dump($d, $db->[0], $db->[1],
				$info{'dump_charset_'.$db->[0]},
				&mysql_user($d), &mysql_pass($d, 1));
		}
	else {
		# Use the MySQL module's configured administrator login.
		($ex, $out) = &restore_mysql_dump($d, $db->[0], $db->[1],
				$info{'dump_charset_'.$db->[0]});
		}
	if ($ex) {
		# Stop before replaying binary logs if the SQL import failed.
		&$second_print(&text('restore_mysqlloadfailed',
				     "<pre>$out</pre>"));
		$rv = 0;
		last;
		}
	else {
		# Report the completed import before any optional log replay.
		&$second_print($text{'setup_done'});
		}

	# Roll the database forward from the binary logs, if requested,
	# using the coordinates validated before the restore began
	if ($opts->{'replay_binlogs'}) {
		&$first_print(&text('restore_mysqlreplay', $db->[0]));
		my ($logfile, $logpos) =
			@{$replay_coords{$db->[0]} || [ ]};
		my $err;
		if (!$logfile) {
			# A requested replay must fail if the dump has no
			# coordinates to start from
			$err = $text{'restore_mysqlreplaynone'};
			}
		else {
			$err = &replay_mysql_binlogs(
				$d, $db->[0], $logfile, $logpos,
				$opts->{'stop_time'},
				$replay_stopfile, $replay_stoppos);
			}
		if ($err) {
			&$second_print(&text('restore_mysqlreplayerr',
					     "<pre>$err</pre>"));
			$rv = 0;
			last;
			}
		else {
			&$second_print(&text('restore_mysqlreplaydone',
					     $logfile, $logpos));
			}
		}
	}

# Re-grant allowed hosts, as deleting and re-creating DBs may have cleared them
if (@lhosts) {
	&save_mysql_allowed_hosts($d, \@lhosts);
	}

# If the restore re-created a domain, the list of databases should be synced
# to those in the backup
if ($d->{'wasmissing'}) {
	$d->{'db_mysql'} = join(" ", map { $_->[0] } @dbs);
	}

# Grant back permissions to any users who had access to the restored DBs
# previously
foreach my $uname (keys %userdbs) {
	my @grant = grep { $created{$_} } @{$userdbs{$uname}};
	if (@grant) {
		&create_mysql_database_user($d, \@grant, $uname, undef,
					    $userpasses{$uname},
					    $userplugins{$uname});
		}
	}

# Restoring virtual MySQL users
my @dbusers_virt = &list_extra_db_users($d);
if (@dbusers_virt) {
	&$first_print($text{'restore_mysqludummy'});
	&$indent_print();
	foreach my $dbuser_virt (@dbusers_virt) {
		&$first_print(&text('restore_mysqludummy2', $dbuser_virt->{'user'}));	
		# If restored user not under the same domain already
		# exists, delete extra user record, and skip it
		if (&check_any_database_user_clash($d, $dbuser_virt->{'user'}) &&
		    $dbuser_virt->{'user'} eq &remove_userdom($dbuser_virt->{'user'}, $d)) {
			&$second_print($text{'restore_emysqluimport2'});
			&delete_extra_user($d, $dbuser_virt);
			next;
			}
		my $err = &create_databases_user($d, $dbuser_virt, 'mysql');
		if ($err) {
			&$second_print(&text('restore_emysqluimport', $err));
			}
		else {
			&$second_print($text{'setup_done'});
			}

		}
	&$outdent_print();
	&$second_print($text{'setup_done'});
	}

# Put quotas back
&enable_quotas($d);

return $rv;
}

# validate_mysql_backup(file)
# Returns an error message if a file doesn't look like a valid MySQL backup
sub validate_mysql_backup
{
my ($dbfile) = @_;
open(DBFILE, "<".$dbfile);
my $first = <DBFILE>;
close(DBFILE);
if ($first =~ /^mysqldump:.*error/i) {
	return $first;
	}
if ($first eq "") {
	return "MySQL backup is empty!";
	}
return undef;
}

# mysql_user(&domain, [always-new])
# Returns the MySQL login name for a domain
sub mysql_user
{
my ($d, $renew) = @_;
&require_mysql();
if ($d->{'parent'}) {
	# Get from parent domain
	return &mysql_user(&get_domain($d->{'parent'}), $renew);
	}
return $d->{'mysql_user'} if (defined($d->{'mysql_user'}) && !$renew);
my $rv = length($d->{'user'}) > $mysql_user_size ?
	  substr($d->{'user'}, 0, $mysql_user_size) : $d->{'user'};
$rv =~ s/\./_/g;
return $rv;
}

# set_mysql_user(&domain, newuser)
# Updates a domain object with a new MySQL username
sub set_mysql_user
{
&require_mysql();
$_[0]->{'mysql_user'} = length($_[1]) > $mysql_user_size ?
	substr($_[1], 0, $mysql_user_size) : $_[1];
}

# mysql_username(username)
# Adjusts a username to be suitable for MySQL
sub mysql_username
{
&require_mysql();
return length($_[0]) > $mysql_user_size ?
	substr($_[0], 0, $mysql_user_size) : $_[0];
}

# set_mysql_pass(&domain, [password])
# Updates a domain object to use the specified login for mysql. Does not
# actually change the database - that must be done by modify_mysql.
sub set_mysql_pass
{
my ($d, $pass) = @_;
if (defined($pass)) {
	$d->{'mysql_pass'} = $pass;
	}
else {
	delete($d->{'mysql_pass'});
	}
delete($d->{'mysql_enc_pass'});		# Clear encrypted password, as we
					# have a plain password now
}

# mysql_pass(&domain)
# Returns the plain-text password for the MySQL admin for this domain
sub mysql_pass
{
my ($d) = @_;
if ($d->{'parent'}) {
	# Password comes from parent domain
	my $parent = &get_domain($d->{'parent'});
	return &mysql_pass($parent);
	}
return $d->{'mysql_pass'} ne '' ? $d->{'mysql_pass'} : $d->{'pass'};
}

# mysql_enc_pass(&domain)
# If this domain has only a pre-encrypted MySQL password, return it
sub mysql_enc_pass
{
return $_[0]->{'mysql_enc_pass'};
}

# mysql_escape(string)
# Returns a string with quotes escaped, for use in SQL
sub mysql_escape
{
my ($rv) = @_;
$rv =~ s/'/''/g;
return $rv;
}

# mysql_size(&domain, dbname, [size-only])
# Returns the size, number of tables in a database, size included in a
# domain's Unix quota, and number of files.
sub mysql_size
{
my ($d, $dbname, $sizeonly) = @_;
&require_mysql();
my ($size, $qsize, $count);
my $dd = &get_mysql_database_dir($d, $dbname);
if ($dd) {
	# Can check actual on-disk size
	($size, undef, $count) = &recursive_disk_usage_mtime($dd);
	my @dst = stat($dd);
	if (&has_group_quotas() && &has_mysql_quotas() &&
            $dst[5] == $d->{'gid'}) {
		$qsize = $size;
		}
	}
else {
	# Use 'show table status'
	$size = 0;
	$count = 0;
	eval {
		local $main::error_must_die = 1;
		my $rv = &execute_dom_sql($d, $dbname, "show table status");
		foreach my $r (@{$rv->{'data'}}) {
			$size += $r->[6];
			$count++;
			}
		};
	if ($@) {
		$size = $count = undef;
		}
	}
my @tables;
if (!$sizeonly) {
	eval {
		# Make sure DBI errors don't cause a total failure
		local $main::error_must_die = 1;
		if ($d->{'provision_mysql'}) {
			# Stop supports_views from trying to access the
			# 'mysql' DB
			$mysql::supports_views_cache = 0;
			}
		@tables = &list_dom_mysql_tables($d, $dbname, 1);
		};
	}
return ($size, scalar(@tables), $qsize, $count);
}

# check_mysql_database_clash(&domain, dbname)
# Check if some MySQL database already exists
sub check_mysql_database_clash
{
my ($d, $name) = @_;
&require_mysql();
if ($d->{'provision_mysql'}) {
	# Check on provisioning server
	my ($ok, $msg) = &provision_api_call(
		"check-mysql-database", { 'database' => $name });
	&error(&text('provision_emysqldbcheck', $msg)) if (!$ok);
	return $msg =~ /host=/ ? 1 : 0;
	}
else {
	# Check locally
	my @dblist = &list_dom_mysql_databases($d);
	return &indexof($name, @dblist) >= 0 ? 1 : 0;
	}
}

# create_mysql_database(&domain, dbname, &opts)
# Add one database to this domain, and grants access to it to the user
sub create_mysql_database
{
my ($d, $dbname, $opts) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my @dbs = split(/\s+/, $d->{'db_mysql'});

if ($d->{'provision_mysql'}) {
	# Create the database on the provisioning server
	&$first_print(&text('setup_mysqldb_provision', $dbname));
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => &mysql_user($d),
		     'host' => $mymod->{'config'}->{'host'},
		     'database' => $dbname };
	$info->{'charset'} = $opts->{'charset'} if ($opts->{'charset'});
	$info->{'collate'} = $opts->{'collate'} if ($opts->{'collate'});
	my ($ok, $msg) = &provision_api_call(
		"provision-mysql-database", $info, 0);
	if (!$ok) {
		&release_lock_mysql($d);
		&$second_print(&text('setup_emysqldb_provision', $msg));
		return 0;
		}
	&$second_print($text{'setup_done'});
	}
else {
	# Create the database locally, unless it already exists
	if (&indexof($dbname, &list_dom_mysql_databases($d)) < 0) {
		if ($d->{'mysql_module'} ne 'mysql') {
			my $host = &get_database_host_mysql($d);
			&$first_print(&text('setup_mysqldb2', $dbname, $host));
			}
		else {
			&$first_print(&text('setup_mysqldb', $dbname));
			}
		&execute_dom_sql($d, $mysql::master_db,
				 "create database ".&mysql::quotestr($dbname).
				 ($opts->{'charset'} ?
				 " character set $opts->{'charset'}" : "").
				 ($opts->{'collate'} ?
				 " collate $opts->{'collate'}" : ""));
		}
	else {
		&$first_print(&text('setup_mysqldbimport', $dbname));
		}

	# Make the DB accessible to the domain owner
	&grant_mysql_database($d, $dbname);
	&$second_print($text{'setup_done'});
	}
push(@dbs, $dbname);
$d->{'db_mysql'} = join(" ", &unique(@dbs));
&release_lock_mysql($d);
return 1;
}

# grant_mysql_database(&domain, dbname)
# Adds MySQL permission entries to grant the domain owner access to some DB,
# and sets file ownership so that quotas work.
sub grant_mysql_database
{
my ($d, $dbname) = @_;
&require_mysql();
&obtain_lock_mysql($d);

if ($d->{'provision_mysql'}) {
	# Call remote API to grant access
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => &mysql_user($d),
		     'host' => $mymod->{'config'}->{'host'},
		     'add-database' => $dbname };
	my ($ok, $msg) = &provision_api_call("modify-mysql-login", $info, 0);
	&error(&text('user_emysqlprov', $msg)) if (!$ok);
	}
else {
	# Add db entries for the user for each host
	my @hosts = &get_mysql_hosts($d);
	my $user = &mysql_user($d);
	foreach my $h (@hosts) {
		&create_mysql_db_grant($d, $h, $dbname, $user);
		}

	# Set group ownership of database directory, to enforce quotas
	my $dd = &get_mysql_database_dir($d, $dbname);
	my $tmpl = &get_template($d->{'template'});
	if ($tmpl->{'mysql_chgrp'} && $dd) {
		&system_logged("chgrp -R $d->{'group'} ".quotemeta($dd));
		&system_logged("chmod +s ".quotemeta($dd));
		}
	}
&release_lock_mysql($d);
}

# delete_mysql_database(&domain, dbname, ...)
# Remove one or more MySQL database from this domain
sub delete_mysql_database
{
my ($d, @dbnames) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my @dbs = split(/\s+/, $d->{'db_mysql'});
my @missing;
my $failed = 0;

if ($d->{'provision_mysql'}) {
	# Delete on provisioning server
	&$first_print(&text('delete_mysqldb_provision', join(", ", @dbnames)));
	my $mymod = &get_domain_mysql_module($d);
	foreach my $db (@dbnames) {
		my $info = { 'database' => $db,
			     'host' => $mymod->{'config'}->{'host'} };
		my ($ok, $msg) = &provision_api_call(
			"unprovision-mysql-database", $info, 0);
		if (!$ok) {
			&$second_print(
				&text('delete_emysqldb_provision', $msg));
			$failed++;
			}
		@dbs = grep { $_ ne $db } @dbs;
		}
	}
else {
	# Delete locally
	my @dblist = &list_dom_mysql_databases($d);
	&$first_print(&text('delete_mysqldb', join(", ", @dbnames)));
	foreach my $db (@dbnames) {
		my $qdb = &quote_mysql_database($db);
		if (&indexof($db, @dblist) >= 0) {
			# Drop the DB
			&execute_dom_sql($d, 
				$mysql::master_db, "drop database ".
				&mysql::quotestr($db));
			if (defined(&mysql::delete_database_backup_job)) {
				&mysql::delete_database_backup_job($db);
				}
			}
		else {
			push(@missing, $db);
			&$second_print(&text('delete_mysqlmissing', $db));
			$failed++;
			}
		@dbs = grep { $_ ne $db } @dbs;
		}

	# Drop permissions
	foreach my $db (@dbnames) {
		&revoke_mysql_database($d, $db);
		}
	}

$d->{'db_mysql'} = join(" ", &unique(@dbs));
&release_lock_mysql($d);
if (!$failed) {
	&$second_print($text{'setup_done'});
	}
}

# revoke_mysql_database(&domain, dbname)
# Remove a domain's access to a MySQL database, by delete from the db table.
# Also resets group permissions.
sub revoke_mysql_database
{
my ($d, $dbname) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my @oldusers = &list_mysql_database_users($d, $dbname);
my @users = &list_domain_users($d, 1, 1, 1, 0);
my @unames = ( &mysql_user($d),
		  map { &mysql_username($_->{'user'}) } @users );

# Take away MySQL permissions for users in this domain
foreach my $uname (@unames) {
	&delete_mysql_db_grant($d, $dbname, $uname);
	}

# If any users had access to this DB only, remove them too
my $duser = &mysql_user($d);
foreach my $up (grep { $_->[0] ne $duser } @oldusers) {
	# XXX why is this query needed when we already know the DB?
	my $o = &execute_dom_sql($d, $mysql::master_db, "select db from db where user = '$up->[0]'");
	if (!@{$o->{'data'}}) {
		&execute_user_deletion_sql($d, undef, $up->[0]);
		}
	}

# Fix group owner, if the DB still exists, by setting to the owner of the
# 'mysql' database
my $tmpl = &get_template($d->{'template'});
my $dd = &get_mysql_database_dir($d, $dbname);
if ($tmpl->{'mysql_chgrp'} && $dd && -d $dd) {
	my @st = stat("$dd/../mysql");
	my $group = scalar(@st) ? $st[5] : "mysql";
	&system_logged("chgrp -R $group ".quotemeta($dd));
	}
&release_lock_mysql($d);
}

# get_mysql_database_dir(&domain, db)
# Returns the directory in which a DB's files are stored, or undef if unknown.
# If MySQL is running remotely, this will always return undef.
sub get_mysql_database_dir
{
my ($d, $db) = @_;
&require_mysql();
return undef if ($d->{'provision_mysql'});
return undef if (!$db);
my $mymod = &require_dom_mysql($d);
my %myconfig = &foreign_config($mymod);
return undef if ($myconfig{'host'} &&
		 $myconfig{'host'} ne 'localhost' &&
		 &to_ipaddress($myconfig{'host'}) ne
			&to_ipaddress(&get_system_hostname()));
my $mysql_dir;
my $conf = &foreign_call($mymod, "get_mysql_config");
my ($mysqld) = grep { $_->{'name'} eq 'mysqld' ||
		      $_->{'name'} eq 'mariadbd' } @$conf;
my $dir;
if ($mysqld) {
	$dir = &foreign_call($mymod, "find_value",
			     "datadir", $mysqld->{'members'});
	}
$dir ||= $myconfig{'mysql_data'};
return undef if (!-d $dir);
my $escdb = $db;
$escdb =~ s/-/\@002d/g;
if (-d "$myconfig{'mysql_data'}/$escdb") {
	return "$myconfig{'mysql_data'}/$escdb";
	}
else {
	return "$myconfig{'mysql_data'}/$db";
	}
}

# get_mysql_hosts(&domain, [always-from-template])
# Returns the allowed MySQL hosts for some domain, to be used when creating.
# Uses hosts the user has currently by default, or those from the template.
# If always-from-template == 0, then hosts already granted will be used if
#   there are any, otherwise the template hosts will be used
# If always-from-template == 1, then hosts already granted will never be used.
#   Instead, those from the template will be used.
# If always-from-template == 2, then template hosts will be used AND we will
#   assume that we're connecting to a remote system.
# If always-from-template == 3, then only existing hosts will be used
sub get_mysql_hosts
{
my ($d, $always) = @_;
&require_mysql();
my @hosts;
if (!$always) {
	@hosts = &get_mysql_allowed_hosts($d);
	}
if (!@hosts) {
	# Fall back to those from template
	my $tmpl = &get_template($d->{'template'});
	@hosts = $tmpl->{'mysql_hosts'} eq "none" ? ( ) :
	    split(/\s+/, &substitute_domain_template(
				$tmpl->{'mysql_hosts'}, $d));
	@hosts = ( 'localhost', '127.0.0.1' ) if (!@hosts);
	my $mymod = &require_dom_mysql($d);
	my %myconfig = &foreign_config($mymod);
	if ($always == 2 ||
	    $myconfig{'host'} && $myconfig{'host'} ne 'localhost') {
		# Remove localhost from hosts as we are creating on the remote
		@hosts = grep { $_ ne 'localhost' && !/^127\./ } @hosts;

		# Add this host too, as we are talking to a remote server
		my $myhost = &get_system_hostname();
		my $myip = &to_ipaddress($myhost);
		if ($myip =~ /^127\./) {
			# Try again to get an actual IP address
			($myip) = grep { &check_ipaddress($_) &&
					 $_ !~ /^127\./ }
				       &active_ip_addresses();
			}
		push(@hosts, $myip) if ($myip);
		push(@hosts, $myhost) if ($myhost);
		}
	if (&indexof("%", @hosts) >= 0) {
		# All hosts allowed - no need for other entries
		@hosts = ( "%" );
		}
	}
return &unique(@hosts);
}

# list_mysql_database_users(&domain, db)
# Returns a list of MySQL users and passwords who can access some database. Each
# value in the returned array is a hash ref containing the username, hashed
# password, a list of allowed hosts
sub list_mysql_database_users
{
my ($d, $db) = @_;
&require_mysql();
if ($d->{'provision_mysql'}) {
	# Fetch from provisioning server
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'host' => $mymod->{'config'}->{'host'},
		     'database' => $db };
	my ($ok, $msg) = &provision_api_call(
		"list-provision-mysql-users", $info, 1);
	&error(&text('user_emysqllist', $msg)) if (!$ok);
	my @rv;
	foreach my $u (@$msg) {
		push(@rv, [ $u->{'name'}, $u->{'values'}->{'pass'} ]);
		}
	return @rv;
	}
else {
	# Query local MySQL server
	my $qdb = &quote_mysql_database($db);
	my $rv;
	eval {
		# Try old password column first
		local $main::error_must_die = 1;
		$rv = &execute_dom_sql($d, $mysql::master_db, "select user.user,user.password,db.host from user,db where db.user = user.user and (db.db = '$db' or db.db = '$qdb')");
		};
	if ($@ || @{$rv->{'data'}} && $rv->{'data'}->[0]->[1] eq '') {
		# Try new mysql user table format if the password query failed,
		# or if the password was empty
		eval {
			local $main::error_must_die = 1;
			$rv = &execute_dom_sql($d, $mysql::master_db, "select user.user,user.authentication_string,db.host from user,db where db.user = user.user and (db.db = '$db' or db.db = '$qdb')");
			};
		}
	my (@rv, %done);
	foreach my $r (@{$rv->{'data'}}) {
		my $u = $done{$r->[0]};
		if (!$u) {
			$u = [ $r->[0], $r->[1], [ $r->[2] ] ];
			push(@rv, $u);
			$done{$r->[0]} = $u;
			}
		else {
			$u->[2] = [ &unique(@{$u->[2]}, $r->[2]) ];
			}
		}
	return @rv;
	}
}

# check_mysql_user_clash(&domain, username)
# Returns 1 if some user exists on the MySQL server
sub check_mysql_user_clash
{
my ($d, $user) = @_;
&require_mysql();
return 1 if ($user eq 'root');	# Never available
if ($d->{'provision_mysql'}) {
	# Query provisioning server
	my ($ok, $msg) = &provision_api_call(
		"check-mysql-login", { 'user' => $user });
	&error(&text('provision_emysqlcheck', $msg)) if (!$ok);
	return $msg =~ /host=/ ? 1 : 0;
	}
else {
	# Check locally
	my $rv = &execute_dom_sql($d, $mysql::master_db,
		"select user from user where user = ?", $user);
	return @{$rv->{'data'}} ? 1 : 0;
	}
}

# create_mysql_database_user(&domain, &dbs, username, plain-pass, [enc-pass],
#			     [auth-plugin])
# Adds one mysql user, who can access multiple databases
sub create_mysql_database_user
{
my ($d, $dbs, $user, $pass, $encpass, $auth_plugin) = @_;
&require_mysql();
&obtain_lock_mysql($d);
if ($d->{'provision_mysql'}) {
	# Create on provisioning server
	my $info = { 'user' => $user };
	if ($encpass) {
		$info->{'encpass'} = $encpass;
		}
	else {
		$info->{'pass'} = $pass;
		}
	my @hosts = map { &to_ipaddress($_) } &get_mysql_hosts($d, 2);
	$info->{'remote'} = \@hosts;
	$info->{'database'} = $dbs;
	my $conns = &get_mysql_user_connections($d, 1);
	$info->{'conns'} = $conns if ($conns);
	my ($ok, $msg) = &provision_api_call(
		"provision-mysql-login", $info, 0);
	if (!$ok) {
		&error(&text('setup_emysqluser_provision', $msg));
		}
	}
else {
	# Create locally
	my $myuser = &mysql_username($user);
	my @hosts = &get_mysql_hosts($d, 1);
	foreach my $h (@hosts) {
		&execute_user_deletion_sql($d, $h, $user);
		&execute_user_creation_sql($d, $h, $myuser, 
		      $encpass ? "'".&mysql_escape($encpass)."'" :undef,
		      $pass, $auth_plugin);
		my $db;
		foreach $db (@$dbs) {
			&create_mysql_db_grant($d, $h, $db, $myuser);
			}
		&set_mysql_user_connections($d, $h, $myuser, 1);
		}
	}
&release_lock_mysql($d);
}

# delete_mysql_database_user(&domain, username)
# Removes one database user and his access to all databases
sub delete_mysql_database_user
{
my ($d, $user) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my $myuser = &mysql_username($user);
if ($d->{'provision_mysql'}) {
	# Delete on provisioning server
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => $myuser,
		     'host' => $mymod->{'config'}->{'host'} };
	my ($ok, $msg) = &provision_api_call(
		"unprovision-mysql-login", $info, 0);
	&error(&text('user_emysqldelete', $msg)) if (!$ok);
	}
else {
	# Delete locally
	&execute_user_deletion_sql($d, undef, $myuser, 1);
	}
&release_lock_mysql($d);
}

# modify_mysql_database_user(&domain, &olddbs, &dbs, oldusername, username,
#			     [password], [encrypted-password])
# Renames or changes the password for a database user, and his list of allowed
# mysql databases
sub modify_mysql_database_user
{
my ($d, $olddbs, $dbs, $olduser, $user, $pass, $encpass) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my $myuser = &mysql_username($user);
my $myolduser = &mysql_username($olduser);
if ($d->{'provision_mysql'}) {
	# Update on provisioning server
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => $myolduser,
		     'host' => $mymod->{'config'}->{'host'} };
	if ($olduser ne $user) {
		$info->{'new-user'} = $myuser;
		}
	if ($encpass) {
		$info->{'encpass'} = $encpass;
		}
	elsif (defined($pass)) {
		$info->{'pass'} = $pass;
		}
	if (join(" ", @$dbs) ne join(" ", @$olddbs)) {
		$info->{'database'} = join("\0", @$dbs);
		}
	if (keys %$info > 1) {
		my ($ok, $msg) = &provision_api_call(
			"modify-mysql-login", $info, 0);
		&error(&text('user_emysqlprov', $msg)) if (!$ok);
		}
	}
else {
	# Update locally
	if ($olduser ne $user) {
		# Change the username
		&execute_user_rename_sql($d, $myolduser, $myuser);
		}
	if (defined($pass)) {
		# Change the password
		if ($encpass && !$pass) {
			&execute_password_change_sql(
				$d, $myuser, "'".&mysql_escape($encpass)."'");
			}
		else {
			&execute_password_change_sql(
			    $d, $myuser, undef, $pass);
			}
		}
	if (join(" ", @$dbs) ne join(" ", @$olddbs)) {
		# Update accessible database list
		my @hosts = &get_mysql_user_allowed_hosts($d, $myuser);
		my %keep = map { $_ => 1 } @$dbs;
		my $h;
		foreach $h (@hosts) {
			my $db;
			foreach $db (@$olddbs) {
				next if ($keep{$db});
				&delete_mysql_db_grant($d, $db, $myuser, $h);
				}
			foreach $db (@$dbs) {
				&create_mysql_db_grant($d, $h, $db, $myuser);
				}
			}
		}
	}
&release_lock_mysql($d);
}

# list_mysql_tables(&domain, database)
# Returns a list of tables in the given database
sub list_mysql_tables
{
my ($d, $db) = @_;
&require_mysql();
return &list_dom_mysql_tables($d, $db, 1);
}

# get_database_host_mysql([&domain])
# Returns the hostname of the server on which MySQL is actually running
sub get_database_host_mysql
{
my ($d) = @_;
my $mymod = &require_dom_mysql($d);
my %myconfig = &foreign_config($mymod);
return $myconfig{'host'} || 'localhost';
}

# get_database_port_mysql([&domain])
# Returns the port on the server on which MySQL is actually running
sub get_database_port_mysql
{
my ($d) = @_;
my $mymod = &require_dom_mysql($d);
my %myconfig = &foreign_config($mymod);
return $myconfig{'port'} || 3306;
}

# get_database_ssl_mysql([&domain])
# Returns 1 if connections to MySQL should be made using SSL
sub get_database_ssl_mysql
{
my ($d) = @_;
my $mymod = &require_dom_mysql($d);
my %myconfig = &foreign_config($mymod);
return $myconfig{'ssl'};
}

# sysinfo_mysql()
# Returns the MySQL version
sub sysinfo_mysql
{
&require_mysql();
return ( ) if ($config{'provision_mysql'});
my $v = &get_dom_remote_mysql_version();
return ( [ $text{'sysinfo_mysql'}, $v ] );
}

sub startstop_mysql
{
my ($typestatus) = @_;
&require_mysql();
return ( ) if ($config{'provision_mysql'} ||
	       !&mysql::is_mysql_local());	# cannot stop/start remote
my $r = defined($typestatus->{'mysql'}) ?
		$typestatus->{'mysql'} == 1 :
		&mysql::is_mysql_running();
my @links = ( { 'link' => '/mysql/',
		   'desc' => $text{'index_mymanage'},
		   'manage' => 1 } );
if ($r == 1) {
	return ( { 'status' => 1,
		   'name' => $text{'index_myname'},
		   'desc' => $text{'index_mystop'},
		   'restartdesc' => $text{'index_myrestart'},
		   'longdesc' => $text{'index_mystopdesc'},
		   'links' => \@links } );
	}
elsif ($r == 0) {
	return ( { 'status' => 0,
		   'name' => $text{'index_myname'},
		   'desc' => $text{'index_mystart'},
		   'longdesc' => $text{'index_mystartdesc'},
		   'links' => \@links } );
	}
else {
	return ( );
	}
}

sub stop_service_mysql
{
&require_mysql();
return &mysql::stop_mysql();
}

sub start_service_mysql
{
&require_mysql();
return &mysql::start_mysql();
}

# restart_mysql_server()
# Called from post-actions to restart MySQL and print stuff
sub restart_mysql_server
{
&$first_print($text{'mysql_restarting'});
if (&mysql::is_mysql_running() <= 0) {
	&$second_print($text{'mysql_erestarting'});
	}
else {
	&mysql::stop_mysql();
	my $err = &mysql::start_mysql();
	if ($err) {
		&$second_print(&text('copycert_emysqlstart', $err));
		}
	else {
		&$second_print($text{'setup_done'});
		}
	}
}

# unquote_mysql_database(name)
# Returns a MySQL escaped database name like \% and \_ unescaped
sub unquote_mysql_database
{
my ($db) = @_;
$db =~ s/\\_/_/g;
$db =~ s/\\%/%/g;
return $db;
}

# quote_mysql_database(name)
# Returns a MySQL database name with % and _ characters escaped
sub quote_mysql_database
{
my ($db) = @_;
$db =~ s/_/\\_/g;
$db =~ s/%/\\%/g;
return $db;
}

# show_template_mysql(&tmpl)
# Outputs HTML for the database template options. Settings shared by MySQL and
# PostgreSQL come first, followed by those for each enabled database type.
sub show_template_mysql
{
my ($tmpl) = @_;
my %dbtypes = map { $_, 1 } &list_template_database_types();

# Default database name template
print &ui_table_row(&hlink($text{'tmpl_mysql'}, "template_mysql"),
	&none_def_input("mysql", $tmpl->{'mysql'}, $text{'tmpl_mysqlpat'}, 1,
			0, undef, [ "mysql" ]).
	&ui_textbox("mysql", $tmpl->{'mysql'}, 20));

# Enforced suffix for database names
print &ui_table_row(&hlink($text{'tmpl_mysql_suffix'}, "template_mysql_suffix"),
	&none_def_input("mysql_suffix", $tmpl->{'mysql_suffix'},
		        $text{'tmpl_mysqlpat'}, 0, 0, undef,
			[ "mysql_suffix" ]).
	&ui_textbox("mysql_suffix", $tmpl->{'mysql_suffix'} eq "none" ?
					undef : $tmpl->{'mysql_suffix'}, 20));

# Create DB at virtual server creation?
print &ui_table_row(&hlink($text{'tmpl_mysql_mkdb'}, "template_mysql_mkdb"),
	&ui_radio("mysql_mkdb", $tmpl->{'mysql_mkdb'},
		[ [ 1, $text{'yes'} ], [ 0, $text{'no'} ],
		  ($tmpl->{'default'} ? ( ) : ( [ "", $text{'default'} ] ) )]));

# Update database usernames to match domain?
print &ui_table_row(&hlink($text{'tmpl_mysql_nouser'}, "template_mysql_nouser"),
	&ui_radio("mysql_nouser", $tmpl->{'mysql_nouser'},
		[ [ 0, $text{'yes'} ], [ 1, $text{'no'} ],
		  ($tmpl->{'default'} ? ( ) : ( [ "", $text{'default'} ] ) )]));

# Update database passwords to match domain?
if (!$tmpl->{'hashpass'}) {
	print &ui_table_row(&hlink($text{'tmpl_mysql_nopass2'},
				   "template_mysql_nopass"),
		&ui_radio("mysql_nopass", $tmpl->{'mysql_nopass'},
			[ [ 0, $text{'tmpl_mysql_nopass_sync'} ],
			  [ 1, $text{'tmpl_mysql_nopass_same'} ],
			  [ 2, $text{'tmpl_mysql_nopass_random'} ],
			  ($tmpl->{'default'} ? ( ) :
			     ( [ "", $text{'default'} ] ) )]));
	}

if ($dbtypes{'mysql'}) {
	# Settings that only apply to MySQL
	&require_mysql();
	print &ui_table_hr();

	# Additional host wildcards to add
	# Deprecated, so only show if already set
	if ($tmpl->{'mysql_wild'}) {
		print &ui_table_row(&hlink($text{'tmpl_mysql_wild'},
					   "template_mysql_wild"),
			&none_def_input("mysql_wild", $tmpl->{'mysql_wild'},
					$text{'tmpl_mysqlpat'}, 1, 0, undef,
					[ "mysql_wild" ]).
			&ui_textbox("mysql_wild", $tmpl->{'mysql_wild'}, 20));
		}

	# Additonal allowed hosts
	print &ui_table_row(&hlink($text{'tmpl_mysql_hosts'},
				   "template_mysql_hosts"),
		&none_def_input("mysql_hosts", $tmpl->{'mysql_hosts'},
				$text{'tmpl_mysqlh'}, 0, 0, undef,
				[ "mysql_hosts" ]).
		&ui_textbox("mysql_hosts", $tmpl->{'mysql_hosts'} eq "none" ?
					   "" : $tmpl->{'mysql_hosts'}, 40));

	# Make MySQL DBs group-owned by domain, for quotas?
	if (-d $mysql::config{'mysql_data'} &&
	    !$config{'provision_mysql'}) {
		print &ui_table_row(&hlink($text{'tmpl_mysql_chgrp'},
					   "template_mysql_chgrp"),
			&ui_radio("mysql_chgrp", $tmpl->{'mysql_chgrp'},
				[ [ 1, $text{'yes'} ],
				  [ 0, $text{'no'} ],
				  ($tmpl->{'default'} ? ( ) :
					( [ "", $text{'default'} ] ) )]));
		}

	# Character set and collation menus share the default choice
	my $csdef = "&lt;$text{'tmpl_mysql_charsetdef'}&gt;";
	if (&get_dom_remote_mysql_version() >= 4.1) {
		# Default MySQL character set
		print &ui_table_row(&hlink($text{'tmpl_mysql_charset'},
					   "template_mysql_charset"),
		    &ui_select("mysql_charset",  $tmpl->{'mysql_charset'},
			[ $tmpl->{'default'} ? ( ) :
			    ( [ "", $csdef ] ),
			  [ "none", "&lt;$text{'tmpl_mysql_charsetnone'}&gt;" ],
			  map { [ $_->[0], $_->[0]." (".$_->[1].")" ] }
			      &list_mysql_character_sets() ]));
		}

	if (&get_dom_remote_mysql_version() >= 5) {
		# Default MySQL collation order
		print &ui_table_row(&hlink($text{'tmpl_mysql_collate'},
					   "template_mysql_collate"),
		    &ui_select("mysql_collate",  $tmpl->{'mysql_collate'},
			[ $tmpl->{'default'} ? ( ) :
			    ( [ "", $csdef ] ),
			  [ "none", "&lt;$text{'tmpl_mysql_charsetnone'}&gt;" ],
			  map { $_->[0] } &list_mysql_collation_orders() ]));
		}

	# Max DB connections for domain owner
	my $c = $tmpl->{'mysql_conns'};
	$c = "" if ($c eq "none");
	print &ui_table_row(&hlink($text{'tmpl_mysql_conns'},
				   "template_mysql_conns"),
			    &none_def_input("mysql_conns",
					    $tmpl->{'mysql_conns'},
					    $text{'tmpl_mysql_maxconns'}, 0, 0,
					    $text{'tmpl_mysql_unlimited'}).
			    &ui_textbox("mysql_conns", $c, 5));

	# Max DB connections for mailbox users
	my $uc = $tmpl->{'mysql_uconns'};
	$uc = "" if ($uc eq "none");
	print &ui_table_row(&hlink($text{'tmpl_mysql_uconns'},
				   "template_mysql_uconns"),
			    &none_def_input("mysql_uconns",
					    $tmpl->{'mysql_uconns'},
					    $text{'tmpl_mysql_maxconns'}, 0, 0,
					    $text{'tmpl_mysql_unlimited'}).
			    &ui_textbox("mysql_uconns", $uc, 5));
	}

if ($dbtypes{'postgres'}) {
	# Settings that only apply to PostgreSQL
	print &ui_table_hr();
	&show_template_postgres($tmpl);
	}
}

# parse_template_mysql(&tmpl)
# Updates the database template options from %in. Only settings for enabled
# database types are shown, so only those are saved.
sub parse_template_mysql
{
my ($tmpl) = @_;
my %dbtypes = map { $_, 1 } &list_template_database_types();

# Save settings shared by MySQL and PostgreSQL
if ($in{'mysql_mode'} == 1) {
	$tmpl->{'mysql'} = undef;
	}
else {
	$in{'mysql'} =~ /^\S+$/ || &error($text{'tmpl_emysql'});
	$tmpl->{'mysql'} = $in{'mysql'};
	}
if ($in{'mysql_suffix_mode'} == 0) {
	$tmpl->{'mysql_suffix'} = "none";
	}
elsif ($in{'mysql_suffix_mode'} == 1) {
	$tmpl->{'mysql_suffix'} = undef;
	}
else {
	$in{'mysql_suffix'} =~ /\S/ || &error($text{'tmpl_emysql_suffix'});
	$tmpl->{'mysql_suffix'} = $in{'mysql_suffix'};
	}
$tmpl->{'mysql_mkdb'} = $in{'mysql_mkdb'};
if (!$tmpl->{'hashpass'}) {
	$tmpl->{'mysql_nopass'} = $in{'mysql_nopass'};
	}
$tmpl->{'mysql_nouser'} = $in{'mysql_nouser'};

if ($dbtypes{'mysql'}) {
	# Save settings that only apply to MySQL
	&require_mysql();
	if (defined($in{'mysql_wild_mode'})) {
		if ($in{'mysql_wild_mode'} == 1) {
			$tmpl->{'mysql_wild'} = undef;
			}
		else {
			$in{'mysql_wild'} =~ /^\S*$/ ||
				&error($text{'tmpl_emysql_wild'});
			$tmpl->{'mysql_wild'} = $in{'mysql_wild'};
			}
		}
	if ($in{'mysql_hosts_mode'} == 0) {
		$tmpl->{'mysql_hosts'} = "none";
		}
	elsif ($in{'mysql_hosts_mode'} == 1) {
		$tmpl->{'mysql_hosts'} = undef;
		}
	else {
		$in{'mysql_hosts'} =~ /\S/ ||
			&error($text{'tmpl_emysql_hosts'});
		$tmpl->{'mysql_hosts'} = $in{'mysql_hosts'};
		}
	if (-d $mysql::config{'mysql_data'} &&
	    !$config{'provision_mysql'}) {
		$tmpl->{'mysql_chgrp'} = $in{'mysql_chgrp'};
		}
	if (&get_dom_remote_mysql_version() >= 4.1) {
		$tmpl->{'mysql_charset'} = $in{'mysql_charset'};
		$tmpl->{'mysql_collate'} = $in{'mysql_collate'};
		}

	$in{'mysql_conns_mode'} < 2 || $in{'mysql_conns'} =~ /^[1-9]\d*$/ ||
		&error($text{'tmpl_emysql_conns'});
	$tmpl->{'mysql_conns'} = &parse_none_def("mysql_conns");

	$in{'mysql_uconns_mode'} < 2 || $in{'mysql_uconns'} =~ /^[1-9]\d*$/ ||
		&error($text{'tmpl_emysql_conns'});
	$tmpl->{'mysql_uconns'} = &parse_none_def("mysql_uconns");
	}

# Save settings that only apply to PostgreSQL
&parse_template_postgres($tmpl)
	if ($dbtypes{'postgres'} && defined($in{'postgres_encoding'}));
}

# creation_form_mysql(&domain)
# Returns options for a new mysql database
sub creation_form_mysql
{
my ($d) = @_;
&require_mysql();
my $rv;
if (&get_dom_remote_mysql_version($d) >= 4.1) {
	my $tmpl = &get_template($d->{'template'});

	# Character set
	my @charsets = &list_mysql_character_sets($d);
	my $cs = $tmpl->{'mysql_charset'};
	$cs = "" if ($cs eq "none");
	$rv .= &ui_table_row($text{'database_charset'},
		     &ui_select("mysql_charset", $cs,
				[ [ undef, "&lt;$text{'default'}&gt;" ],
				  map { [ $_->[0], $_->[0]." (".$_->[1].")" ] }
				      @charsets ]));

	# Collation order
	my $cl = $tmpl->{'mysql_collate'};
	$cl = "" if ($cs eq "none");
	my @colls = &list_mysql_collation_orders($d);
	if (@colls) {
		my %csmap = map { $_->[0], $_->[1] } @charsets;
		$rv .= &ui_table_row($text{'database_collate'},
		     &ui_select("mysql_collate", $cl,
			[ [ undef, "&lt;$text{'default'}&gt;" ],
			  map { [ $_->[0], $_->[0]." (".$csmap{$_->[1]}.")" ] }
			      @colls ]));
		}
	}
return $rv;
}

# creation_parse_mysql(&domain, &in)
# Parse the form generated by creation_form_mysql, and return a structure
# for passing to create_mysql_database
sub creation_parse_mysql
{
my ($d, $in) = @_;
my $opts = { 'charset' => $in->{'mysql_charset'},
		'collate' => $in->{'mysql_collate'} };
return $opts;
}

# get_mysql_allowed_hosts(&domain)
# Returns a list of hostnames or IP addresses from which a domain's user is
# allowed to connect to MySQL.
sub get_mysql_allowed_hosts
{
my ($d) = @_;
return &get_mysql_user_allowed_hosts($d, &mysql_user($d));
}

# get_mysql_allowed_hosts(&domain, username)
# Returns a list of hostnames or IP addresses from which a specific MySQL user
# is allowed to connect.
sub get_mysql_user_allowed_hosts
{
my ($d, $user) = @_;
&require_mysql();
if ($d->{'provision_mysql'}) {
	# Query provisioning server
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'host' => $mymod->{'config'}->{'host'},
		     'user' => $user };
	my ($ok, $msg) = &provision_api_call(
		"list-provision-mysql-users", $info, 1);
	&error(&text('user_emysqllist', $msg)) if (!$ok);
	return split(/\s+/, $msg->[0]->{'values'}->{'hosts'}->[0]);
	}
else {
	# Get from local DB
	my $data = &execute_dom_sql($d, $mysql::master_db,
	    "select distinct host from user where user = ?", $user);
	return map { $_->[0] } @{$data->{'data'}};
	}
}

# save_mysql_allowed_hosts(&domain, &hosts)
# Sets the list of hosts from which this domain's MySQL user can connect.
# Returns undef on success, or an error message on failure.
sub save_mysql_allowed_hosts
{
my ($d, $hosts) = @_;
&require_mysql();
&obtain_lock_mysql($d);
my $user = &mysql_user($d);

if ($d->{'provision_mysql'}) {
	# Call the remote API
	my $mymod = &get_domain_mysql_module($d);
	my $info = { 'user' => $user,
		     'host' => $mymod->{'config'}->{'host'},
		     'remote' => $hosts };
	my ($ok, $msg) = &provision_api_call("modify-mysql-login", $info, 0);
	return &text('user_emysqlprovips', $msg) if (!$ok);
	}
else {
	# Update MySQL permissions locally

	# First get all the DBs owned by this domain, and sub-domains
	my @dbs = &domain_databases($d, [ 'mysql' ]);
	foreach my $sd (&get_domain_by("parent", $d->{'id'})) {
		push(@dbs, &domain_databases($sd, [ 'mysql' ]));
		}

	# First get all the users across all DBs
	my (@allusers, %doneuser);
	foreach my $db (@dbs) {
                foreach my $u (&list_mysql_database_users($d, $db->{'name'})) {
			push(@allusers, $u) if (!$doneuser{$u->[0]}++);
                        }
                }

	# For each user, get all the hosts they have access from and fix the
	# diff between that and the hosts we want
	foreach my $u (@allusers) {
		my $gothosts = [ &get_mysql_user_allowed_hosts($d, $u->[0]) ];
		foreach my $h (@$gothosts) {
			next if (&indexof($h, @$hosts) >= 0);
			&execute_user_deletion_sql($d, $h, $u->[0], 0);
			}
		my $plainpass = $u->[0] eq &mysql_user($d) ?
					&mysql_pass($d) : undef;
		my $auth_plugin = &get_mysql_user_plugin($d, $u->[0]);
		foreach my $h (@$hosts) {
			next if (&indexof($h, @$gothosts) >= 0);
			&execute_user_creation_sql($d, $h, $u->[0],
				"'".&mysql_escape($u->[1])."'",
				$plainpass, $auth_plugin);
			}
		}

	# For each DB, get all the users who have access and all their hosts.
	# Then check the diff between what we want, and what we have.
	foreach my $db (@dbs) {
                foreach my $u (&list_mysql_database_users($d, $db->{'name'})) {
			# Are there hosts we have currently but should remove?
			my $gothosts = $u->[2];
			foreach my $h (@$gothosts) {
				next if (&indexof($h, @$hosts) >= 0);
				&delete_mysql_db_grant(
					$d, $db->{'name'}, $u->[0], $h);
				}
			# Are there hosts we don't have but should add?
			foreach my $h (@$hosts) {
				&create_mysql_db_grant(
					$d, $h, $db->{'name'}, $u->[0]);
				}
			}
		}
	}
&release_lock_mysql($d);

return undef;
}

# has_mysql_quotas()
# Returns 1 if the filesystem for user quotas includes the MySQL data dir.
# Will never be true when using external quota programs.
sub has_mysql_quotas
{
&require_mysql();
# A shared MySQL data subvolume cannot enforce independent domain qgroups.
return &has_home_quotas() &&
       !&has_btrfs_quotas() &&
       $mysql::config{'mysql_data'} &&
       $config{'home_quotas'} &&
       &is_under_directory($config{'home_quotas'},
			   $mysql::config{'mysql_data'});
}

# encrypted_mysql_pass(&domain)
# Returns the encrypted MySQL password for a domain, suitable for use in SQL.
# This can either be a quoted string like 'xxxyyyzzz', or a function call
# like password('smeg')
sub encrypted_mysql_pass
{
my ($d) = @_;
if ($d->{'mysql_enc_pass'}) {
	return "'".&mysql_escape($d->{'mysql_enc_pass'})."'";
	}
else {
	my $qpass = &mysql_escape(&mysql_pass($d));
	my $pf = &get_mysql_password_func($d);
	return "$pf('$qpass')";
	}
}

# encrypt_plain_mysql_pass(&domain, plainpass)
# Returns the encrypted MySQL password
sub encrypt_plain_mysql_pass
{
my ($d, $plainpass) = @_;
my $qpass = &mysql_escape($plainpass);
my $pf = &get_mysql_password_func($d);
return "$pf('$qpass')";
}

# get_mysq_password_func([&domain])
# Returns the function for encrypting passwords
sub get_mysql_password_func
{
my ($d) = @_;
my $mod = &require_dom_mysql($d);
my $pkg = $mod;
$pkg =~ s/[^A-Za-z0-9]/_/g;
my $rv = eval "\$${pkg}::password_func" || "password";
return $rv;
}

# check_mysql_login(&domain, dbname, dbuser, dbpass)
# Tries to login to MySQL with the given credentials, returning an error message
# on failure or undef on success
sub check_mysql_login
{
my ($d, $dbname, $dbuser, $dbpass) = @_;
&require_mysql();
local $main::error_must_die = 1;
# Log in through the domain's own MySQL module, which may be a clone in its
# own package for a remote server
my $mod = &require_dom_mysql($d);
my $pkg = $mod;
$pkg =~ s/[^A-Za-z0-9]/_/g;
local ${$pkg."::mysql_login"} = $dbuser;
local ${$pkg."::mysql_pass"} = $dbpass;
# The mysql command uses login options and a password variable built when the
# module loaded, so rebuild them for this login and restore them afterwards
local ${$pkg."::make_authstr_pass"};
local $ENV{'MYSQL_PWD'};
local ${$pkg."::authstr"} =
	&foreign_call($mod, "make_authstr", $dbuser, $dbpass);
eval { &execute_dom_sql($d, $dbname, "show tables") };
my $err = $@;
if ($err) {
	$err =~ s/\s+at\s+.*\sline//g;
	return $err;
	}
return undef;
}

# list_mysql_collation_orders($d)
# Returns a list of supported collation orders. Each row is an array ref of
# a code and character set it can work with.
sub list_mysql_collation_orders
{
my ($d) = @_;
&require_mysql();
my @rv;
if ($config{'provision_mysql'}) {
	my $mymod = &get_domain_mysql_module($d);
	if ($mymod->{'config'}->{'host'}) {
		# Query provisioning DB system
		my $rv = &mysql::execute_sql(
			"information_schema", "show collation");
		@rv = map { [ $_->[0], $_->[1] ] } @{$rv->{'data'}};
		}
	else {
		# No MySQL host yet
		@rv = ( );
		}
	}
else {
	# Query local DB
	if (&get_dom_remote_mysql_version($d) >= 5) {
		my $rv = &execute_dom_sql($d, 
			$mysql::master_db, "show collation");
		@rv = map { [ $_->[0], $_->[1] ] } @{$rv->{'data'}};
		}
	}
return sort { lc($a->[0]) cmp lc($b->[0]) } @rv;
}

# list_mysql_character_sets(&domain)
# Returns a list of supported character sets. Each row is an array ref of
# a code and character set name
sub list_mysql_character_sets
{
my ($d) = @_;
&require_mysql();
if ($config{'provision_mysql'}) {
	my $mymod = &get_domain_mysql_module($d);
	if ($mymod->{'config'}->{'host'}) {
		# Query provisioning DB system
		return &mysql::list_character_sets("information_schema");
		}
	else {
		# No MySQL host yet
		return ( );
		}
	}
else {
	# Query local DB
	my $mod = &require_dom_mysql($d);
	return &foreign_call($mod, "list_character_sets");
	}
}

# validate_database_name_mysql(&domain, name)
# Checks if a MySQL database name is valid
sub validate_database_name_mysql
{
my ($d, $dbname) = @_;
$dbname =~ /^[a-z0-9\_\-]+$/i ||
	return $text{'database_ename'};
my $maxlen;
if ($d->{'provision_mysql'}) {
	# Just assume that the DB name max is 64 chars
	$maxlen = 64;
	}
else {
	# Get the DB name max from the mysql.db table
	&require_mysql();
	my $mod = &require_dom_mysql($d);
	my @str = &foreign_call($mod, "table_structure",
				   $mysql::master_db, "db");
	my ($dbcol) = grep { lc($_->{'field'}) eq 'db' } @str;
	$maxlen = $dbcol && $dbcol->{'type'} =~ /\((\d+)\)/ ? $1 : 64;
	}
length($dbname) <= $maxlen ||
	return &text('database_enamelen', $maxlen);
return undef;
}

# default_mysql_creation_opts(&domain)
# Returns default options for a new MySQL DB in some domain
sub default_mysql_creation_opts
{
my ($d) = @_;
my $tmpl = &get_template($d->{'template'});
my %opts;
if ($tmpl->{'mysql_charset'} && $tmpl->{'mysql_charset'} ne 'none') {
	$opts{'charset'} = $tmpl->{'mysql_charset'};
	}
if ($tmpl->{'mysql_collate'} && $tmpl->{'mysql_collate'} ne 'none') {
	$opts{'collate'} = $tmpl->{'mysql_collate'};
	}
return \%opts;
}

# get_mysql_creation_opts(&domain, db)
# Returns a hash ref of database creation options for an existing DB
sub get_mysql_creation_opts
{
my ($d, $dbname) = @_;
&require_mysql();
my $data = &execute_dom_sql($d, $dbname, "show create database ".
					    &mysql::quotestr($dbname));
my $sql = $data->{'data'}->[0]->[1];
my $opts = { };
if ($sql =~ /CHARACTER\s+SET\s+(\S+)/i) {
	$opts->{'charset'} = $1;
	}
if ($sql =~ /COLLATE\s+(\S+)/i) {
	$opts->{'collate'} = $1;
	}
return $opts;
}

# list_all_mysql_databases([&domain])
# Returns the names of all known MySQL databases
sub list_all_mysql_databases
{
my ($d) = @_;
my $prov = $d ? $d->{'provision_mysql'} : $config{'provision_mysql'};
&require_mysql();
if ($prov) {
	# From provisioning server
	my $info = { 'feature' => 'mysqldb' };
	my ($ok, $msg) = &provision_api_call(
		"list-provision-history", $info, 1);
	if (!$ok) {
		&error($msg);
		}
	return map { $_->{'values'}->{'mysql_database'}->[0] } @$msg;
	}
else {
	# Local list
	return &list_dom_mysql_databases($d);
	}
}

# set_mysql_user_connections(&domain, hostname, username, is-mailbox)
# Sets the max connections for a user if defined in the template
sub set_mysql_user_connections
{
my ($d, $host, $user, $mailbox) = @_;
my $conns = &get_mysql_user_connections($d, $mailbox);
if ($conns) {
	if (&mysql_supports_grants($d)) {
		# Need to use the alter user command
		&execute_dom_sql($d, $mysql::master_db,
			"alter user '$user'\@'$host' ".
			"with max_user_connections $conns");
		}
	else {
		# Directly update the user table
		&execute_dom_sql($d, $mysql::master_db,
			"update user set max_user_connections = ? ".
			"where user = ? and host = ?", $conns, $user, $host);
		}
	}
}

# get_mysql_user_connections(&domain, is-mailbox)
# Returns the max connections to MySQL from a template
sub get_mysql_user_connections
{
my ($d, $mailbox) = @_;
my $tmpl = &get_template($d->{'template'});
my $conns = $tmpl->{$mailbox ? 'mysql_uconns' : 'mysql_conns'};
$conns = undef if ($conns eq "none");
return $conns;
}

sub list_mysql_size_setting_types
{
return ("default", "small", "medium", "large", "huge");
}

# list_mysql_size_settings("small"|"medium"|"large"|"huge")
# Returns an array of tupes for MySQL my.cnf settings for some size
# diff my-large.cnf my-huge.cnf  | grep ">" | grep -v "#" | grep = | perl -ne 'print "[ \"$1\", \"$2\" ],\n" if (/(\S+)\s*=\s*(\S+)/)'
sub list_mysql_size_settings
{
my ($size, $myver, $variant) = @_;
&require_mysql();
($myver, $variant) = &get_dom_remote_mysql_version() if (!$myver && !$variant);
my $cachedir = &compare_versions($myver, "5.1.3") > 0 ? "table_open_cache"
						      : "table_cache";
my $mysql8 = &compare_versions($myver, "8.0") >= 0 && $variant ne "mariadb";
if ($size eq "default") {
	return ([ "key_buffer_size", undef ],
		[ $cachedir, undef ],
		[ "sort_buffer_size", undef ],
		[ "read_buffer_size", undef ],
		[ "read_rnd_buffer_size", undef ],
		[ "net_buffer_length", undef ],
		[ "myisam_sort_buffer_size", undef ],
		[ "thread_cache_size", undef ],
		[ "query_cache_size", undef ]);
	}
elsif ($size eq "small") {
	return ([ "key_buffer_size", "128M" ],
		[ $cachedir, undef ],
		[ "sort_buffer_size", "2M" ],
		[ "read_buffer_size", undef ],
		[ "read_rnd_buffer_size", "256K" ],
		[ "net_buffer_length", undef ],
		[ "myisam_sort_buffer_size", undef ],
		[ "thread_cache_size", undef ],
		[ "query_cache_size", undef ]);
	}
elsif ($size eq "medium") {
	return ([ "key_buffer_size", "192M" ],
		[ $cachedir, "4000" ],
		[ "sort_buffer_size", "3M" ],
		[ "read_buffer_size", "256K" ],
		[ "net_buffer_length", undef ],
		[ "read_rnd_buffer_size", "512K" ],
		[ "myisam_sort_buffer_size", undef ],
		[ "thread_cache_size", undef ],
		[ "query_cache_size", undef ]);
	}
elsif ($size eq "large") {
	return ([ "key_buffer_size", "256M" ],
		[ $cachedir, "6000" ],
		[ "sort_buffer_size", "4M" ],
		[ "read_buffer_size", "512K" ],
		[ "net_buffer_length", undef ],
		[ "read_rnd_buffer_size", "1M" ],
		[ "myisam_sort_buffer_size", "256M" ],
		[ "thread_cache_size", "512" ],
		[ "query_cache_size", $mysql8 ? undef : "4M" ]);
	}
elsif ($size eq "huge") {
	return ([ "key_buffer_size", "384M" ],
		[ $cachedir, "8000" ],
		[ "sort_buffer_size", "6M" ],
		[ "read_buffer_size", "768K" ],
		[ "net_buffer_length", undef ],
		[ "read_rnd_buffer_size", "2M" ],
		[ "myisam_sort_buffer_size", "384M" ],
		[ "thread_cache_size", "768" ],
		[ "query_cache_size", $mysql8 ? undef : "8M" ]);
	}
return ( );
}

# execute_user_creation_sql(&domain, host, user, password-sql, plain-pass,
#			    [auth-plugin])
# Create a MySQL user and set his password
sub execute_user_creation_sql
{
my ($d, $host, $user, $encpass, $plainpass, $auth_plugin) = @_;
foreach my $sql (&get_user_creation_sql($d, $host, $user, $encpass,
					$plainpass, $auth_plugin)) {
	if ($sql =~ /^set\s+password/) {
		&execute_set_password_sql($d, $sql, $host);
		}
	else {
		&execute_dom_sql($d, $mysql::master_db, $sql);
		};
	if ($sql =~ /flush\s+privileges/) {
		sleep(1);
		}
	}
}

# execute_set_password_sql(&domain, sql, hostname)
# Runs a 'set password' SQL statement, with a re-try using an IP instead of host
sub execute_set_password_sql
{
my ($d, $sql, $host) = @_;
my $ip = $host =~ /%/ ? undef : &to_ipaddress($host);
eval {
	local $main::error_must_die = 1;
	&execute_dom_sql($d, $mysql::master_db, $sql);
	};
if ($@ && $ip && $ip ne $host) {
	# Try again, this time with IP instead of host
	$sql =~ s/'$host'/'$ip'/g;
	&execute_dom_sql($d, $mysql::master_db, $sql);
	}
elsif ($@) {
	# Some other failure .. re-throw it
	&error($@);
	}
}

# execute_user_deletion_sql(&domain, host, user, db-too)
# Run SQL commands to delete a user
sub execute_user_deletion_sql
{
my ($d, $host, $user, $dbtoo) = @_;
foreach my $sql (&get_user_deletion_sql($d, $host, $user, $dbtoo)) {
	&execute_dom_sql($d, $mysql::master_db, $sql);
	if ($sql =~ /flush\s+privileges/) {
		sleep(1);
		}
	}
}

# execute_user_rename_sql(&domain, old-user, new-user)
# Run SQL commands to rename a user
sub execute_user_rename_sql
{
my ($d, $olduser, $user) = @_;
if (&mysql_supports_grants($d)) {
	# Need to alter user
	my $rv = &execute_dom_sql($d, $mysql::master_db,
		"select host from user where user = ?", $olduser);
	foreach my $r (@{$rv->{'data'}}) {
		&execute_dom_sql($d, $mysql::master_db,
			"rename user '$olduser'\@'$r->[0]' to '$user'\@'$r->[0]'");
		}
	}
else {
	# Can just update in user and db tables
	&execute_dom_sql($d, $mysql::master_db,
		"update user set user = ? where user = ?", $user, $olduser);
	&execute_dom_sql($d, $mysql::master_db,
		"update db set user = ? where user = ?", $user, $olduser);
	&execute_dom_sql($d, mysql::master_db, "flush privileges");
	}
}

# execute_database_reassign_sql(&domain, db, old-user, new-user)
# Change ownership of a DB to a new user
sub execute_database_reassign_sql
{
my ($d, $db, $olduser, $user) = @_;
if (&mysql_supports_grants($d)) {
	# Revoke access from the old user on all hosts
	my $rv = &execute_dom_sql($d, $mysql::master_db,
		"select host from user where user = ?", $olduser);
	my $qdb = &quote_mysql_database($db);
	my $dbs = "`$qdb`.*";
	foreach my $r (@{$rv->{'data'}}) {
		# Use eval here, because the revoke operation will fail if there
		# aren't any privileges to revoke
		eval {
			local $main::error_must_die = 1;
			&execute_dom_sql($d, $mysql::master_db, "revoke all privileges on $dbs from '$olduser'\@'$r->[0]'");
			};
		eval {
			local $main::error_must_die = 1;
			&execute_dom_sql($d, $mysql::master_db, "revoke grant option on $dbs from '$olduser'\@'$r->[0]'");
			};
		&execute_dom_sql($d, $mysql::master_db, "grant all privileges on $dbs to '$user'\@'$r->[0]'");
		}
	}
else {
	# Just update the DB table
	&execute_dom_sql($d, $mysql::master_db,
		"update db set user = ? where user = ? and db = ?",
		$user, $olduser, $db);
	&execute_dom_sql($d, $mysql::master_db, "flush privileges");
	}
}

# get_user_creation_sql(&domain, host, user, password-sql, plain-pass,
#		       [auth-plugin])
# Returns SQL to add a user, with SSL fields if needed
sub get_user_creation_sql
{
my ($d, $host, $user, $encpass, $plainpass, $auth_plugin) = @_;
my ($ver, $variant) = &get_dom_remote_mysql_version($d);
my $plugin = defined($auth_plugin)
	? &format_mysql_plugin_clause($variant, $auth_plugin)
	: &get_mysql_plugin($d);

# Hash password for setting
if (!$encpass && $plainpass) {
	$encpass = &encrypt_plain_mysql_pass($d, $plainpass) 
	}
if (&mysql_supports_grants($d, $ver, $variant)) {
	# Need to use new 'create user' command
	if ($plainpass) {
		# MariaDB requires using WITH an explicit plugin, while MySQL
		# accepts IDENTIFIED WITH ... BY 'plaintext'.
		if ($variant eq "mariadb" && $plugin) {
			return ("create user '$user'\@'$host' identified".
				"${plugin} using $encpass");
			}
		return ("create user '$user'\@'$host' identified".
			($plugin || "")." by '".
			&mysql_escape($plainpass)."'");
		}
	elsif ($variant eq "mysql") {
		# MySQL 8+ with pre-hashed password: use AS keyword
		# MySQL 8 removed 'IDENTIFIED BY PASSWORD' syntax entirely
		my $auth_plugin = $plugin;
		if (!$auth_plugin) {
			# Last-resort fallback when the server default cannot be
			# determined.
			$auth_plugin = &format_mysql_plugin_clause(
				$variant, "caching_sha2_password");
			}
		return ("create user '$user'\@'$host' identified".
			"${auth_plugin} as $encpass");
		}
	else {
		# MariaDB 10.4+ with pre-hashed password
		if ($plugin) {
			# Has plugin - use USING keyword for hashed
			return ("create user '$user'\@'$host' identified".
				"${plugin} using $encpass");
			}
		else {
			# No plugin specified - use BY PASSWORD syntax
			# (still supported in MariaDB)
			return ("create user '$user'\@'$host' identified".
				" by password $encpass");
			}
		}
	}
elsif ($variant eq "mysql" && &compare_versions($ver, "5.7.6") >= 0) {
	my $changepasssql;
	if ($plainpass) {
		$changepasssql = "alter user '$user'\@'$host' identified $plugin by '".&mysql_escape($plainpass)."'";
		}
	else {
		$changepasssql = "update user set authentication_string = $encpass where user = '$user' and host = '$host'";
		}
	return ("insert ignore into user (host, user, ssl_type, ssl_cipher, x509_issuer, x509_subject) values ('$host', '$user', '', '', '', '')", "flush privileges", "$changepasssql", "flush privileges");
	}
elsif (&compare_versions($ver, 5) >= 0) {
	my $setpasssql;
	if ($plainpass) {
		$setpasssql = "set password for '$user'\@'$host' = ".
			      &encrypt_plain_mysql_pass($d, $plainpass);
		}
	else {
		$setpasssql = "set password for '$user'\@'$host' = $encpass";
		}
	return ("insert ignore into user (host, user, ssl_type, ssl_cipher, x509_issuer, x509_subject) values ('$host', '$user', '', '', '', '')", "flush privileges", $setpasssql, "flush privileges");
	}
else {
	return ("insert ignore into user (host, user, password) values ('$host', '$user', $encpass)");
	}
}

# get_user_deletion_sql(&domain, host, user, [db-too])
# Returns SQL to delete a MySQL user
sub get_user_deletion_sql
{
my ($d, $host, $user, $dbtoo) = @_;
my @rv;
if (&mysql_supports_grants($d)) {
	if ($host) {
		# Host is known
		@rv = ("drop user if exists '$user'\@'$host'");
		}
	else {
		# Need to drop from all hosts explicitly
		my $rv = &execute_dom_sql($d, $mysql::master_db,
			"select host from user where user = ?", $user);
		foreach my $r (@{$rv->{'data'}}) {
			push(@rv, "drop user if exists '$user'\@'$r->[0]'");
			}
		}
	}
else {
	@rv = ("delete from user where user = '$user'");
	if ($host) {
		$rv[0] .= "and host = '$host'";
		}
	if ($dbtoo) {
		push(@rv, "delete from db where user = '$user'");
		if ($host) {
			$rv[1] .= "and host = '$host'";
			}
		}
	push(@rv, "flush privileges");
	}
return @rv;
}

# execute_password_change_sql(&domain, user, password-sql, [plaintext-pass],
# 			      [direct])
# Update a MySQL user's password for all hosts. Plainpass is the unencrypted
# password, and encpass is an SQL expression for the hashed password like
# 'fda2343243a' or password('foo')
sub execute_password_change_sql
{
my ($d, $user, $encpass, $plainpass, $direct) = @_;
if (!$encpass && $plainpass) {
	# Hash password for insertion
	$encpass = &encrypt_plain_mysql_pass($d, $plainpass);
	}
my $error;
my $flush;
my ($ver, $variant) = &get_dom_remote_mysql_version($d);
# MariaDB before 10.4 cannot use PASSWORD() in IDENTIFIED VIA clauses.
# Use SET PASSWORD on those versions for both plaintext and stored hashes.
my $mysql_mariadb_with_auth_string = 
   $variant eq "mariadb" && &compare_versions($ver, "10.4") >= 0 ||
   $variant eq "mysql" && &compare_versions($ver, "5.7.6") >= 0;
my $gsql = sub {
	my ($host, $auth_plugin) = @_;
	my $sql;
	my $flush;
	my $plugin = &format_mysql_plugin_clause($variant, $auth_plugin);
	if ($mysql_mariadb_with_auth_string) {
		if ($plainpass) {
			if ($variant eq "mariadb" && $plugin) {
				$sql = "alter user '$user'\@'$host' identified".
				       "${plugin} using $encpass";
				}
			else {
				$sql = "alter user '$user'\@'$host' identified".
				       ($plugin || "")." by '".
				       &mysql_escape($plainpass)."'";
				}
			}
		else {
			$sql = "update user set authentication_string = $encpass where user = '$user' and host = '$host'";
			$flush++;
			}
		}
	else {
		$sql = "set password for '$user'\@'$host' = $encpass";
		}
	return ($sql, $flush);
	};

if ($direct) {
	# Run the SQL directly using the "mysql" command rather than via any
	# DBI connection
	my $sql;
	($sql) = &$gsql('localhost',
			&get_mysql_user_plugin($d, $user, 'localhost') ||
			&get_mysql_default_plugin_name($d));
	my $cmd = $mysql::config{'mysql'} || 'mysql';
	my $out = &backquote_command(quotemeta($cmd)." -D ".
			quotemeta($mysql::master_db)." -e ".
			quotemeta("flush privileges; $sql")." 2>&1 </dev/null");
	if ($?) {
		$out =~ s/\n/ /gm;
		$error = $out;
		}
	} 
else {
	# Get list of affected hosts
	my $rv = &execute_dom_sql($d, $mysql::master_db,
			"select host from user where user = ?", $user);

	# It is needed to run flush privileges to avoid
	# an error as in virtualmin/virtualmin-gpl#213
	&execute_dom_sql($d, $mysql::master_db, "flush privileges");

	# Execute SQL for each host
	foreach my $host (&unique(map { $_->[0] } @{$rv->{'data'}})) {
		# Get the right SQL query first
		my $sql;
		($sql, $flush) = &$gsql(
			$host,
			&get_mysql_user_plugin($d, $user, $host) ||
			&get_mysql_default_plugin_name($d));

		# Execute SQL finally
		if ($sql =~ /^set\s+password/) {
			&execute_set_password_sql($d, $sql, $host);
			}
		else {
			&execute_dom_sql($d, $mysql::master_db, $sql);
			};
	}

	# Flush privileges finally
	if ($flush) {
		&execute_dom_sql($d, $mysql::master_db, "flush privileges");
		}
	}
return $error;
}

# mysql_password_synced(&domain)
# Returns 1 if a domain's MySQL password will change along with its admin pass
sub mysql_password_synced
{
my ($d) = @_;
if ($d->{'parent'}) {
	my $parent = &get_domain($d->{'parent'});
	return &mysql_password_synced($parent);
	}
if ($d->{'hashpass'}) {
	# Hashed passwords are being used
	return 0;
	}
if ($d->{'mysql_pass'}) {
	# Separate password set
	return 0;
	}
my $tmpl = &get_template($d->{'template'});
if ($tmpl->{'mysql_nopass'}) {
	# Syncing disabled in the template
	return 0;
	}
return 1;
}

# remote_mysql(&domain)
# Returns 1 if the domain's MySQL DB is on a remote system
sub remote_mysql
{
my ($d) = @_;
my $mymod = &get_domain_mysql_module($d);
return $mymod->{'config'}->{'host'};
}

# update_webmin_mysql_pass(user, password)
# Update Webmin module config, if admin user is getting updated
sub update_webmin_mysql_pass
{
my ($user, $pass) = @_;
if ($user eq ($mysql::config{'login'} || "root")) {
	$mysql::config{'pass'} = $pass;
	$mysql::mysql_pass = $pass;
	&mysql::save_module_config(\%mysql::config, "mysql");
	$mysql::authstr = &mysql::make_authstr();
	}
}

# force_set_mysql_password(user, pass)
# Forcibly change the MySQL password for some user by shutting down the server.
# May print stuff. Returns undef on success or an error message on failure.
sub force_set_mysql_password
{
my ($user, $pass) = @_;
&require_mysql();
&foreign_require("proc");

# This is only possible when run locally
if (&remote_mysql()) {
	&$second_print($text{'mysqlpass_eremote'});
	return $text{'mysqlpass_eremote'};
	}

# Find the mysqld_safe command
my $safe = &has_command("mysqld_safe");
if (!$safe) {
	&$second_print(&text('mysqlpass_esafecmd', "<tt>mysqld_safe</tt>"));
	return &text('mysqlpass_esafecmd', "<tt>mysqld_safe</tt>");
	}

# Shut down server if running
if (&mysql::is_mysql_running()) {
	&$first_print($text{'mysqlpass_shutdown'});
	my $err = &stop_service_mysql();
	if ($err) {
		&$second_print(&text('mysqlpass_eshutdown', $err));
		return &text('mysqlpass_eshutdown', $err);
		}
	else {
		&$second_print($text{'setup_done'});
		}
	}

# Start up with skip-grants flag
&$first_print($text{'mysqlpass_safe'});
my $cmd = $safe." --skip-grant-tables";

# Running with `mysqld_safe` - when called, command doesn't create "mysqld" directory under 
# "/var/run" eventually resulting in DBI connect failed error on all MySQL versions
my $ver = &mysql::get_mysql_version();
if ($ver !~ /mariadb/i) {
	my $mysockdir = '/var/run/mysqld';
	my $myusergrp = 'mysql';
	my $myconf = &mysql::get_mysql_config();
	if ($myconf) {
		my ($mysqld) = grep { $_->{'name'} eq 'mysqld' } @$myconf;
		if ($mysqld) {
			my $members = $mysqld->{'members'};

			# Look for user
			my $myusergrp_ = &mysql::find_value("user", $members);
			if ($myusergrp_) {
				$myusergrp = $myusergrp_;
				}

			# Look for socket
			my $mysockdir_ = &mysql::find_value("socket", $members);
			if ($mysockdir_) {
				$mysockdir = $mysockdir_;
				$mysockdir =~ s/^(.+)\/([^\/]+)$/$1/;
				}
			}
		}
	$cmd = "mkdir -p ".quotemeta($mysockdir)." && ".
	       "chown ".quotemeta("$myusergrp:$myusergrp")." ".
		quotemeta($mysockdir)." && $cmd";
	}
my ($pty, $pid) = &proc::pty_process_exec($cmd, 0, 0);
my $rv = undef;
sleep(5);
if (!$pid || !kill(0, $pid)) {
	my $err = <$pty>;
	$rv = &text('mysqlpass_esafe', $err);
	&$second_print($rv);
	}
else {
	&$second_print($text{'setup_done'});
	}

if (!$rv) {
	# Change the password
	&$first_print(&text('mysqlpass_change', $user));

	# Update password first by running command directly
	my $err = &execute_password_change_sql(undef, $user, undef, $pass, 1);
	if ($err) {
		$rv = &text('mysqlpass_echange', "$err");
		&$second_print($rv);
		}
	else {
		&update_webmin_mysql_pass($user, $pass);

		# Update root password now for other
		# hosts, using regular database connection
		eval {
			&execute_password_change_sql(undef, $user, undef,$pass);
			};
		if ($@) {
			$rv = &text('mysqlpass_echange', "$err");
			&$second_print($rv);
			}
		else {
			&$second_print($text{'setup_done'});
			}
		}

	# Shut down again, with the mysqladmin command
	&$first_print($text{'mysqlpass_kill'});
	my $mysql_shutdown = $mysql::config{'mysqladmin'} || 'mysqladmin';
	my $out = &backquote_logged("$mysql_shutdown shutdown 2>&1 </dev/null");
	if ($?) {
		$out =~ s/\n/ /gm;
		$rv = &text('mysqlpass_eshutdown', $out);
		&$second_print($rv);
		return $rv;
		}
	else {
		&$second_print($text{'setup_done'});
		}
	}

# Finally, re-start in normal mode
&$first_print($text{'mysqlpass_startup'});
my $err = &start_service_mysql();
if ($err) {
	$rv = &text('mysqlpass_estartup', $err);
	&$second_print($rv);
	}
else {
	&$second_print($text{'setup_done'});
	}

return $rv;
}

# list_remote_mysql_modules()
# Returns a list of hash refs containing details of MySQL module clones for
# local or remote databases
sub list_remote_mysql_modules
{
my @rv;
foreach my $minfo (&get_all_module_infos()) {
	next if ($minfo->{'dir'} ne 'mysql' &&
		 $minfo->{'cloneof'} ne 'mysql');
	my %mconfig = &foreign_config($minfo->{'dir'});
	my $mm = { 'minfo' => $minfo,
		   'dbtype' => 'mysql',
		   'master' => $minfo->{'cloneof'} ? 0 : 1,
		   'config' => \%mconfig };
	if ($mconfig{'sock'}) {
		$mm->{'desc'} = &text('mysql_rsock',
				      "<tt>$mconfig{'sock'}</tt>");
		}
	elsif ($mconfig{'host'} && $mconfig{'port'}) {
		$mm->{'desc'} = &text('mysql_rhostport',
			"<tt>$mconfig{'host'}</tt>", $mconfig{'port'});
		}
	elsif ($mconfig{'host'}) {
		$mm->{'desc'} = &text('mysql_rhost',
			"<tt>$mconfig{'host'}</tt>");
		}
	elsif ($mconfig{'port'}) {
		$mm->{'desc'} = &text('mysql_rport', $mconfig{'port'});
		}
	else {
		$mm->{'desc'} = $text{'mysql_rlocal'};
		}
	$mm->{'desc'} .= " (SSL)" if ($mconfig{'ssl'});
	push(@rv, $mm);
	}
@rv = sort { $a->{'minfo'}->{'dir'} cmp $b->{'minfo'}->{'dir'} } @rv;
my ($def) = grep { $_->{'config'}->{'virtualmin_default'} } @rv;
if (!$def) {
	# Assume core module is the default
	$rv[0]->{'config'}->{'virtualmin_default'} = 1;
	}
return @rv;
}

# create_remote_mysql_module(&mod)
# Creates and configures a new clone of the mysql module
sub create_remote_mysql_module
{
my ($mm) = @_;

# Create the config dir
if (!$mm->{'minfo'}->{'dir'}) {
	my $sock = $mm->{'config'}->{'sock'};
	$sock =~ s/\//-/g;
	$mm->{'minfo'}->{'dir'} =
		"mysql-".($mm->{'config'}->{'host'} ||
			  $mm->{'config'}->{'port'} ||
			  $sock ||
			  'local');
	$mm->{'minfo'}->{'dir'} =~ s/\./-/g;
	if (&foreign_check($mm->{'minfo'}->{'dir'})) {
		# Clash! Try appending username
		$mm->{'minfo'}->{'dir'} .= "-".($mm->{'config'}->{'user'} || 'root');
		$mm->{'minfo'}->{'dir'} =~ s/\./-/g;
		if (&foreign_check($mm->{'minfo'}->{'dir'})) {
			&error("The module ".$mm->{'minfo'}->{'dir'}.
			       " already exists");
			}
		}
	}
$mm->{'minfo'}->{'cloneof'} = 'mysql';
my $cdir = "$config_directory/$mm->{'minfo'}->{'dir'}";
my $srccdir = "$config_directory/mysql";
-d $cdir && &error("Config directory $cdir already exists!");
&make_dir($cdir, 0700);
&copy_source_dest("$srccdir/config", "$cdir/config");

# Create the clone symlink
my $mdir = "$root_directory/$mm->{'minfo'}->{'dir'}";
&symlink_logged("mysql", $mdir);

# Populate the config dir
my %mconfig = &foreign_config($mm->{'minfo'}->{'dir'});
foreach my $k (keys %{$mm->{'config'}}) {
	$mconfig{$k} = $mm->{'config'}->{$k};
	}
foreach my $k (keys %mconfig) {
	if ($k =~ /^(backup_|sync_)/) {
		delete($mconfig{$k});
		}
	}
&save_module_config(\%mconfig, $mm->{'minfo'}->{'dir'});

# Create the clone description
my %myinfo = &get_module_info('mysql');
my $defdesc = $mm->{'config'}->{'host'} ? 
		"MySQL Server on ".$mm->{'config'}->{'host'} :
	      $mm->{'config'}->{'port'} ?
		"MySQL Server on port ".$mm->{'config'}->{'host'} :
	      $mm->{'config'}->{'sock'} ?
		"MySQL Server via ".$mm->{'config'}->{'host'} :
		"MySQL Server on local";
my %cdesc = ( 'desc' => $mm->{'minfo'}->{'desc'} || $defdesc );
&write_file("$config_directory/$mm->{'minfo'}->{'dir'}/clone", \%cdesc);

# Grant access to the current (root) user
&add_user_module_acl($base_remote_user, $mm->{'minfo'}->{'dir'});

# Refresh visible modules cache
&flush_webmin_caches();
}

# delete_remote_mysql_module(&mod)
# Removes one MySQL module clone
sub delete_remote_mysql_module
{
my ($mm) = @_;
$mm->{'minfo'}->{'cloneof'} eq 'mysql' ||
	&error("Only MySQL clones can be removed!");
$mm->{'minfo'}->{'dir'} || &error("Module has no directory!");
my $cdir = "$config_directory/$mm->{'minfo'}->{'dir'}";
my $rootdir = &module_root_directory($mm->{'minfo'}->{'dir'});
-l $rootdir || &error("Module is not actually a clone!");
&unlink_logged($cdir);
&unlink_logged($rootdir);

# Refresh visible modules cache
unlink("$config_directory/module.infos.cache");
unlink("$var_directory/module.infos.cache");
}

# get_remote_mysql_module(name)
# Returns a mysql module hash, looked up by hostname or socket file
sub get_remote_mysql_module
{
my ($name) = @_;
foreach my $mm (&list_remote_mysql_modules()) {
	my $c = $mm->{'config'};
	if ($c->{'sock'} && $name eq $c->{'sock'} ||
	    $c->{'host'} && $name eq $c->{'host'}.':'.($c->{'port'} || 3306) ||
	    $c->{'host'} && $name eq $c->{'host'} ||
	    !$c->{'host'} && $name eq "localhost:".($c->{'port'} || 3306) ||
	    !$c->{'host'} && $name eq "localhost") {
		return $mm;
		}
	}
return undef;
}

# require_dom_mysql([&domain])
# Finds and loads the MySQL module for a domain
sub require_dom_mysql
{
my ($d) = @_;
my $mod = !$d ? 'mysql' : $d->{'mysql_module'} || 'mysql';
my $pkg = $mod;
$pkg =~ s/[^A-Za-z0-9]/_/g;
eval "\$${pkg}::use_global_login = 1;";
&foreign_require($mod);
return $mod;
}

# get_domain_mysql_module(&domain)
# Returns the mysql module hash for a domain, or undef
sub get_domain_mysql_module
{
my ($d) = @_;
my @mymods = &list_remote_mysql_modules();
my ($mymod) = grep { $_->{'minfo'}->{'dir'} eq
		     ($d->{'mysql_module'} || 'mysql') } @mymods;
return $mymod;
}

# is_domain_mysql_remote(&domain)
# Is this domain using a remote MySQL server?
sub is_domain_mysql_remote
{
my ($d) = @_;
my $mod = !$d ? 'mysql' : $d->{'mysql_module'} || 'mysql';
return $mod ne "mysql";
}

# execute_dom_sql(&domain, db, sql, ...)
# Run some SQL, but in the module for the domain's MySQL connection
sub execute_dom_sql
{
my ($d, $db, $sql, @params) = @_;
my $mod = &require_dom_mysql($d);
if ($sql =~ /^(select|show)\s+/i) {
	return &foreign_call($mod, "execute_sql", $db, $sql, @params);
	}
else {
	return &foreign_call($mod, "execute_sql_logged", $db, $sql, @params);
	}
}

# execute_dom_sql_file(&domain, db, file, ...)
# Run some SQL file, but in the module for the domain's MySQL connection
sub execute_dom_sql_file
{
my ($d, $db, $file, @params) = @_;
my $mod = &require_dom_mysql($d);
return &foreign_call($mod, "execute_sql_file", $db, $file, @params);
}

# list_dom_mysql_tables(&domain, db, empty-if-denied, no-filter-views)
# Returns a list of mysql tables in some DB, from the server used by a domain
sub list_dom_mysql_tables
{
my ($d, $db, $empty_denied, $include_views) = @_;
my $mod = &require_dom_mysql($d);
return &foreign_call($mod, "list_tables", $db, $empty_denied, $include_views);
}

# list_dom_mysql_databases(&domain)
# Returns a list of mysql databases, from the server used by a domain
sub list_dom_mysql_databases
{
my ($d, $db) = @_;
my $mod = &require_dom_mysql($d);
return &foreign_call($mod, "list_databases");
}

# get_dom_remote_mysql_version([&domain|module])
# Returns the MySQL server version for a domain
sub get_dom_remote_mysql_version
{
my ($d) = @_;
my $mod;
if ($d && !ref($d)) {
	# Asking for a specific module
	$mod = $d;
	&foreign_require($mod);
	}
else {
	# Get module based on domain
	$mod = &require_dom_mysql($d);
	}
my $rv;
my $err;
if ($get_dom_remote_mysql_version_cache{$mod}) {
	$rv = $get_dom_remote_mysql_version_cache{$mod};
	}
else {
	eval {
		local $main::error_must_die = 1;
		$rv = &foreign_call($mod, "get_remote_mysql_version");
		};
	$err = $@ || ($rv < 0 ? "Failed to get version" : undef);
	$rv = undef if ($rv < 0);
	$rv ||= eval $mod.'::mysql_version';
	$rv ||= $mysql::mysql_version;
	if (!$err) {
		$get_dom_remote_mysql_version_cache{$mod} = $rv;
		}
	}
my $variant = "mysql";
my ($ver, $variant_);
if ($rv =~ /^([0-9\.]+)\-(.*)/) {
	($ver, $variant_) = ($1, $2);
	}
if ($ver && $variant_ && 
    ($rv !~ /ubuntu/i || ($rv =~ /ubuntu/i && $rv =~ /mariadb/i && $ver > 10))) {
	# Check if this looks like MariaDB
	$rv = $ver;
	$variant = $variant_;
	if ($variant =~ /mariadb/i) {
		$variant = "mariadb";
		}
	else {
		$variant = "mysql";
		}
	}
return wantarray ? ($rv, $variant, $err) : $rv;
}

# get_default_mysql_module()
# Returns the name of the default module for remote MySQL
sub get_default_mysql_module
{
my ($def) = grep { $_->{'config'}->{'virtualmin_default'} }
		 &list_remote_mysql_modules();
return $def ? $def->{'minfo'}->{'dir'} : 'mysql';
}

# get_mysql_default_plugin_name(&domain)
# Returns the default authentication plugin used for new MySQL accounts, if
# it can be determined from the server.
sub get_mysql_default_plugin_name
{
my ($d) = @_;
&require_mysql();
my (undef, $variant) = &get_dom_remote_mysql_version($d);

my $plugin;
foreach my $sql ("show variables like 'default_authentication_plugin'",
		 $variant eq "mysql"
		  ? "show variables like 'authentication_policy'" : ()) {
	my $rv;
	eval {
		local $main::error_must_die = 1;
		$rv = &execute_dom_sql($d, $mysql::master_db, $sql);
		};
	next if ($@ || !$rv || !@{$rv->{'data'}});
	my $value = $rv->{'data'}->[0]->[1];
	next if (!defined($value) || $value eq '');
	if ($sql =~ /authentication_policy/) {
		my ($factor1) = split(/\s*,\s*/, $value);
		next if (!defined($factor1) || $factor1 eq '');
		$plugin = $factor1 eq '*' ? 'caching_sha2_password' : $factor1;
		}
	else {
		$plugin = $value;
		}
	last if ($plugin);
	}
return $plugin;
}

# format_mysql_plugin_clause(mysql-variant, plugin-name)
# Returns the IDENTIFIED clause fragment for some authentication plugin.
sub format_mysql_plugin_clause
{
my ($variant, $plugin) = @_;
return undef if (!defined($plugin) || $plugin eq '');
my $keyword = $variant eq "mariadb" ? 'via' : 'with';
return " $keyword $plugin";
}

# get_mysql_plugin(&domain)
# Returns the IDENTIFIED clause fragment for the default plugin used by MySQL.
sub get_mysql_plugin
{
my ($d) = @_;
my (undef, $variant) = &get_dom_remote_mysql_version($d);
return &format_mysql_plugin_clause($variant,
				   &get_mysql_default_plugin_name($d));
}

# get_mysql_user_plugin(&domain, user, [host])
# Returns the plugin for an existing MySQL user. Without a host, a plugin is
# only returned if it is the same for all of the user's host entries.
sub get_mysql_user_plugin
{
my ($d, $user, $host) = @_;
&require_mysql();
my $rv;
eval {
	local $main::error_must_die = 1;
	if (defined($host)) {
		$rv = &execute_dom_sql($d, $mysql::master_db,
			"select plugin from user where user = ? and host = ?",
			$user, $host);
		}
	else {
		$rv = &execute_dom_sql($d, $mysql::master_db,
			"select distinct plugin from user where user = ?",
			$user);
		}
	};
return undef if ($@ || !$rv || !@{$rv->{'data'}});
if (defined($host)) {
	return $rv->{'data'}->[0]->[0];
	}
my @plugins = grep { defined($_) && $_ ne '' }
		   map { $_->[0] } @{$rv->{'data'}};
@plugins = &unique(@plugins);
return @plugins == 1 ? $plugins[0] : undef;
}

# move_mysql_server(&domain, new-mysql-module)
# Update the MySQL module for a domain, by moving across all databases and
# permissions. Prints progress, and returns 1 on success or 0 on failure.
sub move_mysql_server
{
my ($d, $newmod, $newhost) = @_;
return 1 if (&require_dom_mysql($d) eq $newmod);	# Already using it

# Get all the domain objects being moved
my $oldd = { %$d };
my @doms = ( $d );
my @olddoms = ( $oldd );
if (!$d->{'parent'}) {
	foreach my $pd (&get_domain_by("parent", $d->{'id'})) {
		my $oldpd = { %$pd };
		push(@doms, $pd);
		push(@olddoms, $oldpd);
		}
	}

# Backup just mysql to a temp file
my $temp = &transname();
&$first_print($text{'mysql_movebackup'});
&$indent_print();
my ($ok) = &backup_domains($temp, \@olddoms, [ 'mysql' ], 0, 0, undef, 0, undef,
			   0, 0, 0);
&$outdent_print();
if (!$ok) {
	&unlink_file($temp);
	return 0;
	}

# Get all users and their DBs (deep copy so that subsequent calls don't re-use
# the same user objects)
my %umap;
foreach my $ad (@olddoms) {
	my @users = &list_domain_users($ad, 1, 1, 1, 0);
	$umap{$ad->{'id'}} = [ map { my %u = %$_; \%u } @users ];
	}

# Restore from the temp file on the new system
foreach my $ad (@doms) {
	$ad->{'mysql_module'} = $newmod;
	}
&$first_print($text{'mysql_moverestore'});
&$indent_print();
my $ok = &restore_domains($temp, \@doms, [ 'mysql' ]);
&$outdent_print();
if (!$ok) {
	&unlink_file($temp);
	return 0;
	}

# Delete users and databases on the old system
&$first_print($text{'mysql_movedelete'});
&$indent_print();
foreach my $dd (reverse(@olddoms)) {
	&delete_mysql($dd);
	}
&$outdent_print();

# Re-grant users access to their databases
foreach my $ad (@doms) {
	my @users = &list_domain_users($ad, 1);
	my @oldusers = @{$umap{$ad->{'id'}}};
	foreach my $u (@users) {
		my ($oldu) = grep { $_->{'user'} eq $u->{'user'} } @oldusers;
		next if (!$oldu);	# Should never happen!
		my $beforeu = { %$u };
		$u->{'dbs'} = $oldu->{'dbs'};
		$u->{'pass_mysql'} = $oldu->{'pass_mysql'};
		&modify_user($u, $beforeu, $ad);
		}
	}

# Update access
&update_dom_mysql_access($d, $newmod, $newhost);

# Update all installed scripts database host which are using MySQL
$newhost ||= 'localhost';
&update_scripts_creds(
	$d, $oldd, 'dbhost', $newhost, 'mysql');
foreach my $sd (@doms) {
	&save_domain($sd);
	}
return 1;
}

# update_dom_mysql_access(&domain, [new-module], [new-host])
# Re-grants access to MySQL databases for a domain, and updates the allowed
sub update_dom_mysql_access
{
my ($d, $newmod, $newhost) = @_;
# Make the DB accessible to the domain owner
my @dbs = &domain_databases($d, ["mysql"]);
foreach my $db (@dbs) {
	&grant_mysql_database($d, $db->{'name'});
	}
# Re-grant allowed hosts, as deleting and re-creating DBs may have cleared them
my @hosts = &get_mysql_hosts($d, &remote_mysql($d) ? 2 : 1);
if (&indexof("%", @hosts) >= 0 &&
	&indexof("localhost", @hosts) < 0 &&
	&indexof("127.0.0.1", @hosts) < 0) {
	# Always add localhost if % was allowed
	push(@hosts, "localhost");
	}
if (@hosts) {
	&save_mysql_allowed_hosts($d, \@hosts);
	}
@dbs = &domain_databases($d, ["mysql"]);
foreach my $db (@dbs) {
	&grant_mysql_database($d, $db->{'name'});
	}
}

# check_reset_mysql(&domain)
# Returns an error message if the reset would delete any domains
sub check_reset_mysql
{
my ($d) = @_;
return undef if ($d->{'alias'});
my @dbs = &domain_databases($d, ["mysql"]);
return undef if (!@dbs);
if (@dbs == 1 && $dbs[0]->{'name'} eq $d->{'db'}) {
	# There is just one default database .. but is it empty?
	my @tables = &list_dom_mysql_tables($d, $dbs[0]->{'name'}, 0, 1);
	return undef if (!@tables);
	}
return &text('reset_emysql', join(" ", map { $_->{'name'} } @dbs));
}

# mysql_single_transaction(&domain, db)
# Should backups be done in a single transaction?
sub mysql_single_transaction
{
my ($d, $db) = @_;
return $config{'single_tx'};
}

# mysql_supports_grants(&domain, [version], [variant])
# Returns 1 if grant commands can be used to manage MySQL users and permissions,
# or 0 if direct updates to permissions tables should be used.
sub mysql_supports_grants
{
my ($d, $ver, $variant) = @_;
if (!$ver) {
	($ver, $variant) = &get_dom_remote_mysql_version($d);
	}
return $variant eq "mariadb" && &compare_versions($ver, "10.4") >= 0 ||
       $variant eq "mysql" && &compare_versions($ver, 8) >= 0;
}

$done_feature_script{'mysql'} = 1;

1;
