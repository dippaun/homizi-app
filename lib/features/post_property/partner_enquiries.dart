import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PartnerEnquiry {
  const PartnerEnquiry({
    required this.name,
    required this.place,
    required this.ask,
    required this.line,
    required this.avatar,
  });

  final String name;
  final String place;
  final String ask;

  /// Short line under the name, for example "Koramangala · 2BHK".
  final String line;
  final String avatar;
}

/// Leads on the signed-in host's listings. Empty when there are none.
final partnerLeadProvider = FutureProvider<List<PartnerEnquiry>>((ref) async {
  try {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      return const [];
    }
    final properties = await client
        .from('properties')
        .select('id, locality, city')
        .eq('host_user_id', userId);
    final ids = <String>[
      for (final row in properties)
        if (row['id'] != null) '${row['id']}',
    ];
    if (ids.isEmpty) {
      return const [];
    }
    final leads = await client
        .from('owner_leads')
        .select('id, person_user_id, kind, property_id')
        .inFilter('property_id', ids);
    final personIds = <String>{
      for (final row in leads)
        if (row['person_user_id'] != null) '${row['person_user_id']}',
    };
    final names = <String, String>{};
    if (personIds.isNotEmpty) {
      final faces = await client
          .from('member_profile')
          .select('user_id, public_name')
          .inFilter('user_id', personIds.toList());
      for (final face in faces) {
        final name = face['public_name']?.toString().trim() ?? '';
        if (name.isNotEmpty) {
          names['${face['user_id']}'] = name;
        }
      }
    }
    final places = <String, String>{
      for (final row in properties)
        '${row['id']}': [row['locality'], row['city']]
            .whereType<String>()
            .where((part) => part.trim().isNotEmpty)
            .join(', '),
    };
    return [
      for (final lead in leads)
        PartnerEnquiry(
          name: names['${lead['person_user_id']}'] ?? '',
          place: places['${lead['property_id']}'] ?? '',
          ask: lead['kind']?.toString() ?? '',
          line: places['${lead['property_id']}'] ?? '',
          avatar: '',
        ),
    ];
  } on Object {
    return const [];
  }
});

/// Horizontal row of real owner leads. Empty when there are none.
class PartnerEnquiryStrip extends StatefulWidget {
  const PartnerEnquiryStrip({this.enquiries = const [], super.key});

  final List<PartnerEnquiry> enquiries;

  @override
  State<PartnerEnquiryStrip> createState() => _PartnerEnquiryStripState();
}

class _PartnerEnquiryStripState extends State<PartnerEnquiryStrip> {
  final _hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final enquiry in widget.enquiries)
        if (!_hidden.contains(enquiry.name)) enquiry,
    ];
    if (shown.isEmpty) {
      return Text(
        homiziText(context, 'No enquiries yet.'),
        style: const TextStyle(color: HomiziColors.inkSoft),
      );
    }
    return SizedBox(
      key: const Key('partner-enquiry-strip'),
      height: 248,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shown.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final enquiry = shown[index];
          return _SuggestedCard(
            enquiry: enquiry,
            onDismiss: () => setState(() => _hidden.add(enquiry.name)),
          );
        },
      ),
    );
  }
}

class _SuggestedCard extends StatelessWidget {
  const _SuggestedCard({required this.enquiry, required this.onDismiss});

  final PartnerEnquiry enquiry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: HomiziMatchCard(
        compact: true,
        title: enquiry.name,
        price: enquiry.ask,
        locality: enquiry.place,
        person: true,
        photos: [enquiry.avatar],
        photoSeed: enquiry.name,
        chips: [
          HomiziCardChip(
            enquiry.line,
            chipKey: Key('enquiry-line-${enquiry.name}'),
          ),
        ],
        actions: [
          HomiziCardAction(
            actionKey: Key('enquiry-dismiss-${enquiry.name}'),
            tooltip: 'Dismiss',
            icon: Icons.close,
            onPressed: onDismiss,
          ),
          HomiziCardAction(
            actionKey: Key('enquiry-respond-${enquiry.name}'),
            tooltip: 'Respond',
            icon: Icons.reply,
            label: 'Respond',
            primary: true,
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    homiziText(context, 'Response noted for ${enquiry.name}.'),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
