# Expose certificate renewal schedules to Webmin's ACME module.
do 'virtual-server-lib.pl' unless (defined(&list_acme_renewals));

# acme_renewal_info()
# Only master administrators can see request history because it covers all domains.
sub acme_renewal_info
{
return undef unless (&can_edit_ssl());
return {
	'source' => 'virtualmin',
	'requests' => &master_admin(),
	'desc' => $text{'cert_acmeschedule'},
	};
}

1;
