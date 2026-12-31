import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/support/domain/faq_catalog.dart';
import 'package:homizi/features/support/support_gateway.dart';
import 'package:homizi/features/support/support_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  /// "Chat with support" opens the support note in a sheet.
  void _toContact() {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: const SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: _Contact(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzTitleBar(
                    plain: 'Help and',
                    italic: 'safety',
                    onBack: () => handoffLeave(context),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                      children: const [
                        _Guides(),
                        SizedBox(height: 22),
                        _Safety(),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 16,
                child: SafeArea(
                  top: false,
                  child: HzCta(
                    buttonKey: const Key('help-chat-support'),
                    label: 'Chat with support',
                    onPressed: _toContact,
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

String _faqArt(String category) => switch (category) {
  'payments' => 'paid_tenant',
  'safety' => 'scene_verified',
  'flatmates' => 'glass_flatmates',
  'renting' => 'glass_2bhk',
  _ => 'scene_chat',
};

class _Guides extends StatefulWidget {
  const _Guides();

  @override
  State<_Guides> createState() => _GuidesState();
}

/// The four questions the canvas lists before anything is typed.
const _commonQuestions = <String>[
  'Can I send my phone number in chat?',
  'When can someone see my phone number?',
  'Is identity verification real?',
  'How do I report someone?',
];

/// The canvas pictures for the common questions.
const _questionArt = <String, String>{
  'Can I send my phone number in chat?': 'scene_chat',
  'When can someone see my phone number?': 'who_couple',
  'Is identity verification real?': 'scene_verified',
  'How do I report someone?': 'step_rules',
};

class _GuidesState extends State<_Guides> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _query.text.trim().isNotEmpty;
    final found = searchFaqs(query: _query.text, category: 'all');
    final entries = typed
        ? found
        : [
            for (final question in _commonQuestions)
              ...found.where((entry) => entry.question == question),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('faq-search'),
          controller: _query,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: homiziText(context, 'Search for help'),
            hintStyle: const TextStyle(color: Hz.muted, fontSize: 14.5),
            prefixIcon: const Icon(Icons.search_rounded, color: Hz.muted),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Hz.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Hz.accent, width: 1.5),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          homiziText(context, 'Common questions'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Text(
            homiziText(context, 'No matching questions.'),
            key: const Key('faq-empty'),
            style: const TextStyle(color: Hz.muted),
          )
        else
          DecoratedBox(
            decoration: Hz.card(radius: 18),
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0xFFF0EBE6)),
                  _Faq(
                    question: entries[i].question,
                    answer: entries[i].answer,
                    art:
                        _questionArt[entries[i].question] ??
                        _faqArt(entries[i].category),
                  ),
                ],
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
        Text(
          homiziText(context, 'Stay safe'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 10),
        Container(
          key: const Key('help-stay-safe'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6F1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFF8E1D6)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const HzArt('visit_common'),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(
                          context,
                          'Chat refuses phone numbers and emails.',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text:
                            ' ${homiziText(context, 'Share contact only with the match control. A visit request is a time, not a street address.')}',
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: Hz.ink,
                  ),
                ),
              ),
            ],
          ),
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
          style: Hz.display.copyWith(fontSize: 18),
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

class _Faq extends StatefulWidget {
  const _Faq({required this.question, required this.answer, this.art});

  final String question;
  final String answer;
  final String? art;

  @override
  State<_Faq> createState() => _FaqState();
}

class _FaqState extends State<_Faq> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (widget.art != null) ...[
                      HzArt(widget.art!, size: 40),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        homiziText(context, widget.question),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _open
                      ? Padding(
                          padding: EdgeInsets.fromLTRB(
                            widget.art == null ? 0 : 52,
                            8,
                            8,
                            2,
                          ),
                          child: Text(
                            homiziText(context, widget.answer),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: Hz.muted,
                            ),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
