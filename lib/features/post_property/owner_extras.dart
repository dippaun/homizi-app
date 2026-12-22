import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/auth/otp/indian_phone_field.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/design/hz_wizard.dart';

class OwnerDocs {
  const OwnerDocs({this.pan = '', this.aadhaar = '', this.ownership = ''});

  final String pan;
  final String aadhaar;
  final String ownership;

  bool get any => pan.isNotEmpty || aadhaar.isNotEmpty || ownership.isNotEmpty;

  bool get hasId => aadhaar.isNotEmpty || pan.isNotEmpty;

  bool get ready => hasId && ownership.isNotEmpty;

  OwnerDocs copyWith({String? pan, String? aadhaar, String? ownership}) {
    return OwnerDocs(
      pan: pan ?? this.pan,
      aadhaar: aadhaar ?? this.aadhaar,
      ownership: ownership ?? this.ownership,
    );
  }
}

class OwnerDocsController extends Notifier<OwnerDocs> {
  @override
  OwnerDocs build() => const OwnerDocs();

  void set(OwnerDocs next) => state = next;
}

final ownerDocsProvider = NotifierProvider<OwnerDocsController, OwnerDocs>(
  OwnerDocsController.new,
);

final listingVerificationProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return RegistrationRepository.listingVerificationState();
});

/// Name, mobile, and email on the owner Basic Info stage. OTP reuses the
/// partner verification screen and the existing demo code.
class OwnerContactFields extends ConsumerStatefulWidget {
  const OwnerContactFields({super.key});

  @override
  ConsumerState<OwnerContactFields> createState() => _OwnerContactFieldsState();
}

class _OwnerContactFieldsState extends ConsumerState<OwnerContactFields> {
  late final TextEditingController _name;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  var _known = false;

  @override
  void initState() {
    super.initState();
    final contact = ref.read(postContactProvider);
    _name = TextEditingController(text: contact.fullName);
    _mobile = TextEditingController(text: contact.mobile);
    _email = TextEditingController(text: contact.email);
    _name.addListener(_sync);
    _mobile.addListener(_sync);
    _email.addListener(_sync);
    unawaited(_prefill());
  }

  Future<void> _prefill() async {
    final identity = await RegistrationRepository.ownIdentity();
    final contacts = await RegistrationRepository.ownContacts();
    if (!mounted) {
      return;
    }
    final savedName =
        [
              identity?['public_name'],
              identity?['first_name'],
              identity?['surname'],
            ]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty);
    final name = savedName.isEmpty
        ? ''
        : (identity?['public_name']?.toString().trim().isNotEmpty == true
              ? identity!['public_name'].toString().trim()
              : savedName.join(' '));
    final mobile = contacts?['mobile']?.toString().trim() ?? '';
    final email = contacts?['email']?.toString().trim() ?? '';
    if (_name.text.trim().isEmpty && name.length >= 2) {
      _name.text = name;
    }
    if (_mobile.text.trim().isEmpty && mobile.length >= 10) {
      _mobile.text = mobile;
    }
    if (_email.text.trim().isEmpty && email.contains('@')) {
      _email.text = email;
    }
    _sync();
    final ready =
        _name.text.trim().length >= 2 &&
        _mobile.text.replaceAll(RegExp(r'\D'), '').length >= 10 &&
        _email.text.contains('@');
    if (ready) {
      setState(() => _known = true);
    }
  }

  @override
  void dispose() {
    _name.removeListener(_sync);
    _mobile.removeListener(_sync);
    _email.removeListener(_sync);
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  void _sync() {
    ref
        .read(postContactProvider.notifier)
        .replace(
          ref
              .read(postContactProvider)
              .copyWith(
                fullName: _name.text.trim(),
                mobile: _mobile.text.trim(),
                email: _email.text.trim(),
              ),
        );
  }

  @override
  Widget build(BuildContext context) {
    if (_known) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Basic Info'),
          style: Hz.display.copyWith(fontSize: 27),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('post-full-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: postFieldDecoration(
            context,
            'Full Name',
            Icons.badge_outlined,
            hint: 'Meera Krishnan',
          ),
        ),
        const SizedBox(height: 12),
        IndianPhoneField(
          controller: _mobile,
          fieldKey: const Key('post-mobile'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('post-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: postFieldDecoration(
            context,
            'Email',
            Icons.mail_outline,
            hint: 'meera@example.com',
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Mobile and email codes. Used on verification, not on Basic Info.
class PostChannelOtp extends ConsumerStatefulWidget {
  const PostChannelOtp({super.key});

  @override
  ConsumerState<PostChannelOtp> createState() => _PostChannelOtpState();
}

class _PostChannelOtpState extends ConsumerState<PostChannelOtp> {
  String? _note;

  Future<void> _send(bool mobile) async {
    final saved = ref.read(postContactProvider);
    final contact = mobile ? saved.mobile.trim() : saved.email.trim();
    final error = await sendPostCode(ref, mobile: mobile, contact: contact);
    if (!mounted) {
      return;
    }
    if (error != null) {
      setState(() => _note = error);
      return;
    }
    // The code went out, so an earlier send error no longer applies.
    setState(() => _note = null);
    ref
        .read(postOtpTargetProvider.notifier)
        .set(
          PostOtpTarget(
            channel: mobile ? PostOtpChannel.mobile : PostOtpChannel.email,
            contact: contact,
          ),
        );
    await context.push<bool>(RoutePaths.postPartnerOtp);
    if (mounted) {
      setState(() => _note = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = ref.watch(postContactProvider);
    // A changed mobile or email makes the old send error stale.
    ref.listen(postContactProvider, (before, after) {
      if (_note != null &&
          (before?.mobile != after.mobile || before?.email != after.email)) {
        setState(() => _note = null);
      }
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HzFormLabel('Verify contact', trailing: 'Optional'),
        Text(
          homiziText(
            context,
            'Send a code to confirm this mobile or email. You can publish without it.',
          ),
          style: const TextStyle(color: Hz.muted, fontSize: 13, height: 1.35),
        ),
        const SizedBox(height: 12),
        _ChannelRow(
          buttonKey: const Key('post-send-mobile-otp'),
          art: 'scene_chat',
          title: 'Mobile',
          value: contact.mobile.trim(),
          done: contact.mobileVerified,
          label: contact.mobileVerified
              ? 'Mobile verified'
              : 'Send code to mobile',
          onTap: () => unawaited(_send(true)),
        ),
        const SizedBox(height: 10),
        _ChannelRow(
          buttonKey: const Key('post-send-email-otp'),
          art: 'scene_verified',
          title: 'Email',
          value: contact.email.trim(),
          done: contact.emailVerified,
          label: contact.emailVerified
              ? 'Email code sent'
              : 'Send code to email',
          onTap: () => unawaited(_send(false)),
        ),
        if (_note != null) ...[
          const SizedBox(height: 8),
          Text(
            homiziText(context, _note!),
            style: const TextStyle(color: Hz.danger, fontSize: 13),
          ),
        ],
      ],
    );
  }
}

/// One contact to confirm, as a canvas card: art, the channel and its value,
/// and a pill that sends the code (green once done).
class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.buttonKey,
    required this.art,
    required this.title,
    required this.value,
    required this.done,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final String art;
  final String title;
  final String value;
  final bool done;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16794A);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Hz.line),
      ),
      child: Row(
        children: [
          HzArt(art, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: Hz.display.copyWith(fontSize: 14.5),
                ),
                if (value.isNotEmpty)
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Material(
              color: done ? const Color(0xFFE6F4EC) : Hz.wash,
              borderRadius: BorderRadius.circular(99),
              child: InkWell(
                key: buttonKey,
                borderRadius: BorderRadius.circular(99),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        done ? Icons.verified : Icons.sms_outlined,
                        size: 15,
                        color: done ? green : Hz.accent,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          homiziText(context, label),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: done ? green : Hz.accent,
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
    );
  }
}

class OwnerVerifyPanel extends ConsumerWidget {
  const OwnerVerifyPanel({required this.onVerifyLater, super.key});

  final VoidCallback onVerifyLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      key: const Key('post-owner-verify'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Verification'),
          style: Hz.display.copyWith(fontSize: 27),
        ),
        const SizedBox(height: 12),
        const HzNote(
          'No ID or ownership document is needed. Tap Publish listing to go live.',
        ),
        const SizedBox(height: 16),
        const PostChannelOtp(),
        const SizedBox(height: 18),
        HzOutlineButton(
          buttonKey: const Key('post-verify-later'),
          label: 'Save as draft',
          onPressed: onVerifyLater,
        ),
      ],
    );
  }
}
