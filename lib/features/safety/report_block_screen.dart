import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/safety/domain/safety_rules.dart';
import 'package:homizi/features/safety/safety_gateway.dart';
import 'package:homizi/features/safety/safety_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class ReportBlockScreen extends ConsumerStatefulWidget {
  const ReportBlockScreen({
    required this.targetType,
    required this.targetId,
    this.blockedUserId,
    super.key,
  });

  final String targetType;
  final String targetId;
  final String? blockedUserId;

  @override
  ConsumerState<ReportBlockScreen> createState() => _ReportBlockScreenState();
}

/// The canvas reasons, each saved as the server's reason code.
const _reasons = <(String, String, String)>[
  ('fake_listing', 'Fake or misleading listing', 'bhk_1'),
  ('scam', 'Asked for money before a visit', 'fee_fixed'),
  ('harassment', 'Rude or unsafe behaviour', 'db_loud'),
  ('inappropriate', 'Shared contact details', 'scene_chat'),
  ('other', 'Something else', 'step_rules'),
];

class _ReportBlockScreenState extends ConsumerState<ReportBlockScreen> {
  String _reason = _reasons[1].$1;
  late bool _block = widget.blockedUserId != null;
  var _busy = false;
  String? _confirmation;

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(safetyGatewayProvider)
          .submit(
            targetType: widget.targetType,
            targetId: widget.targetId,
            reason: _reason,
            details: '',
            blockedUserId: widget.blockedUserId,
            alsoBlock:
                _block &&
                widget.blockedUserId != null &&
                safetySubjectIdOk(widget.blockedUserId!),
          );
      if (!mounted) {
        return;
      }
      if (demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Report sent',
          detail: 'The report is saved for this demo.',
        );
        return;
      }
      setState(() {
        _busy = false;
        _confirmation = result.message;
      });
    } on SafetyFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _confirmation = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetLabel = switch (normalizeReportTarget(widget.targetType)) {
      'user' => 'a person',
      'property' => 'a listing',
      'listing_requirement' => 'a requirement',
      'message' => 'a message',
      _ => 'this item',
    };
    final canBlock =
        widget.blockedUserId != null &&
        safetySubjectIdOk(widget.blockedUserId!);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HzTitleBar(
                plain: 'Report',
                italic: targetLabel,
                subtitle: 'Reports are private',
                onBack: () => handoffLeave(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    Text(
                      homiziText(context, 'What happened?'),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final (reason, label, art) in _reasons)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ReasonRow(
                          reason: reason,
                          label: label,
                          art: art,
                          selected: _reason == reason,
                          onTap: _busy
                              ? null
                              : () => setState(() => _reason = reason),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (canBlock)
                      Container(
                        decoration: Hz.card(),
                        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                        child: Row(
                          children: [
                            const HzArt('db_loud'),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    homiziText(
                                      context,
                                      'Also block this account',
                                    ),
                                    style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Hz.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    homiziText(
                                      context,
                                      'Stops interest, messages and contact both ways',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.35,
                                      color: Hz.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            HzSwitch(
                              key: const Key('report-block'),
                              value: _block,
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() => _block = value),
                            ),
                          ],
                        ),
                      ),
                    if (_confirmation != null) ...[
                      const SizedBox(height: 16),
                      LiveNotice(
                        textKey: const Key('report-confirmation'),
                        message: homiziText(context, _confirmation!),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: const Key('submit-report'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Hz.danger,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Hz.danger.withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _busy ? null : () => unawaited(_submit()),
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Text(homiziText(context, 'Send report')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.reason,
    required this.label,
    required this.art,
    required this.selected,
    required this.onTap,
  });

  final String reason;
  final String label;
  final String art;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? Hz.wash : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? Hz.accent : Hz.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          key: Key('report-reason-$reason'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                HzArt(art, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    homiziText(context, label),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? Hz.accent : const Color(0xFFD8D1CA),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Hz.accent,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
