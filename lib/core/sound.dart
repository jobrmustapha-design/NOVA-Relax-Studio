import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'settings.dart';

/// Sons doux de NOVA Relax Studio.
///
/// Les fichiers `assets/sounds/<name>.wav` sont synthétisés par
/// `tools/generate_sounds.py` (originaux, volumes modestes). Un petit pool
/// de lecteurs en rotation permet des lectures qui se chevauchent (bulles,
/// ondulations) sans se couper. [play] ne lève jamais d'exception : tout
/// échec audio est silencieux, l'expérience continue sans son.
class NovaSound {
  NovaSound();

  /// Noms de sons valides (fichiers `assets/sounds/<name>.wav`).
  static const Set<String> names = {
    'tap',
    'pop',
    'chime',
    'breath',
    'ripple',
    'soft',
  };

  static const int _poolSize = 6;

  /// Interrupteur global, synchronisé avec le réglage utilisateur.
  bool enabled = true;

  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool _disposed = false;

  /// Prépare le pool et précharge les sons. Sans danger si appelé deux fois,
  /// et ne lève jamais d'exception.
  Future<void> init() async {
    if (_pool.isNotEmpty) return;
    _disposed = false;
    try {
      // Préchargement : la première lecture n'attend pas la copie de l'asset.
      await AudioCache.instance.loadAll([
        for (final name in names) 'sounds/$name.wav',
      ]);
    } catch (_) {
      // Le préchargement est un confort, pas une condition de lecture.
    }
    try {
      for (var i = 0; i < _poolSize; i++) {
        final player = AudioPlayer();
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        _pool.add(player);
      }
    } catch (_) {
      // Pool partiel ou vide : play() réessaiera ou restera silencieux.
    }
  }

  /// Joue le son [name] ('tap', 'pop', 'chime', 'breath', 'ripple', 'soft').
  ///
  /// No-op si [enabled] est faux, si le nom est inconnu ou après [dispose].
  /// Ne lève jamais d'exception.
  Future<void> play(String name) async {
    if (!enabled || _disposed || !names.contains(name)) return;
    try {
      if (_pool.isEmpty) await init();
      if (_pool.isEmpty || _disposed) return;
      final player = _pool[_next % _pool.length];
      _next++;
      await player.play(AssetSource('sounds/$name.wav'));
    } catch (_) {
      // Audio indisponible (plateforme, asset, focus…) : silence assumé.
    }
  }

  /// Libère tous les lecteurs. [play] devient ensuite un no-op
  /// (un nouvel [init] peut réactiver l'objet si besoin).
  Future<void> dispose() async {
    _disposed = true;
    final players = List<AudioPlayer>.of(_pool);
    _pool.clear();
    _next = 0;
    for (final player in players) {
      try {
        await player.dispose();
      } catch (_) {
        // Libération au mieux, jamais d'exception propagée.
      }
    }
  }
}

/// Retour haptique doux, uniquement si l'utilisateur l'a activé.
///
/// [strong] pour les moments marquants (réussite, fin de session),
/// sinon un simple clic de sélection. Ne lève jamais d'exception.
void novaHaptic(NovaSettings settings, {bool strong = false}) {
  if (!settings.haptics) return;
  try {
    final future = strong
        ? HapticFeedback.mediumImpact()
        : HapticFeedback.selectionClick();
    unawaited(future.catchError((Object _) {}));
  } catch (_) {
    // Haptique indisponible sur cet appareil : rien à faire.
  }
}
