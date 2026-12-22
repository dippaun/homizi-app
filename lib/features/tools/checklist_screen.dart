import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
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

  MoveInChecklist? get _open {
    for (final list in _lists) {
      if (list.id == _openId) {
        return list;
      }
    }
    return null;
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
    return HzPage(
      plain: 'Move-in',
      italic: 'checklist',
      onBack: () => HomiziBackButton.leave(context),
      body: HandoffPage(
        children: [
          if (total > 0)
            Container(
              key: const Key('checklist-progress'),
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFF5DDD0)),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF1EB), Color(0xFFFFF8F4)],
                ),
              ),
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
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: Hz.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$done',
                                style: Hz.display.copyWith(fontSize: 22),
                              ),
                              TextSpan(
                                text:
                                    ' ${homiziText(context, 'of')} $total ${homiziText(context, 'done')}',
                              ),
                            ],
                          ),
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (var i = 0; i < total.clamp(0, 12); i++)
                              Expanded(
                                child: Container(
                                  height: 6,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    color: i < done * 12 / total.clamp(12, 999)
                                        ? Hz.orange
                                        : const Color(0xFFF0E6DE),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const HzArt('step_rules', size: 70),
                ],
              ),
            ),
          Text(
            homiziText(
              context,
              'Photograph each room on day one. The other person sees the same photos, so nobody argues about the deposit later.',
            ),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
          ),
          Text(
            homiziText(
              context,
              'Room by room. Link a match if the other person should read this. They cannot edit it.',
            ),
            style: handoffLabel,
          ),
          TextField(
            key: const Key('checklist-title'),
            controller: _title,
            decoration: InputDecoration(
              labelText: homiziText(context, 'Checklist title'),
              filled: true,
              fillColor: HomiziColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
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
          HandoffCta(
            buttonKey: const Key('checklist-create'),
            label: homiziText(context, 'Create checklist'),
            busy: _busy,
            onPressed: () => unawaited(_create()),
          ),
          if (_note != null)
            Text(
              homiziText(context, _note!),
              key: const Key('checklist-note'),
              style: handoffBody,
            ),
          for (final list in _lists)
            HandoffSection(
              sectionKey: Key('checklist-${list.id}'),
              onTap: () => setState(() {
                _openId = _openId == list.id ? null : list.id;
              }),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          list.title,
                          style: handoffBody.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          homiziText(
                            context,
                            list.ownedByMe
                                ? '${list.items.length} items'
                                : 'Shared with you, read only',
                          ),
                          style: handoffLabel,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _openId == list.id ? Icons.expand_less : Icons.expand_more,
                  ),
                ],
              ),
            ),
          if (open != null) ...[
            Text(open.title, style: handoffSectionTitle),
            if (!open.ownedByMe)
              Text(
                homiziText(
                  context,
                  'Shared from a match. You can read this checklist.',
                ),
                key: const Key('checklist-readonly'),
                style: handoffLabel,
              ),
            if (open.items.isNotEmpty)
              HandoffSection(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < open.items.length; i++)
                      _itemRow(open, open.items[i], i == open.items.length - 1),
                  ],
                ),
              ),
            if (open.ownedByMe) ...[
              KitChoiceField<String>(
                key: const Key('checklist-room'),
                label: 'Room',
                icon: RealLifeIcons.privateRoom,
                dense: true,
                selected: _room,
                options: [
                  for (final room in inventoryRooms)
                    KitOption(
                      value: room,
                      label: room,
                      icon: RealLifeIcons.privateRoom,
                    ),
                ],
                onChanged: (value) => setState(() => _room = value),
              ),
              TextField(
                key: const Key('checklist-item'),
                controller: _item,
                decoration: InputDecoration(
                  labelText: homiziText(context, 'Item'),
                  filled: true,
                  fillColor: HomiziColors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              KitChoiceField<String>(
                key: const Key('checklist-condition'),
                label: 'Condition',
                icon: RealLifeIcons.summary,
                dense: true,
                selected: _condition,
                options: [
                  for (final condition in inventoryConditions)
                    KitOption(
                      value: condition,
                      label: conditionLabel(condition),
                      icon: RealLifeIcons.summary,
                    ),
                ],
                onChanged: (value) => setState(() => _condition = value),
              ),
              TextField(
                key: const Key('checklist-notes'),
                controller: _notes,
                decoration: InputDecoration(
                  labelText: homiziText(context, 'Notes'),
                  filled: true,
                  fillColor: HomiziColors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              HandoffCta(
                buttonKey: const Key('checklist-add'),
                label: homiziText(context, 'Add item'),
                busy: _busy,
                onPressed: () => unawaited(_addItem()),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _itemRow(MoveInChecklist list, InventoryItem item, bool last) {
    final hasPhoto = item.photoBytes != null || item.photoPath != null;
    return HandoffRow(
      title: '${item.room} · ${item.name}',
      subtitle: [
        conditionLabel(item.condition),
        if (item.notes.isNotEmpty) item.notes,
        if (!hasPhoto) 'Not photographed yet',
      ].join(' · '),
      divider: !last,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 56,
          height: 48,
          child: item.photoBytes != null
              ? Image.memory(
                  Uint8List.fromList(item.photoBytes!),
                  fit: BoxFit.cover,
                )
              : ColoredBox(
                  color: HomiziColors.soft,
                  child: Icon(
                    Icons.photo_outlined,
                    color: hasPhoto ? HomiziColors.success : HomiziColors.muted,
                  ),
                ),
        ),
      ),
      trailing: hasPhoto
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_user, color: HomiziColors.success),
                if (item.photoPath != null)
                  Text(
                    homiziText(context, 'Photo saved'),
                    key: Key('photo-${item.id}'),
                    style: handoffLabel.copyWith(fontSize: 11),
                  ),
                if (list.ownedByMe)
                  TextButton(
                    key: Key('photo-button-${item.id}'),
                    onPressed: _busy ? null : () => unawaited(_photo(item)),
                    child: Text(homiziText(context, 'Add photo')),
                  ),
              ],
            )
          : list.ownedByMe
          ? HandoffPill(
              pillKey: Key('photo-button-${item.id}'),
              label: homiziText(context, 'Add'),
              tone: HandoffTone.caution,
              icon: Icons.photo_camera_outlined,
              onTap: _busy ? null : () => unawaited(_photo(item)),
            )
          : null,
    );
  }
}
