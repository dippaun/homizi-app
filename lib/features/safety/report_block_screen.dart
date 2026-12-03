import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/safety/domain/safety_rules.dart';
import 'package:homizi/features/safety/safety_gateway.dart';
import 'package:homizi/features/safety/safety_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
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
    return MinTouchScope(
      child: HandoffScaffold(
        bar: HandoffBar(
          title: homiziText(context, 'Report'),
          onBack: () => handoffLeave(context),
        ),
        bottom: HandoffBottomBar(
          child: HandoffCta(
            buttonKey: const Key('submit-report'),
            label: homiziText(context, 'Send report'),
            busy: _busy,
            onPressed: () => unawaited(_submit()),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            HandoffBanner(
              text: homiziText(
                context,
                'Reports are private. The $targetLabel you report is not told who filed it.',
              ),
              icon: Icons.shield_outlined,
            ),
            const SizedBox(height: 16),
            Text(
              homiziText(context, 'What happened?'),
              style: handoffSectionTitle,
            ),
            const SizedBox(height: 8),
            for (final reason in reportReasonValues)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HandoffChoice(
                  title: homiziText(context, reportReasonLabel(reason)),
                  selected: _reason == reason,
                  onTap: _busy ? () {} : () => setState(() => _reason = reason),
                ),
              ),
            TextField(
              key: const Key('report-details'),
              controller: _details,
              maxLines: 4,
              maxLength: 1000,
              style: handoffBody,
              decoration: InputDecoration(
                labelText: homiziText(context, 'Details (optional)'),
                helperText: homiziText(
                  context,
                  'Do not include a phone number or an email address.',
                ),
                errorText: _detailsError == null
                    ? null
                    : homiziText(context, _detailsError!),
                filled: true,
                fillColor: HomiziColors.white,
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: canBlock && _block,
              onChanged: !canBlock || _busy
                  ? null
                  : (value) => setState(() => _block = value ?? false),
              title: Text(
                homiziText(
                  context,
                  canBlock ? 'Also block this account' : 'Also block',
                ),
              ),
              subtitle: Text(
                homiziText(
                  context,
                  canBlock
                      ? 'A block stops new interest, messages, and contact visibility in both directions.'
                      : 'This report has no account id to block.',
                ),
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
    );
  }
}
