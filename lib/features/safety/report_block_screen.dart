import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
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

class _ReportBlockScreenState extends ConsumerState<ReportBlockScreen> {
  String _reason = reportReasonValues.first;
  final _details = TextEditingController();
  late bool _block = widget.blockedUserId != null;
  var _busy = false;
  String? _confirmation;
  String? _detailsError;
  SafetyResult? _sent;
  var _blocked = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _detailsError = null;
    });
    try {
      final result = await ref
          .read(safetyGatewayProvider)
          .submit(
            targetType: widget.targetType,
            targetId: widget.targetId,
            reason: _reason,
            details: _details.text,
            blockedUserId: widget.blockedUserId,
            alsoBlock: _block,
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
        _detailsError = null;
        _sent = result;
        _blocked =
            _block &&
            widget.blockedUserId != null &&
            safetySubjectIdOk(widget.blockedUserId!);
      });
    } on SafetyFailure catch (error) {
      if (!mounted) {
        return;
      }
      final aboutDetails = error.message.toLowerCase().contains('contact');
      setState(() {
        _busy = false;
        if (aboutDetails) {
          _detailsError = error.message;
          _confirmation = null;
        } else {
          _detailsError = null;
          _confirmation = error.message;
        }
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
    final sent = _sent;
    if (sent != null) {
      return MinTouchScope(
        child: _SentPage(result: sent, blocked: _blocked),
      );
    }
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
                subtitle: 'Reports are private. Nobody is told who filed one.',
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
                    for (final reason in reportReasonValues)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ReasonRow(
                          reason: reason,
                          selected: _reason == reason,
                          onTap: _busy
                              ? null
                              : () => setState(() => _reason = reason),
                        ),
                      ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('report-details'),
                      controller: _details,
                      maxLines: 4,
                      maxLength: 1000,
                      style: const TextStyle(fontSize: 15, color: Hz.ink),
                      decoration: InputDecoration(
                        hintText: homiziText(context, 'Details (optional)'),
                        helperText: homiziText(
                          context,
                          'Do not include a phone number or an email address.',
                        ),
                        errorText: _detailsError == null
                            ? null
                            : homiziText(context, _detailsError!),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.all(16),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Hz.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Hz.accent,
                            width: 1.5,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Hz.danger),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Hz.danger,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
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
                                    canBlock
                                        ? 'Also block this account'
                                        : 'Also block',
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
                                    canBlock
                                        ? 'A block stops new interest, messages, and contact visibility in both directions.'
                                        : 'This report has no account id to block.',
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
                            value: canBlock && _block,
                            onChanged: !canBlock || _busy
                                ? null
                                : (value) => setState(() => _block = value),
                          ),
                        ],
                      ),
                    ),
                    if (_detailsError != null)
                      LiveLabel(
                        key: const Key('report-details-error'),
                        message: homiziText(context, _detailsError!),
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

/// The canvas "Report sent" page shown once the report is filed.
class _SentPage extends StatefulWidget {
  const _SentPage({required this.result, required this.blocked});

  final SafetyResult result;
  final bool blocked;

  @override
  State<_SentPage> createState() => _SentPageState();
}

class _SentPageState extends State<_SentPage> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const Key('report-sent'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
                children: [
                  const Center(child: HzArt('scene_verified', size: 190)),
                  const SizedBox(height: 14),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${homiziText(context, 'Report')} '),
                        TextSpan(
                          text: homiziText(context, 'sent'),
                          style: Hz.serif.copyWith(
                            fontSize: 26,
                            color: Hz.orange,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: Hz.display.copyWith(fontSize: 26),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      'Thanks for keeping HOMIZI safe. They will not be told who reported.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Hz.muted,
                    ),
                  ),
                  if (!widget.result.storedOnServer) ...[
                    const SizedBox(height: 10),
                    LiveNotice(
                      textKey: const Key('report-confirmation'),
                      message: homiziText(context, widget.result.message),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Container(
                    decoration: Hz.card(),
                    padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                    child: Row(
                      children: [
                        const HzArt('visit_no'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                homiziText(
                                  context,
                                  widget.blocked
                                      ? 'This account is blocked'
                                      : 'This account is not blocked',
                                ),
                                style: Hz.display.copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                homiziText(
                                  context,
                                  widget.blocked
                                      ? 'No interest, messages or contact both ways'
                                      : 'They can still message you',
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
                        HzSwitch(value: widget.blocked, onChanged: null),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: Hz.card(),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: const Key('report-next'),
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => setState(() => _open = !_open),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      homiziText(context, 'What happens next'),
                                      style: Hz.display.copyWith(
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _open
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    color: Hz.muted,
                                  ),
                                ],
                              ),
                              if (_open)
                                for (final line in const [
                                  'Our safety team reviews your report.',
                                  'If it breaks our rules, the listing or account is removed.',
                                  'You get a notification when it is closed.',
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                      homiziText(context, line),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.45,
                                        color: Hz.muted,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzCta(
                    buttonKey: const Key('report-back-to-chats'),
                    label: 'Back to chats',
                    onPressed: () => context.go(RoutePaths.chats),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      key: const Key('report-help'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Hz.ink,
                        side: const BorderSide(color: Hz.line, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => context.push(RoutePaths.help),
                      child: Text(homiziText(context, 'Help and safety')),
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

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.reason,
    required this.selected,
    required this.onTap,
  });

  final String reason;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final art = switch (reason) {
      'spam' => 'scene_chat',
      'harassment' => 'db_loud',
      'scam' => 'fee_fixed',
      'fake_listing' => 'bhk_1',
      'inappropriate' => 'visit_no',
      _ => 'step_rules',
    };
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
                    homiziText(context, reportReasonLabel(reason)),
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
