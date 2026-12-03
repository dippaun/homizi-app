import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/support/domain/faq_catalog.dart';
import 'package:homizi/features/support/support_gateway.dart';
import 'package:homizi/features/support/support_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MinTouchScope(
      child: HandoffScaffold(
        bar: HandoffBar(
          title: homiziText(context, 'Help and safety'),
          onBack: () => handoffLeave(context),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: const [
            _Guides(),
            SizedBox(height: 16),
            _Safety(),
            SizedBox(height: 16),
            _Contact(),
          ],
        ),
      ),
    );
  }
}

class _Guides extends StatefulWidget {
  const _Guides();

  @override
  State<_Guides> createState() => _GuidesState();
}

class _GuidesState extends State<_Guides> {
  final _query = TextEditingController();
  var _category = 'all';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = searchFaqs(query: _query.text, category: _category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HandoffSearchBox(
          fieldKey: const Key('faq-search'),
          hint: homiziText(context, 'Search for help'),
          controller: _query,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in faqCategories)
              FilterChip(
                key: Key('faq-$category'),
                label: Text(homiziText(context, faqCategoryLabel(category))),
                selected: _category == category,
                showCheckmark: true,
                onSelected: (_) => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          homiziText(context, 'Common questions'),
          style: handoffSectionTitle,
        ),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          Text(
            homiziText(context, 'No matching questions.'),
            key: const Key('faq-empty'),
          )
        else
          HandoffSection(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final entry in entries)
                  _Faq(question: entry.question, answer: entry.answer),
              ],
            ),
          ),
      ],
    );
  }
}

class _Safety extends StatelessWidget {
  const _Safety();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(homiziText(context, 'Stay safe'), style: handoffSectionTitle),
        const SizedBox(height: 12),
        for (final tip in safetyTips)
          Card.outlined(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(homiziText(context, tip)),
            ),
          ),
        const _Faq(
          question: 'Can I send my phone number in chat?',
          answer:
              'No. Chat refuses a phone number or an email address, on the server and in demo mode. Share contact only with the match control, which still does not put those details in the thread. A visit request is a time, not a street address.',
        ),
      ],
    );
  }
}

class _Contact extends ConsumerStatefulWidget {
  const _Contact();

  @override
  ConsumerState<_Contact> createState() => _ContactState();
}

class _ContactState extends ConsumerState<_Contact> {
  final _message = TextEditingController();
  var _topic = 'renting';
  var _busy = false;
  String? _note;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = supportMessageError(_message.text);
    if (error != null) {
      if (demoModeOn(ref)) {
        openDemoSuccess(
          context,
          title: 'Message sent',
          detail: 'Support can read this note in the demo.',
        );
        return;
      }
      setState(() => _note = error);
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await ref
          .read(supportGatewayProvider)
          .submit(topic: _topic, message: _message.text);
      if (!mounted) {
        return;
      }
      _message.clear();
      if (demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Message sent',
          detail: 'Support can read this note in the demo.',
        );
        return;
      }
      setState(() {
        _note =
            'Ticket saved. A person on the HOMIZI project can read it. No phone number or email is stored in the ticket.';
      });
    } on SupportFailure catch (error) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, 'Chat with support'),
          style: handoffSectionTitle,
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'This note stays on your account. Do not include a phone number or an email address.',
          ),
        ),
        const SizedBox(height: 16),
        KitChoiceField<String>(
          key: const Key('support-topic'),
          label: 'Topic',
          icon: RealLifeIcons.chat,
          selected: _topic,
          options: [
            for (final topic in supportTopics)
              KitOption(
                value: topic,
                label: faqCategoryLabel(topic),
                icon: RealLifeIcons.chat,
              ),
          ],
          onChanged: (value) {
            if (!_busy) {
              setState(() => _topic = value);
            }
          },
        ),
        KitTextField(
          fieldKey: const Key('support-message'),
          label: 'Message',
          controller: _message,
          hint: 'What should we look at?',
          icon: RealLifeIcons.mail,
          minLines: 4,
          maxLines: 8,
        ),
        const SizedBox(height: 16),
        HandoffCta(
          buttonKey: const Key('submit-support'),
          label: homiziText(context, _busy ? 'Saving…' : 'Send'),
          busy: _busy,
          onPressed: () => unawaited(_submit()),
        ),
        if (_note != null) ...[
          const SizedBox(height: 12),
          Text(homiziText(context, _note!), key: const Key('support-note')),
        ],
      ],
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(
        homiziText(context, question),
        style: handoffBody.copyWith(fontWeight: FontWeight.w700),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(homiziText(context, answer), style: handoffLabel),
          ),
        ),
      ],
    );
  }
}
