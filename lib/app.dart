import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/locale_controller.dart';
import 'package:homizi/core/routing/app_router.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/features/demo/demo_copy.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_prompt.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/post_property/partner_shell.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/session_reset.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/glassy_nav_bar.dart';
import 'package:homizi/features/shell/homizi_nav.dart';
import 'package:homizi/features/shell/role_nav.dart';
import 'package:homizi/features/tenant/tenant_resume.dart';
import 'package:homizi/l10n/app_localizations.dart';

class HomiziApp extends ConsumerWidget {
  const HomiziApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(localeProvider);
    final hideSignIn = ref.watch(appConfigProvider).demoSkipLogin;
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(personalizationProvider);
    ref.watch(sessionIsolationProvider);
    return MaterialApp.router(
      title: 'HOMIZI',
      theme: HomiziTheme.light(),
      darkTheme: HomiziTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const HomiziScrollBehavior(),
      builder: (context, child) {
        return _Chrome(
          router: router,
          hideSignIn: hideSignIn,
          child: _SocialSession(
            child: SocialPromptHost(
              child: HomiziErrorBoundary(
                child: child ?? const HomiziErrorFallback(detail: ''),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Keeps likes, matches, and the interest listener alive on every page.
class _SocialSession extends ConsumerWidget {
  const _SocialSession({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(socialGraphProvider);
    return child;
  }
}

/// Keeps the bottom bar on the route that is actually showing.
///
/// The app builder runs before the launch redirect, and
/// [GoRouter.routeInformationProvider] does not notify for that redirect.
/// The delegate does, sometimes while the frame is still building, so the
/// path update waits until the frame has finished.
class _Chrome extends StatefulWidget {
  const _Chrome({
    required this.router,
    required this.hideSignIn,
    required this.child,
  });

  final GoRouter router;
  final bool hideSignIn;
  final Widget child;

  @override
  State<_Chrome> createState() => _ChromeState();
}

class _ChromeState extends State<_Chrome> {
  late String _path;
  var _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _path = _pathNow();
    _listen(widget.router);
    _scheduleSync();
  }

  @override
  void didUpdateWidget(covariant _Chrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      _ignore(oldWidget.router);
      _listen(widget.router);
      _scheduleSync();
    }
  }

  @override
  void dispose() {
    _ignore(widget.router);
    super.dispose();
  }

  void _listen(GoRouter router) {
    router.routerDelegate.addListener(_onRoute);
    router.routeInformationProvider.addListener(_onRoute);
  }

  void _ignore(GoRouter router) {
    router.routerDelegate.removeListener(_onRoute);
    router.routeInformationProvider.removeListener(_onRoute);
  }

  void _onRoute() {
    if (_pathNow() == _path) {
      return;
    }
    final phase = WidgetsBinding.instance.schedulerPhase;
    final building =
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
    if (building) {
      _scheduleSync();
      return;
    }
    _applyPath();
  }

  void _scheduleSync() {
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) {
        return;
      }
      _applyPath();
    });
  }

  void _applyPath() {
    final next = _pathNow();
    if (next == _path) {
      return;
    }
    setState(() => _path = next);
  }

  String _pathNow() {
    final matches = widget.router.routerDelegate.currentConfiguration;
    if (matches.isEmpty) {
      return widget.router.routeInformationProvider.value.uri.path;
    }
    // Imperative pushes (Search, Priorities) stay off [RouteMatchList.uri].
    // [GoRouter.state] is the page actually on screen.
    final full = widget.router.state.uri.path;
    if (full.isNotEmpty) {
      return full;
    }
    return matches.uri.path;
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    return ColoredBox(
      color: HomiziColors.white,
      child: Center(
        child: _PhoneFrame(
          hideSignIn: widget.hideSignIn,
          nav: _ShellNav(path: path, router: widget.router),
          child: widget.child,
        ),
      ),
    );
  }
}

/// The bottom bar. Chat threads show it for seekers only; when it is hidden
/// the page keeps its full height, message input included.
class _ShellNav {
  const _ShellNav({required this.path, required this.router});

  final String path;
  final GoRouter router;

  bool shows(WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    return showShellNav(
      path,
      role: role,
      signedIn: ref.watch(signedInProvider),
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
      brokerDesk:
          (ref.watch(partnerShellProvider) && role == HomiziRole.broker) ||
          isPartnerDesk(path),
    );
  }

  Widget build() => HomiziBottomNav(path: path, router: router);
}

class _PhoneFrame extends ConsumerWidget {
  const _PhoneFrame({
    required this.hideSignIn,
    required this.child,
    required this.nav,
  });

  final bool hideSignIn;
  final Widget child;
  final _ShellNav? nav;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    final width = media.size.width > 720 ? 720.0 : media.size.width;
    // The bar occupies the bottom of the frame, including the home
    // indicator. Pages are told that inset is already spent, and that
    // their height stops at the top of the bar, so lists and safe areas
    // do not slide content under it or leave a second empty gap.
    final slot = nav;
    final navHidden = slot != null && !slot.shows(ref);
    final navSlot = nav == null || navHidden
        ? 0.0
        : GlassyNavigationBar.slotHeight(
            GlassyNavigationBar.bottomInsetFrom(media),
          );
    final bodyHeight = media.size.height - navSlot;
    final framed = MediaQuery(
      data: media.copyWith(
        size: Size(width, bodyHeight < 0 ? 0 : bodyHeight),
        padding: nav == null || navHidden
            ? null
            : media.padding.copyWith(bottom: 0),
        viewPadding: nav == null || navHidden
            ? null
            : media.viewPadding.copyWith(bottom: 0),
      ),
      child: DemoCopyGuard(
        hideSignIn: hideSignIn,
        child: TenantJourneyResume(child: child),
      ),
    );
    return SizedBox(
      width: width,
      height: media.size.height,
      child: nav == null || navHidden
          ? framed
          : Column(
              children: [
                Expanded(child: framed),
                nav!.build(),
              ],
            ),
    );
  }
}

/// Phone-like scrolling everywhere: springy edges, and touch, mouse and
/// trackpad can all drag lists on the web build.
class HomiziScrollBehavior extends MaterialScrollBehavior {
  const HomiziScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: RangeMaintainingScrollPhysics());
}
