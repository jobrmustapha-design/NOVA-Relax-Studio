/// Bannière publicitaire adaptative ancrée de l'écran d'accueil.
///
/// Placement imposé par la politique NOVA (voir [AdPolicy]) :
///  - écran d'accueil UNIQUEMENT, ancrée en bas de l'écran
///    (`bottomNavigationBar` du Scaffold, hors du défilement, jamais
///    en surimpression sur le contenu ni près des contrôles) ;
///  - jamais pendant une session, jamais au lancement ;
///  - jamais pour un niveau sans pub (Premium, déblocage unique) ;
///  - étiquetée « Publicité », séparée du contenu par un filet.
///
/// Correction 15/12/2026 (clic pub sans réponse sur Redmi) : avant,
/// la bannière vivait au bas d'une longue liste défilante, à hauteur
/// zéro tant qu'elle n'était pas chargée, et un échec de chargement
/// la masquait définitivement. Désormais l'emplacement est visible
/// dès l'accueil avec un état honnête (chargement, consentement à
/// choisir, échec avec bouton Réessayer) et la vraie pub de test
/// remplace l'état dès qu'elle est chargée. Aucun état ne simule une
/// pub : le placeholder dit ce qui se passe, rien d'autre.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/l10n.dart';
import 'ads_config.dart';
import 'ads_service.dart';

class HomeAdBanner extends StatefulWidget {
  const HomeAdBanner({
    super.key,
    required this.isPremium,
    this.isInSession = false,
    this.isLaunch = false,
    this.service,
  });

  /// Niveau sans pub (Premium ou déblocage unique) : rien n'est
  /// chargé, l'emplacement disparaît complètement.
  final bool isPremium;

  /// `true` pendant une session d'expérience (défense en profondeur).
  final bool isInSession;

  /// `true` pendant l'écran de lancement / première frame.
  final bool isLaunch;

  /// Service publicitaire (défaut : [AdsService.instance]).
  final AdsService? service;

  @override
  State<HomeAdBanner> createState() => _HomeAdBannerState();
}

class _HomeAdBannerState extends State<HomeAdBanner> {
  BannerAd? _bannerAd;
  AdSize? _adSize;
  bool _loaded = false;
  bool _loading = false;
  bool _failed = false;

  AdsService get _service => widget.service ?? AdsService.instance;

  bool get _eligible => AdPolicy.canShowBanner(
        isPremium: widget.isPremium,
        isInSession: widget.isInSession,
        consentStatus: _service.consentStatus.value,
        isLaunch: widget.isLaunch,
        isHomeScreen: true, // Ce widget n'existe que sur l'accueil.
      );

  /// L'emplacement doit-il exister ? Oui en Free hors session, même
  /// si le consentement n'est pas encore résolu : l'état affiché dit
  /// alors honnêtement ce qui bloque et propose le choix. Non pour
  /// un niveau sans pub, en session ou au lancement.
  bool get _slotVisible =>
      !widget.isPremium && !widget.isInSession && !widget.isLaunch;

  @override
  void initState() {
    super.initState();
    _service.consentStatus.addListener(_onAdsChanged);
    _service.state.addListener(_onAdsChanged);
  }

  @override
  void didUpdateWidget(HomeAdBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_slotVisible) _disposeBanner();
  }

  @override
  void dispose() {
    _service.consentStatus.removeListener(_onAdsChanged);
    _service.state.removeListener(_onAdsChanged);
    _disposeBanner();
    super.dispose();
  }

  void _onAdsChanged() {
    if (!mounted) return;
    if (!_eligible) _disposeBanner();
    setState(() {}); // Réévalue l'état et relance le chargement si prêt.
  }

  void _disposeBanner() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _adSize = null;
    _loaded = false;
    _loading = false;
  }

  /// Réessai explicite après échec : repart de zéro, réinitialise le
  /// service si besoin (consentement, SDK), puis recharge.
  void _retry() {
    setState(() => _failed = false);
    unawaited(_service.initialize());
  }

  Future<void> _loadBanner(double width) async {
    if (_loading || _loaded || _failed) return;
    final unitId = _service.config.bannerUnitId;
    if (unitId == null || !_service.canRequestAds) return;
    _loading = true;
    try {
      final adaptiveSize =
          await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width.truncate());
      if (!mounted || !_eligible) {
        _loading = false;
        return;
      }
      final size = adaptiveSize ?? AdSize.banner;
      final banner = BannerAd(
        size: size,
        adUnitId: unitId,
        request: _service.buildAdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) {
            debugPrint('HomeAdBanner: bannière de test chargée.');
            if (!mounted) {
              ad.dispose();
              return;
            }
            setState(() {
              _loaded = true;
              _loading = false;
              _failed = false;
            });
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            debugPrint(
              'HomeAdBanner: chargement impossible '
              '${error.code} ${error.message}',
            );
            ad.dispose();
            if (!mounted) return;
            setState(() {
              _bannerAd = null;
              _loaded = false;
              _loading = false;
              _failed = true;
            });
          },
          onAdClicked: (Ad ad) {
            // Journal de preuve uniquement : aucun clic artificiel,
            // jamais. Le clic réel ouvre la destination de la pub
            // de test dans le navigateur, comportement SDK standard.
            debugPrint('HomeAdBanner: clic utilisateur sur la bannière.');
          },
        ),
      );
      _bannerAd = banner;
      _adSize = size;
      await banner.load();
    } on Object catch (e) {
      debugPrint('HomeAdBanner: chargement impossible ($e).');
      _loading = false;
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_slotVisible) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = S(Localizations.localeOf(context).languageCode);
    final banner = _bannerAd;
    final size = _adSize;
    final showAd = _loaded && banner != null && size != null;

    if (_eligible && !showAd && !_loading && !_failed) {
      // Chargement après le frame courant : pas de pub sur la
      // première frame, pas de setState pendant le build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _eligible) {
          _loadBanner(MediaQuery.sizeOf(context).width);
        }
      });
    }

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    s.t('ads.label'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
            if (showAd)
              SizedBox(
                width: size.width.toDouble(),
                height: size.height.toDouble(),
                child: AdWidget(ad: banner),
              )
            else
              AdBannerPlaceholder(
                strings: s,
                consentNeeded: !_eligible,
                failed:
                    _failed || _service.state.value == AdsServiceState.failed,
                onRetry: _retry,
                onConsent: _retry,
              ),
          ],
        ),
      ),
    );
  }
}

/// État honnête de l'emplacement bannière tant que la vraie pub
/// n'est pas chargée : chargement, consentement à choisir, ou échec
/// avec réessai. Ne simule jamais une publicité. Widget séparé pour
/// être capturable et testable sans le SDK.
class AdBannerPlaceholder extends StatelessWidget {
  const AdBannerPlaceholder({
    super.key,
    required this.strings,
    this.consentNeeded = false,
    this.failed = false,
    this.onRetry,
    this.onConsent,
  });

  final S strings;
  final bool consentNeeded;
  final bool failed;
  final VoidCallback? onRetry;
  final VoidCallback? onConsent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String message;
    final Widget action;
    if (consentNeeded) {
      message = strings.t('ads.consentNeeded');
      action = TextButton(
        onPressed: onConsent,
        child: Text(strings.t('ads.consentButton')),
      );
    } else if (failed) {
      message = strings.t('ads.failed');
      action = TextButton(
        onPressed: onRetry,
        child: Text(strings.t('ads.retry')),
      );
    } else {
      message = strings.t('ads.loading');
      action = const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(width: 12),
            action,
          ],
        ),
      ),
    );
  }
}
