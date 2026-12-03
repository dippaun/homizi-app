import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Inquiries counted on the profile stats row.
///
/// The list is the same request rows [ProfileActivity] already loads. There
/// is no separate inquiries screen elsewhere.
class ProfileInquiriesScreen extends ConsumerStatefulWidget {
  const ProfileInquiriesScreen({super.key});

  @override
  ConsumerState<ProfileInquiriesScreen> createState() =>
      _ProfileInquiriesScreenState();
}

class _ProfileInquiriesScreenState
    extends ConsumerState<ProfileInquiriesScreen> {
  ProfileActivity? _activity;
  String? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activity = await ref.read(profileHubGatewayProvider).loadActivity();
      if (!mounted) {
        return;
      }
      setState(() {
        _activity = activity;
        _loading = false;
      });
    } on ProfileHubFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Inquiries did not load.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = _activity;
    final requests = [
      for (final request in activity?.requests ?? const <ActivityRequest>[])
        if (request.city.trim().isNotEmpty) request,
    ];
    return HandoffScaffold(
      scaffoldKey: const Key('profile-inquiries-screen'),
      bar: HandoffBar(
        title: homiziText(context, 'Who asked about you'),
        onBack: () => handoffLeave(context),
      ),
      body: _loading
          ? const LoadingState(message: 'Opening inquiries…')
          : _error != null
          ? ErrorState(
              title: 'Inquiries did not load',
              message: _error!,
              onRetry: () => unawaited(_load()),
            )
          : requests.isEmpty
          ? const EmptyState(
              title: 'No inquiries yet',
              message:
                  'When someone asks about a home, or you send a request, it shows up here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                Text(
                  homiziText(
                    context,
                    'Owners and flatmates who opened your profile or asked about you.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 12),
                HandoffRowGroup(
                  children: [
                    for (var index = 0; index < requests.length; index++)
                      HandoffRow(
                        rowKey: Key('profile-inquiry-$index'),
                        title: requests[index].city.trim(),
                        subtitle:
                            '${formatInr(requests[index].budgetMinInr)} – ${formatInr(requests[index].budgetMaxInr)}',
                        leading: const IconTile(
                          icon: Icons.mail_outline,
                          meaning: IconTileMeaning.chat,
                          label: 'Inquiry',
                        ),
                        divider: index < requests.length - 1,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
