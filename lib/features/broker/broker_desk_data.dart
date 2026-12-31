import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/broker/broker_profile.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';

/// One lead on a home the broker manages, with the home's title and the
/// lead's extras (photo, asked-for visit time) when they loaded.
class BrokerDeskLead {
  const BrokerDeskLead({
    required this.lead,
    required this.listingTitle,
    this.extra,
  });

  final OwnerLead lead;
  final String listingTitle;
  final HostLeadExtra? extra;
}

/// Every lead on the broker's homes, newest first. Empty on an error, so
/// the desk shows no made-up counts.
final brokerDeskLeadsProvider =
    FutureProvider.autoDispose<List<BrokerDeskLead>?>((ref) async {
      try {
        final gateway = ref.watch(ownerGatewayProvider);
        final listings = await gateway.myListings();
        final rows = <(OwnerLead, String)>[];
        for (final listing in listings) {
          for (final lead in await gateway.leads(listing.id)) {
            rows.add((lead, listing.title));
          }
        }
        rows.sort((a, b) => b.$1.createdAt.compareTo(a.$1.createdAt));
        var extras = const <String, HostLeadExtra>{};
        final client = supabaseClientOrNull();
        if (client != null &&
            rows.isNotEmpty &&
            !ref.read(appConfigProvider).demoSkipLogin) {
          try {
            extras = await loadHostLeadExtras(client, [
              for (final row in rows) row.$1.id,
            ]);
          } on Object {
            extras = const {};
          }
        }
        return [
          for (final (lead, title) in rows)
            BrokerDeskLead(
              lead: lead,
              listingTitle: title,
              extra: extras[lead.id],
            ),
        ];
      } on Object {
        return null;
      }
    });

/// The same seeker page the Tenant briefs list shows. Null on an error.
final brokerDeskSeekersProvider =
    FutureProvider.autoDispose<List<SeekerMatch>?>((ref) async {
      try {
        final page = await ref.watch(seekerMatchGatewayProvider).load();
        return page.seekers;
      } on Object {
        return null;
      }
    });

/// The broker's saved profile (name, agency, areas). Null when none.
final brokerDeskProfileProvider =
    FutureProvider.autoDispose<BrokerProfileDraft?>((ref) async {
      try {
        return await ref.watch(brokerGatewayProvider).load();
      } on Object {
        return null;
      }
    });
