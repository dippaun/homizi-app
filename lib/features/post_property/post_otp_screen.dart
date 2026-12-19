import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/auth/otp/otp_code_field.dart';
import 'package:homizi/features/auth/otp/otp_visuals.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/ui/kit/kit.dart';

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
    return HandoffScaffold(
      scaffoldKey: const Key('post-otp-screen'),
      bar: HandoffBar(
        title: 'Confirm it\'s you',
        onBack: () => HomiziBackButton.leave(context),
        backKey: const Key('post-property-back'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '2 of 4',
              style: handoffLabel.copyWith(fontWeight: FontWeight.w600),
            ),
            HandoffIconButton(
              buttonKey: const Key('post-property-home'),
              label: 'Home',
              icon: Icons.home_outlined,
              onPressed: () => context.go(RoutePaths.home),
            ),
          ],
        ),
      ),
      bottom: HandoffBottomBar(
        child: HandoffCta(
          buttonKey: const Key('post-otp-verify'),
          label: 'Confirm',
          busy: _busy,
          onPressed: _busy ? null : _verify,
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              if (name.isNotEmpty || shownContact != null)
                HandoffSection(
                  child: Row(
                    children: [
                      const IconTile(
                        icon: Icons.person_outline,
                        meaning: IconTileMeaning.people,
                        label: 'Profile',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (name.isNotEmpty)
                              Text(
                                name,
                                style: handoffBody.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            if (shownContact != null)
                              Text(shownContact, style: handoffLabel),
                          ],
                        ),
                      ),
                      const HandoffPill(
                        label: 'From profile',
                        tone: HandoffTone.success,
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'To protect tenants, we confirm it\'s really you before every new listing. Enter the code we just sent.',
                style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(
                  context,
                  mobile ? 'Verify mobile OTP' : 'Verify email OTP',
                ),
                style: handoffSectionTitle,
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(
                  context,
                  target == null
                      ? 'Go back and send a code first.'
                      : 'Enter the 6-digit code sent to ${target.contact}.',
                ),
                style: handoffLabel,
              ),
              if (demo) ...[
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    'Demo code ${AppConfig.devOtp}. No new SMS provider is used.',
                  ),
                  key: const Key('post-otp-demo'),
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              OtpCodeField(
                controller: _code,
                showBoxes: true,
                fieldKey: const Key('post-otp-field'),
                errorText: _error,
              ),
              const SizedBox(height: 12),
              OtpResendLine(
                remaining: _seconds,
                onResend: _resend,
                resendKey: const Key('post-otp-resend'),
              ),
            ],
          ),
          if (_busy) const Positioned.fill(child: OtpVerifyingVeil()),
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
