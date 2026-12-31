import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/flow_accent.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_repository.dart';
import 'package:homizi/features/shared_home/tenant_home_intake.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

const _propertyTypes = ['1 RK', '1 BHK', '2 BHK', '3 BHK', '4 BHK'];

int _roomsFor(String type) => switch (type) {
  '1 RK' || '1 BHK' => 1,
  '2 BHK' => 2,
  '4 BHK' => 4,
  _ => 3,
};

/// "Post a shared home – add complete details", for hosts, owners and
/// existing tenants. Adds occupancy to one of their listings.
class HostSharedHomeScreen extends ConsumerStatefulWidget {
  const HostSharedHomeScreen({this.postChrome = false, super.key});

  /// Post Property shared-room path. The host route keeps the previous bar.
  final bool postChrome;

  @override
  ConsumerState<HostSharedHomeScreen> createState() =>
      _HostSharedHomeScreenState();
}

class _HostSharedHomeScreenState extends ConsumerState<HostSharedHomeScreen> {
  String? _listingId;
  var _type = '3 BHK';
  var _rooms = 3;
  var _living = 1;
  var _vacant = 2;
  var _capacity = 3;
  var _occupancy = HostOccupancy.separate;
  final _mateName = TextEditingController();
  final _mateInitial = TextEditingController();
  final _mateAge = TextEditingController();
  final _mateJob = TextEditingController();
  final _address = TextEditingController();
  double? _addressLat;
  double? _addressLng;
  var _mateFood = 'veg';
  var _mateGender = 'male';
  var _mateSmoker = false;
  var _busy = false;
  String? _problem;
  bool? _savedToAccount;

  @override
  void dispose() {
    _mateName.dispose();
    _mateInitial.dispose();
    _mateAge.dispose();
    _mateJob.dispose();
    _address.dispose();
    super.dispose();
  }

  HomeOccupancy get _details => HomeOccupancy(
    totalRooms: _rooms,
    totalCapacity: _capacity,
    currentlyLiving: _living,
    vacantRooms: _vacant,
    type: _occupancy,
    address: _address.text.trim(),
    latitude: _addressLat,
    longitude: _addressLng,
    housemates: [
      if (_living > 0 && _mateName.text.trim().isNotEmpty)
        Housemate(
          firstName: _mateName.text.trim(),
          lastInitial: _mateInitial.text.trim().toUpperCase(),
          age: int.tryParse(_mateAge.text.trim()),
          occupation: _mateJob.text.trim(),
          food: _mateFood,
          gender: _mateGender,
          smoker: _mateSmoker,
        ),
    ],
  );

  Future<void> _save(List<OwnerListing> listings) async {
    final id = _listingId ?? listings.first.id;
    final details = _details;
    final problem = details.problem;
    final text = [_mateName.text, _mateJob.text].join(' ');
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    if (text.contains('@') || RegExp('[0-9]{6,}').hasMatch(text)) {
      setState(
        () => _problem = 'Names cannot include a phone number or email.',
      );
      return;
    }
    if (widget.postChrome && !await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final saved = await ref
        .read(sharedHomeRepositoryProvider)
        .saveDetails(listingId: id, label: _type, occupancy: details);
    ref.invalidate(sharedHomeDetailsProvider);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _savedToAccount = saved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(ownerListingsProvider);
    final page = listings.when(
      loading: () => _shell(body: const ListingListSkeleton()),
      error: (error, _) => _shell(
        body: ErrorState(
          title: 'Your homes did not load',
          message: 'Check your connection and try again.',
          onRetry: () => ref.invalidate(ownerListingsProvider),
        ),
      ),
      data: (rows) {
        if (ref.watch(currentRoleProvider) == HomiziRole.tenant) {
          return _shell(
            body: const TenantSharedIntake(key: Key('tenant-shared-intake')),
          );
        }
        if (_savedToAccount != null) {
          return _shell(body: _done(rows));
        }
        if (rows.isEmpty) {
          return _shell(
            body: EmptyState(
              title: 'Post your home first',
              message:
                  'Add the home as a listing, then come back to add who lives there and the vacant rooms.',
              actionLabel: 'Post a listing',
              onAction: () => context.push(
                widget.postChrome
                    ? RoutePaths.postOwner
                    : '${RoutePaths.listingEditor}?fresh=1',
              ),
            ),
          );
        }
        return _shell(
          body: _form(rows),
          bottom: widget.postChrome
              ? null
              : HzMainButton(
                  buttonKey: const Key('host-save'),
                  label: 'Publish room',
                  busy: _busy,
                  onPressed: () => _save(rows),
                ),
        );
      },
    );
    if (!widget.postChrome) {
      return page;
    }
    return FlowAccentScope(child: page);
  }

  Widget _shell({required Widget body, Widget? bottom}) {
    final footer = bottom == null ? null : HandoffBottomBar(child: bottom);
    if (widget.postChrome) {
      return Scaffold(
        key: const Key('host-shared-screen'),
        backgroundColor: HomiziColors.soft,
        appBar: const PostPropertyBar(),
        body: body,
        bottomNavigationBar: footer,
      );
    }
    return HzPage(
      scaffoldKey: const Key('host-shared-screen'),
      plain: 'Find a',
      italic: 'flatmate',
      subtitle: 'Seekers match on rooms that are actually free',
      onBack: () => HomiziBackButton.leave(context),
      bottom: bottom,
      body: body,
    );
  }

  Widget _number({
    required String key,
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return KitChoiceField<int>(
      key: Key(key),
      label: label,
      icon: Icons.bed_outlined,
      dense: true,
      selected: value.clamp(min, max),
      options: [
        for (var i = min; i <= max; i++)
          KitOption(value: i, label: '$i', icon: _countIcon(i)),
      ],
      onChanged: (next) => setState(() {
        onChanged(next);
        _problem = null;
      }),
    );
  }

  Widget _form(List<OwnerListing> rows) {
    final selected = rows.any((row) => row.id == _listingId)
        ? _listingId!
        : rows.first.id;
    return ListView(
      key: const Key('host-shared-list'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (widget.postChrome) ...[
          PostGradientButton(
            buttonKey: const Key('host-save'),
            label: 'Publish room',
            busy: _busy,
            onPressed: _busy ? null : () => _save(rows),
          ),
          const SizedBox(height: 12),
          HzNote(
            homiziText(
              context,
              'Seekers match on the rooms that are actually free, not just BHK.',
            ),
          ),
          const SizedBox(height: 12),
        ],
        _roomStats(),
        const SizedBox(height: 22),
        Text(
          homiziText(context, 'Add complete details'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 12),
        HzBox(
          title: 'Your home',
          child: Column(
            children: [
              KitChoiceField<String>(
                key: const Key('host-listing'),
                label: 'Listing',
                icon: RealLifeIcons.house,
                dense: true,
                selected: selected,
                options: [
                  for (final row in rows)
                    KitOption(
                      value: row.id,
                      label: '${row.title} · ${row.locality}',
                      icon: RealLifeIcons.house,
                    ),
                ],
                onChanged: (value) => setState(() => _listingId = value),
              ),
              const SizedBox(height: 12),
              PlaceAutocompleteField(
                controller: _address,
                fieldKey: const Key('host-shared-address'),
                labelText: homiziText(context, 'Address'),
                hintText: homiziText(context, '12th Main, Indiranagar'),
                textCapitalization: TextCapitalization.sentences,
                prefixIcon: const Icon(
                  Icons.signpost_outlined,
                  color: HomiziColors.logoOrange,
                ),
                onSelected: (place) {
                  setState(() {
                    _address.text = place.label;
                    _addressLat = place.latitude;
                    _addressLng = place.longitude;
                    _problem = place.label.trim().isEmpty
                        ? _problem
                        : '${place.label.trim()} set from maps.';
                  });
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: KitChoiceField<String>(
                      key: const Key('host-type'),
                      label: 'Property type',
                      icon: RealLifeIcons.house,
                      dense: true,
                      selected: _type,
                      options: [
                        for (final type in _propertyTypes)
                          KitOption(
                            value: type,
                            label: type == '1 RK' ? type : '$type Apartment',
                            icon: RealLifeIcons.house,
                          ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _type = value;
                          _rooms = _roomsFor(value);
                          _vacant = _vacant.clamp(1, _rooms);
                          _capacity = _capacity.clamp(_rooms, _rooms * 2);
                          _problem = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _number(
                      key: 'host-total-rooms',
                      label: 'Total rooms',
                      value: _rooms,
                      min: 1,
                      max: 6,
                      onChanged: (v) => _rooms = v,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _number(
                      key: 'host-living',
                      label: 'Currently living',
                      value: _living,
                      min: 0,
                      max: 8,
                      onChanged: (v) => _living = v,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _number(
                      key: 'host-vacant',
                      label: 'Vacant rooms',
                      value: _vacant,
                      min: 0,
                      max: 6,
                      onChanged: (v) => _vacant = v,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _number(
                key: 'host-capacity',
                label: 'Total capacity (persons)',
                value: _capacity,
                min: 1,
                max: 12,
                onChanged: (v) => _capacity = v,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HzBox(
          title: 'Occupancy type',
          child: OptionGrid(
            maxColumns: 1,
            children: [
              for (final option in HostOccupancy.values)
                OptionTile(
                  key: Key('host-occupancy-${option.wire}'),
                  label: homiziText(
                    context,
                    option == HostOccupancy.separate
                        ? '${option.label} (recommended)'
                        : option.label,
                  ),
                  subtitle: homiziText(context, option.hint),
                  icon: RealLifeIcons.privateRoom,
                  selected: _occupancy == option,
                  onTap: () => setState(() => _occupancy = option),
                ),
            ],
          ),
        ),
        if (_living > 0) ...[
          const SizedBox(height: 14),
          HzBox(
            title: 'Who lives there now',
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        key: const Key('host-mate-name'),
                        controller: _mateName,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 30,
                        decoration: InputDecoration(
                          labelText: homiziText(context, 'First name'),
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        key: const Key('host-mate-initial'),
                        controller: _mateInitial,
                        maxLength: 1,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: homiziText(context, 'Initial'),
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        key: const Key('host-mate-age'),
                        controller: _mateAge,
                        keyboardType: TextInputType.number,
                        maxLength: 2,
                        decoration: InputDecoration(
                          labelText: homiziText(context, 'Age'),
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: TextField(
                        key: const Key('host-mate-job'),
                        controller: _mateJob,
                        maxLength: 40,
                        decoration: InputDecoration(
                          labelText: homiziText(context, 'Occupation'),
                          hintText: homiziText(context, 'e.g. IT Professional'),
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: KitChoiceField<String>(
                        key: const Key('host-mate-food'),
                        label: 'Food',
                        icon: RealLifeIcons.veg,
                        dense: true,
                        selected: _mateFood,
                        options: [
                          for (final entry in foodOptions.entries)
                            KitOption(
                              value: entry.key,
                              label: entry.value,
                              icon: iconForChoice(entry.value),
                            ),
                        ],
                        onChanged: (value) => setState(() => _mateFood = value),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: KitChoiceField<String>(
                        key: const Key('host-mate-gender'),
                        label: 'Gender',
                        icon: RealLifeIcons.inclusive,
                        dense: true,
                        selected: _mateGender,
                        options: const [
                          KitOption(
                            value: 'male',
                            label: 'Male',
                            icon: RealLifeIcons.man,
                          ),
                          KitOption(
                            value: 'female',
                            label: 'Female',
                            icon: RealLifeIcons.woman,
                          ),
                          KitOption(
                            value: '',
                            label: 'Prefer not to say',
                            icon: RealLifeIcons.inclusive,
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _mateGender = value),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  key: const Key('host-mate-smoker'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(homiziText(context, 'Smoker')),
                  value: _mateSmoker,
                  onChanged: (v) => setState(() => _mateSmoker = v),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _example(),
        if (_problem != null) ...[
          const SizedBox(height: 10),
          Text(
            homiziText(context, _problem!),
            key: const Key('host-problem'),
            style: const TextStyle(color: HomiziColors.error),
          ),
        ],
        const SizedBox(height: 8),
        HzLinkButton(
          buttonKey: const Key('host-open-requests'),
          label: 'See join requests',
          onPressed: () => context.push(SharedHomePaths.hostRequests),
        ),
      ],
    );
  }

  /// The canvas Rooms row: total, living now and free, from the form.
  Widget _roomStats() {
    Widget stat(String art, int value, String label, {bool hot = false}) {
      return Expanded(
        child: Column(
          children: [
            HzArt(art, size: 48),
            const SizedBox(height: 6),
            Text(
              '$value',
              style: Hz.display.copyWith(
                fontSize: 24,
                color: hot ? Hz.accent : Hz.ink,
              ),
            ),
            Text(
              homiziText(context, label),
              style: const TextStyle(fontSize: 12, color: Hz.muted),
            ),
          ],
        ),
      );
    }

    return Column(
      key: const Key('host-room-stats'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                homiziText(context, 'Rooms'),
                style: Hz.display.copyWith(fontSize: 17),
              ),
            ),
            Text(
              homiziText(context, 'From your home details'),
              style: const TextStyle(fontSize: 12.5, color: Hz.muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            stat('home_room', _rooms, 'Total rooms'),
            stat('who_friends', _living, 'Living now'),
            stat(
              'share_single',
              _vacant,
              _vacant == 1 ? 'Free room' : 'Free rooms',
              hot: true,
            ),
          ],
        ),
      ],
    );
  }

  /// "How it works for this example", from the values in the form.
  Widget _example() {
    final mate = _mateName.text.trim();
    final total =
        _living +
        (_occupancy == HostOccupancy.double ? (_capacity - _living) : _vacant);
    final living = _living == 1 ? '1 person' : '$_living persons';
    final vacant = _vacant == 1 ? '1 vacant room' : '$_vacant vacant rooms';
    return HzBox(
      key: const Key('host-example'),
      title: 'How it works for this home',
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          _Pill(text: '$_type home'),
          const Icon(Icons.arrow_forward, size: 16),
          _Pill(
            text: _living == 0
                ? 'Nobody living yet'
                : '$living already living${mate.isEmpty ? '' : ' ($mate)'}',
          ),
          const Icon(Icons.add, size: 16),
          _Pill(text: '$vacant (${_occupancy.label.toLowerCase()})'),
          const Icon(Icons.arrow_forward, size: 16),
          _Pill(text: 'Full home match (total $total persons)', green: true),
        ],
      ),
    );
  }

  Widget _done(List<OwnerListing> rows) {
    final id = _listingId ?? (rows.isEmpty ? '' : rows.first.id);
    final listing = rows.where((row) => row.id == id).firstOrNull;
    return ListView(
      key: const Key('host-done-list'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const HzBadgeArt(art: 'home_flatmate'),
        const SizedBox(height: 14),
        Text(
          homiziText(
            context,
            widget.postChrome
                ? 'Shared listing saved'
                : 'Shared home details saved',
          ),
          key: const Key('host-done'),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 8),
        if (listing != null)
          Text(
            '${listing.title} · ${listing.locality}',
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 8),
        Text(
          '$_type · ${_details.livingLine} ${homiziText(context, 'living')} · ${_details.vacantLine}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          homiziText(
            context,
            _savedToAccount == true
                ? 'Saved to your HOMIZI account. Seekers now see the free rooms.'
                : 'Saved on this device. Seekers will see these details once the shared-home update is switched on.',
          ),
          key: const Key('host-saved-where'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: Hz.muted),
        ),
        const SizedBox(height: 20),
        HzMainButton(
          buttonKey: const Key('host-see-requests'),
          label: 'See join requests',
          onPressed: () => context.push(SharedHomePaths.hostRequests),
        ),
        const SizedBox(height: 10),
        HzOutlineButton(
          buttonKey: const Key('host-finish'),
          label: 'Done',
          onPressed: () => HomiziBackButton.leave(context),
        ),
        if (widget.postChrome) ...[
          const SizedBox(height: 8),
          TextButton(
            key: const Key('post-back-home'),
            onPressed: () => context.go(RoutePaths.home),
            child: Text(
              homiziText(context, 'Back to Home'),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.green = false});

  final String text;
  final bool green;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: green ? HomiziColors.success : HomiziColors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: green ? HomiziColors.success : HomiziColors.line,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          homiziText(context, text),
          style: TextStyle(
            color: green ? HomiziColors.onSuccess : HomiziColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

final hostJoinRequestsProvider =
    FutureProvider.autoDispose<List<HostJoinRequest>?>((ref) {
      return ref.watch(sharedHomeRepositoryProvider).remote.hostRequests();
    });

/// Join requests for the host's shared homes, with accept and decline.
class HostJoinRequestsScreen extends ConsumerStatefulWidget {
  const HostJoinRequestsScreen({super.key});

  @override
  ConsumerState<HostJoinRequestsScreen> createState() =>
      _HostJoinRequestsScreenState();
}

class _HostJoinRequestsScreenState
    extends ConsumerState<HostJoinRequestsScreen> {
  final _decided = <String, JoinStatus>{};
  String? _busy;

  Future<void> _decide(HostJoinRequest request, JoinStatus status) async {
    setState(() => _busy = request.id);
    final ok = await ref
        .read(sharedHomeRepositoryProvider)
        .remote
        .setStatus(request.id, status);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = null;
      if (ok) {
        _decided[request.id] = status;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          homiziText(
            context,
            !ok
                ? 'That did not save. Try again.'
                : status == JoinStatus.accepted
                ? 'Accepted. ${request.firstName} can now confirm the move-in. To chat, accept their interest under Interested seekers.'
                : 'Declined. ${request.firstName} will see that you chose someone else.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(hostJoinRequestsProvider);
    return Scaffold(
      key: const Key('host-requests-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Builder(
              builder: (context) {
                final list = rows.asData?.value;
                if (list == null || list.isEmpty) {
                  return FmTitleBar(
                    plain: 'Join requests',
                    italic: '',
                    onBack: () => HomiziBackButton.leave(context),
                  );
                }
                return FmTitleBar(
                  plain: 'Join',
                  italic: 'requests',
                  subtitle: 'For your shared homes',
                  onBack: () => HomiziBackButton.leave(context),
                );
              },
            ),
            Expanded(
              child: rows.when(
                loading: () => const RowListSkeleton(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                ),
                error: (error, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
                  children: [
                    const HzEmptyLine(
                      'Check your connection and try again.',
                      art: 'scene_chat',
                      title: 'Join requests did not load',
                    ),
                    const SizedBox(height: 12),
                    HzCta(
                      label: 'Try again',
                      onPressed: () => ref.invalidate(hostJoinRequestsProvider),
                    ),
                  ],
                ),
                data: (list) {
                  if (list == null || list.isEmpty) {
                    final off = list == null;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                      children: [
                        HzEmptyPage(
                          key: Key(
                            off
                                ? 'host-requests-unavailable'
                                : 'host-requests-empty',
                          ),
                          art: 'home_master_room',
                          badge: 'Same city only',
                          title: 'No requests',
                          italic: 'yet',
                          body:
                              'People who want the room in your flat ask to join here. You see how well they fit before you reply.',
                          steps: const [
                            ('step_photo', 'Add photos', 'Of the room'),
                            ('step_rules', 'House rules', 'Who fits'),
                            ('glass_flatmates', 'Get requests', 'Matched people'),
                          ],
                          footnote: 'You decide who joins',
                          cta: 'Edit my room',
                          ctaKey: const Key('host-requests-edit-room'),
                          onCta: () => context.push(SharedHomePaths.host),
                        ),
                      ],
                    );
                  }
                  final pending = list
                      .where(
                        (row) =>
                            (_decided[row.id] ?? row.status) ==
                            JoinStatus.pending,
                      )
                      .length;
                  return ListView(
                    key: const Key('host-requests-list'),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                    children: [
                      _RequestsHero(count: pending),
                      for (final row in list) ...[
                        const SizedBox(height: 14),
                        _requestCard(row),
                      ],
                      const SizedBox(height: 14),
                      const HzNote(
                        'Accepting lets them confirm the move-in. Contact details stay hidden until you both share.',
                        art: 'step_rules',
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestCard(HostJoinRequest row) {
    final status = _decided[row.id] ?? row.status;
    return Container(
      key: Key('host-request-${row.id}'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HzRing(photo: '', name: row.firstName, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.mode == JoinMode.group
                          ? '${row.firstName} + ${row.people - 1}'
                          : row.firstName,
                      style: Hz.display.copyWith(
                        fontSize: 16.5,
                        letterSpacing: 0,
                      ),
                    ),
                    Text(
                      homiziText(
                        context,
                        row.mode == JoinMode.group
                            ? 'Group of ${row.people}'
                            : 'Individual',
                      ),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              HzFitPill(
                label:
                    '${formatInr(row.shareInr)} ${homiziText(context, row.mode == JoinMode.group ? 'each' : 'share')}',
                art: 'fee_fixed',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (status == JoinStatus.pending)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: HzCardButton(
                    buttonKey: Key('host-decline-${row.id}'),
                    label: 'Decline',
                    onPressed: _busy == null
                        ? () => _decide(row, JoinStatus.declined)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: HzCardButton(
                    buttonKey: Key('host-accept-${row.id}'),
                    primary: true,
                    label: 'Accept',
                    onPressed: _busy == null
                        ? () => _decide(row, JoinStatus.accepted)
                        : null,
                  ),
                ),
              ],
            )
          else
            Text(
              homiziText(context, switch (status) {
                JoinStatus.accepted => 'Accepted',
                JoinStatus.declined => 'Declined',
                JoinStatus.withdrawn => 'Withdrawn by the seeker',
                JoinStatus.movedIn => 'Moved in',
                JoinStatus.pending => 'Waiting',
              }),
              key: Key('host-status-${row.id}'),
              style: const TextStyle(
                color: Color(0xFF1E7A43),
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _RequestsHero extends StatelessWidget {
  const _RequestsHero({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: Hz.display.copyWith(fontSize: 30, color: Colors.white),
                ),
                Text(
                  homiziText(
                    context,
                    count == 1
                        ? 'person wants your free room'
                        : 'people want your free room',
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  homiziText(
                    context,
                    'Accept one to let them confirm the move-in.',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const FmArt('home_flatmate', size: 120, height: 100),
        ],
      ),
    );
  }
}

IconData _countIcon(int count) => switch (count) {
  1 => Icons.looks_one_outlined,
  2 => Icons.looks_two_outlined,
  3 => Icons.looks_3_outlined,
  4 => Icons.looks_4_outlined,
  5 => Icons.looks_5_outlined,
  6 => Icons.looks_6_outlined,
  _ => Icons.bed_outlined,
};
