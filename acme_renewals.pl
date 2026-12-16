# Expose certificate renewal schedules to Webmin's ACME module.
do 'virtual-server-lib.pl' unless (defined(&list_acme_renewals));

# acme_renewal_info()
# Only master administrators can view renewals across all virtual servers.
sub acme_renewal_info
{
return undef unless (&master_admin());
return {
	'source' => 'virtualmin',
	'desc' => $text{'cert_acmeschedule'},
	};
}

1;
