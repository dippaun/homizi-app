import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/verification/domain/kyc_rules.dart';
import 'package:homizi/features/verification/kyc_gateway.dart';
import 'package:homizi/features/verification/kyc_launcher.dart';
import 'package:homizi/features/verification/kyc_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

/// The steps of the Aadhaar + face check. Only the server (the Digio
/// webhook) can move anyone to [verified].
enum KycPhase {
  loading,
  comingSoon,
  intro,
  method,
  consent,
  face,
  pending,
  expired,
  failed,
  verified,
}

/// How often the pending screen asks the server, and for how long.
const kycPollEvery = Duration(seconds: 5);
const kycPollFor = Duration(minutes: 3);

class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key, this.now});

  /// Test clock for link expiry.
  final DateTime Function()? now;

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen>
    with WidgetsBindingObserver {
  KycPhase _phase = KycPhase.loading;
  KycDocumentKind _kind = KycDocumentKind.digilocker;
  KycSnapshot _snapshot = KycSnapshot.notStarted;
  var _available = false;
  var _consent = false;
  var _busy = false;
  String? _error;
  Timer? _poll;
  DateTime? _pollUntil;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  bool get _inWizard =>
      _phase == KycPhase.intro ||
      _phase == KycPhase.method ||
      _phase == KycPhase.consent ||
      _phase == KycPhase.face;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load(first: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_load());
    }
  }

  Future<void> _load({bool first = false}) async {
    final gateway = ref.read(kycGatewayProvider);
    final results = await Future.wait<Object>([
      gateway.available(),
      gateway.current(),
    ]);
    if (!mounted) {
      return;
    }
    final available = results[0] as bool;
    final fresh = results[1] as KycSnapshot;
    final snapshot = fresh.gatewayUrl == null && fresh.isPending
        ? fresh.copyWith(gatewayUrl: _snapshot.gatewayUrl)
        : fresh;
    final stage = kycStageFor(snapshot, available: available, now: _now());
    final next = switch (stage) {
      KycStage.comingSoon => KycPhase.comingSoon,
      KycStage.start => KycPhase.intro,
      KycStage.pending => KycPhase.pending,
      KycStage.expired => KycPhase.expired,
      KycStage.failed => KycPhase.failed,
      KycStage.verified => KycPhase.verified,
    };
    setState(() {
      _available = available;
      _snapshot = snapshot;
      // Someone mid-way through the steps keeps their place unless the
      // server has a final answer or the service closed.
      final keepStep =
          !first &&
          _inWizard &&
          next != KycPhase.verified &&
          next != KycPhase.comingSoon;
      if (!keepStep) {
        _phase = next;
      }
    });
    _syncPolling();
  }

  void _syncPolling() {
    if (_phase != KycPhase.pending) {
      _poll?.cancel();
      _poll = null;
      _pollUntil = null;
      return;
    }
    if (_poll != null) {
      return;
    }
    _pollUntil = _now().add(kycPollFor);
    _poll = Timer.periodic(kycPollEvery, (_) {
      final until = _pollUntil;
      if (!mounted || until == null || _now().isAfter(until)) {
        _poll?.cancel();
        _poll = null;
        return;
      }
      unawaited(_load());
    });
  }

  void _go(KycPhase phase) {
    setState(() {
      _phase = phase;
      _error = null;
    });
    _syncPolling();
  }

  void _back() {
    switch (_phase) {
      case KycPhase.method:
        _go(
          _snapshot.isFailed || _snapshot.isExpired(_now())
              ? KycPhase.failed
              : KycPhase.intro,
        );
      case KycPhase.consent:
        _go(KycPhase.method);
      case KycPhase.face:
        _go(KycPhase.consent);
      default:
        HomiziBackButton.leave(context);
    }
  }

  Future<void> _begin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final gateway = ref.read(kycGatewayProvider);
      await gateway.giveConsent(_kind);
      final next = await gateway.start(_kind, returnUrl: kycReturnUrl());
      if (!mounted) {
        return;
      }
      if (next.unavailable) {
        setState(() {
          _available = false;
          _snapshot = next;
          _phase = KycPhase.comingSoon;
        });
        _syncPolling();
        return;
      }
      setState(() {
        _snapshot = next;
        _phase = next.isVerified ? KycPhase.verified : KycPhase.pending;
      });
      _syncPolling();
      await _openDigio();
    } on KycFailure catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openDigio() async {
    final gateway = _snapshot.gatewayUrl;
    if (gateway == null) {
      return;
    }
    final uri = kycGatewayUri(gateway, returnUrl: kycReturnUrl());
    final opened = uri != null && await ref.read(kycLauncherProvider).open(uri);
    if (!opened && mounted) {
      setState(
        () => _error =
            'Digio could not be opened. Tap "Open Digio" to try again.',
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const HomiziConfirmDialog(
        icon: Icons.delete_outline_rounded,
        art: 'scene_verified',
        title: 'Delete verification data',
        italic: 'data',
        body: kycDeleteCopy,
        confirmLabel: 'Delete',
        cancelLabel: 'Keep it',
        confirmKey: Key('kyc-delete-confirm'),
        destructive: true,
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      final next = await ref.read(kycGatewayProvider).deleteMine();
      if (!mounted) {
        return;
      }
      setState(() {
        _snapshot = next;
        _consent = false;
        _phase = _available ? KycPhase.intro : KycPhase.comingSoon;
        _error = null;
      });
      _syncPolling();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(homiziText(context, 'Verification data deleted.')),
        ),
      );
    } on KycFailure catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('kyc-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  HzBackButton(key: const Key('kyc-back'), onPressed: _back),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${homiziText(context, 'Verify your')} ',
                          ),
                          TextSpan(
                            text: homiziText(context, 'identity'),
                            style: Hz.serif.copyWith(fontSize: 21),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(fontSize: 21, height: 1.2),
                    ),
                  ),
                ],
              ),
            ),
            if (_phase != KycPhase.loading &&
                _phase != KycPhase.comingSoon &&
                _phase != KycPhase.verified)
              _Progress(phase: _phase),
            Expanded(
              child: ListView(
                key: Key('kyc-phase-${_phase.name}'),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: Column(
                      key: ValueKey(_phase),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _body(context),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    _Notice(key: const Key('kyc-error'), text: _error!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    switch (_phase) {
      case KycPhase.loading:
        return const [
          SizedBox(height: 120),
          Center(child: HomiziLoader(label: 'Checking your verification')),
        ];
      case KycPhase.comingSoon:
        return [
          const SizedBox(height: 12),
          const _Hero(art: 'scene_verified'),
          const SizedBox(height: 16),
          const _Title(
            plain: 'Verification coming',
            italic: 'soon',
            textKey: Key('kyc-coming-soon'),
            semantics: 'Verification coming soon',
          ),
          const SizedBox(height: 8),
          const _Lead(kycComingSoonDetail),
          const SizedBox(height: 20),
          _checks(context),
          const SizedBox(height: 12),
          const _Small(kycComingSoonCopy, textKey: Key('kyc-status')),
          const SizedBox(height: 20),
          HzOutlineButton(
            buttonKey: const Key('kyc-done'),
            label: 'Back to profile',
            onPressed: () => HomiziBackButton.leave(context),
          ),
        ];
      case KycPhase.intro:
        return [
          const SizedBox(height: 4),
          const _Hero(art: 'scene_verified'),
          const SizedBox(height: 16),
          const _Title(
            plain: 'Get verified with',
            italic: 'Aadhaar',
            textKey: Key('kyc-intro'),
            semantics: 'Get verified with Aadhaar',
          ),
          const SizedBox(height: 8),
          const _Lead(
            'Two quick checks through Digio: your Aadhaar, then a live selfie matched to the Aadhaar photo. Verified people get green badges on their profile, listings, and cards.',
          ),
          const SizedBox(height: 20),
          HzBox(
            title: 'Your privacy',
            child: Column(
              key: const Key('kyc-privacy'),
              children: [
                for (final note in kycPrivacyNotes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: HzTick(selected: true),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            homiziText(context, note),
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
            ),
          ),
          const SizedBox(height: 20),
          HzMainButton(
            buttonKey: const Key('kyc-get-started'),
            label: 'Get started',
            onPressed: () => _go(KycPhase.method),
          ),
        ];
      case KycPhase.method:
        return [
          const _Heading('Choose how to share', 'Aadhaar'),
          const SizedBox(height: 14),
          _MethodTile(
            tileKey: const Key('kyc-method-digilocker'),
            art: 'scene_verified',
            title: 'DigiLocker',
            detail: kycDigilockerCopy,
            badge: 'Recommended',
            selected: _kind == KycDocumentKind.digilocker,
            onTap: () => setState(() => _kind = KycDocumentKind.digilocker),
          ),
          const SizedBox(height: 10),
          _MethodTile(
            tileKey: const Key('kyc-method-offline'),
            art: 'db_bills',
            title: 'Offline Aadhaar',
            detail: kycOfflineCopy,
            selected: _kind == KycDocumentKind.aadhaarOffline,
            onTap: () => setState(() => _kind = KycDocumentKind.aadhaarOffline),
          ),
          const SizedBox(height: 20),
          HzMainButton(
            buttonKey: const Key('kyc-method-next'),
            label: 'Continue',
            onPressed: () => _go(KycPhase.consent),
          ),
        ];
      case KycPhase.consent:
        return [
          const _Heading('Your', 'consent'),
          const SizedBox(height: 14),
          HzBox(
            child: Text(
              homiziText(context, kycConsentCopy),
              key: const Key('kyc-consent-copy'),
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: Hz.muted,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            checked: _consent,
            button: true,
            child: InkWell(
              key: const Key('kyc-consent'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _consent = !_consent),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: _consent ? Hz.wash : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _consent ? Hz.accent : Hz.line,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    HzTick(selected: _consent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        homiziText(context, kycConsentCheckbox),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          HzMainButton(
            buttonKey: const Key('kyc-continue'),
            label: 'I agree, continue',
            onPressed: _consent ? () => _go(KycPhase.face) : null,
          ),
        ];
      case KycPhase.face:
        return [
          const _Heading('Next: Aadhaar, then a', 'selfie'),
          const SizedBox(height: 14),
          HzBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HzStepLine(
                  index: 1,
                  current: true,
                  title: _kind == KycDocumentKind.digilocker
                      ? 'Confirm your Aadhaar in DigiLocker'
                      : 'Upload your Aadhaar Offline XML and share code',
                  detail: 'On Digio, the secure page that opens next',
                ),
                const HzStepLine(
                  index: 2,
                  title: 'Take a live selfie',
                  detail: 'Good light, no glasses or mask',
                ),
                const HzStepLine(
                  index: 3,
                  title: 'Digio sends us the result',
                  detail: 'It matches your selfie to your Aadhaar photo',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _Small(kycFaceStepCopy, textKey: Key('kyc-face-step')),
          const SizedBox(height: 20),
          HzMainButton(
            buttonKey: const Key('kyc-open-digio'),
            label: _busy ? 'Opening…' : 'Open secure check',
            busy: _busy,
            onPressed: _busy ? null : () => unawaited(_begin()),
          ),
        ];
      case KycPhase.pending:
        return [
          const SizedBox(height: 16),
          const Center(child: HomiziLoader(size: 64)),
          const SizedBox(height: 18),
          const _Title(
            plain: 'Checking with',
            italic: 'Digio',
            textKey: Key('kyc-pending'),
            semantics: 'Checking with Digio',
          ),
          const SizedBox(height: 8),
          const _Lead(kycPendingCopy, textKey: Key('kyc-status')),
          const SizedBox(height: 20),
          _checks(context),
          const SizedBox(height: 20),
          if (_snapshot.gatewayUrl != null) ...[
            HzMainButton(
              buttonKey: const Key('kyc-reopen'),
              label: 'Open Digio',
              onPressed: () => unawaited(_openDigio()),
            ),
            const SizedBox(height: 8),
          ],
          HzOutlineButton(
            buttonKey: const Key('kyc-refresh'),
            label: 'Check status',
            onPressed: _busy ? null : () => unawaited(_load()),
          ),
          const SizedBox(height: 8),
          _deleteLink(context),
        ];
      case KycPhase.expired:
      case KycPhase.failed:
        final expired = _phase == KycPhase.expired;
        return [
          const SizedBox(height: 12),
          const _Hero(art: 'step_rules'),
          const SizedBox(height: 16),
          _Title(
            plain: expired ? 'Link' : 'Verification did not',
            italic: expired ? 'expired' : 'finish',
            textKey: Key(expired ? 'kyc-expired' : 'kyc-failed'),
            semantics: expired ? 'Link expired' : 'Verification did not finish',
          ),
          const SizedBox(height: 8),
          _Lead(
            expired
                ? kycExpiredCopy
                : 'Digio could not confirm your Aadhaar or the selfie match. This often happens with low light or a mismatch in the photo. Nothing was saved except the result.',
            textKey: const Key('kyc-status'),
          ),
          const SizedBox(height: 20),
          _checks(context),
          const SizedBox(height: 20),
          HzMainButton(
            buttonKey: const Key('kyc-retry'),
            label: 'Try again',
            onPressed: () => _go(KycPhase.method),
          ),
          const SizedBox(height: 8),
          _deleteLink(context),
        ];
      case KycPhase.verified:
        return [
          const SizedBox(height: 16),
          const HzBadgeArt(art: 'scene_verified', size: 140),
          const SizedBox(height: 20),
          const _Title(
            plain: "You're",
            italic: 'verified',
            textKey: Key('kyc-success'),
            semantics: "You're verified",
          ),
          const SizedBox(height: 8),
          const _Lead(kycSuccessCopy, textKey: Key('kyc-status')),
          const SizedBox(height: 20),
          _checks(context),
          if (_snapshot.maskedLast4 != null) ...[
            const SizedBox(height: 12),
            Text(
              '${homiziText(context, 'Aadhaar ending')} ${_snapshot.maskedLast4}',
              key: const Key('kyc-mask'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Hz.muted),
            ),
          ],
          const SizedBox(height: 22),
          HzMainButton(
            buttonKey: const Key('kyc-done'),
            label: 'Done',
            onPressed: () => HomiziBackButton.leave(context),
          ),
          const SizedBox(height: 8),
          _deleteLink(context),
        ];
    }
  }

  Widget _checks(BuildContext context) {
    final unavailable = _phase == KycPhase.comingSoon;
    final aadhaar = unavailable
        ? KycCheckState.notStarted
        : _snapshot.aadhaarStatus;
    final face = unavailable ? KycCheckState.notStarted : _snapshot.faceStatus;
    return HzCardList(
      children: [
        _CheckLine(
          lineKey: const Key('kyc-aadhaar-status'),
          art: 'scene_verified',
          label: aadhaarStatusLabel(aadhaar),
          state: aadhaar,
        ),
        _CheckLine(
          lineKey: const Key('kyc-face-status'),
          art: 'step_photo',
          label: faceStatusLabel(face),
          state: face,
        ),
      ],
    );
  }

  Widget _deleteLink(BuildContext context) {
    return HzLinkButton(
      buttonKey: const Key('kyc-delete'),
      label: 'Delete verification data',
      onPressed: _busy ? null : () => unawaited(_delete()),
    );
  }
}

/// Five short bars under the title, filled up to the current step.
class _Progress extends StatelessWidget {
  const _Progress({required this.phase});

  final KycPhase phase;

  @override
  Widget build(BuildContext context) {
    final step = switch (phase) {
      KycPhase.intro => 1,
      KycPhase.method => 2,
      KycPhase.consent => 3,
      KycPhase.face => 4,
      _ => 5,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Semantics(
        label: homiziText(context, 'Step $step of 5'),
        child: Row(
          children: [
            for (var i = 1; i <= 5; i++) ...[
              if (i > 1) const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= step ? Hz.orange : const Color(0xFFEDE7E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The big HOMIZI picture at the top of a step, as on the Permission board.
class _Hero extends StatelessWidget {
  const _Hero({required this.art});

  final String art;

  @override
  Widget build(BuildContext context) {
    return Center(child: HzArt(art, size: 140));
  }
}

/// A centred Plus Jakarta title with an italic orange word.
class _Title extends StatelessWidget {
  const _Title({
    required this.plain,
    required this.italic,
    required this.textKey,
    required this.semantics,
  });

  final String plain;
  final String italic;
  final Key textKey;

  /// The whole sentence, for screen readers and tests.
  final String semantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: homiziText(context, semantics),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${homiziText(context, plain)} '),
            TextSpan(
              text: homiziText(context, italic),
              style: Hz.serif.copyWith(fontSize: 24),
            ),
          ],
        ),
        key: textKey,
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 23, height: 1.25),
      ),
    );
  }
}

/// A left-aligned step heading with an italic orange word.
class _Heading extends StatelessWidget {
  const _Heading(this.plain, this.italic);

  final String plain;
  final String italic;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${homiziText(context, plain)} '),
          TextSpan(
            text: homiziText(context, italic),
            style: Hz.serif.copyWith(fontSize: 21),
          ),
        ],
      ),
      style: Hz.display.copyWith(fontSize: 20, height: 1.25),
    );
  }
}

class _Lead extends StatelessWidget {
  const _Lead(this.text, {this.textKey});

  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text),
      key: textKey,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 14.5, height: 1.45, color: Hz.muted),
    );
  }
}

class _Small extends StatelessWidget {
  const _Small(this.text, {this.textKey});

  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text),
      key: textKey,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12.5, height: 1.45, color: Hz.muted),
    );
  }
}

/// `.ro`: a radio card with a picture, orange-washed when chosen.
class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.tileKey,
    required this.art,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final Key tileKey;
  final String art;
  final String title;
  final String detail;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: tileKey,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            color: selected ? Hz.wash : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? Hz.accent : Hz.line,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              HzArt(art, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          homiziText(context, title),
                          style: Hz.display.copyWith(fontSize: 15.5),
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7F5EC),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              homiziText(context, badge!),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E6B3A),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(context, detail),
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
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
    );
  }
}

/// One check row: a picture, the status and a coloured pill.
class _CheckLine extends StatelessWidget {
  const _CheckLine({
    required this.lineKey,
    required this.art,
    required this.label,
    required this.state,
  });

  final Key lineKey;
  final String art;
  final String label;
  final KycCheckState state;

  @override
  Widget build(BuildContext context) {
    final (pill, bg, fg) = switch (state) {
      KycCheckState.verified => (
        'Done',
        const Color(0xFFE7F5EC),
        const Color(0xFF1E6B3A),
      ),
      KycCheckState.failed => ('Failed', Hz.dangerWash, Hz.danger),
      KycCheckState.inProgress => (
        'Checking',
        const Color(0xFFFFF1EB),
        const Color(0xFFB3330F),
      ),
      KycCheckState.notStarted => (
        'Not started',
        const Color(0xFFF0EBE6),
        const Color(0xFF4A5262),
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          HzArt(art, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              homiziText(context, label),
              key: lineKey,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: state == KycCheckState.verified
                    ? const Color(0xFF1E6B3A)
                    : Hz.ink,
              ),
            ),
          ),
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              homiziText(context, pill),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft red note for an error from Digio or the network.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Hz.dangerWash,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(fontSize: 13.5, height: 1.4, color: Hz.danger),
      ),
    );
  }
}
