import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/admin/admin_screens.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Staff write one post that every member sees, badged "Posted by HOMIZI".
class AdminPostScreen extends ConsumerWidget {
  const AdminPostScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(adminAccessProvider);
    return access.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const AdminDenied(),
      data: (allowed) => allowed ? const _Compose() : const AdminDenied(),
    );
  }
}

class _Compose extends ConsumerStatefulWidget {
  const _Compose();

  @override
  ConsumerState<_Compose> createState() => _ComposeState();
}

class _ComposeState extends ConsumerState<_Compose> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _city = TextEditingController();
  var _kind = OfficialPostKind.announcement;
  var _pinned = true;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final controller in [_title, _body, _city]) {
      controller.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final error = officialPostError(title: _title.text, body: _body.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final post = await ref
          .read(officialPostsGatewayProvider)
          .create(
            kind: _kind,
            title: _title.text,
            body: _body.text,
            city: _city.text,
            pinned: _pinned,
          );
      ref.invalidate(officialPostsProvider);
      if (!mounted) {
        return;
      }
      context.pushReplacement(RoutePaths.adminPosted, extra: post);
    } on OfficialPostsUnavailable catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error Nothing was posted.';
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'The post could not be saved. Check the connection and try '
              'again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = OfficialPost(
      id: 'preview',
      kind: _kind,
      title: _title.text.trim().isEmpty ? 'Your title' : _title.text.trim(),
      body: _body.text.trim(),
      city: _city.text.trim().isEmpty ? null : _city.text.trim(),
      pinned: _pinned,
    );
    return HandoffScaffold(
      scaffoldKey: const Key('admin-post-screen'),
      bar: const HandoffBar(
        title: 'Post as HOMIZI',
        leading: HomiziBackButton(),
      ),
      bottom: HandoffBottomBar(
        child: HandoffCta(
          buttonKey: const Key('admin-post-submit'),
          label: 'Post to everyone',
          busy: _busy,
          onPressed: _busy ? null : _post,
        ),
      ),
      body: HandoffPage(
        children: [
          const HandoffBanner(
            tone: HandoffTone.caution,
            icon: Icons.campaign_outlined,
            text:
                'Everyone sees this at the top of Home and Explore, in every city and role.',
          ),
          const Text('What is it?', style: handoffSectionTitle),
          for (final kind in OfficialPostKind.values)
            HandoffChoice(
              choiceKey: Key('admin-post-kind-${kind.wire}'),
              title: kind.label,
              subtitle: switch (kind) {
                OfficialPostKind.announcement => 'News, offers, safety notes',
                OfficialPostKind.listing =>
                  'A home HOMIZI wants everyone to see',
                OfficialPostKind.roommate => 'A roommate call-out',
              },
              selected: _kind == kind,
              onTap: () => setState(() => _kind = kind),
            ),
          TextField(
            key: const Key('admin-post-title'),
            controller: _title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          TextField(
            key: const Key('admin-post-body'),
            controller: _body,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          PlaceAutocompleteField(
            fieldKey: const Key('admin-post-city'),
            controller: _city,
            labelText: 'City label (optional)',
            helperText: 'Blank says All cities. Everyone sees it either way.',
            stackedLabel: true,
            pickOnly: true,
            allowTyped: true,
            includedPrimaryTypes: const ['(cities)'],
            nearbyLocalities: catalogCitySuggestions(),
            prefixIcon: const Icon(Icons.location_city_outlined),
            onSelected: (place) {
              _city.text = catalogCityName(pickedCityName(place));
            },
          ),
          SwitchListTile(
            key: const Key('admin-post-pinned'),
            contentPadding: EdgeInsets.zero,
            activeThumbColor: HomiziColors.logoOrange,
            title: const Text('Pin to the top'),
            value: _pinned,
            onChanged: (value) => setState(() => _pinned = value),
          ),
          if (_error != null)
            Text(
              _error!,
              key: const Key('admin-post-error'),
              style: const TextStyle(color: HomiziColors.error),
            ),
          const Text('Preview', style: handoffSectionTitle),
          OfficialPostCard(post: preview),
        ],
      ),
    );
  }
}

/// The confirmation after a post goes live.
class AdminPostedScreen extends StatelessWidget {
  const AdminPostedScreen({this.post, super.key});

  final OfficialPost? post;

  @override
  Widget build(BuildContext context) {
    final post = this.post;
    return HandoffScaffold(
      scaffoldKey: const Key('admin-posted-screen'),
      bar: HandoffBar(
        title: 'Posted',
        leading: HomiziBackButton(
          onPressed: () => context.go(RoutePaths.adminHome),
        ),
      ),
      body: HandoffPage(
        children: [
          const SizedBox(height: 12),
          const Center(child: HomiziLogo(size: 72)),
          const Text(
            'Posted by HOMIZI is live',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: HomiziColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Text(
            'Every member now sees it at the top of Home and Explore, in every '
            'city and role.',
            textAlign: TextAlign.center,
            style: handoffBody,
          ),
          if (post != null) OfficialPostCard(post: post),
          HandoffCta(
            buttonKey: const Key('admin-posted-home'),
            label: 'See it on Home',
            onPressed: () => context.go(RoutePaths.home),
          ),
          HandoffSecondaryCta(
            buttonKey: const Key('admin-posted-admin'),
            label: 'Back to admin',
            onPressed: () => context.go(RoutePaths.adminHome),
          ),
        ],
      ),
    );
  }
}
