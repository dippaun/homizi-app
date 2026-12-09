import 'package:homizi/features/owner/owner_models.dart';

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

/// Fills a blank lead name with the tenant's public name from their member
/// profile. A lead that already has a name keeps it.
List<OwnerLead> withPublicNames(
  List<OwnerLead> leads,
  Map<String, String> publicNames,
) {
  return [
    for (final lead in leads)
      if (lead.displayName.trim().isEmpty &&
          (publicNames[lead.personUserId]?.trim() ?? '').isNotEmpty)
        lead.copyWith(displayName: publicNames[lead.personUserId]!.trim())
      else
        lead,
  ];
}
