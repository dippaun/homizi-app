/// Shown when a tenant has no profile name and no usable email.
const newTenantLabel = 'New tenant';

/// Name to show for a tenant, never blank.
///
/// Uses [displayName] when set. Otherwise the first word of the email's
/// local part, capitalised ("ananya.sharma@x.in" becomes "Ananya"). Otherwise
/// [newTenantLabel]. Only pass [email] when this client is allowed to read it.
String tenantNameLabel(String displayName, {String? email}) {
  final name = displayName.trim();
  if (name.isNotEmpty) {
    return name;
  }
  final address = email?.trim() ?? '';
  final at = address.indexOf('@');
  if (at <= 0) {
    return newTenantLabel;
  }
  final word = RegExp('[A-Za-z]+').firstMatch(address.substring(0, at));
  final first = word?.group(0) ?? '';
  if (first.length < 2) {
    return newTenantLabel;
  }
  return '${first[0].toUpperCase()}${first.substring(1).toLowerCase()}';
}
