import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/account/auth_failure.dart';
import 'package:homizi/features/auth/auth_contact_mode.dart';
import 'package:homizi/features/auth/auth_provider_settings.dart';
import 'package:homizi/features/auth/client_test_login.dart';
import 'package:homizi/features/auth/demo_login.dart';
import 'package:homizi/features/auth/demo_login_store.dart';
import 'package:homizi/features/auth/demo_persona.dart';
import 'package:homizi/features/auth/login_confirm.dart';
import 'package:homizi/features/auth/otp/captcha_token.dart';
import 'package:homizi/features/auth/otp/hcaptcha_field.dart';
import 'package:homizi/features/auth/otp/homizi_fields.dart';
import 'package:homizi/features/auth/otp/otp_attempt.dart';
import 'package:homizi/features/auth/otp/otp_code_field.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:homizi/features/auth/otp/otp_visuals.dart';
import 'package:homizi/features/auth/otp/phone_otp_channel.dart';
import 'package:homizi/features/auth/otp/whatsapp_style_icon.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/host/host_intent.dart';
import 'package:homizi/features/roommates/flatmate_return.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/tenant/tenant_intent.dart';
import 'package:homizi/ui/kit/kit.dart';

enum _AuthPanel { closed, login, signup }

/// Staging and development tools stay off a release build, including a
/// staging release. Debug and profile runs can still open them.
bool showStagingTools(AppConfig config, {bool release = kReleaseMode}) {
  return !release && config.environment != AppEnvironment.prod;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.previewCooldown = 0,
    this.previewCode = '',
    this.previewContact = '',
  });

  /// Shows the resend clock and the six code boxes without sending a message.
  final int previewCooldown;
  final String previewCode;
  final String previewContact;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _contact = TextEditingController();
  final _contactFocus = FocusNode();
  final _name = TextEditingController();
  final _scroll = ScrollController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  late final LoginConfirmHold _confirmHold;
  final _resend = ResendCountdown();
  final _attempts = OtpAttemptGate();
  var _panel = _AuthPanel.login;
  var _codeSent = false;
  var _demoChoice = false;
  DemoLoginRecord? _demoPrevious;
  var _stagingOpen = false;
  String? _error;
  _LoginField? _errorField;
  var _busy = false;
  var _verifying = false;
  var _confirmed = false;
  String _confirmedContact = '';
  String? _signupRole;
  String? _intentNote;
  String? _deliveryNote;
  PhoneOtpChannel _phoneChannel = PhoneOtpChannel.sms;
  AuthContactMode _shownContactMode = AuthContactMode.unknown;
  var _contactModeFrame = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _confirmHold = ref.read(loginConfirmHoldProvider.notifier);
    _contact.addListener(_refreshContactMode);
    _code.addListener(_autoVerify);
    // The role pictures on the next page load while the code is typed, so
    // they are not blank when that page opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      for (final name in const [
        'living_04',
        'bed_01',
        'exterior_01',
        'kitchen_01',
        'workspace_01',
      ]) {
        unawaited(
          precacheImage(AssetImage('assets/photos/$name.webp'), context),
        );
      }
    });
    if (widget.previewCooldown > 0) {
      _resend.remaining = widget.previewCooldown;
      _codeSent = true;
    }
    if (widget.previewCode.isNotEmpty) {
      _code.text = widget.previewCode;
    }
    if (widget.previewContact.isNotEmpty) {
      _contact.text = widget.previewContact;
    }
    if (widget.previewCooldown > 0 ||
        widget.previewCode.isNotEmpty ||
        widget.previewContact.isNotEmpty) {
      _panel = _AuthPanel.login;
    }
    final host = ref.read(hostIntentProvider).afterAuth;
    final tenant = ref.read(tenantIntentProvider) == TenantIntent.profile;
    final flatmate = ref.read(flatmateReturnProvider);
    if (host != null || tenant || (flatmate != null && flatmate.isNotEmpty)) {
      _panel = _AuthPanel.login;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final query = GoRouter.maybeOf(context)?.state.uri.queryParameters;
      final next = query?['next'];
      final safe = hostResumePath(next);
      if (safe != null && ref.read(hostIntentProvider).afterAuth != safe) {
        ref
            .read(hostIntentProvider.notifier)
            .remember(safe, afterProfile: RoutePaths.home);
      }
      final panel = query?['panel'];
      if (panel == 'signup') {
        setState(() => _panel = _AuthPanel.signup);
      } else if ((panel == 'login' || (next != null && next.isNotEmpty)) &&
          _panel == _AuthPanel.closed) {
        setState(() => _panel = _AuthPanel.login);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    _contact.removeListener(_refreshContactMode);
    _contact.dispose();
    _contactFocus.dispose();
    _name.dispose();
    _code
      ..removeListener(_autoVerify)
      ..dispose();
    _password.dispose();
    super.dispose();
  }

  void _releaseHold() {
    try {
      _confirmHold.release();
    } on Exception catch (error) {
      if (!error.toString().contains('after it has been disposed')) {
        rethrow;
      }
    }
  }

  void _refreshContactMode() {
    final next = readAuthContact(_contact.text).mode;
    if (next == _shownContactMode || _contactModeFrame) {
      return;
    }
    _contactModeFrame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _contactModeFrame = false;
      if (!mounted) {
        return;
      }
      final latest = readAuthContact(_contact.text).mode;
      if (latest == _shownContactMode) {
        return;
      }
      setState(() => _shownContactMode = latest);
      _holdContactCaret();
    });
  }

  void _holdContactCaret() {
    final end = _contact.text.length;
    if (!_contactFocus.hasFocus) {
      _contactFocus.requestFocus();
    }
    if (_contact.selection.baseOffset != end ||
        _contact.selection.extentOffset != end) {
      _contact.selection = TextSelection.collapsed(offset: end);
    }
  }

  void _onBack() {
    if (_confirmed) {
      _releaseHold();
      HomiziBackButton.leave(context);
      return;
    }
    if (_codeSent) {
      setState(() {
        _codeSent = false;
        _code.clear();
        _deliveryNote = null;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    if (_panel == _AuthPanel.signup) {
      setState(() {
        _panel = _AuthPanel.login;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    _releaseHold();
    HomiziBackButton.leave(context);
  }

  void _open(_AuthPanel panel) {
    setState(() {
      _panel = panel;
      _showError(null, _LoginField.contact);
    });
  }

  void _startCooldown() {
    _timer?.cancel();
    _attempts.reset();
    _codeSent = true;
    final phone = readAuthContact(_contact.text).isPhone;
    setState(
      () => _resend.start(seconds: phone ? phoneResendCooldownSeconds : null),
    );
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

  void _snack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(homiziText(context, friendlyAuthCopy(message)))),
    );
  }

  bool _isStagingTestMailbox(AppConfig config, String email) {
    if (config.environment != AppEnvironment.staging ||
        !config.allowsStagingTestLogin) {
      return false;
    }
    final normalized = email.trim().toLowerCase();
    return normalized == AppConfig.stagingTestEmail ||
        isStagingFreshTesterEmail(normalized);
  }

  Future<void> _requestCode() async {
    final reading = readAuthContact(_contact.text);
    if (reading.isPhone) {
      await _requestPhone(reading, channel: _phoneChannel);
      return;
    }
    final email = reading.email?.trim() ?? '';
    if (!looksLikeSignInEmail(email)) {
      setState(() {
        _deliveryNote = null;
        _showError(
          'Enter a valid email or a 10-digit Indian mobile number.',
          _LoginField.contact,
        );
      });
      return;
    }
    final config = ref.read(appConfigProvider);
    if (config.demoLogin && isDemoLoginContact(email)) {
      _deliveryNote =
          'Demo login. Enter 123456. No email was sent, and there is no wait.';
      setState(() {
        _demoChoice = false;
        _codeSent = true;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    if (config.demoLogin && demoPersonaForContact(email) != null) {
      _deliveryNote =
          'Demo account. Enter 123456. No email was sent, and there is no wait.';
      setState(() {
        _demoChoice = false;
        _codeSent = true;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    if (config.environment != AppEnvironment.prod &&
        email.toLowerCase() == clientTestDemoEmail) {
      // This mailbox never calls Auth. A send here hits the email rate
      // limit and used to leave the code boxes hidden.
      _deliveryNote = 'Test account. Enter the test code. No email was sent.';
      setState(() => _showError(null, _LoginField.contact));
      _startCooldown();
      return;
    }
    final hosted =
        config.usesHostedEmailOtp && !ref.read(forceDemoModeProvider);
    if (config.captchaEnabled && ref.read(captchaTokenProvider).isEmpty) {
      setState(() => _showError(captchaRequiredMessage, _LoginField.contact));
      return;
    }
    if (hosted && _isStagingTestMailbox(config, email)) {
      // Other staging test mailboxes sign in with the test code, not an email.
      _deliveryNote = 'Test account. Enter the test code. No email was sent.';
      setState(() => _showError(null, _LoginField.contact));
      _startCooldown();
      return;
    }
    if (hosted) {
      setState(() {
        _busy = true;
        _deliveryNote = null;
        _showError(null, _LoginField.contact);
      });
      final error = await ref
          .read(sessionProvider.notifier)
          .requestEmailCode(_contact.text);
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _showError(error, _LoginField.contact);
      });
      if (error == null) {
        _startCooldown();
        _snack('We sent a sign-in link to your email');
      } else {
        _snack(error);
      }
      return;
    }
    if (!config.allowsDevOtp) {
      setState(() {
        _showError(
          'OTP delivery is not configured for production builds. No code was sent.',
          _LoginField.contact,
        );
      });
      return;
    }
    setState(() => _showError(null, _LoginField.contact));
    _startCooldown();
  }

  Future<void> _requestPhone(
    AuthContactReading reading, {
    required PhoneOtpChannel channel,
  }) async {
    final phone = reading.phoneE164;
    if (phone == null) {
      setState(
        () => _showError(indianMobileInvalidMessage, _LoginField.contact),
      );
      return;
    }
    final config = ref.read(appConfigProvider);
    if (config.demoLogin && isDemoLoginContact(phone)) {
      const note =
          'Demo login. Enter 123456. No text was sent, and there is no wait.';
      setState(() {
        _phoneChannel = channel;
        _busy = false;
        _demoChoice = false;
        _codeSent = true;
        _deliveryNote = note;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    if (config.demoLogin && demoPersonaForContact(phone) != null) {
      const note =
          'Demo account. Enter 123456. No text was sent, and there is no wait.';
      setState(() {
        _phoneChannel = channel;
        _busy = false;
        _demoChoice = false;
        _codeSent = true;
        _deliveryNote = note;
        _showError(null, _LoginField.contact);
      });
      return;
    }
    final hosted =
        config.usesHostedPhoneOtp && !ref.read(forceDemoModeProvider);
    final stagingTest = config.phoneTestCode(phone) != null;
    setState(() {
      _phoneChannel = channel;
      _busy = true;
      _deliveryNote = null;
      _showError(null, _LoginField.contact);
    });
    final error = await ref
        .read(sessionProvider.notifier)
        .requestPhoneCode(phone, link: false, channel: channel);
    if (!mounted) {
      return;
    }
    if (error == null && stagingTest) {
      const note =
          'Test number. Enter the test code. No text message was sent.';
      setState(() {
        _busy = false;
        _deliveryNote = note;
        _showError(null, _LoginField.contact);
      });
      _startCooldown();
      return;
    }
    final sent =
        error == null && hosted && ref.read(authProviderSettingsProvider).phone;
    if (error == null && !sent) {
      setState(() {
        _busy = false;
        _deliveryNote = null;
        _showError(phoneCodesUnavailableMessage, _LoginField.contact);
      });
      _snack(phoneCodesUnavailableMessage);
      return;
    }
    final shown = error == null
        ? null
        : channel == PhoneOtpChannel.whatsapp
        ? whatsappSendFailure(error)
        : error;
    setState(() {
      _busy = false;
      _deliveryNote = null;
      _showError(shown, _LoginField.contact);
    });
    if (error == null) {
      _startCooldown();
    } else {
      _snack(shown ?? error);
    }
  }

  Future<void> _passwordAuth(bool createAccount) async {
    setState(() {
      _busy = true;
      _confirmed = false;
      _showError(null, _LoginField.password);
    });
    _confirmHold.hold();
    final error = await ref
        .read(sessionProvider.notifier)
        .signInWithStagingPassword(
          contact: _contact.text,
          password: _password.text,
          createAccount: createAccount,
        );
    if (!mounted) {
      return;
    }
    _applySignInResult(error, _LoginField.password);
  }

  Future<void> _createProfile() async {
    ref
        .read(hostIntentProvider.notifier)
        .remember(RoutePaths.hostProfile, afterProfile: RoutePaths.home);
    ref.read(flatmateReturnProvider.notifier).setPath(flatmateProfileNext);
    if (_contact.text.trim().isEmpty || _code.text.trim().isEmpty) {
      setState(() {
        _intentNote =
            'Sign in with your email and the 6-digit code. Your host profile opens next.';
      });
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            homiziText(context, 'Sign in, then your flatmate profile opens.'),
          ),
        ),
      );
      return;
    }
    await _verify();
  }

  bool _demoContact() {
    return ref.read(appConfigProvider).demoLogin &&
        isDemoLoginContact(_contact.text);
  }

  String _autoVerified = '';

  /// Submits once all six digits are in, as other apps do. A changed code
  /// submits again; the same code does not resubmit on its own.
  void _autoVerify() {
    final code = _code.text.trim();
    if (code.length != 6 || _busy || code == _autoVerified) {
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      return;
    }
    _autoVerified = code;
    unawaited(_verify());
  }

  bool _verifyInFlight = false;
  String _acceptedCode = '';

  /// One sign-in at a time. The sixth digit submits on its own, so a tap on
  /// Verify right after it must not sign in twice.
  Future<void> _verify() async {
    final code = _code.text.trim();
    if (_verifyInFlight || (code.isNotEmpty && code == _acceptedCode)) {
      return;
    }
    _verifyInFlight = true;
    try {
      await _verifyOnce();
      // A code that went through without an error is not sent again.
      if (mounted && _error == null) {
        _acceptedCode = code;
      }
    } finally {
      _verifyInFlight = false;
    }
  }

  Future<void> _verifyOnce() async {
    if (_demoContact()) {
      if (_code.text.trim() != demoLoginCode) {
        setState(
          () => _showError(
            'That code is not valid. The demo code is 123456.',
            _LoginField.code,
          ),
        );
        return;
      }
      final previous = await ref.read(demoLoginStoreProvider).read();
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _verifying = false;
        _demoChoice = true;
        _demoPrevious = previous;
        _showError(null, _LoginField.code);
      });
      return;
    }
    if (_attempts.blocked) {
      setState(() => _showError(retryCapMessage, _LoginField.code));
      _snack(retryCapMessage);
      return;
    }
    final signingUp = _panel == _AuthPanel.signup;
    setState(() {
      _busy = true;
      _verifying = true;
      _confirmed = false;
      _showError(null, _LoginField.code);
    });
    _confirmHold.hold();
    final reading = readAuthContact(_contact.text);
    final error = reading.isPhone
        ? await ref
              .read(sessionProvider.notifier)
              .verifyPhoneCode(
                raw: _contact.text,
                code: _code.text,
                link: false,
              )
        : await ref
              .read(sessionProvider.notifier)
              .signIn(contact: _contact.text, code: _code.text);
    if (!mounted) {
      return;
    }
    if (error == null && signingUp) {
      await _saveSignupProfile();
    }
    if (!mounted) {
      return;
    }
    _applySignInResult(error, _LoginField.code);
  }

  Future<void> _saveSignupProfile() async {
    final name = _name.text.trim();
    if (name.length >= 2) {
      try {
        final gateway = ref.read(accountGatewayProvider);
        final current = await gateway.loadTenantProfile();
        await gateway.saveTenantProfile(current.copyWith(displayName: name));
      } on AccountFailure {
        // The session is already open. The profile can take the name later.
      }
    }
    final role = _signupRole;
    if (role != null && isHomiziRoleWire(role)) {
      await ref.read(sessionProvider.notifier).selectPrimaryRole(role);
    }
  }

  void _applySignInResult(String? error, _LoginField field) {
    _verifying = false;
    if (error != null) {
      final lower = error.toLowerCase();
      if (!_demoContact() &&
          (lower.contains('incorrect') || lower.contains('expired'))) {
        _attempts.recordFailure();
      }
      final shown = _attempts.blocked ? retryCapMessage : error;
      _releaseHold();
      setState(() {
        _busy = false;
        _showError(shown, field);
      });
      _snack(shown);
      return;
    }
    setState(() {
      _busy = false;
      _confirmed = true;
      _confirmedContact = _contact.text.trim();
    });
  }

  Future<void> _continueInDemo() async {
    setState(() {
      _busy = true;
      _confirmed = false;
      _showError(null, _LoginField.code);
    });
    _confirmHold.hold();
    await ref.read(sessionProvider.notifier).enterForcedDemo();
    if (!mounted) {
      return;
    }
    final phase = ref.read(sessionProvider).phase;
    final signedIn =
        phase == SessionPhase.needsRole || phase == SessionPhase.ready;
    if (!signedIn) {
      _releaseHold();
      setState(() {
        _busy = false;
        _showError(
          'Demo mode did not start. Try again from this screen.',
          _LoginField.code,
        );
      });
      return;
    }
    setState(() {
      _busy = false;
      _confirmed = true;
      _confirmedContact = ref.read(sessionProvider).contact;
    });
  }

  void _showError(String? error, _LoginField action) {
    final friendly = error == null ? null : friendlyAuthCopy(error);
    _error = friendly;
    _errorField = friendly == null ? null : _fieldFor(friendly, action);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final demo = ref.watch(forceDemoModeProvider);
    final hosted = config.usesHostedEmailOtp && !demo;
    final showPassword = hosted && config.allowsStagingPassword;
    final stagingTools = showStagingTools(config);
    final onContact = _errorField == _LoginField.contact;
    final onCode = _errorField == _LoginField.code;
    final onPassword = _errorField == _LoginField.password && showPassword;
    final onName = _errorField == _LoginField.name;
    final tied = onContact || onCode || onPassword || onName;
    String? fieldError(_LoginField field) {
      if (_error == null) {
        return null;
      }
      final selected = switch (field) {
        _LoginField.contact => onContact,
        _LoginField.code => onCode,
        _LoginField.password => onPassword,
        _LoginField.name => onName,
      };
      if (!selected) {
        return null;
      }
      return homiziText(context, _error!);
    }

    final creating = _panel == _AuthPanel.signup;
    final reading = readAuthContact(_contact.text);
    final showHero = !_codeSent && !_confirmed && !_demoChoice;
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: HomiziColors.soft,
        body: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: HomiziBackButton(onPressed: _onBack),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (current, previous) =>
                            current ?? const SizedBox.shrink(),
                        child: _confirmed
                            ? _LeaveToRole(contact: _confirmedContact)
                            : SingleChildScrollView(
                                key: ValueKey(
                                  _codeSent ? 'auth-otp' : 'auth-form',
                                ),
                                controller: _scroll,
                                padding: const EdgeInsets.only(bottom: 156),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (showHero && !_codeSent)
                                      _LoginHero(
                                        onLongPress: stagingTools
                                            ? () => setState(
                                                () => _stagingOpen = true,
                                              )
                                            : null,
                                      )
                                    else if (!_codeSent)
                                      _BrandLockup(
                                        onLongPress: stagingTools
                                            ? () => setState(
                                                () => _stagingOpen = true,
                                              )
                                            : null,
                                      ),
                                    if (showHero && !_codeSent) ...[
                                      const SizedBox(height: 16),
                                      const _TrustChips(),
                                    ],
                                    const SizedBox(height: 20),
                                    if (_codeSent)
                                      const SizedBox.shrink()
                                    else
                                      GestureDetector(
                                        key: creating
                                            ? null
                                            : const Key('auth-open-login'),
                                        onTap: () => _open(_AuthPanel.login),
                                        child: Text(
                                          homiziText(
                                            context,
                                            creating
                                                ? 'Create account'
                                                : 'Sign in',
                                          ),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 28,
                                            fontWeight: FontWeight.w800,
                                            color: HomiziColors.ink,
                                          ),
                                        ),
                                      ),
                                    if (!_codeSent &&
                                        (!showHero || creating)) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        homiziText(
                                          context,
                                          creating
                                              ? 'One field. We send a code to confirm it is you.'
                                              : 'Verified homes and flatmates, matched to how you live',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: HomiziColors.inkSoft,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 20),
                                    AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 240,
                                      ),
                                      layoutBuilder: (current, previous) =>
                                          current ?? const SizedBox.shrink(),
                                      child: _demoChoice
                                          ? _demoChoiceCard()
                                          : _codeSent
                                          ? _otpCard(
                                              reading: reading,
                                              hosted: hosted,
                                              fieldError: fieldError,
                                            )
                                          : _entryCard(
                                              reading: reading,
                                              config: config,
                                              fieldError: fieldError,
                                            ),
                                    ),
                                    if (_error != null &&
                                        !onPassword &&
                                        (!tied || (!_codeSent && onCode))) ...[
                                      const SizedBox(height: 12),
                                      LiveNotice(
                                        key: const Key('login-error'),
                                        message: homiziText(context, _error!),
                                        isError: true,
                                      ),
                                    ] else if (_error != null && !onPassword)
                                      LiveLabel(
                                        key: const Key('login-error'),
                                        message: homiziText(context, _error!),
                                      ),
                                    if (!_codeSent) ...[
                                      const SizedBox(height: 8),
                                      creating
                                          ? TextButton(
                                              key: const Key('auth-open-login'),
                                              onPressed: () =>
                                                  _open(_AuthPanel.login),
                                              child: Text(
                                                homiziText(
                                                  context,
                                                  'Already on HOMIZI? Sign in',
                                                ),
                                                style: const TextStyle(
                                                  color: HomiziColors.ink,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            )
                                          : TextButton(
                                              key: const Key(
                                                'auth-open-signup',
                                              ),
                                              onPressed: () =>
                                                  _open(_AuthPanel.signup),
                                              child: Text(
                                                homiziText(
                                                  context,
                                                  'New to HOMIZI? Create account',
                                                ),
                                                style: const TextStyle(
                                                  color: HomiziColors.ink,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                      const SizedBox(height: 4),
                                    ],
                                    if (ref.watch(tenantIntentProvider) ==
                                        TenantIntent.profile) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        key: const Key(
                                          'tenant-profile-signin-prompt',
                                        ),
                                        homiziText(
                                          context,
                                          'Sign in to create your tenant profile.',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: HomiziColors.inkSoft,
                                        ),
                                      ),
                                    ],
                                    if (stagingTools) ...[
                                      const SizedBox(height: 8),
                                      Center(
                                        child: TextButton(
                                          key: const Key('staging-tools-link'),
                                          onPressed: () => setState(
                                            () => _stagingOpen = !_stagingOpen,
                                          ),
                                          child: Text(
                                            homiziText(
                                              context,
                                              config.environment ==
                                                      AppEnvironment.staging
                                                  ? 'Staging tools'
                                                  : 'Development tools',
                                            ),
                                            style: const TextStyle(
                                              color: HomiziColors.muted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_stagingOpen)
                                        _stagingPanel(
                                          config: config,
                                          demo: demo,
                                          showPassword: showPassword,
                                          fieldError: fieldError,
                                          passwordLive: onPassword
                                              ? _error
                                              : null,
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_verifying && !_confirmed)
              const Positioned.fill(child: OtpVerifyingVeil()),
          ],
        ),
      ),
    );
  }

  String _sendLabel(AuthContactReading reading) {
    return switch (reading.mode) {
      AuthContactMode.phone => 'Get code',
      AuthContactMode.email => 'Get code',
      AuthContactMode.unknown => 'Get code',
    };
  }

  Widget _whatsAppSendButton({
    required Key buttonKey,
    required String label,
    required VoidCallback? onPressed,
    required bool spinning,
  }) {
    return _GradientButton(
      buttonKey: buttonKey,
      onPressed: onPressed,
      child: spinning
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HomiziColors.ink,
              ),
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
                  ),
                ),
              ],
            ),
    );
  }

  Widget _smsSendButton({
    required Key buttonKey,
    required VoidCallback? onPressed,
  }) {
    return OutlinedButton(
      key: buttonKey,
      style: OutlinedButton.styleFrom(
        foregroundColor: HomiziColors.ink,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: HomiziColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onPressed,
      child: Text(homiziText(context, 'Send by SMS instead')),
    );
  }

  Widget _entryCard({
    required AuthContactReading reading,
    required AppConfig config,
    required String? Function(_LoginField field) fieldError,
  }) {
    return _AuthCard(
      key: const ValueKey('auth-entry-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('contact-field'),
            controller: _contact,
            focusNode: _contactFocus,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            style: const TextStyle(color: HomiziColors.ink),
            decoration: homiziFieldDecoration(
              labelText: homiziText(
                context,
                reading.isPhone
                    ? 'Your mobile number'
                    : 'Email or mobile number',
              ),
              hintText: reading.isPhone
                  ? homiziText(context, '98765 43210')
                  : homiziText(context, 'meera.nair@homizi.in'),
              errorText: fieldError(_LoginField.contact),
              prefixIcon: _PhonePrefix(show: !reading.isEmail),
              prefixIconConstraints: BoxConstraints(
                minWidth: reading.isPhone ? 72 : 12,
                minHeight: 32,
              ),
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
          const SizedBox(height: 16),
          if (reading.isPhone && phoneWhatsappOtp) ...[
            _whatsAppSendButton(
              buttonKey: const Key('send-code'),
              label: 'Get code',
              spinning: _busy && _phoneChannel == PhoneOtpChannel.whatsapp,
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _requestPhone(
                        // Read the field now, not the text from the last build.
                        readAuthContact(_contact.text),
                        channel: PhoneOtpChannel.whatsapp,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            _smsSendButton(
              buttonKey: const Key('send-code-sms'),
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _requestPhone(
                        // Read the field now, not the text from the last build.
                        readAuthContact(_contact.text),
                        channel: PhoneOtpChannel.sms,
                      ),
                    ),
            ),
          ] else if (reading.isPhone)
            _GradientButton(
              buttonKey: const Key('send-code'),
              onPressed: _busy
                  ? null
                  : () => unawaited(
                      _requestPhone(
                        // Read the field now, not the text from the last build.
                        readAuthContact(_contact.text),
                        channel: PhoneOtpChannel.sms,
                      ),
                    ),
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: HomiziColors.ink,
                      ),
                    )
                  : Text(homiziText(context, 'Get code')),
            )
          else
            _GradientButton(
              buttonKey: const Key('send-code'),
              onPressed: _busy ? null : () => unawaited(_requestCode()),
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: HomiziColors.ink,
                      ),
                    )
                  : Text(homiziText(context, _sendLabel(reading))),
            ),
          const SizedBox(height: 10),
          const _LegalLine(),
        ],
      ),
    );
  }

  Future<void> _pickDemo(bool fresh) async {
    setState(() {
      _busy = true;
      _showError(null, _LoginField.code);
    });
    _confirmHold.hold();
    final error = await ref
        .read(sessionProvider.notifier)
        .signInTestingDemo(fresh: fresh, enteredAs: _contact.text);
    if (!mounted) {
      return;
    }
    _applySignInResult(error, _LoginField.code);
  }

  Widget _demoChoiceCard() {
    final saved = _demoPrevious;
    final savedName = saved?.displayName?.trim() ?? '';
    return _AuthCard(
      key: const ValueKey('demo-login-choice'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Demo profile',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Continue the last demo profile, or start onboarding as a new person. The same email and phone can be used again.',
            style: TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('demo-continue-profile'),
            style: FilledButton.styleFrom(
              backgroundColor: HomiziColors.primary,
              foregroundColor: HomiziColors.white,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy || saved == null
                ? null
                : () => unawaited(_pickDemo(false)),
            icon: const Icon(Icons.person_outline),
            label: Text(
              saved == null
                  ? 'Continue previous profile'
                  : savedName.isEmpty
                  ? 'Continue previous profile'
                  : 'Continue previous profile · $savedName',
            ),
          ),
          if (saved == null) ...[
            const SizedBox(height: 6),
            const Text(
              'No previous demo profile on this device yet.',
              style: TextStyle(color: HomiziColors.inkSoft, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('demo-new-profile'),
            style: OutlinedButton.styleFrom(
              foregroundColor: HomiziColors.ink,
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: HomiziColors.logoOrange),
            ),
            onPressed: _busy ? null : () => unawaited(_pickDemo(true)),
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Create new profile'),
          ),
        ],
      ),
    );
  }

  Widget _otpCard({
    required AuthContactReading reading,
    required bool hosted,
    required String? Function(_LoginField field) fieldError,
  }) {
    final phone = reading.isPhone;
    return _AuthCard(
      key: const ValueKey('auth-otp-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (phone)
            const Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 56,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: HomiziColors.cautionWash,
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Icon(
                    Icons.phone_iphone,
                    color: HomiziColors.primary,
                    size: 28,
                  ),
                ),
              ),
            )
          else
            const Center(child: OtpHeroBadge(size: 72)),
          const SizedBox(height: 14),
          Text(
            homiziText(
              context,
              phone ? 'Enter the 6-digit code' : 'Enter the email code',
            ),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              fontSize: 24,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: HomiziColors.muted, fontSize: 15),
              children: [
                TextSpan(
                  text: phone ? 'We sent it by SMS to ' : 'We sent it to ',
                ),
                TextSpan(
                  text: _contact.text.trim(),
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(text: '. '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const Key('otp-change-number'),
                    onTap: _onBack,
                    child: Text(
<<<<<<< HEAD
                      phone ? 'Change number' : 'Change email',
=======
                      homiziText(
                        context,
                        phone ? 'Change number' : 'Change email',
                      ),
>>>>>>> f81d62f (HOM-66: email OTP sign-up starts on Create account, email-aware code screen, clear mailer errors)
                      style: const TextStyle(
                        color: HomiziColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_deliveryNote != null) ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, _deliveryNote!),
              key: const Key('login-delivery-note'),
              style: const TextStyle(color: HomiziColors.ink, height: 1.35),
            ),
          ],
          const SizedBox(height: 16),
          OtpCodeField(
            controller: _code,
            showBoxes: true,
            autofocus: true,
            errorText: fieldError(_LoginField.code),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.lock_outline,
                size: 16,
                color: HomiziColors.inkSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    phone
                        ? 'We never show your number to other people.'
                        : 'We never show your email to other people.',
                  ),
                  style: const TextStyle(
                    color: HomiziColors.inkSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _GradientButton(
            buttonKey: const Key('verify-code'),
            onPressed: _busy ? null : () => unawaited(_verify()),
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: HomiziColors.onPrimary,
                    ),
                  )
                : Text(homiziText(context, 'Verify and continue')),
          ),
          const SizedBox(height: 10),
          const _LegalLine(),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('send-code'),
            onPressed: !_resend.canResend || _busy
                ? null
                : () => unawaited(_requestCode()),
            child: Text(
              homiziText(
                context,
                !_resend.canResend
                    ? 'Resend in ${otpClock(_resend.remaining)}'
                    : phone &&
                          phoneWhatsappOtp &&
                          _phoneChannel == PhoneOtpChannel.whatsapp
                    ? 'Resend on WhatsApp'
                    : phone
                    ? 'Resend by SMS'
                    : 'Resend code',
              ),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          if (phone &&
              phoneWhatsappOtp &&
              _phoneChannel == PhoneOtpChannel.whatsapp) ...[
            const SizedBox(height: 8),
            _smsSendButton(
              buttonKey: const Key('send-code-sms'),
              onPressed: !_resend.canResend || _busy
                  ? null
                  : () => unawaited(
                      _requestPhone(
                        // Read the field now, not the text from the last build.
                        readAuthContact(_contact.text),
                        channel: PhoneOtpChannel.sms,
                      ),
                    ),
            ),
          ] else if (phone && phoneWhatsappOtp) ...[
            const SizedBox(height: 8),
            _whatsAppSendButton(
              buttonKey: const Key('send-code-whatsapp'),
              label: 'Send code on WhatsApp',
              spinning: false,
              onPressed: !_resend.canResend || _busy
                  ? null
                  : () => unawaited(
                      _requestPhone(
                        // Read the field now, not the text from the last build.
                        readAuthContact(_contact.text),
                        channel: PhoneOtpChannel.whatsapp,
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stagingPanel({
    required AppConfig config,
    required bool demo,
    required bool showPassword,
    required String? Function(_LoginField field) fieldError,
    required String? passwordLive,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.soft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomiziColors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (config.connectsToSupabase)
                TextButton(
                  key: Key(demo ? 'use-staging-sign-in' : 'use-demo-mode'),
                  onPressed: _busy
                      ? null
                      : () {
                          ref
                              .read(forceDemoModeProvider.notifier)
                              .setEnabled(!demo);
                          setState(() => _showError(null, _LoginField.contact));
                        },
                  child: Text(
                    homiziText(
                      context,
                      demo ? 'Use staging sign-in' : 'Use demo mode',
                    ),
                  ),
                ),
              OutlinedButton(
                key: const Key('create-profile'),
                onPressed: _busy ? null : () => unawaited(_createProfile()),
                child: Text(homiziText(context, 'Create profile')),
              ),
              if (_intentNote != null) ...[
                const SizedBox(height: 12),
                LiveNotice(
                  key: const Key('create-profile-note'),
                  message: homiziText(context, _intentNote!),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('broker-create-profile'),
                  onPressed: () => context.go(brokerProfileSignInLocation()),
                  child: Text(homiziText(context, 'Create broker profile')),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('login-pick-role'),
                  onPressed: () => context.go(RoutePaths.role),
                  child: Text(homiziText(context, 'Pick a role')),
                ),
              ),
              if (showPassword) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('password-field'),
                  controller: _password,
                  obscureText: true,
                  style: const TextStyle(color: HomiziColors.ink),
                  decoration: homiziFieldDecoration(
                    labelText: homiziText(context, 'Password'),
                    helperText: homiziText(
                      context,
                      'At least 8 characters. The password is not logged.',
                    ),
                    errorText: fieldError(_LoginField.password),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('password-sign-in'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_passwordAuth(false)),
                  child: Text(homiziText(context, 'Sign in with password')),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('password-sign-up'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_passwordAuth(true)),
                  child: Text(
                    homiziText(context, 'Create account with password'),
                  ),
                ),
              ],
              if (passwordLive != null)
                LiveLabel(
                  key: const Key('login-error'),
                  message: homiziText(context, passwordLive),
                ),
              if (config.allowsDevOtp && !config.usesHostedEmailOtp) ...[
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    'Development code: ${AppConfig.devOtp}. Dev and staging only.',
                  ),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
              if (_error != null && config.connectsToSupabase) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('continue-demo-mode'),
                  onPressed: _busy ? null : () => unawaited(_continueInDemo()),
                  child: Text(homiziText(context, 'Continue in demo mode')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo header for the sign-in and create-account panels.
class _LoginHero extends StatelessWidget {
  const _LoginHero({this.onLongPress});

  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('login-hero'),
      onLongPress: onLongPress,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: SizedBox(
          height: 220,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/photos/living_04.webp',
                fit: BoxFit.cover,
                semanticLabel: homiziText(
                  context,
                  'A bright, furnished living room',
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      HomiziColors.clear,
                      HomiziColors.shadowNight,
                      HomiziColors.heroScrim,
                    ],
                    stops: [0.25, 0.65, 1],
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HOMIZI',
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: HomiziColors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      homiziText(
                        context,
                        'Verified homes and flatmates, matched to how you live',
                      ),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two plain promises shown under the sign-in title.
class _TrustChips extends StatelessWidget {
  const _TrustChips();

  @override
  Widget build(BuildContext context) {
    Widget chip(IconData icon, String text, Color fg, Color bg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              homiziText(context, text),
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return Wrap(
      key: const Key('login-trust'),
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(
          Icons.verified_user_outlined,
          'Every owner verified',
          HomiziColors.success,
          HomiziColors.successWash,
        ),
        chip(
          Icons.lock_outline,
          'Number stays private',
          HomiziColors.roommate,
          HomiziColors.roommateWash,
        ),
      ],
    );
  }
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup({this.onLongPress});

  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: HomiziColors.accentWash,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: const HomiziSquareMark(
              size: 40,
              color: HomiziColors.logoOrange,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'HOMIZI',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: HomiziColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: HomiziColors.line),
        boxShadow: const [
          BoxShadow(
            color: HomiziColors.shadow,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _PhonePrefix extends StatelessWidget {
  const _PhonePrefix({required this.show});

  final bool show;

  @override
  Widget build(BuildContext context) {
    if (!show) {
      return const SizedBox(key: Key('auth-prefix-empty'), width: 8);
    }
    return const Padding(
      key: Key('auth-phone-prefix'),
      padding: EdgeInsets.only(left: 10, right: 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.accentWash,
          borderRadius: BorderRadius.all(Radius.circular(999)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            '+91',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalLine extends StatelessWidget {
  const _LegalLine();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: HomiziColors.muted);
    final link = style?.copyWith(
      color: HomiziColors.ink,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
    );
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          const TextSpan(text: "By continuing you agree to Homizi's "),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              key: const Key('auth-terms'),
              onTap: () {
                showHomiziToast(context, 'Opening Terms and Privacy Policy');
                context.push(RoutePaths.terms);
              },
              child: Text('Terms', style: link),
            ),
          ),
          const TextSpan(text: ' and '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              key: const Key('auth-privacy'),
              onTap: () {
                showHomiziToast(context, 'Opening Privacy Policy');
                context.push(RoutePaths.privacy);
              },
              child: Text('Privacy', style: link),
            ),
          ),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.buttonKey,
    required this.onPressed,
    required this.child,
  });

  final Key buttonKey;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return PressScale(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FilledButton(
              key: buttonKey,
              style: FilledButton.styleFrom(
                backgroundColor: enabled
                    ? HomiziColors.primary
                    : HomiziColors.accentDisabled,
                disabledBackgroundColor: HomiziColors.accentDisabled,
                foregroundColor: HomiziColors.onPrimary,
                disabledForegroundColor: HomiziColors.onPrimary,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: onPressed,
              child: child,
            ),
            const Positioned.fill(
              child: IgnorePointer(child: HandoffButtonShine()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Leaves the code screen once this account's saved profile is known.
///
/// A finished profile goes to Home, or to the page they were opening.
/// A new account opens the role page. A saved role skips that page.
class _LeaveToRole extends ConsumerStatefulWidget {
  const _LeaveToRole({required this.contact});

  final String contact;

  @override
  ConsumerState<_LeaveToRole> createState() => _LeaveToRoleState();
}

class _LeaveToRoleState extends ConsumerState<_LeaveToRole> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_leave());
    });
  }

  Future<void> _leave() async {
    if (!mounted) {
      return;
    }
    if (ref.read(registrationGateProvider).isLoading) {
      try {
        await ref.read(registrationGateProvider.future);
      } on Object {
        // The session role still decides. A failed read is not a new account.
      }
    }
    if (!mounted) {
      return;
    }
    ref.read(loginConfirmHoldProvider.notifier).release();
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final session = ref.read(sessionProvider);
    final needs = ref.read(registrationGateProvider).asData?.value == true;
    if (!needs && isHomiziRoleWire(session.homiziWire)) {
      final target =
          signInResumeTarget(router.state.uri.queryParameters['redirect']) ??
          signInResumeTarget(ref.read(signInReturnPathProvider)) ??
          hostResumePath(router.state.uri.queryParameters['next']);
      if (target != null) {
        ref.read(signInReturnPathProvider.notifier).clear();
        router.go(target);
        return;
      }
      ref.read(registrationHomePassProvider.notifier).allow();
      router.go(RoutePaths.home);
      return;
    }
    router.go(RoutePaths.registerFinish);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.contact,
      child: const SizedBox(key: Key('signup-confirmed')),
    );
  }
}

enum _LoginField { contact, code, password, name }

/// Ties a sign-in sentence to the field it describes.
/// A message about the session or the build stays off the fields.
_LoginField? _fieldFor(String error, _LoginField action) {
  final lower = error.toLowerCase();
  if (lower.contains('your name')) {
    return _LoginField.name;
  }
  if (lower.contains('password')) {
    return _LoginField.password;
  }
  if (lower.contains('too many') ||
      lower.contains('connection dropped') ||
      lower.contains('did not work') ||
      lower.contains('not available yet') ||
      lower.contains('rate limit')) {
    return null;
  }
  if (lower.contains('6-digit') ||
      lower.contains('6 digits') ||
      lower.contains('that code') ||
      lower.contains('the code shown') ||
      lower.contains('check the email and code')) {
    return _LoginField.code;
  }
  if (lower.contains('email or') ||
      lower.contains('email address') ||
      lower.startsWith('email ') ||
      lower.contains('mobile') ||
      lower.contains('phone sms')) {
    return _LoginField.contact;
  }
  if (lower.contains('terms and privacy') ||
      lower.contains('not configured') ||
      lower.contains('redirect') ||
      lower.contains('disabled') ||
      lower.contains('session expired') ||
      lower.contains('sign in again') ||
      lower.contains('sign-in failed')) {
    return null;
  }
  return action;
}
