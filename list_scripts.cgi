#!/usr/local/bin/perl
# Show available and installed scripts for this domain

require './virtual-server-lib.pl';
&ReadParse();
$d = &get_domain($in{'dom'});
&can_edit_domain($d) && &can_edit_scripts() || &error($text{'edit_ecannot'});
&domain_has_website($d) && $d->{'dir'} || &error($text{'scripts_eweb'});
&detect_real_script_versions($d);
@got = &list_domain_scripts($d);

&ui_print_header(&domain_in($d), $text{'scripts_title'}, "", "scripts");
@allscripts = map { &get_script($_) } &list_scripts();
@scripts = grep { $_->{'avail'} } @allscripts;
%smap = map { $_->{'name'}, $_ } @allscripts;

# Start tabs for listing and installing
@tabs = ( [ "existing", $text{'scripts_tabexisting'}."&nbsp;".
			     &ui_tag("sup", scalar(@got)),
	    "list_scripts.cgi?dom=$in{'dom'}&scriptsmode=existing" ],
	  [ "new", $text{'scripts_tabnew'}."&nbsp;".
		 &ui_tag("sup", scalar(@scripts)),
	    "list_scripts.cgi?dom=$in{'dom'}&scriptsmode=new" ] );
if (&can_unsupported_scripts()) {
	push(@tabs, [ "unsup", $text{'scripts_tabunsup'},
		      "list_scripts.cgi?dom=$in{'dom'}&scriptsmode=unsup" ] );
	}
print &ui_tabs_start(\@tabs, "scriptsmode",
	$in{'scriptsmode'} ? $in{'scriptsmode'} : @got ? "existing" : "new", 1);

# Build table of installed scripts (if any)
print &ui_tabs_start_tab("scriptsmode", "existing");
@table = ( );
$upcount = 0;
foreach $sinfo (sort { lc($smap{$a->{'name'}}->{'desc'}) cmp
		       lc($smap{$b->{'name'}}->{'desc'}) } @got) {
	# Check if a newer version exists
	$script = $smap{$sinfo->{'name'}};
	($status, $canup) = &describe_script_status($sinfo, $script);
	$upcount += $canup if (!script_migrated_disallowed($script->{'migrated'}));
	$path = $sinfo->{'opts'}->{'path_real'} || $sinfo->{'opts'}->{'path'};
	($dbtype, $dbname) = split(/_/, $sinfo->{'opts'}->{'db'}, 2);
	if ($dbtype && $dbname && $script->{'name'} !~ /^php(\S+)admin$/i) {
		$dbdesc = &text('scripts_idbname2',
		      "edit_database.cgi?dom=$in{'dom'}&type=$dbtype&".
			"name=$dbname",
		      $text{'databases_'.$dbtype}, "<tt>$dbname</tt>");
		}
	elsif ($sinfo->{'opts'}->{'db'}) {
		# Just a DB name, perhaps for a script that can only
		# use a single type
		$dbdesc = "<tt>$sinfo->{'opts'}->{'db'}</tt>";
		}
	else {
		$dbdesc = "<i>$text{'scripts_nodb'}</i>";
		}
	$desc = $script->{'desc'};
	if ($sinfo->{'partial'}) {
		$desc = "<i>$desc</i>";
		}
	my $desc_full = $script->{'desc'} ? "<a href='edit_script.cgi?dom=$in{'dom'}&".
		 "script=$sinfo->{'id'}'>$desc</a>" : $sinfo->{'name'};
	my $sversion = $script->{'vdesc'}->{$sinfo->{'version'}} || $sinfo->{'version'};
	$sversion =~ s/\.$//;
	push(@table,
	    [
		{ 'type' => 'checkbox', 'name' => 'd',
		  'value' => $sinfo->{'id'}, 'disabled' => !$script->{'desc'} },
		$desc_full,
		$sversion,
		!$sinfo->{'deleted'} ? &get_script_link($d, $sinfo) : $path,
		$dbdesc,
		!$script->{'desc'}
			? &ui_text_color(
				$text{'scripts_discontinued'}."&nbsp;".
				   &ui_help($text{'scripts_discontinued_desc'}),
				'danger')
			: &script_migrated_status($status,
				$script->{'migrated'}, $canup),
	    ]);
	}

# Show table of scripts
if (@got) {
	print $text{'scripts_desc3'},"<p>\n";
	}
print &ui_form_columns_table(
	"mass_uninstall.cgi",
	[ [ "uninstall", $text{'scripts_uninstalls'} ],
	  $upcount ? ( [ "upgrade", $text{'scripts_upgrades'} ] ) : ( ) ],
	1,
	undef,
	[ [ "dom", $in{'dom'} ] ], 
	[ "", $text{'scripts_name'}, $text{'scripts_ver'},
	  $text{'scripts_path'}, $text{'scripts_db'}, $text{'scripts_status'} ],
	100,
	\@table,
	undef,
	0,
	undef,
	$text{'scripts_noexisting'}
	);

print &ui_tabs_end_tab();

# Show the available web app catalog
print &ui_tabs_start_tab("scriptsmode", "new");
# Webmin caches stylesheets, so request a fresh copy after a catalog style change.
my $css = 'scripts/catalog.css';
print &ui_tag('link', undef, { 'rel' => 'stylesheet',
	'href' => $css.'?'.(stat("$module_root_directory/$css"))[9] });
@allscripts = @scripts;
if (@scripts) {
	# Show search form
	print &ui_form_start("list_scripts.cgi");
	print &ui_hidden("dom", $in{'dom'});
	print &ui_hidden("scriptsmode", "new");
	print "<b>$text{'scripts_find'}</b> ",
	      &ui_textbox("search", $in{'search'}, 30)," ",
	      &ui_submit($text{'scripts_findok'});
	print &ui_form_end();
	}

if ($in{'search'}) {
	# Limit to matches
	$search = $in{'search'};
	@scripts = grep { $_->{'desc'} =~ /\Q$search\E/i ||
			  $_->{'longdesc'} =~ /\Q$search\E/i ||
			  join(" ", @{$_->{'categories'}}) =~ /\Q$search\E/i } @scripts;
	}

# Check out migrate scripts for GPL users
if (!$virtualmin_pro) {
	@scripts = grep { !$_->{'migrated'} } @scripts;
	}

# Both layouts use the same scripts, allowed versions and project details.
my $cards = ($config{'script_catalog_layout'} // 'cards') ne 'table';
print &ui_page_assets({ 'nojs' => 1 }) if ($cards);
my (@cards, @rows, %listed);
my @scripts_sorted = sort { lc($a->{'desc'}) cmp lc($b->{'desc'}) } @scripts;
my $show_editions = &list_scripts_pro_tip(\@scripts_sorted);
my $selected;
foreach my $script (@scripts_sorted) {
	my $id = $script->{'name'};
	my @vers = grep { &can_script_version($script, $_) }
		   @{$script->{'install_versions'}};
	next if ((!@vers && !$script->{'pro'}) || $listed{$id}++);

	my $name = &html_escape($script->{'desc'});
	my $title = $name;
	my $site = &script_link($script->{'site'}, undef, 1);
	my $description = $script->{'longdesc'} || '';
	if ($site && $site =~ m!^https?://!i) {
		$description .= ($description ? &ui_tag('br') : '').
			&ui_tag('a', &html_escape($site), { 'href' => $site,
				'target' => '_blank', 'rel' => 'noopener noreferrer' });
		}
	my $categories = join(', ', map { &html_escape($_) }
		@{$script->{'categories'} || []}) || $text{'scripts_nocat'};
	my $details = $description ? &ui_details({
		'class' => 'inline', 'html' => 1,
		'title' => $categories.'&nbsp;&nbsp;', 'content' => $description,
		}) : $categories;
	if ($cards && -f "$module_root_directory/scripts/logos/$id.svg") {
		$title = &ui_tag('img', undef, { 'src' => "scripts/logos/$id.svg",
			'alt' => '', 'width' => 24, 'height' => 24,
			'loading' => 'lazy' }).$title;
		}

	my ($version, $action, $radio);
	if ($script->{'pro'}) {
		# GPL can preview these apps but has no installer for them.
		$version = &html_escape($script->{'version'});
		if ($cards) {
			$version = "$text{'scripts_ver'} $version";
			$action = &ui_badge('Pro');
			}
		}
	else {
		my $ver = $vers[0];
		my %install;
		if (@vers > 1) {
			my $preferred = $script->{'preferred_version_func'};
			$ver = &$preferred($d) if (defined(&$preferred));
			$version = &ui_select("ver_$id", $ver, [
				map { [ $_, $script->{'vdesc'}->{$_} ] } @vers ]);
			# Native submit buttons use the selected version even without JS.
			my %submit = ( 'type' => 'submit' );
			if ($cards) {
				$submit{'form'} = "install-$id";
				$version = &ui_tag('form',
					&ui_hidden('dom', $d->{'id'}).&ui_hidden('script', $id).
					&ui_tag('label', $text{'scripts_ver'}.' '.$version),
					{ 'id' => $submit{'form'}, 'action' => 'script_form.cgi',
					  'method' => 'get' });
				}
			else {
				# Override the selected table row when its app name is clicked.
				$submit{'name'} = 'fast';
				$submit{'value'} = $id;
				}
			$title = &ui_tag('button', $title,
				{ %submit, 'class' => 'script-install-name' });
			%install = %submit;
			}
		else {
			my $url = 'script_form.cgi?dom='.&urlize($d->{'id'}).
				'&script='.&urlize($id).'&ver='.&urlize($ver);
			$title = &ui_tag('a', $title, { 'href' => $url });
			%install = ( 'href' => $url );
			$version = &html_escape($script->{'vdesc'}->{$ver} || $ver);
			$version = $cards ? "$text{'scripts_ver'} $version" :
				$version.&ui_hidden("ver_$id", $ver);
			}
		if ($cards) {
			$action = &ui_action_button($text{'scripts_card_install'}, 'neutral', {
				%install, 'icon' => 'download', 'size' => 'small',
				'attrs' => { 'aria-label' => &text('scripts_install_named', $name) },
				});
			}
		else {
			$radio = { 'type' => 'radio', 'name' => 'script',
				'value' => $id, 'checked' => !$selected };
			$selected = 1;
			}
		}
	if ($cards) {
		push(@cards, &ui_card({ 'title_html' => $title, 'actions' => $action,
			'body' => &ui_tag('div', $version).$details }));
		}
	else {
		push(@rows, [ $radio, $title, $version, $details,
			$show_editions ? ($script->{'pro'} ? 'Pro' : 'GPL') : () ]);
		}
	}

my $empty = !@allscripts ? $text{'scripts_nonew'} : $text{'scripts_nomatch'};
if ($cards) {
	print @cards ? &ui_grid(\@cards, {
		'min' => 'max(16em, calc(25% - 6px))', 'gap' => '6px',
		'class' => 'vmin-script-catalog',
		}) : &ui_tag('p', $empty);
	}
else {
	print &ui_form_columns_table('script_form.cgi',
		[ [ undef, $text{'scripts_ok'}, undef, !$selected ] ], 0, undef,
		[ [ 'dom', $d->{'id'} ] ],
		[ '', $text{'scripts_name'}, $text{'scripts_ver'},
		  $text{'scripts_cats_longdesc'}, $show_editions ? ($text{'scripts_can'}) : () ],
		100, \@rows, undef, 0, undef, $empty);
	}

print &ui_tabs_end_tab();

# Show form for installing a non-standard version
if (&can_unsupported_scripts()) {
	print &ui_tabs_start_tab("scriptsmode", "unsup");
	print $text{'scripts_unsupdesc'},"<p>\n";
	print &ui_form_start("script_form.cgi");
	print &ui_hidden("dom", $in{'dom'}),"\n";
	print &ui_table_start($text{'scripts_unsupheader'}, undef, 2);

	# Script type
	print &ui_table_row($text{'scripts_unsupname'},
	   &ui_select("script", undef, 
	      [ map { [ $_->{'name'}, $_->{'desc'} ] }
		 sort { lc($a->{'desc'}) cmp lc($b->{'desc'}) } @scripts ]));

	# Version to install
	print &ui_table_row($text{'scripts_unsupver'},
		&ui_textbox("ver", undef, 15));

	print &ui_table_end();
	print &ui_form_end([ [ undef, $text{'scripts_ok'} ] ]);
	print &ui_tabs_end_tab();
	}

print &ui_tabs_end(1);

&ui_print_footer(&domain_footer_link($d),
		 "", $text{'index_return'});

