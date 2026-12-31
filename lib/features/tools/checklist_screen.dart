import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch9.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:image_picker/image_picker.dart';

/// The nine day-one checks from the canvas: (name, room, picture).
const _checks = <(String, String, String)>[
  ('Meter readings photographed', 'Living room', 'am_power'),
  ('Walls and floors', 'Living room', 'home_master_room'),
  ('Kitchen fittings', 'Kitchen', 'am_gas'),
  ('Bathroom taps and geyser', 'Bathroom', 'am_geyser'),
  ('Fans and lights', 'Bedroom', 'am_fan'),
  ('Windows and locks', 'Bedroom', 'am_biometric'),
  ('Keys received (count)', 'Living room', 'am_security'),
  ('Furniture list signed', 'Living room', 'furnished'),
  ('Owner contact saved', 'Living room', 'role_owner'),
];

class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  var _busy = false;
  String? _note;
  List<MoveInChecklist> _lists = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final rows = await ref.read(toolsGatewayProvider).loadChecklists();
      if (!mounted) {
        return;
      }
      setState(() => _lists = rows);
    } on ToolsFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    }
  }

  /// The checklist on show: your newest.
  MoveInChecklist? get _open => _lists.isEmpty ? null : _lists.first;

  InventoryItem? _itemFor(MoveInChecklist? list, String name) {
    if (list == null) {
      return null;
    }
    for (final item in list.items) {
      if (item.name == name) {
        return item;
      }
    }
    return null;
  }

  void _replaceList(MoveInChecklist next) {
    final exists = _lists.any((list) => list.id == next.id);
    _lists = exists
        ? [
            for (final list in _lists)
              if (list.id == next.id) next else list,
          ]
        : [next, ..._lists];
  }

  /// Ticks a check: saves it on your checklist (making the checklist the
  /// first time). Unticking removes it again.
  Future<InventoryItem?> _tick((String, String, String) check) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Checklist saved',
        detail: 'The checklist stays on this device for the demo.',
      );
      return null;
    }
    final gateway = ref.read(toolsGatewayProvider);
    final (name, room, _) = check;
    setState(() => _busy = true);
    try {
      var list = _open;
      if (list != null && !list.ownedByMe) {
        return null;
      }
      list ??= await gateway.createChecklist(title: 'Move-in checklist');
      final existing = _itemFor(list, name);
      if (existing != null) {
        await gateway.removeItem(checklistId: list.id, itemId: existing.id);
        final next = list.copyWith(
          items: [
            for (final item in list.items)
              if (item.id != existing.id) item,
          ],
        );
        if (mounted) {
          setState(() => _replaceList(next));
        }
        return null;
      }
      final next = await gateway.addItem(
        checklistId: list.id,
        room: room,
        name: name,
        condition: inventoryConditions.first,
        notes: '',
      );
      if (mounted) {
        setState(() {
          _replaceList(next);
          _note = null;
        });
      }
      return _itemFor(next, name);
    } on ToolsFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
      return null;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _camera((String, String, String) check) async {
    final item = _itemFor(_open, check.$1) ?? await _tick(check);
    if (item != null) {
      await _photo(item);
    }
  }

  Future<void> _photo(InventoryItem item) async {
    final open = _open;
    if (open == null || !open.ownedByMe) {
      return;
    }
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    final lower = file.name.toLowerCase();
    final extension = lower.endsWith('.png') ? 'png' : 'jpg';
    setState(() => _busy = true);
    try {
      await ref
          .read(toolsGatewayProvider)
          .attachPhoto(
            checklistId: open.id,
            itemId: item.id,
            bytes: bytes,
            extension: extension,
          );
      await _load();
      if (!mounted) {
        return;
      }
      setState(() => _note = 'Photo saved in your folder.');
    } on ToolsFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final done = [
      for (final check in _checks)
        if (_itemFor(open, check.$1) != null) check,
    ].length;
    final readOnly = open != null && !open.ownedByMe;
    final extras = [
      for (final item in open?.items ?? const <InventoryItem>[])
        if (!_checks.any((check) => check.$1 == item.name)) item,
    ];
    return HzPage(
      plain: 'Move-in',
      italic: 'checklist',
      onBack: () => HomiziBackButton.leave(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
        children: [
          _progress(done, _checks.length),
          if (readOnly) ...[
            const SizedBox(height: 10),
            Text(
              homiziText(
                context,
                'Shared from a match. You can read this checklist.',
              ),
              key: const Key('checklist-readonly'),
              style: const TextStyle(fontSize: 13, color: Hz.muted),
            ),
          ],
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: Hz.card(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < _checks.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF0EBE6),
                      ),
                    _checkRow(
                      _checks[i],
                      _itemFor(open, _checks[i].$1),
                      readOnly,
                    ),
                  ],
                  for (final item in extras) ...[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFF0EBE6),
                    ),
                    _checkRow(
                      (item.name, item.room, _roomArt(item.room)),
                      item,
                      readOnly,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_note != null) ...[
            const SizedBox(height: 14),
            Text(
              homiziText(context, _note!),
              key: const Key('checklist-note'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
            ),
          ],
          const SizedBox(height: 16),
          const HzWashNote(
            'Photos are dated. They help you get your full deposit back.',
            art: 'step_photo',
          ),
        ],
      ),
    );
  }

  Widget _progress(int done, int total) {
    final bars = total.clamp(1, 12);
    final lit = (done * bars / total).round();
    return HzPeachPanel(
      panelKey: const Key('checklist-progress'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'DAY ONE'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: Color(0xFFB3330F),
                  ),
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$done',
                        style: Hz.display.copyWith(fontSize: 26),
                      ),
                      TextSpan(
                        text:
                            ' ${homiziText(context, 'of')} $total ${homiziText(context, 'done')}',
                        style: Hz.display.copyWith(
                          fontSize: 16,
                          color: Hz.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < bars; i++)
                      Expanded(
                        child: Container(
                          height: 8,
                          margin: EdgeInsets.only(right: i == bars - 1 ? 0 : 4),
                          decoration: BoxDecoration(
                            color: i < lit
                                ? Hz.orange
                                : const Color(0xFFF3E7E0),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const HzArt('step_rules', size: 80),
        ],
      ),
    );
  }

  Widget _checkRow(
    (String, String, String) check,
    InventoryItem? item,
    bool readOnly,
  ) {
    final (name, _, art) = check;
    final ticked = item != null;
    final index = _checks.indexOf(check);
    final keyName = index < 0 ? item?.id ?? name : '$index';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Semantics(
            checked: ticked,
            button: true,
            child: GestureDetector(
              key: Key('checklist-tick-$keyName'),
              onTap: readOnly || _busy || index < 0
                  ? null
                  : () => unawaited(_tick(check)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: ticked ? _green : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: ticked ? _green : const Color(0xFFD8D1CA),
                    width: 2,
                  ),
                ),
                child: ticked
                    ? const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (item?.photoBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                Uint8List.fromList(item!.photoBytes!),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
              ),
            )
          else
            HzArt(art),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, name),
              style: Hz.display.copyWith(
                fontSize: 14.5,
                height: 1.3,
                color: ticked ? const Color(0xFF8A919E) : Hz.ink,
                decoration: ticked ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (!readOnly) ...[
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: homiziText(context, 'Add photo'),
              child: GestureDetector(
                key: Key('photo-button-$keyName'),
                onTap: _busy
                    ? null
                    : () => unawaited(
                        item != null && index < 0
                            ? _photo(item)
                            : _camera(check),
                      ),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF7F3F0),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item?.photoPath != null || item?.photoBytes != null
                        ? Icons.photo_camera_rounded
                        : Icons.photo_camera_outlined,
                    size: 18,
                    color: item?.photoPath != null || item?.photoBytes != null
                        ? _green
                        : const Color(0xFF9AA1AE),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _green = Color(0xFF1E6B3A);

/// A picture for each room in the checklist.
String _roomArt(String room) => switch (room) {
  'Living room' => 'furnished',
  'Bedroom' => 'home_master_room',
  'Kitchen' => 'am_gas',
  'Bathroom' => 'am_geyser',
  'Balcony' => 'am_balcony',
  _ => 'step_photo',
};
