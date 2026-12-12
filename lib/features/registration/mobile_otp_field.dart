import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/auth/auth_provider_settings.dart';
import 'package:homizi/features/auth/contact_otp_screen.dart';
import 'package:homizi/features/auth/otp/indian_phone.dart';
import 'package:homizi/features/auth/otp/phone_otp_channel.dart';
import 'package:homizi/features/session/session_controller.dart';

/// Where the "Your mobile" step stands for the number the person typed.
enum MobileOtpState {
  /// Not a 10-digit Indian mobile yet. No code can be asked for.
  invalid,

  /// This exact number is confirmed on the signed-in account.
  verified,

  /// A code can be sent by SMS (and WhatsApp when that channel is on).
  ready,

  /// The project has phone codes off. The number is saved unverified.
  off,
}

/// Pure decision for the mobile step, kept apart from the widget for tests.
///
/// [typed] is only what the person entered. Nothing is prefilled.
MobileOtpState mobileOtpState({
  required String typed,
  required bool phoneVerified,
  required String verifiedE164,
  required bool phoneCodesOn,
}) {
  final e164 = indianMobileE164(typed);
  if (e164 == null) {
    return MobileOtpState.invalid;
  }
  if (phoneVerified && verifiedE164.trim() == e164) {
    return MobileOtpState.verified;
  }
  return phoneCodesOn ? MobileOtpState.ready : MobileOtpState.off;
}

/// Two buttons under the registration mobile field: "Get code by SMS" and
/// "Get code on WhatsApp". Both open the existing 6-box OTP screen, which
/// sends the code straight away, links the number to this account, rate
/// limits resends and ends on its own confirmation.
class RegistrationMobileOtp extends ConsumerWidget {
  const RegistrationMobileOtp({required this.typed, super.key});

  /// Digits the person typed in the field above.
  final String typed;

  Future<void> _open(BuildContext context, PhoneOtpChannel channel) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ContactOtpScreen(
          link: true,
          initialContact: indianMobileNational(typed) ?? typed.trim(),
          sendOn: channel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final codesOn = ref.watch(authProviderSettingsProvider).phone;
    final state = mobileOtpState(
      typed: typed,
      phoneVerified: session.phoneVerified,
      verifiedE164: session.phoneE164,
      phoneCodesOn: codesOn,
    );
    if (state == MobileOtpState.verified) {
      return Padding(
        key: const Key('reg-mobile-verified'),
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            const Icon(Icons.verified, color: HomiziColors.success, size: 18),
            const SizedBox(width: 6),
            Text(
              homiziText(context, 'Mobile verified'),
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    if (state == MobileOtpState.off) {
      return Padding(
        key: const Key('reg-mobile-codes-off'),
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          homiziText(context, 'You can verify this number later in Profile.'),
          style: const TextStyle(color: HomiziColors.ink, fontSize: 12),
        ),
      );
    }
    final enabled = state == MobileOtpState.ready;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            key: const Key('reg-mobile-sms'),
            style: OutlinedButton.styleFrom(
              foregroundColor: HomiziColors.ink,
              side: const BorderSide(color: HomiziColors.logoOrange),
            ),
            onPressed: enabled
                ? () => _open(context, PhoneOtpChannel.sms)
                : null,
            icon: const Icon(Icons.sms_outlined, size: 18),
            label: Text(homiziText(context, 'Get code by SMS')),
          ),
          OutlinedButton.icon(
            key: const Key('reg-mobile-whatsapp'),
            style: OutlinedButton.styleFrom(
              foregroundColor: HomiziColors.ink,
              side: const BorderSide(color: HomiziColors.logoOrange),
            ),
            onPressed: enabled && phoneWhatsappOtp
                ? () => _open(context, PhoneOtpChannel.whatsapp)
                : null,
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: Text(
              homiziText(
                context,
                phoneWhatsappOtp
                    ? 'Get code on WhatsApp'
                    : 'WhatsApp code coming soon',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
