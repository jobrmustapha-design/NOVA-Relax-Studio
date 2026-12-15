import 'dart:async';

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'business/ad_banner.dart';
import 'business/ads_service.dart';
import 'business/billing_service.dart';
import 'business/paywall_page.dart';
import 'business/premium_features.dart';
import 'core/experience.dart';
import 'core/motion.dart';
import 'core/nova_theme.dart';
import 'core/premium_themes.dart';
import 'core/ritual.dart';
import 'core/settings.dart';
import 'core/sound.dart';
import 'experiences/exp_breathing_glow.dart';
import 'experiences/exp_color_match.dart';
import 'experiences/exp_light_canvas.dart';
import 'experiences/exp_liquid_flow.dart';
import 'experiences/exp_orbit.dart';
import 'experiences/exp_pebble_stack.dart';
import 'experiences/exp_quiet_patterns.dart';
import 'experiences/exp_ripple_touch.dart';
import 'experiences/exp_slow_spin.dart';
import 'experiences/exp_soft_bubbles.dart';
import 'experiences/exp_star_drift.dart';
import 'experiences/exp_zen_garden.dart';
import 'features/daily_pause.dart';
import 'features/home_page.dart';
import 'features/onboarding_page.dart';
import 'features/programs_page.dart';

Future<void> main() async {
  // Filet de sécurité global (crash Redmi 15/12/2026) : aucune erreur
  // Dart, synchrone ou asynchrone, ne doit fermer l'application.
  // Les services (billing, pub, audio) dégradent proprement ; le reste
  // est journalisé et l'interface continue.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('NOVA: erreur Flutter absorbée : ${details.exception}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('NOVA: erreur plateforme absorbée : $error');
    return true;
  };
  ErrorWidget.builder = (details) => const Material(
        color: Color(0xFF0B1226),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Un petit souci est survenu.\nRevenez en arrière et réessayez.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      );
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      NovaSettings settings;
      try {
        settings =
            await NovaSettings.load().timeout(const Duration(seconds: 5));
      } on Object catch (error) {
        debugPrint('NOVA: réglages en mémoire ($error).');
        settings = NovaSettings.inMemory();
      }
      final sound = NovaSound()..enabled = settings.sound;
      final billing = BillingService(gateway: InAppPurchaseBillingGateway());
      runApp(NovaApp(settings: settings, sound: sound, billing: billing));
      // Audio différé après le premier frame : jamais bloquant, jamais
      // fatal (init() absorbe déjà ses erreurs, timeout en plus).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          sound
              .init()
              .timeout(const Duration(seconds: 10))
              .catchError((Object _) {}),
        );
      });
    },
    (error, stack) {
      debugPrint('NOVA: erreur async absorbée : $error');
    },
  );
}

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> _messengerKey =
    GlobalKey<ScaffoldMessengerState>();

class NovaApp extends StatefulWidget {
  const NovaApp({
    super.key,
    required this.settings,
    required this.sound,
    required this.billing,
  });

  final NovaSettings settings;
  final NovaSound sound;
  final BillingService billing;

  @override
  State<NovaApp> createState() => _NovaAppState();
}

class _NovaAppState extends State<NovaApp> {
  final TemporaryPremiumUnlock _unlock = TemporaryPremiumUnlock();
  StreamSubscription<BillingEvent>? _billingEvents;

  NovaSettings get settings => widget.settings;
  NovaSound get sound => widget.sound;
  BillingService get billing => widget.billing;

  /// Premium access = validated purchase OR active rewarded unlock.
  /// The unlock is a trial, never presented as a payment.
  bool get _hasPremiumAccess => PremiumAccess.from(
        isPremium: billing.entitlement.isPremium,
        unlock: _unlock,
      ).hasPremiumAccess;

  @override
  void initState() {
    super.initState();
    _unlock.restore(settings.premiumUnlockExpiryMs);
    _billingEvents = billing.events.listen(_onBillingEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Store + consent start after the first frame: never at launch
      // in front of the user, never blocking the home screen.
      // safeInitialize ne lève jamais : sans produits Play Console
      // (APK hors store), l'app reste en mode gratuit au lieu de
      // crasher au lancement.
      unawaited(billing.safeInitialize());
      unawaited(
        AdsService.instance
            .initialize()
            .timeout(const Duration(seconds: 30))
            .then((_) {
          if (!_hasPremiumAccess) {
            AdsService.instance.preloadRewarded(isPremium: false);
          }
        }).catchError((Object error) {
          debugPrint('NOVA: démarrage sans publicité ($error).');
        }),
      );
    });
  }

  @override
  void dispose() {
    unawaited(_billingEvents?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  void _onBillingEvent(BillingEvent event) {
    final s = settings.strings;
    final message = switch (event.kind) {
      BillingEventKind.purchased => s.t('paywall.current'),
      BillingEventKind.restored => s.t('billing.restored'),
      BillingEventKind.pending => s.t('billing.pending'),
      BillingEventKind.canceled => null,
      BillingEventKind.error => s.t('billing.error'),
    };
    if (message == null) return;
    _messengerKey.currentState?.showSnackBar(SnackBar(content: Text(message)));
    if (billing.entitlement.isPremium) {
      AdsService.instance.disposeRewarded();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[settings, billing]),
      builder: (context, _) {
        sound.enabled = settings.sound;
        final hasAccess = _hasPremiumAccess;
        final paletteId =
            hasAccess ? premiumThemeIdFromName(settings.premiumTheme) : null;
        final palette = paletteId == null ? null : premiumThemeById(paletteId);
        return MaterialApp(
          title: 'NOVA Relax Studio',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          scaffoldMessengerKey: _messengerKey,
          theme: palette?.lightTheme ?? NovaTheme.light(),
          darkTheme: palette?.darkTheme ?? NovaTheme.dark(),
          themeMode: settings.dark ? ThemeMode.dark : ThemeMode.light,
          locale: Locale(settings.language),
          builder: (context, child) {
            return Directionality(
              textDirection: settings.strings.isRtl
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            );
          },
          // Onboarding 90 s une seule fois (bloc 3), sans paywall ni
          // consentement anticipé ; la séquence UMP existante, lancée
          // après le premier frame, est inchangée.
          home: settings.onboardingDone
              ? HomePage(
                  settings: settings,
                  sound: sound,
                  onOpen: _open,
                  isPremium: hasAccess,
                  isPremiumEntitled: billing.entitlement.isPremium,
                  onStartDailyPause: (pick) => _startDailyPause(pick),
                  onOpenPremium: _openPaywall,
                  onOpenPrograms: _openPrograms,
                  onPrivacyOptions: _openPrivacyOptions,
                  bottomBanner:
                      hasAccess ? null : const HomeAdBanner(isPremium: false),
                )
              : OnboardingPage(
                  settings: settings,
                  onDone: ({
                    required goal,
                    required moment,
                    required durationMinutes,
                    required startNow,
                  }) {
                    unawaited(
                      settings
                          .completeOnboarding(
                        goal: goal,
                        moment: moment,
                        durationMinutes: durationMinutes,
                      )
                          .then((_) {
                        if (startNow) {
                          _startDailyPause(
                            settings.dailyPickFor(todayOrdinal()),
                            guided: true,
                          );
                        }
                      }),
                    );
                  },
                ),
        );
      },
    );
  }

  void _openPaywall() {
    unawaited(
      _navigatorKey.currentState?.push(
            novaRoute<void>(
              PaywallPage(
                storePrices: billing.catalog?.storePrices,
                isPremium: billing.entitlement.isPremium,
                onPurchase: (plan) => unawaited(
                  billing.buyPlanId(plan).catchError((Object _) {
                    _messengerKey.currentState?.showSnackBar(
                      SnackBar(
                        content: Text(settings.strings.t('billing.error')),
                      ),
                    );
                  }),
                ),
                onRestore: () => unawaited(
                  billing.restore().catchError((Object _) {
                    _messengerKey.currentState?.showSnackBar(
                      SnackBar(
                        content: Text(settings.strings.t('billing.error')),
                      ),
                    );
                  }),
                ),
              ),
              reducedMotion: settings.reducedMotion,
            ),
          ) ??
          Future<void>.value(),
    );
  }

  void _openPrograms() {
    unawaited(
      _navigatorKey.currentState?.push(
            novaRoute<void>(
              ProgramsPage(
                strings: settings.strings,
                isPremium: _hasPremiumAccess,
                reducedMotion: settings.reducedMotion,
                onOpenExperience: (id) {
                  final info = experienceById(id);
                  unawaited(_open(info));
                },
                onLockedTap: _offerRewardedUnlock,
              ),
              reducedMotion: settings.reducedMotion,
            ),
          ) ??
          Future<void>.value(),
    );
  }

  /// Rewarded trial: explicit user choice, clear reward (24 h Premium),
  /// paywall always offered as the alternative. Never forced.
  void _offerRewardedUnlock() {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    final s = settings.strings;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    s.t('premium.rewarded.title'),
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(s.t('premium.rewarded.desc')),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: Text(s.t('premium.rewarded.cta')),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        AdsService.instance.showRewarded(
                          isPremium: _hasPremiumAccess,
                          isInSession: false,
                          userInitiated: true,
                          onReward: (_) {
                            final expiry = _unlock.grantRewardedUnlock();
                            unawaited(
                              settings.setPremiumUnlockExpiryMs(
                                expiry.millisecondsSinceEpoch,
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          onUnavailable: () {
                            _messengerKey.currentState?.showSnackBar(
                              SnackBar(content: Text(s.t('billing.error'))),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _openPaywall();
                    },
                    child: Text(s.t('premium.unlock')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openPrivacyOptions() {
    unawaited(AdsService.instance.showPrivacyOptionsForm());
  }

  /// Session de pause du jour : minuteur doux, complétion et série
  /// gérés par la page elle-même (bloc 1-2). Aucune publicité
  /// interstitielle, jamais.
  void _startDailyPause(DailyPausePick pick, {bool guided = false}) {
    unawaited(
      _navigatorKey.currentState?.push(
            novaRoute<void>(
              PauseSessionPage(
                settings: settings,
                sound: sound,
                pick: pick,
                sessionDuration: Duration(minutes: settings.durationMinutes),
                experiencePage: _pageFor(experienceById(pick.experience)),
                hasPremiumAccess: _hasPremiumAccess,
                guided: guided,
              ),
              reducedMotion: settings.reducedMotion,
            ),
          ) ??
          Future<void>.value(),
    );
  }

  Future<void> _open(ExperienceInfo info) async {
    final started = DateTime.now();
    await _navigatorKey.currentState?.push(
      novaRoute<void>(
        _pageFor(info),
        reducedMotion: settings.reducedMotion,
      ),
    );
    final seconds = DateTime.now().difference(started).inSeconds;
    await settings.recordSession(info.id, seconds);
  }

  Widget _pageFor(ExperienceInfo info) {
    switch (info.id) {
      case ExperienceId.liquidFlow:
        return LiquidFlowExperience(settings: settings, sound: sound);
      case ExperienceId.zenGarden:
        return ZenGardenExperience(settings: settings, sound: sound);
      case ExperienceId.softBubbles:
        return SoftBubblesExperience(settings: settings, sound: sound);
      case ExperienceId.lightCanvas:
        return LightCanvasExperience(settings: settings, sound: sound);
      case ExperienceId.orbit:
        return OrbitExperience(settings: settings, sound: sound);
      case ExperienceId.pebbleStack:
        return PebbleStackExperience(settings: settings, sound: sound);
      case ExperienceId.breathingGlow:
        return BreathingGlowExperience(settings: settings, sound: sound);
      case ExperienceId.starDrift:
        return StarDriftExperience(settings: settings, sound: sound);
      case ExperienceId.rippleTouch:
        return RippleTouchExperience(settings: settings, sound: sound);
      case ExperienceId.colorMatch:
        return ColorMatchExperience(settings: settings, sound: sound);
      case ExperienceId.slowSpin:
        return SlowSpinExperience(settings: settings, sound: sound);
      case ExperienceId.quietPatterns:
        return QuietPatternsExperience(settings: settings, sound: sound);
    }
  }
}
