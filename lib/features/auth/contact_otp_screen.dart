import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/auth/auth_provider_settings.dart';
import 'package:homizi/features/auth/login_confirm.dart';
import 'package:homizi/features/auth/otp/captcha_token.dart';
import 'package:homizi/features/auth/otp/contact_badges.dart';
import 'package:homizi/features/auth/otp/hcaptcha_field.dart';
import 'package:homizi/features/auth/otp/homizi_fields.dart';
import 'package:homizi/features/auth/otp/indian_phone.dart';
import 'package:homizi/features/auth/otp/indian_phone_field.dart';
import 'package:homizi/features/auth/otp/otp_attempt.dart';
import 'package:homizi/features/auth/otp/otp_code_field.dart';
import 'package:homizi/features/auth/otp/otp_confirmation.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:homizi/features/auth/otp/otp_visuals.dart';
import 'package:homizi/features/auth/otp/phone_otp_channel.dart';
import 'package:homizi/features/auth/otp/whatsapp_style_icon.dart';
import 'package:homizi/features/profile/domain/profile_contact.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

enum ContactChannel { email, phone }

/// Email or mobile code for a signed-in person, or mobile sign-in.
class ContactOtpScreen extends ConsumerStatefulWidget {
  const ContactOtpScreen({
    super.key,
    this.channel = ContactChannel.phone,
    this.link = false,
    this.previewError,
    this.previewCooldown = 0,
    this.previewConfirmed = false,
    this.previewContact = '',
    this.initialContact = '',
    this.sendOn,
  });

  final ContactChannel channel;
  final bool link;
  final String? previewError;
  final int previewCooldown;
  final bool previewConfirmed;
  final String previewContact;

  /// Number the person typed on the previous step. Never a stored default.
  final String initialContact;

  /// When set, the code is requested on this channel as the screen opens.
  final PhoneOtpChannel? sendOn;

  @override
  ConsumerState<ContactOtpScreen> createState() => _ContactOtpScreenState();
}

class _ContactOtpScreenState extends ConsumerState<ContactOtpScreen> {
  final _contact = TextEditingController();
  final _code = TextEditingController();
  final _resend = ResendCountdown();
  final _attempts = OtpAttemptGate();
  Timer? _timer;
  bool _busy = false;
  bool _verifying = false;
  bool _confirmed = false;
  bool _changeContact = false;
  String? _error;
  bool _codeSent = false;
  PhoneOtpChannel _lastChannel = PhoneOtpChannel.sms;

  bool get _email => widget.channel == ContactChannel.email;

  String _confirmedTitle(SessionState session) {
    if (_email) {
      return 'Code accepted';
    }
    final verified = session.phoneVerified;
    if (!verified && widget.previewConfirmed) {
      return 'Mobile verified';
    }
    if (!verified) {
      return 'Code accepted';
    }
    return 'Mobile verified';
  }

  String _confirmedDetail(SessionState session) {
    final verified = _email ? session.emailVerified : session.phoneVerified;
    if (verified || widget.previewConfirmed) {
      return _rawContact;
    }
    return 'This stays on this device until a Supabase project confirms it.';
  }

  @override
  void initState() {
    super.initState();
    if (widget.previewContact.isNotEmpty) {
      _contact.text = widget.previewContact;
    } else if (widget.initialContact.isNotEmpty) {
      _contact.text = widget.initialContact;
    }
    final sendOn = widget.sendOn;
    if (sendOn != null && !_email && widget.initialContact.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_busy && !_codeSent) {
          unawaited(_send(sendOn));
        }
      });
    }
    if (widget.previewCooldown > 0) {
      _resend.remaining = widget.previewCooldown;
      _codeSent = true;
      _startTicks();
    }
    _error = widget.previewError;
    _confirmed = widget.previewConfirmed;
    _clearErrorOnEdit(_contact);
    _clearErrorOnEdit(_code);
  }

  /// Typing a new number, email or code clears the last error line. A
  /// cursor move does not.
  void _clearErrorOnEdit(TextEditingController field) {
    var seen = field.text;
    field.addListener(() {
      if (field.text == seen) {
        return;
      }
      seen = field.text;
      if (_error != null && mounted) {
        setState(() => _error = null);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _contact.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startTicks() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resend.tick();
        if (_resend.canResend) {
          timer.cancel();
        }
      });
    });
  }

  void _toast(String message, {bool error = false}) {
    showHomiziToast(
      context,
      homiziText(context, message),
      kind: error ? HomiziToastKind.error : null,
    );
  }

  String get _rawContact {
    if (_email) {
      return _contact.text.trim();
    }
    return indianMobileE164(_contact.text) ?? _contact.text;
  }

  Future<void> _send([PhoneOtpChannel channel = PhoneOtpChannel.sms]) async {
    final config = ref.read(appConfigProvider);
    if (config.captchaEnabled && ref.read(captchaTokenProvider).isEmpty) {
      setState(() => _error = captchaRequiredMessage);
      _toast(captchaRequiredMessage, error: true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _lastChannel = channel;
    });
    final error = _email
        ? await ref.read(sessionProvider.notifier).requestEmailCode(_rawContact)
        : await ref
              .read(sessionProvider.notifier)
              .requestPhoneCode(
                _rawContact,
                link: widget.link,
                channel: channel,
              );
    if (!mounted) {
      return;
    }
    final shown = error == null || _email || channel != PhoneOtpChannel.whatsapp
        ? error
        : whatsappSendFailure(error);
    setState(() {
      _busy = false;
      _error = shown;
      _codeSent = error == null;
    });
    if (error == null) {
      _attempts.reset();
      setState(
        () =>
            _resend.start(seconds: _email ? null : phoneResendCooldownSeconds),
      );
      _startTicks();
      final stagingTest = !_email && config.phoneTestCode(_rawContact) != null;
      final sms =
          !_email &&
          !stagingTest &&
          config.usesHostedPhoneOtp &&
          !ref.read(forceDemoModeProvider) &&
          ref.read(authProviderSettingsProvider).phone;
      _toast(
        _email
            ? 'Code sent.'
            : stagingTest
            ? 'Test number. Enter the test code. No text message was sent.'
            : sms
            ? channel == PhoneOtpChannel.whatsapp
                  ? 'Code sent on WhatsApp.'
                  : 'Code sent by SMS.'
            : phoneCodesUnavailableMessage,
      );
    } else {
      _toast(shown ?? error, error: true);
    }
  }

  Future<void> _verify() async {
    if (_attempts.blocked) {
      setState(() => _error = retryCapMessage);
      _toast(retryCapMessage, error: true);
      return;
    }
    if (!isSixDigitCode(_code.text)) {
      setState(() => _error = incorrectOtpMessage);
      _toast(incorrectOtpMessage, error: true);
      return;
    }
    setState(() {
      _busy = true;
      _verifying = true;
      _error = null;
    });
    final session = ref.read(sessionProvider.notifier);
    final error = _email
        ? await session.signIn(contact: _rawContact, code: _code.text)
        : await session.verifyPhoneCode(
            raw: _rawContact,
            code: _code.text,
            link: widget.link,
          );
    if (!mounted) {
      return;
    }
    _verifying = false;
    if (error != null) {
      final lower = error.toLowerCase();
      if (lower.contains('incorrect') || lower.contains('expired')) {
        _attempts.recordFailure();
      }
      final shown = _attempts.blocked ? retryCapMessage : error;
      setState(() {
        _busy = false;
        _error = shown;
      });
      _toast(shown, error: true);
      return;
    }
    if (widget.link && ref.read(sessionProvider).userId == null) {
      ref.read(loginConfirmHoldProvider.notifier).hold();
    }
    if (!widget.link) {
      ref.read(loginConfirmHoldProvider.notifier).hold();
    }
    final entered = _contact.text.trim();
    if (_email) {
      await RegistrationRepository.mirrorContacts(email: entered);
    } else {
      await RegistrationRepository.mirrorContacts(mobile: entered);
    }
    setState(() {
      _busy = false;
      _confirmed = true;
    });
    _toast(_email ? 'Code accepted.' : 'Mobile verified.');
  }

  /// Back from the code step goes to the number step. Anywhere else it
  /// leaves the screen. One Back button on every step.
  void _onBack() {
    if (_codeSent && !_confirmed && widget.sendOn == null) {
      _changeNumber();
      return;
    }
    HomiziBackButton.leave(context);
  }

  /// Back to the number step. The resend wait keeps running.
  void _changeNumber() {
    setState(() {
      _codeSent = false;
      _code.clear();
      _error = null;
    });
  }

  String? _fieldError(bool Function(String error) on) {
    final error = _error;
    if (error == null || error == phoneTrialUnverifiedMessage || !on(error)) {
      return null;
    }
    return homiziText(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final already = _email ? session.emailVerified : session.phoneVerified;
    if (already && !_changeContact && !_codeSent && !widget.previewConfirmed) {
      final shown = _email
          ? shownContact(session.contact).email
          : profilePhoneDisplay(
              phoneE164: session.phoneE164,
              fallback: shownContact(session.contact).phone,
            );
      return _OtpPage(
        onBack: () => HomiziBackButton.leave(context),
        child: SavedSummaryCard(
          title: _email ? 'Code accepted' : 'Mobile verified',
          fill: true,
          editLabel: 'Change',
          fields: [
            SavedField(
              label: _email ? 'Email' : 'Mobile',
              icon: _email ? Icons.mail_outline : Icons.phone_outlined,
              value: shown,
            ),
          ],
          onEdit: () => setState(() => _changeContact = true),
        ),
      );
    }
    final config = ref.watch(appConfigProvider);
    final phoneOn = ref.watch(authProviderSettingsProvider).phone;
    final (plain, italic) = _email
        ? ('Verify ', 'email')
        : widget.link
        ? ('Verify ', 'mobile')
        : ('Sign in with ', 'mobile');
    if (!_email && !phoneOn && !config.hasPhoneTestNumbers) {
      return _OtpPage(
        onBack: () => HomiziBackButton.leave(context),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            const _OtpArt(),
            _OtpTitle(plain: plain, italic: italic),
            const SizedBox(height: 10),
            Text(
              homiziText(context, mobileVerificationSoonMessage),
              key: const Key('mobile-verification-soon'),
              style: const TextStyle(
                color: HomiziColors.muted,
                fontSize: 15,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
    }
    if (_confirmed) {
      return _OtpPage(
        onBack: () {
          ref.read(loginConfirmHoldProvider.notifier).release();
          HomiziBackButton.leave(context);
        },
        child: OtpConfirmation(
          title: _confirmedTitle(session),
          detail: _confirmedDetail(session),
          onContinue: () {
            ref.read(loginConfirmHoldProvider.notifier).release();
            HomiziBackButton.leave(context);
          },
        ),
      );
    }
    return _OtpPage(
      onBack: _onBack,
      bottom: _codeSent
          ? HzSignupButton(
              buttonKey: const Key('verify-phone-code'),
              label: 'Verify',
              busy: _busy,
              onPressed: () => unawaited(_verify()),
            )
          : null,
      overlay: _verifying ? const OtpVerifyingVeil() : null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: _codeSent
            ? _codeStep(config)
            : _entryStep(config, plain, italic),
      ),
    );
  }

  /// Number (or email) step: picture, title, one line, the field and the
  /// send button.
  List<Widget> _entryStep(AppConfig config, String plain, String italic) {
    return [
      const _OtpArt(),
      _OtpTitle(plain: plain, italic: italic),
      const SizedBox(height: 10),
      Text(
        homiziText(
          context,
          _email
              ? 'We email a 6-digit code. It confirms this address on the account you are using.'
              : widget.link
              ? (phoneWhatsappOtp
                    ? 'We send a 6-digit code on WhatsApp. SMS is there if you need it. The number is linked to this account. It does not create a second one.'
                    : 'We text a 6-digit code. The number is linked to this account. It does not create a second one.')
              : (phoneWhatsappOtp
                    ? 'Use a mobile that is already verified on your HOMIZI account. The code arrives on WhatsApp, or by SMS if you choose that.'
                    : 'Use a mobile that is already verified on your HOMIZI account. We text a 6-digit code.'),
        ),
        style: const TextStyle(
          color: HomiziColors.muted,
          fontSize: 15,
          height: 1.45,
        ),
      ),
      const SizedBox(height: 22),
      if (!_email && widget.link)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            homiziText(context, 'Verify phone').toUpperCase(),
            key: const Key('verify-phone-prompt'),
            style: const TextStyle(
              color: HomiziColors.muted,
              fontSize: 11.5,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      if (_email)
        TextField(
          key: const Key('verify-email-field'),
          controller: _contact,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: HomiziColors.ink),
          decoration: homiziFieldDecoration(
            labelText: homiziText(context, 'Email'),
            errorText: _fieldError((e) => e.contains('email')),
          ),
        )
      else
        IndianPhoneField(
          controller: _contact,
          errorText: _fieldError(
            (e) =>
                e.contains('mobile') ||
                e.contains('number') ||
                e.contains('linked'),
          ),
        ),
      if (_error == phoneTrialUnverifiedMessage)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            homiziText(context, _error!),
            key: const Key('phone-test-note'),
            style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
        ),
      if (config.captchaEnabled) ...[
        const SizedBox(height: 12),
        HcaptchaField(
          siteKey: config.hcaptchaSiteKey,
          onToken: (token) =>
              ref.read(captchaTokenProvider.notifier).setToken(token),
        ),
      ],
      _otherError(),
      const SizedBox(height: 20),
      if (!_email && phoneWhatsappOtp) ...[
        _WhatsAppButton(
          buttonKey: const Key('send-phone-code'),
          busy: _busy,
          label: !_resend.canResend
              ? 'Resend in ${otpClock(_resend.remaining)}'
              : 'Send code on WhatsApp',
          onPressed: !_resend.canResend
              ? null
              : () => unawaited(_send(PhoneOtpChannel.whatsapp)),
        ),
        const SizedBox(height: 10),
        _OutlineAction(
          buttonKey: const Key('send-phone-sms'),
          label: 'Send by SMS instead',
          onPressed: !_resend.canResend || _busy
              ? null
              : () => unawaited(_send()),
        ),
      ] else
        HzSignupButton(
          buttonKey: const Key('send-phone-code'),
          busy: _busy,
          label: !_resend.canResend
              ? 'Resend in ${otpClock(_resend.remaining)}'
              : _email
              ? 'Send code'
              : 'Send code by SMS',
          onPressed: !_resend.canResend ? null : () => unawaited(_send()),
        ),
      if (_email && config.allowsDevOtp && !config.usesHostedEmailOtp) ...[
        const SizedBox(height: 20),
        Text(
          homiziText(
            context,
            'Development code: ${AppConfig.devOtp}. Dev and staging only.',
          ),
          style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
        ),
      ],
    ];
  }

  /// Otp.dc.html: picture, "Enter the *code*", "Sent to … · Change", six
  /// boxes and the resend pill. Verify sits in the bottom bar.
  List<Widget> _codeStep(AppConfig config) {
    final whatsapp =
        !_email && phoneWhatsappOtp && _lastChannel == PhoneOtpChannel.whatsapp;
    return [
      const _OtpArt(),
      const _OtpTitle(plain: 'Enter the ', italic: 'code'),
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(
          style: const TextStyle(color: HomiziColors.muted, fontSize: 15),
          children: [
            TextSpan(text: '${homiziText(context, 'Sent to')} $_rawContact · '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: GestureDetector(
                key: const Key('otp-change-number'),
                onTap: _busy ? null : _changeNumber,
                child: Text(
                  homiziText(context, 'Change'),
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      OtpCodeField(
        controller: _code,
        fieldKey: const Key('phone-otp-field'),
        showBoxes: true,
        autofocus: true,
        errorText: _fieldError(
          (e) =>
              e.contains('code') ||
              e.contains('expired') ||
              e.contains('tries'),
        ),
      ),
      if (_error == phoneTrialUnverifiedMessage)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            homiziText(context, _error!),
            key: const Key('phone-test-note'),
            style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
        ),
      _otherError(),
      const SizedBox(height: 18),
      Align(
        alignment: Alignment.centerLeft,
        child: _ResendPill(
          buttonKey: const Key('send-phone-code'),
          label: !_resend.canResend
              ? 'Resend code in ${otpClock(_resend.remaining)}'
              : whatsapp
              ? 'Resend on WhatsApp'
              : _email
              ? 'Resend code'
              : 'Resend by SMS',
          onPressed: !_resend.canResend || _busy
              ? null
              : () => unawaited(
                  _send(whatsapp ? PhoneOtpChannel.whatsapp : _lastChannel),
                ),
        ),
      ),
      if (whatsapp) ...[
        const SizedBox(height: 10),
        _OutlineAction(
          buttonKey: const Key('send-phone-sms'),
          label: 'Send by SMS instead',
          onPressed: !_resend.canResend || _busy
              ? null
              : () => unawaited(_send()),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        homiziText(context, otpExpiryHint),
        key: const Key('otp-expiry-hint'),
        style: const TextStyle(color: HomiziColors.muted, fontSize: 13),
      ),
      if (_email && config.allowsDevOtp && !config.usesHostedEmailOtp) ...[
        const SizedBox(height: 20),
        Text(
          homiziText(
            context,
            'Development code: ${AppConfig.devOtp}. Dev and staging only.',
          ),
          style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
        ),
      ],
    ];
  }

  /// An error that belongs to no field, as a line under the fields.
  Widget _otherError() {
    final error = _error;
    if (error == null ||
        error == phoneTrialUnverifiedMessage ||
        error.contains('code') ||
        error.contains('email') ||
        error.contains('mobile') ||
        error.contains('number') ||
        error.contains('expired') ||
        error.contains('tries') ||
        error.contains('linked')) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        homiziText(context, error),
        key: const Key('contact-otp-error'),
        style: const TextStyle(color: HomiziColors.error, height: 1.35),
      ),
    );
  }
}

/// White canvas page: the outlined round Back button, the body and, when
/// given, the main button pinned at the bottom.
class _OtpPage extends StatelessWidget {
  const _OtpPage({
    required this.onBack,
    required this.child,
    this.bottom,
    this.overlay,
  });

  final VoidCallback onBack;
  final Widget child;
  final Widget? bottom;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final bar = bottom;
    final veil = overlay;
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: HomiziColors.white,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: HzOutlineBack(
                        buttonKey: const Key('contact-otp-back'),
                        onPressed: onBack,
                      ),
                    ),
                  ),
                  Expanded(child: child),
                  if (bar != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: bar,
                    ),
                ],
              ),
            ),
            if (veil != null) Positioned.fill(child: veil),
          ],
        ),
      ),
    );
  }
}

/// `.otp-art`: the verified phone picture, floating a little.
class _OtpArt extends StatelessWidget {
  const _OtpArt();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Image.asset(
          'assets/images/choice/scene_verified.webp',
          width: 176,
          height: 150,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox(height: 150),
        ),
      ),
    );
  }
}

/// 30px Plus Jakarta Sans 800 with the italic Fraunces accent word.
class _OtpTitle extends StatelessWidget {
  const _OtpTitle({required this.plain, required this.italic});

  final String plain;
  final String italic;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: homiziText(context, plain)),
          TextSpan(
            text: homiziText(context, italic),
            style: const TextStyle(
              fontFamily: 'Fraunces',
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
              color: HomiziColors.primary,
            ),
          ),
        ],
      ),
      style: const TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontWeight: FontWeight.w800,
        fontSize: 30,
        height: 1.15,
        letterSpacing: -0.5,
        color: HomiziColors.ink,
      ),
    );
  }
}

/// `.rs`: peach pill with a clock, "Resend code in 0:24".
class _ResendPill extends StatelessWidget {
  const _ResendPill({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF6F1),
      shape: const StadiumBorder(),
      child: InkWell(
        key: buttonKey,
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: HomiziColors.muted,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  homiziText(context, label),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: onPressed == null
                        ? HomiziColors.muted
                        : HomiziColors.ink,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// The gradient main button with the WhatsApp mark.
class _WhatsAppButton extends StatelessWidget {
  const _WhatsAppButton({
    required this.buttonKey,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: homiziText(context, label),
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.6,
          child: Container(
            height: 54,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x42D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: HomiziLoader(size: 20, color: Colors.white),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const WhatsAppStyleIcon(),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          homiziText(context, label),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// `.btn.sec`: white with a hairline border.
class _OutlineAction extends StatelessWidget {
  const _OutlineAction({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: buttonKey,
      style: OutlinedButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        backgroundColor: HomiziColors.white,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Color(0xFFE2DCD6), width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
      onPressed: onPressed,
      child: Text(homiziText(context, label)),
    );
  }
}
