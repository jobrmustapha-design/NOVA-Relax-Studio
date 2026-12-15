/// Bannière publicitaire adaptative de l'écran d'accueil.
///
/// Placement imposé par la politique NOVA (voir [AdPolicy]) :
///  - écran d'accueil UNIQUEMENT, en bas de l'écran, dans le flux de mise
///    en page (jamais en surimpression) ;
///  - jamais pendant une session, jamais au lancement ;
///  - jamais pour un utilisateur Premium ;
///  - séparée des contrôles interactifs par une marge (voir [_topGap]) ;
///  - se masque proprement (hauteur 0, aucun espace réservé) dès que
///    l'utilisateur n'est pas éligible, que le consentement UMP interdit
///    les demandes, ou que le chargement échoue.
///
/// Usage (bas de l'écran d'accueil) :
/// ```dart
/// HomeAdBanner(isPremium: settings.isPremium)
/// ```
library;

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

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

  /// Premium = zéro publicité : le widget ne charge rien et reste invisible.
  final bool isPremium;

  /// `true` pendant une session d'expérience (défense en profondeur :
  /// ce widget ne doit de toute façon vivre que sur l'accueil).
  final bool isInSession;

  /// `true` pendant l'écran de lancement / première frame.
  final bool isLaunch;

  /// Service publicitaire (défaut : [AdsService.instance]).
  final AdsService? service;

  @override
  State<HomeAdBanner> createState() => _HomeAdBannerState();
}

class _HomeAdBannerState extends State<HomeAdBanner> {
  /// Marge minimale entre la bannière et tout contrôle interactif au-dessus.
  static const double _topGap = 16;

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

  @override
  void initState() {
    super.initState();
    _service.consentStatus.addListener(_onConsentChanged);
  }

  @override
  void didUpdateWidget(HomeAdBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_eligible) {
      // Passage en Premium, entrée en session… : retrait immédiat.
      _disposeBanner();
    }
  }

  @override
  void dispose() {
    _service.consentStatus.removeListener(_onConsentChanged);
    _disposeBanner();
    super.dispose();
  }

  void _onConsentChanged() {
    if (!mounted) return;
    if (!_eligible) {
      _disposeBanner();
    }
    setState(() {}); // Réévalue l'éligibilité et déclenche le chargement.
  }

  void _disposeBanner() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _adSize = null;
    _loaded = false;
    _loading = false;
  }

  Future<void> _loadBanner(double width) async {
    if (_loading || _loaded || _failed) return;
    final unitId = _service.config.bannerUnitId;
    if (unitId == null || !_service.canRequestAds) return;
    _loading = true;
    try {
      await _loadBannerInner(width, unitId);
    } on Object catch (e) {
      // Le SDK pub ne doit jamais tuer l'accueil.
      debugPrint('HomeAdBanner: chargement impossible ($e).');
      _loading = false;
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _loadBannerInner(double width, String unitId) async {
    // Taille adaptative ancrée, calculée pour la largeur disponible.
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
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _loaded = true;
            _loading = false;
          });
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          // Échec = masquage propre, sans boucle de réessai agressive.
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
      ),
    );
    _bannerAd = banner;
    _adSize = size;
    await banner.load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_eligible || _failed) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (!_loaded && !_loading) {
          // Chargement différé après le frame courant (pas de setState
          // pendant le build, pas de pub sur la première frame).
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _eligible) _loadBanner(width);
          });
        }
        final banner = _bannerAd;
        final size = _adSize;
        if (!_loaded || banner == null || size == null) {
          // Rien à montrer tant que la pub n'est pas chargée :
          // aucun espace réservé, aucun saut de mise en page imposé.
          return const SizedBox.shrink();
        }
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: _topGap),
            child: SizedBox(
              width: size.width.toDouble(),
              height: size.height.toDouble(),
              child: AdWidget(ad: banner),
            ),
          ),
        );
      },
    );
  }
}
