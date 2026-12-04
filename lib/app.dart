import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import 'core/notifications/notification_providers.dart';
import 'core/notifications/push_service.dart';
import 'core/platform/share_intake.dart';
import 'core/router/app_router.dart';
import 'core/security/app_lock.dart';
import 'core/theme/theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/wall/domain/wall_share_routing.dart';
import 'features/prayer_log/domain/adhan_reminders.dart';
import 'features/widget/domain/widget_providers.dart';

/// Handles a push notification the OS delivers while the app is backgrounded
/// or terminated. Content-free by design (see push_service.dart) -- the OS
/// already displays the notification from the FCM payload's `notification`
/// block built server-side, so there is nothing to decrypt or process here.
///
/// Must be a top-level (not class member) function annotated
/// `@pragma('vm:entry-point')` so the Dart VM can find it when relaunching
/// this isolate in the background -- a requirement of the firebase_messaging
/// plugin. Registered (guarded, best-effort) from [_LovinityAppState.initState]
/// only after [PushService.init] confirms Firebase actually initialized --
/// calling `FirebaseMessaging.onBackgroundMessage` before a Firebase app
/// exists throws, which would otherwise crash boot on the (default, expected)
/// no-native-config setup.
///
/// Deliberate deviation from the plugin docs, which register this top-level
/// before `runApp` rather than from `initState`: doing it eagerly would mean
/// calling `onBackgroundMessage` unconditionally, before we know whether
/// Firebase actually initialized (it doesn't with no native config, the
/// default state for this repo) -- and that call throws without a Firebase
/// app. Deferring it to after [PushService.init] succeeds is what makes the
/// no-config case safe. This is harmless because the handler itself is an
/// intentional content-free no-op: the OS renders the notification from the
/// FCM payload's `notification` block directly, so there is nothing for
/// this isolate to do even when it is registered a little later.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Maps a notification tap's content-free routing hint (`NotificationTap.type`)
/// to the app route to deep-link to, or `null` if the type isn't one this app
/// version knows how to route (nothing to navigate to -- never a crash).
/// Pure + exported so it's unit-testable without a widget tree or router.
String? routeForTap(NotificationTap tap) {
  const chatTypes = {'chat', 'message', 'reaction'};
  if (chatTypes.contains(tap.type)) return '/home/chat';
  if (tap.type == 'pairing') return '/home';
  if (tap.type == 'wall') return '/wall';
  if (tap.type == 'moment') return '/moments';
  if (tap.type == 'dua') return '/home/duas';
  // The hourly nudge opens straight into the camera.
  if (tap.type == 'moment_nudge') return '/moments/camera';
  return null;
}

class LovinityApp extends ConsumerStatefulWidget {
  const LovinityApp({super.key});

  @override
  ConsumerState<LovinityApp> createState() => _LovinityAppState();
}

class _LovinityAppState extends ConsumerState<LovinityApp> {
  StreamSubscription<NotificationTap>? _tapSub;
  StreamSubscription<SharedPayload>? _shareSub;
  StreamSubscription<Uri?>? _widgetSub;

  @override
  void initState() {
    super.initState();
    // Fire-and-forget: push setup must never delay first frame, and any
    // failure here (including no native Firebase config at all -- the
    // default state for this repo) must never crash boot.
    unawaited(_initPush());
    unawaited(_initShareIntake());
    unawaited(_initWidgetTaps());
    // Lives as long as the app: clears a pending share on account change.
    ref.listenManual(pendingShareAccountGuardProvider, (_, _) {});
    // Likewise clears the home-screen widgets.
    ref.listenManual(widgetAccountGuardProvider, (_, _) {});
    // And the account's scheduled adhan reminders.
    ref.listenManual(adhanAccountGuardProvider, (_, _) {});
  }

  Future<void> _initPush() async {
    try {
      final pushService = ref.read(pushServiceProvider);
      final available = await pushService.init();
      if (!available) return;

      try {
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
      } catch (e, st) {
        developer.log(
          'Failed to register background message handler',
          name: 'LovinityApp',
          error: e,
          stackTrace: st,
        );
      }

      _tapSub = pushService.taps.listen(_handleTap);

      // Cold-start deep link: if the app was launched by tapping a push
      // (from a fully terminated state), that tap was captured by
      // PushService.init() into a pending field rather than the `taps`
      // broadcast stream above -- emitting it into that stream during
      // init() would be silently dropped, since nothing subscribes until
      // the `listen` call just above returns. Consume it once here, and
      // defer the actual routing to after the first frame: the router
      // isn't guaranteed to be attached yet at this point in boot.
      final initialTap = pushService.takeInitialTap();
      if (initialTap != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _handleTap(initialTap);
        });
      }
    } catch (e, st) {
      developer.log(
        'PushService.init failed',
        name: 'LovinityApp',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _handleTap(NotificationTap tap) {
    try {
      final target = routeForTap(tap);
      if (target != null) ref.read(appRouterProvider).go(target);
    } catch (e, st) {
      developer.log(
        'Failed to handle notification tap',
        name: 'LovinityApp',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _initShareIntake() async {
    try {
      final intake = ref.read(shareIntakeProvider);
      _shareSub = intake.shares.listen((p) => unawaited(_routeShare(p)));
      final initial = await intake.takeInitialShare();
      if (initial != null) unawaited(_routeShare(initial));
    } catch (e, st) {
      developer.log('Share intake setup failed',
          name: 'LovinityApp', error: e, stackTrace: st);
    }
  }

  Future<void> _routeShare(SharedPayload payload) async {
    try {
      final accepted = await ref.read(acceptShareProvider)(payload);
      if (!accepted || !mounted) return;
      await WidgetsBinding.instance.endOfFrame; // router attached
      if (!mounted) return;
      ref.read(appRouterProvider).go('/wall');
    } catch (e, st) {
      developer.log('Failed to route a shared link',
          name: 'LovinityApp', error: e, stackTrace: st);
    }
  }

  /// Home-screen widget taps open the feature they show.
  Future<void> _initWidgetTaps() async {
    try {
      _widgetSub = HomeWidget.widgetClicked.listen(_routeWidgetTap);
      final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initial == null) return;
      await WidgetsBinding.instance.endOfFrame; // router attached
      _routeWidgetTap(initial);
    } catch (e, st) {
      developer.log(
        'Widget tap setup failed',
        name: 'LovinityApp',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _routeWidgetTap(Uri? uri) {
    final route = widgetTapRoute(uri);
    if (route != null && mounted) ref.read(appRouterProvider).go(route);
  }

  @override
  void dispose() {
    unawaited(_widgetSub?.cancel());
    unawaited(_tapSub?.cancel());
    unawaited(_shareSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Lovinity',
      theme: LovTheme.of(ref.watch(themeProvider)),
      themeAnimationDuration: const Duration(milliseconds: 600),
      themeAnimationCurve: Curves.easeOutCubic,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => AppLockGate(child: child!),
    );
  }
}
