import 'dart:async';

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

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
      // Langue du téléphone au premier lancement (fr/ar/en), sans
      // permission de localisation ; un choix persisté prime.
      final deviceLanguage = PlatformDispatcher.instance.locale.languageCode;
      try {
        settings = await NovaSettings.load(
          deviceLanguageCode: deviceLanguage,
        ).timeout(const Duration(seconds: 5));
      } on Object catch (error) {
        debugPrint('NOVA: réglages en mémoire ($error).');
        settings = NovaSettings.inMemory(deviceLanguageCode: deviceLanguage);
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
  StreamSubscription<BillingEvent>? _billingEvents;

  NovaSettings get settings => widget.settings;
  NovaSound get sound => widget.sound;
  BillingService get billing => widget.billing;

  /// Niveau durable validé (Free / déblocage préparé / Premium).
  NovaAccessTier get _tier => billing.entitlement.tier;

  /// Thèmes, ambiances, programmes : Premium uniquement.
  bool get _hasPremiumAccess => hasPremiumFeatures(_tier);

  /// Zéro pub dès le déblocage unique ou Premium.
  bool get _adsFree => isAdsFree(_tier);

  /// Aperçu rewarded encore actif (une expérience, une séance).
  ExperiencePreview? get _preview => settings.activePreview();

  @override
  void initState() {
    super.initState();
    _billingEvents = billing.events.listen(_onBillingEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Store + consent start after the first frame: never at launch
      // in front of the user, never blocking the home screen.
      // safeInitialize ne lève jamais : sans produits Play Console
      // (APK hors store), l'app reste en mode gratuit au lieu de
      // crasher au lancement.
      unawaited(billing.safeInitialize());
      // Aucun timeout global : le formulaire UMP prend le temps du
      // choix de l'utilisateur (cause du bug pub du 15/12/2026).
      unawaited(
        AdsService.instance.initialize().then((_) {
          if (!_adsFree) {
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
    if (_adsFree) {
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
        final tier = _tier;
        final preview = _preview;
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
          // Sans cette liste, Flutter résout fr/ar vers en_US et les
          // écrans lisant Localizations.localeOf (paywall, bannière)
          // resteraient en anglais.
          supportedLocales: const <Locale>[
            Locale('en'),
            Locale('fr'),
            Locale('ar'),
          ],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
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
                  onLockedExperience: _openLockedExperience,
                  tier: tier,
                  preview: preview,
                  isPremium: hasAccess,
                  isPremiumEntitled: billing.entitlement.isPremium,
                  onStartDailyPause: (pick) => _startDailyPause(pick),
                  onOpenPremium: _openPaywall,
                  onOpenPrograms: _openPrograms,
                  onPrivacyOptions: _openPrivacyOptions,
                  bottomBanner:
                      _adsFree ? null : const HomeAdBanner(isPremium: false),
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
                            settings.dailyPickFor(
                              todayOrdinal(),
                              allowedExperiences: accessibleExperiences(_tier),
                            ),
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
                onLockedTap: _openPaywall,
              ),
              reducedMotion: settings.reducedMotion,
            ),
          ) ??
          Future<void>.value(),
    );
  }

  /// Écran Premium honnête au clic sur une expérience verrouillée :
  /// ce qui reste gratuit, l'aperçu rewarded d'UNE séance (1/jour,
  /// états chargement/échec visibles, récompense seulement après
  /// visionnage complet) et le paywall en alternative. Jamais forcé.
  void _openLockedExperience(ExperienceInfo info) {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    final s = settings.strings;
    final quotaAvailable = canGrantPreviewToday(
      todayOrdinal: todayOrdinal(),
      lastGrantOrdinal: settings.previewGrantOrdinal,
    );
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) {
          var busy = false;
          String? errorText;
          return StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.lock_rounded,
                            color: NovaColors.gold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${s.expName(info.id)} · '
                              '${s.t('premium.badge')}',
                              style: Theme.of(sheetContext)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(s.t('premium.lockedExperience')),
                      const SizedBox(height: 8),
                      Text(s.t('premium.rewarded.desc')),
                      if (!quotaAvailable) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          s.t('preview.usedToday'),
                          style: Theme.of(sheetContext)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                      if (errorText != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          errorText!,
                          style: Theme.of(sheetContext)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: Theme.of(sheetContext).colorScheme.error,
                                height: 1.35,
                              ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                Icons.play_circle_outline_rounded,
                              ),
                        label: Text(
                          busy
                              ? s.t('ads.rewardedLoading')
                              : s.t('premium.rewarded.cta'),
                        ),
                        onPressed: (!quotaAvailable || busy)
                            ? null
                            : () {
                                setSheetState(() {
                                  busy = true;
                                  errorText = null;
                                });
                                var earned = false;
                                unawaited(
                                  AdsService.instance.showRewarded(
                                    isPremium: _adsFree,
                                    isInSession: false,
                                    userInitiated: true,
                                    onReward: (reward) {
                                      earned = true;
                                      unawaited(
                                        settings.grantPreview(
                                          ExperiencePreview.granted(
                                            experience: info.id,
                                            now: reward.earnedAt,
                                            grantOrdinal: todayOrdinal(),
                                          ),
                                        ),
                                      );
                                    },
                                    onDismissed: (rewardEarned) {
                                      if (!sheetContext.mounted) return;
                                      if (rewardEarned && earned) {
                                        Navigator.of(sheetContext).pop();
                                        unawaited(_open(info));
                                      } else {
                                        setSheetState(() {
                                          busy = false;
                                          errorText =
                                              s.t('ads.rewardedNotFinished');
                                        });
                                      }
                                    },
                                    onUnavailable: (reason) {
                                      if (!sheetContext.mounted) return;
                                      setSheetState(() {
                                        busy = false;
                                        errorText = reason ==
                                                RewardedUnavailable.consent
                                            ? s.t('ads.consentNeeded')
                                            : s.t('ads.rewardedFailed');
                                      });
                                    },
                                  ),
                                );
                              },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () {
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
    final previewSession =
        _preview?.experience == info.id && _tier == NovaAccessTier.free;
    await _navigatorKey.currentState?.push(
      novaRoute<void>(
        _pageFor(info),
        reducedMotion: settings.reducedMotion,
      ),
    );
    final seconds = DateTime.now().difference(started).inSeconds;
    await settings.recordSession(info.id, seconds);
    if (previewSession) {
      // Fin de séance : l'aperçu se referme (quota du jour consommé).
      await settings.endPreview();
      if (mounted) setState(() {});
    }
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
