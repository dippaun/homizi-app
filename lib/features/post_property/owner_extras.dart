import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/auth/otp/indian_phone_field.dart';
import 'package:homizi/features/listings/photo_file_picker.dart';
import 'package:homizi/features/post_property/partner_application.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';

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
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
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
        Text(
          homiziText(context, 'Verify contact'),
          style: const TextStyle(
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          homiziText(
            context,
            'Send a code to confirm this mobile or email. You can publish without it.',
          ),
          style: const TextStyle(color: HomiziColors.inkSoft, height: 1.3),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('post-send-mobile-otp'),
            onPressed: () => unawaited(_send(true)),
            icon: Icon(
              contact.mobileVerified ? Icons.verified : Icons.sms_outlined,
              color: contact.mobileVerified
                  ? HomiziColors.success
                  : HomiziColors.logoOrange,
            ),
            label: Text(
              homiziText(
                context,
                contact.mobileVerified
                    ? 'Mobile verified'
                    : 'Send code to mobile',
              ),
              style: TextStyle(
                color: contact.mobileVerified
                    ? HomiziColors.success
                    : HomiziColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('post-send-email-otp'),
            onPressed: () => unawaited(_send(false)),
            icon: Icon(
              contact.emailVerified ? Icons.verified : Icons.sms_outlined,
              color: contact.emailVerified
                  ? HomiziColors.success
                  : HomiziColors.logoOrange,
            ),
            label: Text(
              homiziText(
                context,
                contact.emailVerified
                    ? 'Email code sent'
                    : 'Send code to email',
              ),
              style: TextStyle(
                color: contact.emailVerified
                    ? HomiziColors.success
                    : HomiziColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (_note != null)
          Text(
            homiziText(context, _note!),
            style: const TextStyle(color: HomiziColors.error),
          ),
      ],
    );
  }
}

class OwnerVerifyPanel extends ConsumerWidget {
  const OwnerVerifyPanel({required this.onVerifyLater, super.key});

  final VoidCallback onVerifyLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docs = ref.watch(ownerDocsProvider);
    final trial =
        ref.watch(listingVerificationProvider).value?['trial'] == true;
    return Column(
      key: const Key('post-owner-verify'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Verification'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            trial
                ? 'Trial account: you can publish without these documents.'
                : 'Upload your PAN card and proof of ownership. The listing goes live only after both are uploaded. Aadhaar is checked only through Digio.',
          ),
          style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
        ),
        const SizedBox(height: 12),
        const PostChannelOtp(),
        const SizedBox(height: 12),
        _Doc(
          rowKey: const Key('post-owner-pan'),
          title: 'ID document (PAN)',
          done: docs.pan.isNotEmpty,
          onTap: () => unawaited(_pick(context, ref, 'pan')),
        ),
        const SizedBox(height: 8),
        _Doc(
          rowKey: const Key('post-owner-ownership'),
          title: 'Proof of ownership',
          done: docs.ownership.isNotEmpty,
          onTap: () => unawaited(_pick(context, ref, 'ownership')),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          key: const Key('post-verify-later'),
          onPressed: onVerifyLater,
          child: Text(
            homiziText(
              context,
              trial ? 'Publish without documents' : 'Save as draft',
            ),
          ),
        ),
      ],
    );
  }

  void _say(BuildContext context, String message) {
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(homiziText(context, message))));
  }

  Future<void> _pick(BuildContext context, WidgetRef ref, String kind) async {
    try {
      final picked = await ref.read(photoFilePickerProvider).pick();
      if (picked == null) {
        return;
      }
      final type = picked.contentType ?? '';
      if (type != 'image/jpeg' && type != 'image/png' && type != 'image/webp') {
        if (!context.mounted) {
          return;
        }
        _say(context, 'Use a JPEG, PNG or WebP image for this document.');
        return;
      }
      if (picked.bytes.length > partnerDocumentMaxBytes) {
        if (!context.mounted) {
          return;
        }
        _say(context, 'This file is too large. Pick a smaller image.');
        return;
      }
      final path = await storePartnerDocument(
        ref: ref,
        applicationId: 'owner',
        kind: kind,
        bytes: picked.bytes,
        contentType: type,
      );
      final live =
          ref.read(appConfigProvider).connectsToSupabase &&
          !ref.read(forceDemoModeProvider);
      if (path == null && live) {
        if (!context.mounted) {
          return;
        }
        _say(context, 'The document did not upload. Try again.');
        return;
      }
      final label = path ?? kind;
      final current = ref.read(ownerDocsProvider);
      ref.read(ownerDocsProvider.notifier).set(switch (kind) {
        'pan' => current.copyWith(pan: label),
        'aadhaar' => current.copyWith(aadhaar: label),
        _ => current.copyWith(ownership: label),
      });
      if (path != null) {
        await RegistrationRepository.saveListingVerificationDocs(
          idPath: kind == 'ownership' ? null : path,
          ownershipPath: kind == 'ownership' ? path : null,
        );
        ref.invalidate(listingVerificationProvider);
      }
    } on PhotoPickUnavailable {
      return;
    }
  }
}

class _Doc extends StatelessWidget {
  const _Doc({
    required this.rowKey,
    required this.title,
    required this.done,
    required this.onTap,
  });

  final Key rowKey;
  final String title;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: rowKey,
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: HomiziColors.line),
      ),
      leading: Icon(
        done ? Icons.verified : Icons.upload_file_outlined,
        color: done ? HomiziColors.success : HomiziColors.logoOrange,
      ),
      title: Text(
        homiziText(context, title),
        style: const TextStyle(
          color: HomiziColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      trailing: Text(
        homiziText(context, done ? 'Added' : 'Upload'),
        style: TextStyle(
          color: done ? HomiziColors.success : HomiziColors.inkSoft,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
