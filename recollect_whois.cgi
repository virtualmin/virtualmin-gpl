#!/usr/local/bin/perl
# recollect_whois.cgi
# Refreshes given domains whois status

require './virtual-server-lib.pl';
&ReadParse();
my $domsstr = $in{'doms'};
if ($domsstr) {
	my @doms = split(" ", $domsstr);
	foreach my $dom (@doms) {
		my $listed = &get_domain_by('dom', $dom);
		next if (!$listed || !&can_edit_domain($listed));

		# Another refresh may have finished while we waited for the lock.
		my $d = &get_lock_domain($listed);
		if (!$d || $d->{'dom'} ne $dom || !&can_edit_domain($d)) {
			&unlock_domain($listed);
			next;
			}
		if ($in{'ignore'}) {
			# Ignore expiry forever
			$d->{'whois_ignore'} = 1;
			}
		else {
			# Re-check expiry time
			my $now = time();
			my ($exp, $err, $grace) = &get_whois_expiry($d);
			$d->{'whois_next'} = $now + 7*24*60*60 + int(rand(24*60*60));
			$d->{'whois_last'} = $now;
			$d->{'whois_err'} = $err;
			$d->{'whois_expiry'} = $exp;
			$d->{'whois_autorenew_period'} = $grace;
			delete($d->{'whois_ignore'});
			}
		&save_domain($d);
		&unlock_domain($d);
		}
	}
&redirect(&get_referer_relative());

