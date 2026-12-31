import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location_models.dart' as geo;
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/theme/flow_accent.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/broker_flow/broker_listing_extras.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/data/locality_seed.dart';
import 'package:homizi/features/host_flow/host_flow_chrome.dart';
import 'package:homizi/features/host_flow/listing_spec.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/photo_upload.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/listings/listing_draft_controller.dart';
import 'package:homizi/features/listings/listing_field_anchor.dart';
import 'package:homizi/features/listings/listing_wizard_steps.dart';
import 'package:homizi/features/listings/photo_file_picker.dart';
import 'package:homizi/features/maps/domain/geo.dart';
import 'package:homizi/features/nearby/nearby_places_service.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/post_property/owner_extras.dart';
import 'package:homizi/features/post_property/pg_listing.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/post_property/post_confirm_screen.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/features/post_property/poster_address_step.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/registration/test_photo.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

/// Eight-section listing wizard. Drafts autosave once the server can store them.
class ListingEditorScreen extends ConsumerStatefulWidget {
  const ListingEditorScreen({
    this.propertyId,
    this.fresh = false,
    this.brokerMode = false,
    this.spec = false,
    this.showMarketing = false,
    this.postFlow = false,
    this.pgMode = false,
    this.roomSharerMode = false,
    this.initialIntent = '',
    this.initialPrivateRoom = false,
    this.openPhotos = false,
    this.onLeaveIntro,
    super.key,
  });

  /// Opens the listing straight at its photos, from My Listings "Photos".
  final bool openPhotos;

  /// Owned listing to edit. Null resumes the latest draft.
  final String? propertyId;

  /// Start empty instead of resuming a draft.
  final bool fresh;

  /// Broker listing. Shows the brokerage fee, owner authorisation, and the
  /// Listed by Broker badge without changing the host wizard.
  final bool brokerMode;

  /// Spec layout used by `/list/start`, `/flow/listing`, and the host flow.
  final bool spec;

  /// Page 7, then the intro, then the eight steps. Edit of an existing
  /// listing skips this and opens the steps.
  final bool showMarketing;

  /// Groups the same eight sections into Basic Info, Property Details, and
  /// a skippable verification step. Publish still uses [InventoryGateway].
  final bool postFlow;

  /// Post as PG Owner. Starts the same stepper with paying-guest fields.
  final bool pgMode;

  /// Tenant room or full-house post. Address first, photos on the next page.
  final bool roomSharerMode;

  /// Intent chosen before the wizard, such as `shared_space` or `whole_flat`.
  final String initialIntent;

  /// Started from "Private room": one private room, single occupancy.
  final bool initialPrivateRoom;

  bool get addressFirst => postFlow && (pgMode || brokerMode || roomSharerMode);

  /// Back from the first marketing page. The host flow returns to its confirmation.
  final VoidCallback? onLeaveIntro;

  @override
  ConsumerState<ListingEditorScreen> createState() =>
      _ListingEditorScreenState();
}

class _ListingEditorScreenState extends ConsumerState<ListingEditorScreen> {
  /// A new listing has no furnishing answer until the poster taps one.
  var _furnishingPicked = false;

  late final TextEditingController _title;
  late final TextEditingController _locality;
  late final TextEditingController _building;
  late final TextEditingController _rent;
  late final TextEditingController _deposit;
  late final TextEditingController _maintenance;
  late final TextEditingController _brokerage;
  late final TextEditingController _brokerageTerms;
  late final TextEditingController _address;
  late final TextEditingController _landmark;
  late final TextEditingController _area;
  late final TextEditingController _floor;
  late final TextEditingController _totalFloors;
  late final TextEditingController _age;
  late final TextEditingController _waterHours;
  late final TextEditingController _oneTime;
  late final TextEditingController _electricity;
  late final TextEditingController _waterCharge;
  late final TextEditingController _wifiCharge;
  late final TextEditingController _otherMonthly;
  late final TextEditingController _flatmates;
  late final TextEditingController _possession;
  late final TextEditingController _highlights;
  var _loading = true;
  var _busy = false;
  var _step = 0;
  String? _pickedCity;
  var _stage = 0;
  var _verifyLater = true;
  var _overview = false;
  var _intro = false;
  var _review = false;
  String? _note;
  String? _photoError;
  var _titleTouched = false;
  final _targets = WizardTargets();
  final _formScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _overview = widget.spec && widget.showMarketing;
    _title = TextEditingController();
    _locality = TextEditingController();
    _building = TextEditingController();
    _rent = TextEditingController();
    _deposit = TextEditingController();
    _maintenance = TextEditingController();
    _brokerage = TextEditingController();
    _brokerageTerms = TextEditingController();
    _address = TextEditingController();
    _landmark = TextEditingController();
    _area = TextEditingController();
    _floor = TextEditingController();
    _totalFloors = TextEditingController();
    _age = TextEditingController();
    _waterHours = TextEditingController();
    _oneTime = TextEditingController();
    _electricity = TextEditingController();
    _waterCharge = TextEditingController();
    _wifiCharge = TextEditingController();
    _otherMonthly = TextEditingController();
    _flatmates = TextEditingController();
    _possession = TextEditingController();
    _highlights = TextEditingController();
    for (final field in [
      _title,
      _locality,
      _building,
      _rent,
      _deposit,
      _maintenance,
      _brokerage,
      _brokerageTerms,
      _address,
      _landmark,
      _area,
      _floor,
      _totalFloors,
      _age,
      _waterHours,
      _oneTime,
      _electricity,
      _waterCharge,
      _wifiCharge,
      _otherMonthly,
      _flatmates,
      _possession,
      _highlights,
    ]) {
      _watchField(field);
    }
    unawaited(_load());
    unawaited(_prefillStoredCity());
  }

  /// The city is asked once, at sign-up. A new listing starts from that
  /// saved city instead of asking again. The person can still change it.
  Future<void> _prefillStoredCity() async {
    try {
      final stored = (await ref.read(ownCityProvider.future)).trim();
      if (!mounted || stored.isEmpty) {
        return;
      }
      // Wait for the fresh draft to be created before reading it.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted) {
        return;
      }
      final draft = ref.read(listingDraftProvider);
      if (draft.city.trim().isEmpty && draft.id == null) {
        ref
            .read(listingDraftProvider.notifier)
            .update(draft.copyWith(city: stored));
      }
    } on Object {
      // No saved city: the field stays empty.
    }
  }

  Future<void> _load() async {
    if (widget.fresh && await _resumeSavedDraft()) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (widget.fresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final poster = widget.pgMode
            ? posterPg
            : _brokerPoster
            ? posterBroker
            : widget.roomSharerMode
            ? posterRoomSharer
            : '';
        final intent = widget.pgMode
            ? 'pg'
            : widget.initialIntent.trim().isNotEmpty
            ? widget.initialIntent.trim()
            : '';
        ref
            .read(listingDraftProvider.notifier)
            .update(
              ListingDraft(
                listedBy: _brokerPoster ? 'broker' : 'host',
                // The stored city is filled in below. Nothing is invented.
                listingIntent: intent,
                propertyType: widget.pgMode
                    ? 'pg'
                    : intent == 'shared_space'
                    ? 'shared_room'
                    : 'apartment',
                posterKind: poster,
                rentableArea: widget.initialPrivateRoom ? 'single' : '',
                shareJson: widget.initialPrivateRoom
                    ? const RoomSharePlan(
                        roomsForRent: 1,
                        occupancy: [1],
                        privateRoom: true,
                      ).encode()
                    : '',
              ),
            );
        _ensureDemoPhotos();
        _ensureSuggestedTitle();
        setState(() => _loading = false);
      });
      return;
    }
    final current = ref.read(listingDraftProvider);
    final wanted = widget.propertyId;
    if (wanted == null &&
        (current.id != null || current.title.trim().isNotEmpty)) {
      _furnishingPicked = current.id != null;
      _applyControllers(current);
      _loading = false;
      return;
    }
    try {
      final loaded = await ref
          .read(inventoryGatewayProvider)
          .loadListingDraft(id: wanted);
      if (!mounted) {
        return;
      }
      if (loaded != null && wanted != null && _openedInWrongWizard(loaded)) {
        // Edit from a list opened the room wizard. Reopen the one the
        // listing was posted in, so a PG keeps its sharing prices and rules.
        final mode = isPgDraft(loaded) ? 'pg=1' : 'broker=1';
        final photos = widget.openPhotos ? '&photos=1' : '';
        context.pushReplacement(
          '${RoutePaths.listingEditor}?id=$wanted&$mode$photos',
        );
        return;
      }
      if (loaded != null) {
        _furnishingPicked = loaded.id != null;
        ref.read(listingDraftProvider.notifier).update(loaded);
        _ensureDemoPhotos();
        _applyControllers(ref.read(listingDraftProvider));
        if (widget.openPhotos) {
          _step = 7;
          _stage = widget.addressFirst ? 2 : 1;
        }
      }
    } on InventoryFailure catch (error) {
      _note = error.message;
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  /// Starting "Post Your Property" again opens the owner's unfinished
  /// listing from this wizard instead of creating another draft row.
  Future<bool> _resumeSavedDraft() async {
    if (demoModeOn(ref)) {
      return false;
    }
    ListingDraft? loaded;
    try {
      loaded = await ref.read(inventoryGatewayProvider).loadListingDraft();
    } on Object {
      return false;
    }
    if (!mounted || loaded == null || loaded.id == null) {
      return false;
    }
    if (!resumesInWizard(
      loaded,
      pgMode: widget.pgMode,
      broker: _brokerPoster,
      roomSharer: widget.roomSharerMode,
      initialIntent: widget.initialIntent,
    )) {
      return false;
    }
    _furnishingPicked = true;
    ref.read(listingDraftProvider.notifier).update(loaded);
    _applyControllers(ref.read(listingDraftProvider));
    return true;
  }

  /// A signed-in broker lists as a broker on any listing route, so whole
  /// homes are offered and the Listed by Broker badge is kept.
  bool get _brokerPoster =>
      widget.brokerMode || ref.read(currentRoleProvider) == HomiziRole.broker;

  bool _openedInWrongWizard(ListingDraft loaded) {
    if (isPgDraft(loaded)) {
      return !widget.pgMode;
    }
    return loaded.listedBy == 'broker' && !widget.brokerMode;
  }

  void _ensureDemoPhotos() {
    if (!demoModeOn(ref)) {
      return;
    }
    final current = ref.read(listingDraftProvider);
    if (current.photos.length >= 3) {
      return;
    }
    ref
        .read(listingDraftProvider.notifier)
        .update(current.copyWith(photos: demoSampleListingPhotos));
  }

  void _applyControllers(ListingDraft draft) {
    if (draft.title.trim().isNotEmpty) {
      _titleTouched = true;
    }
    _assign(_title, draft.title);
    _assign(_locality, draft.locality);
    _assign(_building, draft.buildingName);
    _assign(_rent, draft.rentText);
    _assign(_deposit, draft.depositText);
    _assign(_maintenance, draft.maintenanceText);
    _assign(_brokerage, draft.brokerageText);
    _assign(_brokerageTerms, draft.brokerageTerms);
    _assign(_address, draft.addressLine);
    _assign(_landmark, draft.landmark);
    _assign(_area, draft.areaText);
    _assign(_floor, draft.floorText);
    _assign(_totalFloors, draft.totalFloorsText);
    _assign(_age, draft.propertyAgeText);
    _assign(_waterHours, draft.waterHours);
    _assign(_oneTime, draft.oneTimeChargesText);
    _assign(_electricity, draft.electricityText);
    _assign(_waterCharge, draft.waterChargeText);
    _assign(_wifiCharge, draft.wifiChargeText);
    _assign(_otherMonthly, draft.otherMonthlyText);
    _assign(_flatmates, draft.flatmatesBrief);
    _assign(_possession, draft.possessionDate);
    _assign(_highlights, draft.highlights);
  }

  /// A late draft load must not replace characters the person already typed.
  void _assign(TextEditingController controller, String value) {
    if (controller.text.isNotEmpty) {
      return;
    }
    _quietly(
      () => controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      ),
    );
  }

  /// True while the screen itself fills a field, so that fill is not taken
  /// for the person editing the form.
  var _filling = false;

  void _quietly(void Function() fill) {
    final before = _filling;
    _filling = true;
    try {
      fill();
    } finally {
      _filling = before;
    }
  }

  /// Typing in a field clears the form's old error or notice line. A cursor
  /// move or the screen's own fill does not.
  void _watchField(TextEditingController field) {
    var seen = field.text;
    field.addListener(() {
      if (field.text == seen) {
        return;
      }
      seen = field.text;
      if (!_filling) {
        _clearNotes();
        _syncPostDraftSoon();
      }
    });
  }

  var _syncQueued = false;

  /// The post flow's "next missing answer" line reads the saved draft, so a
  /// typed or picked value is saved after the frame. Without this the line
  /// kept asking for an answer that was already filled in until Continue.
  void _syncPostDraftSoon() {
    if (!widget.postFlow || _syncQueued) {
      return;
    }
    _syncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncQueued = false;
      if (mounted) {
        _persist();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The person changed the form, so an earlier error or notice no longer
  /// applies. A new error or a success sets its own line after this.
  void _clearNotes() {
    if (!mounted || (_note == null && _photoError == null)) {
      return;
    }
    void clear() {
      if (!mounted) {
        return;
      }
      setState(() {
        _note = null;
        _photoError = null;
      });
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => clear());
      return;
    }
    clear();
  }

  @override
  void dispose() {
    _title.dispose();
    _locality.dispose();
    _building.dispose();
    _rent.dispose();
    _deposit.dispose();
    _maintenance.dispose();
    _brokerage.dispose();
    _brokerageTerms.dispose();
    _address.dispose();
    _landmark.dispose();
    _area.dispose();
    _floor.dispose();
    _totalFloors.dispose();
    _age.dispose();
    _waterHours.dispose();
    _oneTime.dispose();
    _electricity.dispose();
    _waterCharge.dispose();
    _wifiCharge.dispose();
    _otherMonthly.dispose();
    _flatmates.dispose();
    _possession.dispose();
    _highlights.dispose();
    _formScroll.dispose();
    _targets.dispose();
    super.dispose();
  }

  void _onTitleEdited(String value) {
    final draft = ref.read(listingDraftProvider);
    final suggested = suggestedListingTitle(
      intent: draft.listingIntent,
      city: draft.city,
      locality: draft.locality,
      privateRoom: RoomSharePlan.decode(draft.shareJson).privateRoom,
    );
    _titleTouched = suggested == null || value.trim() != suggested;
  }

  /// Fills an untouched title from the type and place so Basic Info does
  /// not wait on a field the person never saw.
  void _ensureSuggestedTitle() {
    if (_titleTouched) {
      return;
    }
    final draft = ref.read(listingDraftProvider);
    final next = suggestedListingTitle(
      intent: draft.listingIntent,
      city: draft.city,
      locality: draft.locality.trim().isNotEmpty
          ? draft.locality
          : _locality.text.trim(),
      privateRoom: RoomSharePlan.decode(draft.shareJson).privateRoom,
    );
    if (next == null) {
      return;
    }
    _assignIfDifferent(_title, next);
    if (draft.title != next) {
      ref
          .read(listingDraftProvider.notifier)
          .update(draft.copyWith(title: next));
    }
    if (_note != null &&
        _note!.toLowerCase().contains('title') &&
        next.length >= 3) {
      _note = null;
    }
  }

  ListingDraft _draftForGaps(ListingDraft draft) {
    if (_titleTouched || draft.title.trim().length >= 3) {
      return draft;
    }
    final suggested = suggestedListingTitle(
      intent: draft.listingIntent,
      city: draft.city,
      locality: draft.locality,
      privateRoom: RoomSharePlan.decode(draft.shareJson).privateRoom,
    );
    if (suggested == null) {
      return draft;
    }
    return draft.copyWith(title: suggested);
  }

  /// Basic Info only waits for a property type. Later stages name the
  /// first missing answer.
  String? _postReadyBlocker(ListingDraft draft) {
    if (widget.addressFirst) {
      if (_stage == 0) {
        return posterAddressGap(draft, rooms: widget.pgMode);
      }
      if (_stage == 1) {
        for (final gap in wizardGaps(_draftForGaps(draft))) {
          if (!gap.toLowerCase().contains('photo')) {
            return gap;
          }
        }
        return _furnishingPicked ? null : _furnishingGap;
      }
      if (_stage == 2) {
        final photos = photoQualityGaps(draft.photos);
        return photos.isEmpty ? null : photos.first;
      }
      return null;
    }
    if (_stage == 0 && draft.listingIntent.isEmpty) {
      return 'Choose what you want to list.';
    }
    if (_stage == 1) {
      final photos = photoQualityGaps(draft.photos);
      if (photos.isNotEmpty) {
        return photos.first;
      }
    }
    if (_stage > 3) {
      return null;
    }
    // Each page asks only what it shows; a gap from another page would be
    // a dead end here.
    for (final gap in wizardGaps(_draftForGaps(draft))) {
      if (postStageForGap(gap) == _stage) {
        return gap;
      }
    }
    if (_stage == 3 && !_furnishingPicked) {
      return _furnishingGap;
    }
    return null;
  }

  static const _furnishingGap = 'Choose the furnishing.';

  bool _pointsAtField(String note) {
    final id = wizardAnchorId(note);
    if (id != 'intent') {
      return true;
    }
    return note.toLowerCase().contains('what you want to list');
  }

  void _persist() {
    final current = ref.read(listingDraftProvider);
    final broker =
        widget.brokerMode || ref.read(currentRoleProvider) == HomiziRole.broker;
    final pg = widget.pgMode || isPgDraft(current);
    final sharing = pg ? lowestPgSharingRent(current.pgJson) : null;
    final amenities = [
      for (final key in current.amenities)
        if (!inFlatAmenityKeys.contains(key)) key,
      ...current.inFlatAmenities,
    ];
    ref
        .read(listingDraftProvider.notifier)
        .update(
          current.copyWith(
            title: _title.text,
            locality: _locality.text.trim().isNotEmpty
                ? _locality.text
                : current.locality,
            city: cityForLocality(
              _locality.text.trim().isNotEmpty
                  ? _locality.text
                  : current.locality,
              current.city,
            ),
            buildingName: shortBuildingName(_building.text),
            rentText: sharing == null ? _rent.text : '$sharing',
            depositText: _deposit.text,
            maintenanceText: _maintenance.text,
            brokerageText: _brokerage.text,
            addressLine: _address.text.trim().length <= 160
                ? _address.text.trim()
                : _address.text.trim().substring(0, 160).trimRight(),
            landmark: _landmark.text,
            areaText: _area.text,
            floorText: floorApplies(current.buildingKind) ? _floor.text : '',
            totalFloorsText: floorApplies(current.buildingKind)
                ? _totalFloors.text
                : '',
            listedBy: broker ? 'broker' : current.listedBy,
            posterKind: current.posterKind.trim().isNotEmpty
                ? current.posterKind
                : widget.pgMode
                ? posterPg
                : broker
                ? posterBroker
                : widget.roomSharerMode
                ? posterRoomSharer
                : current.posterKind,
            brokerageTerms: _brokerageTerms.text,
            propertyAgeText: _age.text,
            waterHours: _waterHours.text,
            oneTimeChargesText: _oneTime.text,
            electricityText: _electricity.text,
            waterChargeText: _waterCharge.text,
            wifiChargeText: _wifiCharge.text,
            otherMonthlyText: _otherMonthly.text,
            flatmatesBrief: showsFlatmates(current) ? _flatmates.text : '',
            possessionDate: _possession.text,
            highlights: _highlights.text,
            amenities: amenities,
          ),
        );
  }

  /// Every option tap and pick goes through here, so it clears the form's
  /// old error or notice line first.
  void _set(ListingDraft Function(ListingDraft current) change) {
    _clearNotes();
    _persist();
    final current = ref.read(listingDraftProvider);
    ref.read(listingDraftProvider.notifier).update(change(current));
  }

  void _refreshNearby(String locality, String city) {
    final places = nearbyPlacesFor(city: city, locality: locality);
    _set(
      (current) => current.copyWith(
        locality: locality,
        city: city,
        nearby: places,
        nearbyEdited: false,
      ),
    );
    _assignIfDifferent(_locality, locality);
    _ensureSuggestedTitle();
    unawaited(_measureNearbyIfMapped());
  }

  /// Replaces estimates when a maps key and a point are both present.
  Future<void> _measureNearbyIfMapped() async {
    final service = ref.read(locationServiceProvider);
    if (!service.mapsEnabled) {
      return;
    }
    final current = ref.read(listingDraftProvider);
    if (current.nearbyEdited || current.locality.trim().isEmpty) {
      return;
    }
    final origin = _draftPoint(current);
    if (origin == null) {
      return;
    }
    final rows = await measureNearbyCommute(
      service: service,
      origin: origin,
      city: current.city,
      locality: current.locality,
      mapsApiKey: ref.read(appConfigProvider).mapsApiKey,
    );
    if (!mounted || rows.isEmpty) {
      return;
    }
    final latest = ref.read(listingDraftProvider);
    if (latest.nearbyEdited ||
        latest.locality.trim() != current.locality.trim()) {
      return;
    }
    ref
        .read(listingDraftProvider.notifier)
        .update(latest.copyWith(nearby: rows));
  }

  geo.GeoFix? _draftPoint(ListingDraft current) {
    final latitude = current.latitude;
    final longitude = current.longitude;
    if (latitude != null && longitude != null) {
      return geo.GeoFix(latitude: latitude, longitude: longitude);
    }
    final approx = approxPointFor(current.city, current.locality);
    if (approx == null) {
      return null;
    }
    return geo.GeoFix(latitude: approx.$1, longitude: approx.$2);
  }

  void _assignIfDifferent(TextEditingController controller, String value) {
    if (controller.text == value) {
      return;
    }
    _quietly(
      () => controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      ),
    );
  }

  List<String> _stepIssues() {
    _ensureSuggestedTitle();
    _persist();
    final blockers = ref.read(listingDraftProvider).persistBlockers();
    return switch (_step) {
      0 => [
        for (final issue in blockers)
          if (issue.contains('title')) issue,
      ],
      1 => [
        for (final issue in blockers)
          if (issue.contains('locality') ||
              issue.contains('city') ||
              issue.contains('street') ||
              issue.contains('area') ||
              issue.toLowerCase().contains('floor') ||
              issue.contains('building'))
            issue,
      ],
      6 => [
        for (final issue in blockers)
          if (issue.contains('rent') ||
              issue.contains('deposit') ||
              issue.contains('maintenance') ||
              issue.contains('charges') ||
              issue.contains('electricity') ||
              issue.contains('Wi-Fi') ||
              issue.contains('water charges') ||
              issue.contains('one-time'))
            issue,
      ],
      _ => const <String>[],
    };
  }

  Future<void> _pickSlotPhoto(String label) async {
    final PickedListingPhoto? picked;
    try {
      picked = await ref.read(photoFilePickerProvider).pick();
    } on PhotoPickUnavailable {
      if (!mounted) {
        return;
      }
      setState(() => _photoError = PhotoPickUnavailable.message);
      return;
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _photoError = PhotoPickUnavailable.message);
      return;
    }
    if (!mounted || picked == null) {
      return;
    }
    final type = picked.contentType;
    if (type == null) {
      setState(() => _photoError = 'Use a JPEG, PNG, or WebP photo.');
      return;
    }
    final rejection = listingPhotoRejection(picked.bytes, type);
    if (rejection != null) {
      setState(() => _photoError = rejection);
      return;
    }
    final current = ref.read(listingDraftProvider).photos;
    final inRoom = current.where((photo) => photo.label == label).length;
    if (inRoom >= maxPhotosPerRoom) {
      setState(
        () => _photoError =
            'That room already has $maxPhotosPerRoom photos. Remove one first.',
      );
      return;
    }
    final slot = PhotoSlot(
      label: label,
      isPrimary: false,
      bytes: picked.bytes,
      contentType: type,
    );
    setState(() => _photoError = null);
    _set(
      (draft) => draft.copyWith(photos: arrangeRoomPhotos([...current, slot])),
    );
    await _autosave();
  }

  /// Staging test mailboxes only. See [offersTestPhoto].
  bool _offersTestPhotos() {
    String? email;
    try {
      email = Supabase.instance.client.auth.currentUser?.email;
    } on Object {
      email = null;
    }
    return offersTestPhoto(ref.read(appConfigProvider), email);
  }

  /// Adds one licensed demo photo to each needed room (Room, Kitchen, WC)
  /// that is still empty, through the same draft save as a picked photo.
  Future<void> _useTestPhotos() async {
    const demo = {
      'Room': 'assets/photos/bed_01.jpg',
      'Kitchen': 'assets/photos/kitchen_01.jpg',
      'WC': 'assets/photos/bath_01.jpg',
    };
    final current = ref.read(listingDraftProvider).photos;
    final added = <PhotoSlot>[];
    for (final entry in demo.entries) {
      if (current.any((photo) => photo.label == entry.key)) {
        continue;
      }
      final data = await rootBundle.load(entry.value);
      added.add(
        PhotoSlot(
          label: entry.key,
          isPrimary: false,
          bytes: data.buffer.asUint8List(),
          contentType: 'image/jpeg',
        ),
      );
    }
    if (!mounted || added.isEmpty) {
      return;
    }
    setState(() => _photoError = null);
    _set(
      (draft) => draft.copyWith(
        photos: arrangeRoomPhotos([...draft.photos, ...added]),
      ),
    );
    await _autosave();
  }

  Future<void> _removePhoto(PhotoSlot photo) async {
    final rest = [
      for (final slot in ref.read(listingDraftProvider).photos)
        if (!identical(slot, photo)) slot,
    ];
    setState(() => _photoError = null);
    _set((draft) => draft.copyWith(photos: arrangeRoomPhotos(rest)));
    await _autosave();
  }

  Future<void> _makeCover(PhotoSlot photo) async {
    final photos = [
      for (final slot in ref.read(listingDraftProvider).photos)
        slot.copyWith(isPrimary: identical(slot, photo)),
    ];
    _set((draft) => draft.copyWith(photos: arrangeRoomPhotos(photos)));
    await _autosave();
  }

  /// Saves run one after another. Two photo picks in a row used to start two
  /// saves before either had stored the new listing id, and each save made
  /// its own draft row on the server.
  Future<void> _saveQueue = Future<void>.value();

  Future<bool> _autosave() {
    final run = _saveQueue.then((_) => _autosaveNow());
    _saveQueue = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<bool> _autosaveNow() async {
    _persist();
    final draft = ref.read(listingDraftProvider);
    if (draft.persistBlockers().isNotEmpty) {
      return true;
    }
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(inventoryGatewayProvider)
          .saveListing(draft);
      if (!mounted) {
        return false;
      }
      ref
          .read(listingDraftProvider.notifier)
          .update(
            ref
                .read(listingDraftProvider)
                .copyWith(id: result.draft.id, photos: result.draft.photos),
          );
      setState(() {
        _note = result.message;
        _busy = false;
      });
      return true;
    } on InventoryFailure catch (error) {
      if (!mounted) {
        return false;
      }
      setState(() {
        _note = error.message;
        _busy = false;
      });
      return false;
    }
  }

  Future<void> _continue() async {
    final demo = demoModeOn(ref);
    final issues = _stepIssues();
    if (issues.isNotEmpty && !demo) {
      _pointAt(issues.first);
      return;
    }
    if (_step == 1) {
      await _measureNearbyIfMapped();
      _ensureNearbyRows();
    }
    if (_step >= 1) {
      final saved = await _autosave();
      if (!mounted || (!saved && !demo)) {
        return;
      }
    }
    setState(() {
      _note = null;
      _photoError = null;
      if (widget.spec && _step >= listingWizardSteps.length - 1) {
        _review = true;
      } else {
        _step = (_step + 1).clamp(0, listingWizardSteps.length - 1);
      }
    });
  }

  NearbyPlace _nearbyRow(
    String kind,
    Map<String, NearbyPlace> known,
    Map<String, NearbyPlace> estimates,
  ) {
    final existing = known[kind];
    if (existing != null && existing.name.trim().isNotEmpty) {
      return existing;
    }
    return estimates[kind] ?? existing ?? NearbyPlace(kind: kind, name: '');
  }

  void _ensureNearbyRows() {
    final current = ref.read(listingDraftProvider);
    if (current.nearby.length >= nearbyKinds.length) {
      return;
    }
    final known = {for (final place in current.nearby) place.kind: place};
    final estimates = {
      for (final place in realisticNearbyPlaces(
        city: current.city,
        locality: current.locality,
      ))
        place.kind: place,
    };
    ref
        .read(listingDraftProvider.notifier)
        .update(
          current.copyWith(
            nearby: [
              for (final kind in nearbyKinds)
                _nearbyRow(kind, known, estimates),
            ],
          ),
        );
  }

  /// A tenant sharing a room. It goes live with no ID or ownership upload,
  /// so the verification stage is left out of this flow.
  bool get _isRoomShare {
    if (widget.roomSharerMode) {
      return true;
    }
    final draft = ref.read(listingDraftProvider);
    return draft.listingIntent == 'shared_space' ||
        draft.posterKind == 'room_sharer';
  }

  List<String> get _postStageLabels => widget.roomSharerMode
      ? const ['Address', 'Details', 'Photos']
      : widget.addressFirst
      ? const ['Address', 'Details', 'Photos', 'Verification']
      : const [
          'Property type',
          'Photos',
          'Location',
          'Rent and amenities',
          'Verification',
        ];

  int get _lastPostStage =>
      widget.addressFirst ? (widget.roomSharerMode ? 2 : 3) : 4;

  bool _visibleStep(int step) {
    if (!widget.postFlow) {
      return _step == step;
    }
    if (widget.addressFirst) {
      if (_stage == 1) {
        if (step == 0) {
          return !widget.pgMode;
        }
        return step >= 1 && step <= 6;
      }
      if (_stage == 2) {
        return step == 7;
      }
      return false;
    }
    // Owner wizard: type, photos, location, rent and amenities, verify.
    return switch (_stage) {
      0 => step == 0,
      1 => step == 7,
      2 => step == 1 || step == 2,
      3 => step >= 3 && step <= 6,
      _ => false,
    };
  }

  void _postAdvance() {
    _persist();
    // Nearby places follow the place: after the address page, or on the
    // owner wizard's Location page.
    if (_stage == 0 || (!widget.addressFirst && _stage == 2)) {
      _ensureNearbyRows();
    }
    setState(() {
      _note = null;
      _photoError = null;
      _stage = (_stage + 1).clamp(0, _lastPostStage);
    });
  }

  void _listingBack() {
    // Another step or page: the last step's error line does not follow.
    _clearNotes();
    if (widget.postFlow) {
      if (_stage > 0) {
        setState(() => _stage -= 1);
        return;
      }
      HomiziBackButton.leave(context);
      return;
    }
    if (_review) {
      setState(() => _review = false);
      return;
    }
    if (!_overview && !_intro && _step > 0) {
      setState(() => _step -= 1);
      return;
    }
    if (widget.showMarketing && !_overview && !_intro) {
      setState(() => _intro = true);
      return;
    }
    if (widget.showMarketing && _intro) {
      setState(() {
        _intro = false;
        _overview = true;
      });
      return;
    }
    final leave = widget.onLeaveIntro;
    if (leave != null) {
      leave();
      return;
    }
    HomiziBackButton.leave(context);
  }

  void _applyPlace(geo.PlaceSuggestion place, {required String kind}) {
    final label = place.label.trim();
    if (kind == 'address') {
      _assignIfDifferent(_address, label);
    } else if (kind == 'landmark') {
      _assignIfDifferent(_landmark, label);
      // A landmark is a nearby reference. It never moves the home's pin or
      // changes its locality once the home itself is placed.
      final placed = ref.read(listingDraftProvider);
      if (placed.latitude != null && placed.longitude != null) {
        return;
      }
    } else if (kind == 'building') {
      _assignIfDifferent(_building, shortBuildingName(label));
    }
    final locality = (place.locality ?? '').trim();
    final cityName = (place.city ?? '').trim();
    if (locality.isNotEmpty) {
      _assignIfDifferent(_locality, locality);
    }
    if (place.hasCoordinates) {
      _set(
        (draft) => draft.copyWith(
          latitude: place.latitude,
          longitude: place.longitude,
          locality: locality.isNotEmpty ? locality : draft.locality,
          city: cityName.isNotEmpty ? cityName : draft.city,
        ),
      );
    }
    if (locality.isNotEmpty) {
      _refreshNearby(
        locality,
        cityName.isNotEmpty ? cityName : ref.read(listingDraftProvider).city,
      );
    } else {
      unawaited(_measureNearbyIfMapped());
    }
    if (label.isEmpty) {
      return;
    }
    setState(() => _note = '$label set from maps. Nearby places updated.');
  }

  void _pointAt(String note) {
    final id = wizardAnchorId(note);
    final node = _targets.focus(id);
    setState(() {
      _note = note;
      if (widget.postFlow) {
        _stage = postStageForGap(note, addressFirst: widget.addressFirst);
      } else {
        _step = wizardStepForGap(note);
        _intro = false;
        _overview = false;
        _review = false;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final target = _targets.key(id).currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.12,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
      if (node.context != null) {
        node.requestFocus();
      }
    });
  }

  /// A Places pick in the locality box: locality is the first part of the
  /// suggestion, the city follows when it is one we list, and the
  /// coordinates are kept.
  void _onLocalityPlace(geo.PlaceSuggestion place) {
    final parts = [
      for (final part in place.label.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    if (parts.isEmpty) {
      return;
    }
    final locality = parts.first;
    final known = {...exploreCities, ...personalCities};
    String? city;
    for (final part in parts.skip(1)) {
      for (final name in known) {
        if (name.toLowerCase() == part.toLowerCase()) {
          city = name;
          break;
        }
      }
      if (city != null) {
        break;
      }
    }
    final current = ref.read(listingDraftProvider);
    _refreshNearby(locality, city ?? current.city);
    if (place.hasCoordinates) {
      _set(
        (draft) => draft.copyWith(
          latitude: place.latitude,
          longitude: place.longitude,
          addressLine: (place.address ?? place.label).trim().isEmpty
              ? draft.addressLine
              : (place.address ?? place.label).trim(),
        ),
      );
    } else {
      final line = (place.address ?? place.label).trim();
      if (line.isNotEmpty) {
        _assignIfDifferent(_address, line);
      }
    }
  }

  Future<void> _save() async {
    final saved = await _autosave();
    if (!saved || !mounted) {
      return;
    }
    final issues = ref.read(listingDraftProvider).persistBlockers();
    if (issues.isNotEmpty) {
      _pointAt(issues.first);
      return;
    }
    if (demoModeOn(ref)) {
      setState(
        () => _note = 'Draft kept on this device. Nothing was published.',
      );
    }
  }

  /// "Save as draft" on the last post step keeps the listing private.
  Future<void> _verifyLaterPressed() async {
    await _save();
    if (!mounted) {
      return;
    }
    setState(() => _note = 'Saved as a draft. Publish it when you are ready.');
  }

  /// No ID or ownership document is needed to publish (Deep, 19 Dec 2026).
  Future<void> _publishIfAllowed() async {
    setState(() => _verifyLater = false);
    await _publish();
  }

  Future<void> _publishSharedRoom() async {
    final ask = ref
        .read(finderProvider)
        .ask
        .copyWith(profilePosted: true, postAsked: true);
    ref.read(finderProvider.notifier).saveAsk(ask);
    await writeDeviceString('roommate_finder_post', 'allow');
    await LiveAccountSync.roommateBrief(ask.toJson());
  }

  Future<void> _publish() async {
    if (!await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    final demo = demoModeOn(ref);
    _ensureSuggestedTitle();
    _persist();
    if (demo) {
      _ensureDemoPhotos();
    }
    final draft = ref.read(listingDraftProvider);
    final issues = releaseGaps(draft);
    if (issues.isNotEmpty) {
      _pointAt(issues.first);
      return;
    }
    setState(() => _busy = true);
    try {
      final gateway = ref.read(inventoryGatewayProvider);
      late final ListingWriteResult result;
      final publish = _saveQueue.then((_) async {
        // Read again after queued saves so the stored listing id is reused.
        result = await gateway.publishListing(ref.read(listingDraftProvider));
      });
      _saveQueue = publish.then((_) {}, onError: (Object _) {});
      await publish;
      if (!mounted) {
        return;
      }
      ref.read(listingDraftProvider.notifier).update(result.draft);
      if (result.publishedByServer) {
        ref.read(listingDraftProvider.notifier).forgetSaved();
      }
      if (widget.roomSharerMode ||
          result.draft.listingIntent == 'shared_space') {
        await _publishSharedRoom();
      }
      if (!mounted) {
        return;
      }
      if (widget.postFlow) {
        rememberPublishedHome(
          ref,
          result.draft,
          onServer: result.publishedByServer,
        );
        ref
            .read(ownerPostOutcomeProvider.notifier)
            .set(
              OwnerPostOutcome(
                draft: result.draft,
                verifyLater: _verifyLater,
                serverPublished: result.publishedByServer,
                message: result.message,
              ),
            );
        if (!mounted) {
          return;
        }
        setState(() => _busy = false);
        if (GoRouter.maybeOf(context) != null) {
          final pgOwner =
              widget.pgMode ||
              result.draft.listingIntent == 'pg' ||
              result.draft.posterKind == posterPg;
          if (pgOwner) {
            await ref.read(pgOwnerModeProvider.notifier).enable();
            if (!mounted) {
              return;
            }
          }
          // Every post ends on the confirmation page, PG included.
          context.go(RoutePaths.postOwnerDone);
        }
        return;
      }
      final shown = await finishListingPublish(context, ref, result: result);
      if (!mounted) {
        return;
      }
      if (shown) {
        setState(() => _busy = false);
        return;
      }
      setState(() {
        _note = result.message;
        _busy = false;
      });
    } on InventoryFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _note = error.message;
        _busy = false;
      });
    }
  }

  void _toggleAmenity(String key, bool selected) {
    _set((current) {
      final next = [
        for (final item in current.inFlatAmenities)
          if (item != key) item,
        if (selected) key,
      ];
      return current.copyWith(inFlatAmenities: next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(listingDraftProvider);
    // Name, mobile and email on Basic Info live outside this screen's
    // fields. Editing them clears the old error line too.
    ref.listen(postContactProvider, (before, after) {
      if (before?.fullName != after.fullName ||
          before?.mobile != after.mobile ||
          before?.email != after.email) {
        _clearNotes();
      }
    });
    final role = ref.watch(currentRoleProvider);
    if (widget.pgMode &&
        !_loading &&
        widget.fresh &&
        draft.listingIntent.trim().isEmpty) {
      // A PG wizard has no intent step. A cold start can land here before
      // the new draft carries its type, so set the one choice this flow has.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final current = ref.read(listingDraftProvider);
        if (current.listingIntent.trim().isEmpty) {
          ref
              .read(listingDraftProvider.notifier)
              .update(
                current.copyWith(listingIntent: 'pg', propertyType: 'pg'),
              );
        }
      });
    }
    if (widget.spec && _overview) {
      return ListingTransparencyPage(
        onBack: _listingBack,
        onContinue: () => setState(() {
          _overview = false;
          _intro = true;
        }),
      );
    }
    if (widget.spec && _intro) {
      return ListingIntroPage(
        onBack: _listingBack,
        onContinue: () => setState(() => _intro = false),
      );
    }
    final last = _step == listingWizardSteps.length - 1;
    final gaps = releaseGaps(draft);
    final broker =
        widget.brokerMode ||
        role == HomiziRole.broker ||
        draft.listedBy == 'broker';
    if (widget.spec && _review && !_loading) {
      return ListingReviewPage(
        draft: draft,
        gaps: gaps,
        busy: _busy,
        note: _note,
        onBack: _listingBack,
        onDraft: () => unawaited(_save()),
        onPreview: () {
          _persist();
          context.push(RoutePaths.listingPreview);
        },
        onPublish: () => unawaited(_publish()),
      );
    }
    final postBlocker = widget.postFlow ? _postReadyBlocker(draft) : null;
    final shownNote = postBlocker ?? _note;
    final done = widget.postFlow
        ? (_stage + 1) / (_lastPostStage + 1)
        : (_step + 1) / listingWizardSteps.length;
    final scaffold = Scaffold(
      key: widget.postFlow ? const Key('post-owner-flow') : null,
      backgroundColor: widget.postFlow ? Colors.white : HomiziColors.soft,
      body: Column(
        children: [
          if (widget.postFlow)
            SafeArea(
              bottom: false,
              child: HzWizardHeader(
                title: widget.pgMode ? 'Add a PG' : 'Post your property',
                onBack: _listingBack,
                backKey: const Key('post-property-back'),
                onSaveDraft: _busy || _loading
                    ? null
                    : () {
                        _persist();
                        unawaited(_autosave());
                      },
                saveKey: const Key('post-save-draft'),
                step: _stage,
                total: _postStageLabels.length,
                label:
                    _postStageLabels[_stage.clamp(
                      0,
                      _postStageLabels.length - 1,
                    )],
                stepKeyPrefix: 'post-step-',
              ),
            ),
          if (!widget.postFlow)
            HandoffBar(
              title: 'List your property',
              onBack: _listingBack,
              backKey: const Key('listing-flow-back'),
              trailing: Text(
                '${(done * 100).round()}% done',
                style: handoffLabel.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          if (widget.spec && !widget.postFlow)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: SizedBox(width: 190, child: FlowWordmark()),
            ),
          if (!widget.postFlow)
            HandoffStepFill(
              progress: done,
              label: '${(done * 100).round()}% done',
            ),
          Expanded(
            child: ListingWizardScope(
              targets: _targets,
              child: PageBackground(
                variant: widget.postFlow
                    ? PageBackgroundVariant.plain
                    : pageVariantFor('listing-wizard'),
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          key: Key('listing-loading'),
                        ),
                      )
                    : Column(
                        children: [
                          if (!widget.postFlow)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                              child: StepHeader(
                                step: _step + 1,
                                total: listingWizardSteps.length,
                                title: widget.spec
                                    ? listingFlowTitles[_step]
                                    : listingWizardSteps[_step],
                                subtitle: widget.spec
                                    ? listingFlowSubtitles[_step]
                                    : null,
                                progressColor: widget.spec
                                    ? HomiziColors.logoOrange
                                    : HomiziColors.accent,
                                fractionKey: const Key('flow-step-pill'),
                              ),
                            ),
                          if (widget.spec && !widget.postFlow)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                              child: Text(
                                homiziText(context, listingFlowSection[_step]),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          Expanded(
                            child: ListView(
                              controller: _formScroll,
                              // Build the whole form, not only what is on
                              // screen. Tapping a missing-answer note scrolls
                              // to its field; a field that was never built
                              // has no position, so the tap did nothing.
                              scrollCacheExtent: const ScrollCacheExtent.pixels(
                                100000,
                              ),
                              padding: EdgeInsets.fromLTRB(
                                20,
                                16,
                                20,
                                widget.postFlow ? 140 : 24,
                              ),
                              children: [
                                if (widget.postFlow &&
                                    widget.addressFirst &&
                                    _stage == 0)
                                  PosterAddressStep(
                                    draft: draft,
                                    rooms: widget.pgMode,
                                    onChanged: (next) {
                                      _assignIfDifferent(
                                        _building,
                                        next.buildingName,
                                      );
                                      _assignIfDifferent(
                                        _address,
                                        next.addressLine,
                                      );
                                      _assignIfDifferent(
                                        _locality,
                                        next.locality,
                                      );
                                      _clearNotes();
                                      ref
                                          .read(listingDraftProvider.notifier)
                                          .update(next);
                                      _ensureSuggestedTitle();
                                    },
                                  ),
                                if (widget.postFlow &&
                                    !widget.addressFirst &&
                                    _stage == 4)
                                  const OwnerContactFields(),
                                if (widget.postFlow &&
                                    widget.addressFirst &&
                                    _stage == 1) ...[
                                  Text(
                                    homiziText(context, 'Property Details'),
                                    style: Hz.display.copyWith(fontSize: 27),
                                  ),
                                  const SizedBox(height: 12),
                                  ListingTitleField(
                                    controller: _title,
                                    onChanged: _onTitleEdited,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                // The owner wizard names the home on its
                                // Rent and amenities page; the name is
                                // filled from the type and place.
                                if (widget.postFlow &&
                                    !widget.addressFirst &&
                                    _stage == 3) ...[
                                  ListingTitleField(
                                    controller: _title,
                                    onChanged: _onTitleEdited,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (widget.postFlow &&
                                    !widget.roomSharerMode &&
                                    _stage == (widget.addressFirst ? 3 : 4))
                                  OwnerVerifyPanel(
                                    onVerifyLater: () {
                                      setState(() => _verifyLater = true);
                                      unawaited(_verifyLaterPressed());
                                    },
                                  ),
                                if (widget.postFlow &&
                                    _visibleStep(0) &&
                                    !(widget.addressFirst &&
                                        draft.listingIntent.isNotEmpty)) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    homiziText(
                                      context,
                                      'What are you listing?',
                                    ),
                                    style: Hz.display.copyWith(fontSize: 27),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if (_visibleStep(0) &&
                                    !(widget.addressFirst &&
                                        draft.listingIntent.isNotEmpty))
                                  IntentStep(
                                    draft: draft,
                                    title: _title,
                                    hostPair:
                                        widget.spec &&
                                        !widget.postFlow &&
                                        !widget.pgMode &&
                                        !_brokerPoster &&
                                        !widget.roomSharerMode,
                                    hideSharedSpace: _brokerPoster,
                                    showTitle: !widget.postFlow,
                                    onTitleChanged: _onTitleEdited,
                                    onIntent: (value) {
                                      _set(
                                        (current) => current.copyWith(
                                          listingIntent: value,
                                          rentableArea: rentableForIntent(
                                            value,
                                          ),
                                        ),
                                      );
                                      _ensureSuggestedTitle();
                                    },
                                  ),
                                if (widget.postFlow &&
                                    !widget.addressFirst &&
                                    _stage == 0 &&
                                    draft.listingIntent.isNotEmpty &&
                                    !isPgDraft(draft)) ...[
                                  const SizedBox(height: 16),
                                  ListingSizePicker(
                                    draft: draft,
                                    onConfiguration: (value) => _set(
                                      (current) => current.copyWith(
                                        configuration: value,
                                      ),
                                    ),
                                  ),
                                ],
                                if (_visibleStep(1))
                                  LocationStep(
                                    draft: draft,
                                    locality: _locality,
                                    building: _building,
                                    area: _area,
                                    floor: _floor,
                                    totalFloors: _totalFloors,
                                    landmark: _landmark,
                                    hidePlace: widget.addressFirst,
                                    hideConfiguration:
                                        widget.postFlow && !widget.addressFirst,
                                    hideArea: widget.pgMode || isPgDraft(draft),
                                    onCity: (city) => _pickedCity = city,
                                    onLocality: (value) {
                                      final city = _pickedCity ?? draft.city;
                                      _pickedCity = null;
                                      _assignIfDifferent(_locality, value);
                                      _refreshNearby(value, city);
                                    },
                                    onPlace: _onLocalityPlace,
                                    onLandmarkPlace: (place) =>
                                        _applyPlace(place, kind: 'landmark'),
                                    onFlat: (value) => _set(
                                      (current) =>
                                          current.copyWith(flatNo: value),
                                    ),
                                    onShare: (value) {
                                      final plan = RoomSharePlan.decode(value);
                                      final shared = plan.occupancy.any(
                                        (seats) => seats >= 2,
                                      );
                                      final listed = plan.listedRent;
                                      // Follow every keystroke of the plan, not just the
                                      // first digit, or 15000 is saved as 1.
                                      _assignIfDifferent(
                                        _rent,
                                        listed == null ? '' : '$listed',
                                      );
                                      _set(
                                        (current) => current.copyWith(
                                          shareJson: value,
                                          rentText: listed == null
                                              ? current.rentText
                                              : '$listed',
                                          rentableArea: shared
                                              ? 'double'
                                              : 'single',
                                        ),
                                      );
                                    },
                                    onBuildingKind: (value) {
                                      if (!floorApplies(value)) {
                                        _floor.clear();
                                        _totalFloors.clear();
                                      }
                                      _set(
                                        (current) => current.copyWith(
                                          buildingKind: value,
                                          floorText: floorApplies(value)
                                              ? current.floorText
                                              : '',
                                          totalFloorsText: floorApplies(value)
                                              ? current.totalFloorsText
                                              : '',
                                        ),
                                      );
                                    },
                                    onConfiguration: (value) => _set(
                                      (current) => current.copyWith(
                                        configuration: value,
                                      ),
                                    ),
                                  ),
                                if (_visibleStep(2))
                                  NearbyStep(
                                    draft: draft,
                                    latitude:
                                        draft.latitude ??
                                        approxPointFor(
                                          draft.city,
                                          draft.locality,
                                        )?.$1,
                                    longitude:
                                        draft.longitude ??
                                        approxPointFor(
                                          draft.city,
                                          draft.locality,
                                        )?.$2,
                                    mapsEnabled: ref
                                        .watch(appConfigProvider)
                                        .mapsEnabled,
                                    apiKey: ref
                                        .watch(appConfigProvider)
                                        .mapsApiKey,
                                    mapLabel: draft.locality.trim().isEmpty
                                        ? 'Your home'
                                        : draft.locality.trim(),
                                    onChanged: (index, place) {
                                      final next = [...draft.nearby];
                                      if (index < 0 || index >= next.length) {
                                        return;
                                      }
                                      next[index] = place;
                                      _set(
                                        (current) => current.copyWith(
                                          nearby: next,
                                          nearbyEdited: true,
                                        ),
                                      );
                                    },
                                  ),
                                if (_visibleStep(3) &&
                                    draft.listingIntent == 'pg')
                                  PgListingFields(
                                    details: PgListingDetails.decode(
                                      draft.pgJson,
                                    ),
                                    amenities: draft.inFlatAmenities,
                                    onChanged: (details) {
                                      final encoded = details.encode();
                                      final lowest = lowestPgSharingRent(
                                        encoded,
                                      );
                                      if (lowest != null) {
                                        _assign(_rent, '$lowest');
                                      }
                                      _set(
                                        (current) => current.copyWith(
                                          pgJson: encoded,
                                          rentText: lowest == null
                                              ? current.rentText
                                              : '$lowest',
                                        ),
                                      );
                                    },
                                    onAmenity: _toggleAmenity,
                                  ),
                                if (_visibleStep(3))
                                  LivingStep(
                                    draft: draft,
                                    age: _age,
                                    waterHours: _waterHours,
                                    furnishingPicked: _furnishingPicked,
                                    onFurnishing: (value) {
                                      _furnishingPicked = true;
                                      _set(
                                        (current) =>
                                            current.copyWith(furnishing: value),
                                      );
                                    },
                                    onParking: (value) => _set(
                                      (current) => current.copyWith(
                                        parkingKind: value,
                                        parking:
                                            value == 'car' || value == 'bike',
                                      ),
                                    ),
                                    onWc: (value) => _set(
                                      (current) =>
                                          current.copyWith(wcType: value),
                                    ),
                                    onBathrooms: draft.listingIntent == 'pg'
                                        ? null
                                        : (value) => _set(
                                            (current) => current.copyWith(
                                              bathroomsText: value,
                                            ),
                                          ),
                                    onWater: (value) => _set(
                                      (current) =>
                                          current.copyWith(waterSupply: value),
                                    ),
                                    onAmenity: _toggleAmenity,
                                    showAmenities: draft.listingIntent != 'pg',
                                  ),
                                if (_visibleStep(4))
                                  RulesStep(
                                    draft: draft,
                                    onBedroomPrivacy: (value) => _set(
                                      (current) => current.copyWith(
                                        bedroomPrivacy: value,
                                      ),
                                    ),
                                    onPets: (value) => _set(
                                      (current) => current.copyWith(
                                        petsChoice: value,
                                        petsAllowed: value,
                                      ),
                                    ),
                                    onSmoking: (value) => _set(
                                      (current) => current.copyWith(
                                        smokingChoice: value,
                                      ),
                                    ),
                                    onSchedule: (value) => _set(
                                      (current) => current.copyWith(
                                        occupantSchedule: value,
                                      ),
                                    ),
                                    onGuests: (value) => _set(
                                      (current) => current.copyWith(
                                        guestsAllowed: value,
                                      ),
                                    ),
                                    onNonVeg: (value) => _set(
                                      (current) => current.copyWith(
                                        nonVegChoice: value,
                                        nonVegAllowed: value,
                                      ),
                                    ),
                                    onDrinking: (value) => _set(
                                      (current) => current.copyWith(
                                        drinkingAllowed: value,
                                      ),
                                    ),
                                    onPartying: (value) => _set(
                                      (current) => current.copyWith(
                                        partyingAllowed: value,
                                      ),
                                    ),
                                    onSuitable: (value) => _set((current) {
                                      final selected = current.suitableFor
                                          .contains(value);
                                      return current.copyWith(
                                        suitableFor: [
                                          for (final item
                                              in current.suitableFor)
                                            if (item != value) item,
                                          if (!selected) value,
                                        ],
                                      );
                                    }),
                                    onFriendlyTag: (value) => _set((current) {
                                      final selected = current.friendlyTags
                                          .contains(value);
                                      return current.copyWith(
                                        friendlyTags: [
                                          for (final item
                                              in current.friendlyTags)
                                            if (item != value) item,
                                          if (!selected) value,
                                        ],
                                      );
                                    }),
                                    onGender: (value) => _set(
                                      (current) => current.copyWith(
                                        genderPreference: value,
                                      ),
                                    ),
                                    onOccupation: (value) => _set(
                                      (current) => current.copyWith(
                                        preferredOccupation: value,
                                      ),
                                    ),
                                  ),
                                if (_visibleStep(5))
                                  ServicesStep(
                                    draft: draft,
                                    flatmates: _flatmates,
                                    possession: _possession,
                                    highlights: _highlights,
                                    onCook: (value) => _set(
                                      (current) =>
                                          current.copyWith(cookService: value),
                                    ),
                                    onMaid: (value) => _set(
                                      (current) =>
                                          current.copyWith(maidService: value),
                                    ),
                                    onConsent: (value) => _set(
                                      (current) => current.copyWith(
                                        linkFlatmateProfiles: value,
                                      ),
                                    ),
                                    hidePossession:
                                        widget.pgMode || isPgDraft(draft),
                                  ),
                                if (_visibleStep(6)) ...[
                                  ChargesStep(
                                    draft: draft,
                                    rent: _rent,
                                    deposit: _deposit,
                                    brokerage: _brokerage,
                                    oneTime: _oneTime,
                                    maintenance: _maintenance,
                                    electricity: _electricity,
                                    water: _waterCharge,
                                    wifi: _wifiCharge,
                                    other: _otherMonthly,
                                    brokerageTerms: _brokerageTerms,
                                    showBroker: broker,
                                    hideRent:
                                        widget.pgMode ||
                                        isPgDraft(draft) ||
                                        _isRoomShare,
                                    hideBrokerage: _isRoomShare,
                                  ),
                                ],
                                if (_visibleStep(7))
                                  PhotosStep(
                                    draft: draft,
                                    error: _photoError,
                                    onPickSlot: (label) =>
                                        unawaited(_pickSlotPhoto(label)),
                                    onRemove: (photo) =>
                                        unawaited(_removePhoto(photo)),
                                    onCover: (photo) =>
                                        unawaited(_makeCover(photo)),
                                    onUseTestPhotos: _offersTestPhotos()
                                        ? () => unawaited(_useTestPhotos())
                                        : null,
                                  ),
                                if (last && broker) ...[
                                  const SizedBox(height: 12),
                                  const ListedByBrokerBadge(),
                                ],
                                if (last && !widget.spec) ...[
                                  const SizedBox(height: 12),
                                  const HandoffBanner(
                                    text:
                                        'Your name, phone and house rules come from your profile.',
                                    tone: HandoffTone.success,
                                    icon: Icons.verified_user_outlined,
                                  ),
                                  const SizedBox(height: 16),
                                  if (gaps.isEmpty)
                                    Text(
                                      homiziText(
                                        context,
                                        'Ready to publish. The server still checks the listing.',
                                      ),
                                    )
                                  else ...[
                                    Text(
                                      key: const Key('listing-missing'),
                                      homiziText(
                                        context,
                                        'Publish stays off until these are filled:',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final gap in gaps)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Text(
                                          homiziText(context, '• $gap'),
                                        ),
                                      ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _loading
          ? null
          : Material(
              color: HomiziColors.white,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shownNote != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const Key('listing-save-note'),
                            style: TextButton.styleFrom(
                              foregroundColor: postBlocker != null
                                  ? HomiziColors.error
                                  : HomiziColors.ink,
                              disabledForegroundColor: postBlocker != null
                                  ? HomiziColors.error
                                  : HomiziColors.ink,
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(48, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              alignment: Alignment.centerLeft,
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: _pointsAtField(shownNote)
                                ? () => _pointAt(shownNote)
                                : null,
                            child: Text(
                              homiziText(context, shownNote),
                              textAlign: TextAlign.start,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (widget.postFlow)
                        PostGradientButton(
                          buttonKey: const Key('post-owner-continue'),
                          label: _stage == _lastPostStage
                              ? 'Publish listing'
                              : 'Continue',
                          busy: _busy,
                          ready: postBlocker == null && !_busy,
                          onPressed: _busy
                              ? null
                              : () {
                                  _ensureSuggestedTitle();
                                  _persist();
                                  final block = _postReadyBlocker(
                                    ref.read(listingDraftProvider),
                                  );
                                  if (block != null) {
                                    _pointAt(block);
                                    return;
                                  }
                                  if (_stage < _lastPostStage) {
                                    _postAdvance();
                                    return;
                                  }
                                  unawaited(_publishIfAllowed());
                                },
                        )
                      else if (widget.spec)
                        FlowContinueButton(
                          buttonKey: const Key('listing-continue'),
                          label: 'Continue',
                          busy: _busy,
                          gradient: true,
                          onPressed: _busy
                              ? null
                              : () => unawaited(_continue()),
                        )
                      else ...[
                        Row(
                          children: [
                            Expanded(
                              child: HandoffSecondaryCta(
                                buttonKey: Key(
                                  last
                                      ? 'save-listing'
                                      : 'listing-save-anytime',
                                ),
                                label: _busy ? 'Saving…' : 'Save draft',
                                onPressed: _busy
                                    ? null
                                    : () => unawaited(_save()),
                              ),
                            ),
                            if (!last) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: HandoffCta(
                                  buttonKey: const Key('listing-continue'),
                                  label: 'Continue',
                                  busy: _busy,
                                  onPressed: _busy
                                      ? null
                                      : () => unawaited(_continue()),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (last) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: HandoffSecondaryCta(
                                  label: 'Preview listing',
                                  onPressed: () {
                                    _persist();
                                    context.push(RoutePaths.listingPreview);
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: HandoffCta(
                                  buttonKey: const Key(
                                    'listing-review-publish',
                                  ),
                                  label: 'Publish',
                                  busy: _busy,
                                  onPressed: _busy || gaps.isNotEmpty
                                      ? null
                                      : () => unawaited(_publish()),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
    if (!widget.postFlow) {
      return scaffold;
    }
    final theme = Theme.of(context);
    return FlowAccentScope(
      child: Theme(
        data: theme.copyWith(
          chipTheme: theme.chipTheme.copyWith(
            backgroundColor: HomiziColors.white,
            selectedColor: HomiziColors.primaryTint,
            checkmarkColor: HomiziColors.logoOrange,
            labelStyle: const TextStyle(color: HomiziColors.ink),
            secondaryLabelStyle: const TextStyle(color: HomiziColors.ink),
            side: const BorderSide(color: HomiziColors.line),
          ),
        ),
        child: scaffold,
      ),
    );
  }
}

const demoSampleListingPhotos = wizardSamplePhotos;
