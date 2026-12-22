import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/auth/otp/otp_code_field.dart';
import 'package:homizi/features/auth/otp/otp_visuals.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch2.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';

class PostOtpScreen extends ConsumerStatefulWidget {
  const PostOtpScreen({super.key});

  @override
  ConsumerState<PostOtpScreen> createState() => _PostOtpScreenState();
}

class _PostOtpScreenState extends ConsumerState<PostOtpScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  var _seconds = 60;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(_onCodeEdited);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _seconds <= 0) {
        return;
      }
      setState(() => _seconds -= 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.removeListener(_onCodeEdited);
    _code.dispose();
    super.dispose();
  }

  var _seenCode = '';

  /// A new code typed in clears the last code's error. A cursor move does
  /// not.
  void _onCodeEdited() {
    if (_code.text == _seenCode) {
      return;
    }
    _seenCode = _code.text;
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  Future<void> _verify() async {
    final target = ref.read(postOtpTargetProvider);
    if (target == null) {
      setState(() => _error = 'Send a code from the previous page.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await verifyPostCode(
      ref,
      mobile: target.channel == PostOtpChannel.mobile,
      contact: target.contact,
      code: _code.text,
    );
    if (!mounted) {
      return;
    }
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    if (target.channel == PostOtpChannel.mobile) {
      ref.read(postContactProvider.notifier).markMobile(target.contact);
    } else {
      ref.read(postContactProvider.notifier).markEmail(target.contact);
    }
    context.pop(true);
  }

  Future<void> _resend() async {
    final target = ref.read(postOtpTargetProvider);
    if (target == null || _seconds > 0) {
      return;
    }
    final error = await sendPostCode(
      ref,
      mobile: target.channel == PostOtpChannel.mobile,
      contact: target.contact,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _error = error;
      if (error == null) {
        _seconds = 60;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(postOtpTargetProvider);
    final contact = ref.watch(postContactProvider);
    final demo = ref.watch(appConfigProvider).allowsDevOtp;
    final mobile = target?.channel != PostOtpChannel.email;
    final name = contact.fullName.trim();
    final shownContact = _maskContact(target?.contact ?? '');
    return Scaffold(
      key: const Key('post-otp-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                HzStepHeader(
                  onBack: () => HomiziBackButton.leave(context),
                  backKey: const Key('post-property-back'),
                  label: mobile ? 'Verify mobile' : 'Verify email',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    children: [
                      const _OtpArt(),
                      const SizedBox(height: 18),
                      HzHeadline(
                        plain: 'Verify your',
                        italic: mobile ? 'mobile' : 'email',
                        center: true,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        homiziText(
                          context,
                          target == null
                              ? 'Go back and send a code first.'
                              : 'Enter the 6-digit code we sent to',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          color: Hz.muted,
                        ),
                      ),
                      if (shownContact != null) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: _ContactPill(
                            name: name,
                            contact: shownContact,
                            onChange: () => HomiziBackButton.leave(context),
                          ),
                        ),
                      ],
                      if (demo) ...[
                        const SizedBox(height: 10),
                        Text(
                          homiziText(
                            context,
                            'Demo code ${AppConfig.devOtp}. No new SMS provider '
                            'is used.',
                          ),
                          key: const Key('post-otp-demo'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: Hz.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      OtpCodeField(
                        controller: _code,
                        showBoxes: true,
                        fieldKey: const Key('post-otp-field'),
                        errorText: _error,
                      ),
                      const SizedBox(height: 4),
                      OtpResendLine(
                        remaining: _seconds,
                        onResend: _resend,
                        resendKey: const Key('post-otp-resend'),
                      ),
                      const SizedBox(height: 14),
                      const HzNote(
                        'To protect tenants, we confirm it\'s really you before '
                        'every new listing.',
                        art: 'step_rules',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: HzSignupButton(
                    buttonKey: const Key('post-otp-verify'),
                    label: mobile ? 'Verify mobile' : 'Verify email',
                    busy: _busy,
                    onPressed: () => unawaited(_verify()),
                  ),
                ),
              ],
            ),
            if (_busy) const Positioned.fill(child: OtpVerifyingVeil()),
          ],
        ),
      ),
    );
  }
}

/// The verified-home picture inside a soft peach ring.
class _OtpArt extends StatelessWidget {
  const _OtpArt();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [Colors.white, Color(0xFFFFF0E8)],
          ),
          border: Border.all(color: const Color(0xFFF6C3AE), width: 1.5),
        ),
        alignment: Alignment.center,
        child: const HzArt('scene_verified', size: 140),
      ),
    );
  }
}

/// `+91 98•••• 3210` with a Change link back to the details page.
class _ContactPill extends StatelessWidget {
  const _ContactPill({
    required this.name,
    required this.contact,
    required this.onChange,
  });

  final String name;
  final String contact;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F2EE),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              name.isEmpty ? contact : '$name · $contact',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onChange,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                homiziText(context, 'Change'),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _maskContact(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  if (trimmed.contains('@')) {
    final at = trimmed.indexOf('@');
    if (at < 2) {
      return null;
    }
    return '${trimmed.substring(0, 2)}•••${trimmed.substring(at)}';
  }
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 10) {
    return null;
  }
  final local = digits.substring(digits.length - 10);
  return '+91 ${local.substring(0, 2)}•••• ${local.substring(6)}';
}
