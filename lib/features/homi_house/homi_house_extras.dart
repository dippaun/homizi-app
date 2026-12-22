import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// The rent days the HouseEdit canvas offers.
const homiRentDays = [3, 5, 7, 10];

/// The house rules the HouseEdit canvas offers.
const homiRuleChoices = [
  'No smoking',
  'Quiet after 11 pm',
  'Guests till 10 pm',
  'Clean kitchen daily',
  'No pets',
  'Veg kitchen only',
  'Bills split equally',
];

String homiDayLabel(int day) {
  final teen = day % 100 >= 11 && day % 100 <= 13;
  final end = teen
      ? 'th'
      : switch (day % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$day$end';
}

/// Rent day and house rules, as saved by the house's maker. The maker gets
/// an edit button; everyone else sees what is saved. Hidden when nothing is
/// saved and the viewer cannot change it.
class HomiRentRulesCard extends StatelessWidget {
  const HomiRentRulesCard({
    required this.house,
    required this.owner,
    required this.onSave,
    super.key,
  });

  final HomiHouse house;
  final bool owner;
  final Future<void> Function(int? day, bool remind, List<String> rules)
  onSave;

  @override
  Widget build(BuildContext context) {
    final day = house.rentDueDay;
    final rules = house.houseRules;
    if (!owner && day == null && rules.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('homi-rent-rules'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('RENT AND RULES', style: Hz.label),
          const SizedBox(height: 8),
          Text(
            day == null
                ? 'No rent day set yet.'
                : 'Rent is due every month on the ${homiDayLabel(day)}.'
                      '${house.rentRemind ? ' Everyone gets a reminder 2 days before.' : ''}',
            key: const Key('homi-rent-day'),
            style: const TextStyle(fontSize: 14, color: Hz.ink, height: 1.4),
          ),
          if (rules.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final rule in rules)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Hz.wash,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      rule,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Hz.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (owner) ...[
            const SizedBox(height: 12),
            HzOutlineButton(
              buttonKey: const Key('homi-edit-rules'),
              icon: Icons.edit_outlined,
              label: 'Edit rent and rules',
              onPressed: () => unawaited(_edit(context)),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final result =
        await showHomiziSheet<(int?, bool, List<String>)>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.white,
          builder: (context) => _RentRulesSheet(house: house),
        );
    if (result != null) {
      await onSave(result.$1, result.$2, result.$3);
    }
  }
}

class _RentRulesSheet extends StatefulWidget {
  const _RentRulesSheet({required this.house});

  final HomiHouse house;

  @override
  State<_RentRulesSheet> createState() => _RentRulesSheetState();
}

class _RentRulesSheetState extends State<_RentRulesSheet> {
  late int? _day = widget.house.rentDueDay;
  late bool _remind = widget.house.rentRemind;
  late final Set<String> _rules = {...widget.house.houseRules};

  @override
  Widget build(BuildContext context) {
    final days = {...homiRentDays, ?widget.house.rentDueDay}.toList()..sort();
    final rules = {...homiRuleChoices, ...widget.house.houseRules}.toList();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Rent and rules', style: Hz.display.copyWith(fontSize: 20)),
            const SizedBox(height: 14),
            const Text('RENT IS DUE EVERY MONTH ON THE', style: Hz.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final day in days)
                  HzChip(
                    chipKey: Key('homi-rent-day-$day'),
                    label: homiDayLabel(day),
                    selected: _day == day,
                    onTap: () =>
                        setState(() => _day = _day == day ? null : day),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Remind everyone 2 days before',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Hz.ink,
                    ),
                  ),
                ),
                HzSwitch(
                  key: const Key('homi-rent-remind'),
                  value: _remind && _day != null,
                  onChanged: _day == null
                      ? null
                      : (on) => setState(() => _remind = on),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('HOUSE RULES', style: Hz.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final rule in rules)
                  HzChip(
                    chipKey: Key('homi-rule-$rule'),
                    label: rule,
                    selected: _rules.contains(rule),
                    onTap: () => setState(() {
                      if (!_rules.remove(rule)) {
                        _rules.add(rule);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Everyone in the house sees these rules, and so does anyone who asks to join.',
              style: TextStyle(fontSize: 12.5, color: Hz.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            HzCta(
              buttonKey: const Key('homi-rules-save'),
              label: 'Save',
              onPressed: () => Navigator.of(context).pop((
                _day,
                _remind && _day != null,
                [
                  for (final rule in rules)
                    if (_rules.contains(rule)) rule,
                ],
              )),
            ),
          ],
        ),
      ),
    );
  }
}

/// The house chat for members, newest at the bottom. Empty until someone
/// writes; never sample messages.
final homiHouseChatProvider = FutureProvider.autoDispose
    .family<List<HomiHouseMessage>, String>(
      (ref, id) => ref.watch(homiHouseRepositoryProvider).chat(id),
    );

class HomiHouseChatCard extends ConsumerStatefulWidget {
  const HomiHouseChatCard({required this.houseId, required this.me, super.key});

  final String houseId;
  final String? me;

  @override
  ConsumerState<HomiHouseChatCard> createState() => _HomiHouseChatCardState();
}

class _HomiHouseChatCardState extends ConsumerState<HomiHouseChatCard> {
  final _text = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref
          .read(homiHouseRepositoryProvider)
          .sendMessage(widget.houseId, body);
      _text.clear();
      ref.invalidate(homiHouseChatProvider(widget.houseId));
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages =
        ref.watch(homiHouseChatProvider(widget.houseId)).asData?.value ??
        const <HomiHouseMessage>[];
    final shown = messages.length > 20
        ? messages.sublist(messages.length - 20)
        : messages;
    return Container(
      key: const Key('homi-house-chat'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('HOUSE CHAT', style: Hz.label),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            const Text(
              'Say hi to your flatmates. Only people in this house see it.',
              style: TextStyle(fontSize: 13, color: Hz.muted, height: 1.4),
            ),
          for (final message in shown)
            _Bubble(message: message, mine: message.senderId == widget.me),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('homi-chat-field'),
                  controller: _text,
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => unawaited(_send()),
                  decoration: const InputDecoration(
                    hintText: 'Message the house',
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                key: const Key('homi-chat-send'),
                tooltip: 'Send',
                onPressed: _sending ? null : () => unawaited(_send()),
                icon: const Icon(Icons.send_rounded, color: Hz.accent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final HomiHouseMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(message.sentAt.toLocal());
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFFFFF1EB) : const Color(0xFFF4F2EF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine)
              Text(
                message.name,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.accent,
                ),
              ),
            Text(
              message.body,
              style: const TextStyle(fontSize: 14, color: Hz.ink),
            ),
            Text(
              time.format(context),
              style: const TextStyle(fontSize: 10.5, color: Hz.muted),
            ),
          ],
        ),
      ),
    );
  }
}
