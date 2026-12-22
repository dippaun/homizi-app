import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch9.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:image_picker/image_picker.dart';

class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  final _title = TextEditingController();
  final _item = TextEditingController();
  final _notes = TextEditingController();
  var _room = inventoryRooms.first;
  var _condition = inventoryConditions.first;
  String? _matchId;
  String? _openId;
  var _busy = false;
  String? _note;
  List<MoveInChecklist> _lists = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _title.dispose();
    _item.dispose();
    _notes.dispose();
    super.dispose();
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

  /// The checklist on show: the one you picked, else your newest.
  MoveInChecklist? get _open {
    for (final list in _lists) {
      if (list.id == _openId) {
        return list;
      }
    }
    return _lists.isEmpty ? null : _lists.first;
  }

  Future<void> _create() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Checklist saved',
        detail: 'The checklist stays on this device for the demo.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await ref
          .read(toolsGatewayProvider)
          .createChecklist(title: _title.text, matchId: _matchId);
      if (!mounted) {
        return;
      }
      _title.clear();
      setState(() {
        _lists = [created, ..._lists];
        _openId = created.id;
        _note = 'Checklist saved on your account.';
      });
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

  Future<void> _addItem() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Checklist saved',
        detail: 'The checklist stays on this device for the demo.',
      );
      return;
    }
    final open = _open;
    if (open == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final next = await ref
          .read(toolsGatewayProvider)
          .addItem(
            checklistId: open.id,
            room: _room,
            name: _item.text,
            condition: _condition,
            notes: _notes.text,
          );
      if (!mounted) {
        return;
      }
      _item.clear();
      _notes.clear();
      setState(() {
        _lists = [
          for (final list in _lists)
            if (list.id == next.id) next else list,
        ];
        _note = 'Item added.';
      });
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
    final matches = ref.watch(discoveryProvider).matches;
    final open = _open;
    final done = open == null
        ? 0
        : open.items
              .where(
                (item) => item.photoBytes != null || item.photoPath != null,
              )
              .length;
    final total = open?.items.length ?? 0;
    final gap = <Widget>[];
    void add(Widget child, {double top = 16}) {
      gap
        ..add(SizedBox(height: gap.isEmpty ? 4 : top))
        ..add(child);
    }

    if (total > 0) {
      add(_progress(done, total));
    }
    if (_lists.length > 1) {
      add(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final list in _lists)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: HzChip(
                    chipKey: Key('checklist-${list.id}'),
                    label: list.title,
                    selected: open?.id == list.id,
                    onTap: () => setState(() => _openId = list.id),
                  ),
                ),
            ],
          ),
        ),
      );
    } else if (open != null) {
      add(
        Text(
          open.title,
          key: Key('checklist-${open.id}'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
      );
    }
    if (open != null && !open.ownedByMe) {
      add(
        Text(
          homiziText(
            context,
            'Shared from a match. You can read this checklist.',
          ),
          key: const Key('checklist-readonly'),
          style: const TextStyle(fontSize: 13, color: Hz.muted),
        ),
        top: 8,
      );
    }
    if (open != null && open.items.isNotEmpty) {
      add(
        DecoratedBox(
          decoration: Hz.card(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < open.items.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFF0EBE6),
                    ),
                  _itemRow(open, open.items[i]),
                ],
              ],
            ),
          ),
        ),
      );
    }
    if (open != null && open.ownedByMe) {
      add(_addItemForm(open));
    }
    if (_note != null) {
      add(
        Text(
          homiziText(context, _note!),
          key: const Key('checklist-note'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
      );
    }
    add(_newChecklist(matches), top: 24);
    add(
      const HzWashNote(
        'Photos are dated. They help you get your full deposit back.',
        art: 'step_photo',
      ),
    );
    return HzPage(
      plain: 'Move-in',
      italic: 'checklist',
      onBack: () => HomiziBackButton.leave(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        children: gap,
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
                          margin: EdgeInsets.only(
                            right: i == bars - 1 ? 0 : 4,
                          ),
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

  Widget _newChecklist(List<MatchSummary> matches) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HzFormLabel(_lists.isEmpty ? 'Start your checklist' : 'New checklist'),
        Text(
          homiziText(
            context,
            'Photograph each room on day one. The other person sees the same photos, so nobody argues about the deposit later.',
          ),
          style: const TextStyle(fontSize: 13, height: 1.5, color: Hz.muted),
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Checklist title',
          controller: _title,
          fieldKey: const Key('checklist-title'),
        ),
        const SizedBox(height: 12),
        KitChoiceField<String?>(
          key: const Key('checklist-match'),
          label: 'Share with a match',
          icon: RealLifeIcons.sharedRoom,
          dense: true,
          selected: _matchId,
          options: [
            const KitOption(
              value: null,
              label: 'Only me',
              icon: RealLifeIcons.person,
            ),
            for (final match in matches)
              KitOption(
                value: match.matchId,
                label: match.otherDisplayName,
                icon: RealLifeIcons.person,
              ),
          ],
          onChanged: (value) => setState(() => _matchId = value),
        ),
        const SizedBox(height: 6),
        Text(
          homiziText(
            context,
            'Room by room. Link a match if the other person should read this. They cannot edit it.',
          ),
          style: const TextStyle(fontSize: 12, color: Hz.muted),
        ),
        const SizedBox(height: 14),
        HzCta(
          buttonKey: const Key('checklist-create'),
          label: 'Create checklist',
          onPressed: () {
            if (!_busy) {
              unawaited(_create());
            }
          },
        ),
      ],
    );
  }

  Widget _addItemForm(MoveInChecklist open) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HzFormLabel('Add an item'),
        Wrap(
          key: const Key('checklist-room'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final room in inventoryRooms)
              HzChip(
                label: room,
                selected: _room == room,
                onTap: () => setState(() => _room = room),
              ),
          ],
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Item',
          controller: _item,
          fieldKey: const Key('checklist-item'),
        ),
        const SizedBox(height: 12),
        Wrap(
          key: const Key('checklist-condition'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final condition in inventoryConditions)
              HzChip(
                label: conditionLabel(condition),
                selected: _condition == condition,
                onTap: () => setState(() => _condition = condition),
              ),
          ],
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Notes',
          controller: _notes,
          fieldKey: const Key('checklist-notes'),
        ),
        const SizedBox(height: 14),
        HzOutlineButton(
          buttonKey: const Key('checklist-add'),
          label: 'Add item',
          onPressed: _busy ? null : () => unawaited(_addItem()),
        ),
      ],
    );
  }

  Widget _itemRow(MoveInChecklist list, InventoryItem item) {
    final hasPhoto = item.photoBytes != null || item.photoPath != null;
    final line = [
      item.room,
      conditionLabel(item.condition),
      if (item.notes.isNotEmpty) item.notes,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: hasPhoto ? _green : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: hasPhoto ? _green : const Color(0xFFD8D1CA),
                width: 2,
              ),
            ),
            child: hasPhoto
                ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 12),
          if (item.photoBytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                Uint8List.fromList(item.photoBytes!),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
              ),
            )
          else
            Opacity(
              opacity: hasPhoto ? 0.55 : 1,
              child: HzArt(_roomArt(item.room)),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: hasPhoto ? const Color(0xFF7A8396) : Hz.ink,
                    decoration: hasPhoto ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
                if (item.photoPath != null)
                  Text(
                    homiziText(context, 'Photo saved'),
                    key: Key('photo-${item.id}'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _green,
                    ),
                  ),
              ],
            ),
          ),
          if (list.ownedByMe) ...[
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: homiziText(context, hasPhoto ? 'Add photo' : 'Add'),
              child: GestureDetector(
                key: Key('photo-button-${item.id}'),
                onTap: _busy ? null : () => unawaited(_photo(item)),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF7F3F0),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    size: 18,
                    color: Color(0xFF9AA1AE),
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
