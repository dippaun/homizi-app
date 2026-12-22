import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/flow_accent.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/homizi_tab_header.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Solid brand fill. Primary actions stay one orange with dark text.
const postPropertyGradient = LinearGradient(
  colors: [HomiziColors.accent, HomiziColors.accent],
);

/// Canvas gradient for continue and publish actions.
const postContinueGradient = hzWizardGradient;

/// Round back, centred HOMIZI mark, round home. One back control per page.
class PostPropertyBar extends StatelessWidget implements PreferredSizeWidget {
  const PostPropertyBar({this.onBack, this.showAccount = false, super.key});

  final VoidCallback? onBack;

  /// Profile photo on the partner home, listings, and enquiries tabs.
  final bool showAccount;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    if (showAccount) {
      return Material(
        color: HomiziColors.white,
        child: SafeArea(
          bottom: false,
          child: HomiziTabHeader(
            leading: _RoundIconButton(
              buttonKey: const Key('post-property-back'),
              tooltip: 'Back',
              icon: Icons.arrow_back,
              onPressed: onBack ?? () => HomiziBackButton.leave(context),
            ),
            actions: [
              _RoundIconButton(
                buttonKey: const Key('post-property-home'),
                tooltip: 'Home',
                icon: Icons.home_outlined,
                onPressed: () {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    router.go(RoutePaths.home);
                  }
                },
              ),
            ],
          ),
        ),
      );
    }
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: HomiziColors.soft,
      surfaceTintColor: HomiziColors.soft,
      elevation: 0,
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: _RoundIconButton(
          buttonKey: const Key('post-property-back'),
          tooltip: 'Back',
          icon: Icons.arrow_back,
          onPressed: onBack ?? () => HomiziBackButton.leave(context),
        ),
      ),
      title: const _CenteredMark(),
      centerTitle: true,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _RoundIconButton(
            buttonKey: const Key('post-property-home'),
            tooltip: 'Home',
            icon: Icons.home_outlined,
            onPressed: () {
              final router = GoRouter.maybeOf(context);
              if (router != null) {
                router.go(RoutePaths.home);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _CenteredMark extends StatelessWidget {
  const _CenteredMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const HomiziMark(size: 28, color: HomiziColors.logoOrange),
        const SizedBox(width: 8),
        Text(
          homiziText(context, 'HOMIZI'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: HomiziColors.white,
        shape: const CircleBorder(side: BorderSide(color: HomiziColors.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: homiziText(context, tooltip),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, color: HomiziColors.ink, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class PostPropertyPage extends StatelessWidget {
  const PostPropertyPage({
    required this.body,
    this.footer,
    this.pageKey,
    this.onBack,
    this.showAccount = false,
    super.key,
  });

  final Widget body;
  final Widget? footer;
  final Key? pageKey;
  final VoidCallback? onBack;
  final bool showAccount;

  @override
  Widget build(BuildContext context) {
    return FlowAccentScope(
      child: Scaffold(
        key: pageKey,
        backgroundColor: HomiziColors.soft,
        appBar: PostPropertyBar(onBack: onBack, showAccount: showAccount),
        body: ColoredBox(color: HomiziColors.soft, child: body),
        bottomNavigationBar: footer == null ? null : StickyCta(child: footer!),
      ),
    );
  }
}

class PostGradientButton extends StatelessWidget {
  const PostGradientButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.busy = false,
    this.showArrow = false,
    this.ready = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool busy;

  /// When false the button stays tappable so a tap can reveal the missing
  /// field, but it no longer uses the gradient.
  final bool ready;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final tappable = onPressed != null && !busy;
    final filled = tappable && ready;
    final labelColor = filled ? HomiziColors.white : HomiziColors.muted;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: filled ? postContinueGradient : null,
        color: filled ? null : HomiziColors.mist,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: HomiziColors.line),
        boxShadow: filled
            ? const [
                BoxShadow(
                  color: Color(0x47D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: buttonKey,
          onTap: tappable ? onPressed : null,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: filled ? HomiziColors.white : HomiziColors.muted,
                      ),
                    )
                  else ...[
                    Flexible(
                      child: Text(
                        homiziText(context, label),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: labelColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    if (showArrow) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.arrow_forward, color: labelColor, size: 20),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PostChip extends StatelessWidget {
  const PostChip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.primaryTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          homiziText(context, label),
          style: const TextStyle(
            color: HomiziColors.ink,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class PostStepper extends StatelessWidget {
  const PostStepper({required this.labels, required this.index, super.key});

  final List<String> labels;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                color: i <= index ? HomiziColors.primary : HomiziColors.line,
              ),
            ),
          _StepDot(
            label: labels[i],
            number: i + 1,
            done: i < index,
            active: i == index,
            stepKey: Key('post-step-$i'),
          ),
        ],
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.label,
    required this.number,
    required this.done,
    required this.active,
    required this.stepKey,
  });

  final String label;
  final int number;
  final bool done;
  final bool active;
  final Key stepKey;

  @override
  Widget build(BuildContext context) {
    final fill = done
        ? HomiziColors.success
        : active
        ? HomiziColors.primary
        : HomiziColors.white;
    final ink = done || active ? HomiziColors.white : HomiziColors.muted;
    return SizedBox(
      key: stepKey,
      width: 92,
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(
                color: done
                    ? HomiziColors.success
                    : active
                    ? HomiziColors.primary
                    : HomiziColors.line,
              ),
            ),
            child: SizedBox(
              width: 28,
              height: 28,
              child: Center(
                child: done
                    ? const Icon(
                        Icons.check,
                        size: 16,
                        color: HomiziColors.onSuccess,
                      )
                    : Text(
                        '$number',
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, label),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? HomiziColors.ink : HomiziColors.inkSoft,
              fontSize: 11,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class PostTrustPill extends StatelessWidget {
  const PostTrustPill({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.primaryTint,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(
              Icons.verified_user_outlined,
              color: HomiziColors.logoOrange,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                homiziText(context, text),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Labelled field used by this flow. Leading icon stays orange.
InputDecoration postFieldDecoration(
  BuildContext context,
  String label,
  IconData icon, {
  String? hint,
  String? helper,
  String? error,
  Widget? prefix,
}) {
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    borderSide: BorderSide(color: HomiziColors.line, width: 1.5),
  );
  return InputDecoration(
    labelText: homiziText(context, label),
    hintText: hint == null ? null : homiziText(context, hint),
    helperText: helper == null ? null : homiziText(context, helper),
    errorText: error == null ? null : homiziText(context, error),
    prefixIcon: prefix ?? Icon(icon, color: HomiziColors.logoOrange),
    filled: true,
    fillColor: HomiziColors.white,
    labelStyle: const TextStyle(color: HomiziColors.inkSoft),
    hintStyle: const TextStyle(color: HomiziColors.muted),
    enabledBorder: border,
    border: border,
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: HomiziColors.logoOrange, width: 2),
    ),
  );
}

class PropertyPhotoUploadCard extends StatelessWidget {
  const PropertyPhotoUploadCard({
    required this.onTap,
    this.photoCount = 0,
    super.key,
  });

  final VoidCallback onTap;

  /// Photos already added. Shown so the owner can see the upload worked.
  final int photoCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.primaryTint,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: const Key('post-photo-upload'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HomiziColors.logoOrange),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.cloud_upload_outlined,
                color: HomiziColors.logoOrange,
                size: 36,
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(context, 'Upload Property Photos'),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                homiziText(
                  context,
                  photoCount == 0
                      ? 'Tap to upload or drag and drop. JPG/PNG up to 10MB.'
                      : photoCount == 1
                      ? '1 photo added. Tap to add more or reorder.'
                      : '$photoCount photos added. Tap to add more or reorder.',
                ),
                key: const Key('post-photo-count'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HomiziColors.inkSoft,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
