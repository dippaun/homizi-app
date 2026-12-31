import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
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
    super.dispose();
  }

  HomeOccupancy get _details => HomeOccupancy(
    totalRooms: _rooms,
    totalCapacity: _capacity,
    currentlyLiving: _living,
    vacantRooms: _vacant,
    type: _occupancy,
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
              : FmCta(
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
    return FmPage(
      scaffoldKey: const Key('host-shared-screen'),
      title: FmTitleBar(
        plain: 'Find a',
        italic: 'flatmate',
        subtitle: 'Seekers match on rooms that are actually free',
        onBack: () => HomiziBackButton.leave(context),
      ),
      bottom: bottom,
      body: body,
    );
  }

  Future<void> _pickListing(List<OwnerListing> rows) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ListView(
          key: const Key('host-listing'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          children: [
            Text(
              homiziText(context, 'Which home?'),
              style: Hz.display.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 8),
            for (final row in rows)
              ListTile(
                key: Key('host-listing-${row.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(row.title),
                subtitle: Text(row.place),
                trailing: row.id == (_listingId ?? rows.first.id)
                    ? const Icon(Icons.check_rounded, color: Hz.accent)
                    : null,
                onTap: () => Navigator.of(context).pop(row.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _listingId = picked);
    }
  }

  /// "From your home details": the flat size and the room counts.
  Future<void> _editDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, redraw) {
          void set(VoidCallback change) {
            setState(() {
              change();
              _problem = null;
            });
            redraw(() {});
          }

          Widget stepper(
            String key,
            String label,
            int value,
            int min,
            int max,
            ValueChanged<int> onChanged,
          ) {
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                key: Key(key),
                children: [
                  Expanded(
                    child: Text(
                      homiziText(context, label),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: Hz.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('$key-minus'),
                    tooltip: homiziText(context, 'Less'),
                    onPressed: value > min
                        ? () => set(() => onChanged(value - 1))
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$value',
                      textAlign: TextAlign.center,
                      style: Hz.display.copyWith(fontSize: 17),
                    ),
                  ),
                  IconButton(
                    key: Key('$key-plus'),
                    tooltip: homiziText(context, 'More'),
                    onPressed: value < max
                        ? () => set(() => onChanged(value + 1))
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    homiziText(context, 'Your home details'),
                    style: Hz.display.copyWith(fontSize: 17),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    key: const Key('host-type'),
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final type in _propertyTypes)
                        FmChip(
                          chipKey: Key('host-type-$type'),
                          label: type,
                          selected: _type == type,
                          onTap: () => set(() {
                            _type = type;
                            _rooms = _roomsFor(type);
                            _vacant = _vacant.clamp(1, _rooms);
                            _capacity = _capacityFor();
                          }),
                        ),
                    ],
                  ),
                  stepper('host-total-rooms', 'Total rooms', _rooms, 1, 6, (v) {
                    _rooms = v;
                    _vacant = _vacant.clamp(1, _rooms);
                    _capacity = _capacityFor();
                  }),
                  stepper('host-living', 'Living now', _living, 0, 8, (v) {
                    _living = v;
                  }),
                  stepper('host-vacant', 'Free rooms', _vacant, 0, 6, (v) {
                    _vacant = v;
                    _capacity = _capacityFor();
                  }),
                  const SizedBox(height: 16),
                  FmCta(
                    buttonKey: const Key('host-details-done'),
                    label: 'Done',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// One person a room, or two people sharing each free room.
  int _capacityFor() {
    final living = _rooms - _vacant;
    final perFree = _occupancy == HostOccupancy.double ? 2 : 1;
    return (living < 0 ? 0 : living) + _vacant * perFree;
  }

  /// Who lives with you: first name, initial, age, work, food and gender.
  Future<void> _editMate() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, redraw) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: _mateFields(redraw),
            ),
          ),
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Widget _mateFields(StateSetter redraw) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, 'Who lives with you'),
          style: Hz.display.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 12),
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
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          key: const Key('host-mate-food'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in foodOptions.entries)
              if (entry.key != 'any')
                FmChip(
                  label: entry.value,
                  selected: _mateFood == entry.key,
                  onTap: () => redraw(() => _mateFood = entry.key),
                ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          key: const Key('host-mate-gender'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (wire, label) in const [
              ('female', 'Woman'),
              ('male', 'Man'),
            ])
              FmChip(
                label: label,
                selected: _mateGender == wire,
                onTap: () => redraw(() => _mateGender = wire),
              ),
            FmChip(
              chipKey: const Key('host-mate-smoker'),
              label: 'Smokes',
              selected: _mateSmoker,
              onTap: () => redraw(() => _mateSmoker = !_mateSmoker),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FmCta(
          buttonKey: const Key('host-mate-done'),
          label: 'Done',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _form(List<OwnerListing> rows) {
    final listing = rows.firstWhere(
      (row) => row.id == _listingId,
      orElse: () => rows.first,
    );
    final mate = _mateName.text.trim();
    return ListView(
      key: const Key('host-shared-list'),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        if (widget.postChrome) ...[
          PostGradientButton(
            buttonKey: const Key('host-save'),
            label: 'Publish room',
            busy: _busy,
            onPressed: _busy ? null : () => _save(rows),
          ),
          const SizedBox(height: 12),
        ],
        _HomeHero(
          title: [
            _type,
            if (listing.locality.trim().isNotEmpty) listing.locality.trim(),
          ].join(' · '),
          onTap: rows.length > 1 ? () => _pickListing(rows) : null,
        ),
        const SizedBox(height: 22),
        _roomStats(),
        const SizedBox(height: 26),
        _SectionHead(title: 'The free room is for', hint: 'Tap one'),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ForPick(
                pickKey: Key('host-occupancy-${HostOccupancy.separate.wire}'),
                art: 'who_single',
                title: 'One person',
                line: 'Single room',
                badge: 'Recommended',
                selected: _occupancy != HostOccupancy.double,
                onTap: () => setState(() {
                  _occupancy = HostOccupancy.separate;
                  _capacity = _capacityFor();
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ForPick(
                pickKey: Key('host-occupancy-${HostOccupancy.double.wire}'),
                art: 'share_double',
                title: 'Two people',
                line: 'Twin sharing',
                selected: _occupancy == HostOccupancy.double,
                onTap: () => setState(() {
                  _occupancy = HostOccupancy.double;
                  _capacity = _capacityFor();
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        _SectionHead(title: 'Who lives there now', hint: 'Seekers see this'),
        const SizedBox(height: 10),
        if (_living > 0)
          _PersonRow(
            rowKey: const Key('host-you'),
            initial: 'Y',
            name: 'You',
            line: '',
            room: 'Room 1',
          ),
        if (_living > 1 || (_living > 0 && mate.isNotEmpty)) ...[
          const SizedBox(height: 10),
          mate.isEmpty
              ? _DashedRow(
                  rowKey: const Key('host-add-mate'),
                  art: 'live_any',
                  title: 'Add who lives with you',
                  line: 'First name only. No phone or email.',
                  onTap: _editMate,
                )
              : _PersonRow(
                  rowKey: const Key('host-mate'),
                  initial: mate[0].toUpperCase(),
                  name: mate,
                  line: [
                    _mateJob.text.trim(),
                    _mateAge.text.trim(),
                  ].where((part) => part.isNotEmpty).join(', '),
                  room: 'Room 2',
                  onTap: _editMate,
                ),
        ],
        for (var i = 0; i < _vacant; i++) ...[
          const SizedBox(height: 10),
          _DashedRow(
            rowKey: Key('host-free-$i'),
            art: 'who_single',
            title:
                'Room ${(_rooms - _vacant + i + 1).clamp(1, 10)} is free',
            line: 'Your new flatmate goes here',
          ),
        ],
        if (_problem != null) ...[
          const SizedBox(height: 12),
          Text(
            homiziText(context, _problem!),
            key: const Key('host-problem'),
            style: const TextStyle(color: Hz.danger),
          ),
        ],
      ],
    );
  }

  /// The canvas Rooms row: total, living now and free, from the details.
  Widget _roomStats() {
    Widget stat(String art, int value, String label, {bool hot = false}) {
      return Expanded(
        child: Column(
          children: [
            FmArt(art, size: 48),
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
            GestureDetector(
              key: const Key('host-edit-details'),
              onTap: _editDetails,
              child: Text(
                homiziText(context, 'From your home details'),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _editDetails,
          child: Row(
            children: [
              stat('home_room', _rooms, 'Total rooms'),
              stat('who_friends', _living, 'Living now'),
              stat(
                'who_single',
                _vacant,
                _vacant == 1 ? 'Free room' : 'Free rooms',
                hot: true,
              ),
            ],
          ),
        ),
      ],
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
                            (
                              'glass_flatmates',
                              'Get requests',
                              'Matched people',
                            ),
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

/// The orange "3 BHK · Kharadi / Your home" card with the flatmates art.
class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.title, this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('host-home-hero'),
      onTap: onTap,
      child: Container(
        height: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40D63E12),
              blurRadius: 24,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          children: [
            const Positioned(
              right: 0,
              bottom: 0,
              child: FmArt('home_flatmate', size: 230, height: 180),
            ),
            Positioned(
              left: 14,
              top: 12,
              right: 120,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    style: Hz.display.copyWith(
                      fontSize: 18,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      homiziText(context, 'Your home'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB3330F),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A section title with a small grey hint on the right.
class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, title),
            style: Hz.display.copyWith(fontSize: 17),
          ),
        ),
        Text(
          homiziText(context, hint),
          style: const TextStyle(fontSize: 12.5, color: Hz.muted),
        ),
      ],
    );
  }
}

/// "One person" or "Two people": a big picture that lifts when picked.
class _ForPick extends StatelessWidget {
  const _ForPick({
    required this.pickKey,
    required this.art,
    required this.title,
    required this.line,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final Key pickKey;
  final String art;
  final String title;
  final String line;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: pickKey,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: AnimatedScale(
                scale: selected ? 1.06 : 1,
                duration: const Duration(milliseconds: 250),
                child: FmArt(art, size: 120, height: 90),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, title),
              style: Hz.display.copyWith(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: selected ? Hz.accent : Hz.ink,
              ),
            ),
            Text(
              homiziText(context, line),
              style: const TextStyle(fontSize: 12.5, color: Hz.muted),
            ),
            if (badge != null) ...[
              const SizedBox(height: 6),
              Container(
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE7F5EC),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  homiziText(context, badge!),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E6B3A),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A person who lives there, with their room on the right.
class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.rowKey,
    required this.initial,
    required this.name,
    required this.line,
    required this.room,
    this.onTap,
  });

  final Key rowKey;
  final String initial;
  final String name;
  final String line;
  final String room;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: rowKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEEE8E2)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: const Color(0xFFE8EEF9),
              child: Text(
                initial,
                style: Hz.display.copyWith(
                  fontSize: 14,
                  color: const Color(0xFF24408E),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, name),
                    style: Hz.display.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      line,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                ],
              ),
            ),
            Container(
              height: 30,
              padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EFEA),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FmArt('home_room', size: 22),
                  const SizedBox(width: 4),
                  Text(
                    homiziText(context, room),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF4A5262),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A dashed peach row: a free room, or a person still to add.
class _DashedRow extends StatelessWidget {
  const _DashedRow({
    required this.rowKey,
    required this.art,
    required this.title,
    required this.line,
    this.onTap,
  });

  final Key rowKey;
  final String art;
  final String title;
  final String line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: rowKey,
      onTap: onTap,
      child: CustomPaint(
        painter: const _DashPainter(),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF8),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1EB),
                  shape: BoxShape.circle,
                ),
                child: FmArt(art, size: 32),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: Hz.display.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      homiziText(context, line),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(18),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFF2B79F);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}
