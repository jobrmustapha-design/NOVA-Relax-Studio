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
///
/// Les ambiances premium en boucle (pluie, forêt, vagues, nuit) sont
/// synthétisées par `tool/generate_premium_audio.py` et jouées via
/// [playAmbience] / [stopAmbience] / [setAmbienceVolume] (voir
/// [PremiumAmbience] et [AmbiencePlayer]).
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

  bool _enabled = true;

  /// Interrupteur global, synchronisé avec le réglage utilisateur
  /// (`NovaSettings.sound`, recopié ici par `main.dart`).
  ///
  /// Passer à `false` arrête aussi l'ambiance en cours (fondu rapide) :
  /// couper le son dans les réglages coupe donc tout, immédiatement.
  /// Repasser à `true` ne relance pas l'ambiance tout seul ; c'est à
  /// l'écran qui l'a demandée de rappeler [playAmbience] si besoin.
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    if (!value) unawaited(ambience.stop());
  }

  /// Lecteur d'ambiance dédié (boucle + fondus), séparé du pool de sons
  /// courts pour ne jamais être coupé par un `tap` ou un `pop`.
  final AmbiencePlayer ambience = AmbiencePlayer();

  /// Ambiance en cours de lecture, ou `null`.
  PremiumAmbience? get currentAmbience => ambience.current;

  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool _disposed = false;

  /// Prépare le pool et précharge les sons courts. Sans danger si appelé
  /// deux fois, et ne lève jamais d'exception.
  ///
  /// Les ambiances (~1 Mo chacune) ne sont volontairement pas préchargées :
  /// elles sont lues à la demande depuis l'asset, hors ligne.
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

  /// Démarre l'ambiance [ambience] en boucle, avec fondu d'entrée.
  ///
  /// Si une autre ambiance joue déjà, les deux se croisent en fondu
  /// (crossfade) sans silence ni clic. No-op si [enabled] est faux
  /// (réglage son coupé) ou après [dispose]. [volume] (0..1) devient le
  /// nouveau volume d'ambiance si fourni. Ne lève jamais d'exception.
  Future<void> playAmbience(PremiumAmbience ambience, {double? volume}) async {
    if (!enabled || _disposed) return;
    await this.ambience.play(ambience, volume: volume);
  }

  /// Arrête l'ambiance en cours avec un fondu de sortie propre.
  /// Sans effet si rien ne joue. Ne lève jamais d'exception.
  Future<void> stopAmbience() => ambience.stop();

  /// Règle le volume d'ambiance (0..1, borné), appliqué immédiatement
  /// si une ambiance joue et mémorisé pour les suivantes.
  Future<void> setAmbienceVolume(double volume) => ambience.setVolume(volume);

  /// Libère tous les lecteurs (sons courts et ambiance). [play] et
  /// [playAmbience] deviennent ensuite des no-op (un nouvel [init] peut
  /// réactiver les sons courts si besoin).
  Future<void> dispose() async {
    _disposed = true;
    await ambience.dispose();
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

/// Les 4 ambiances premium, synthétisées en code (aucun échantillon
/// externe) par `tool/generate_premium_audio.py`, WAV mono 22050 Hz
/// 16-bit, boucles sans clic (crossfade de queue sur tête), hors ligne :
///
/// | Ambiance | Fichier                    | Boucle | Taille    | RMS    |
/// |----------|----------------------------|--------|-----------|--------|
/// | rain     | ambience_rain.wav          | 24 s   | 1 058 444 | -21 dB |
/// | forest   | ambience_forest.wav        | 28 s   | 1 234 844 | -24 dB |
/// | waves    | ambience_waves.wav         | 24 s   | 1 058 444 | -21 dB |
/// | night    | ambience_night.wav         | 24 s   | 1 058 444 | -25 dB |
enum PremiumAmbience { rain, forest, waves, night }

/// Chemin d'asset et durée de boucle de chaque [PremiumAmbience].
extension PremiumAmbienceAsset on PremiumAmbience {
  /// Nom de fichier sans extension, dans `assets/sounds/`.
  String get assetName => switch (this) {
        PremiumAmbience.rain => 'ambience_rain',
        PremiumAmbience.forest => 'ambience_forest',
        PremiumAmbience.waves => 'ambience_waves',
        PremiumAmbience.night => 'ambience_night',
      };

  /// Chemin relatif aux assets, tel qu'attendu par [AssetSource].
  String get assetPath => 'sounds/$assetName.wav';

  /// Durée d'une boucle du fichier (lecture en `ReleaseMode.loop`).
  Duration get loopDuration => switch (this) {
        PremiumAmbience.forest => const Duration(seconds: 28),
        PremiumAmbience.rain ||
        PremiumAmbience.waves ||
        PremiumAmbience.night =>
          const Duration(seconds: 24),
      };
}

/// Lecteur d'ambiance en boucle : fondu d'entrée/sortie, crossfade entre
/// ambiances, volume réglable, arrêt propre. Ne lève jamais d'exception.
///
/// Deux lecteurs en alternance permettent le vrai crossfade : la nouvelle
/// ambiance monte pendant que l'ancienne descend, puis l'ancienne est
/// arrêtée. Un compteur de génération annule tout fondu devenu obsolète
/// (appels rapides play/stop/play) sans laisser de lecteur orphelin.
class AmbiencePlayer {
  AmbiencePlayer({double volume = 0.8})
      : _volume = volume.clamp(0.0, 1.0).toDouble();

  /// Fondu d'entrée quand rien ne jouait.
  static const Duration fadeInDuration = Duration(milliseconds: 1200);

  /// Fondu de sortie à l'arrêt.
  static const Duration fadeOutDuration = Duration(milliseconds: 800);

  /// Crossfade quand on change d'ambiance en cours de lecture.
  static const Duration crossfadeDuration = Duration(milliseconds: 1500);

  static const Duration _fadeStep = Duration(milliseconds: 40);

  final List<AudioPlayer?> _players = [null, null];
  final List<double> _playerVolumes = [0.0, 0.0];
  int _active = 0;
  PremiumAmbience? _current;
  bool _playing = false;
  bool _disposed = false;
  int _generation = 0;
  double _volume;

  /// Ambiance en cours, ou `null` si arrêtée / en fondu de sortie.
  PremiumAmbience? get current => _current;

  /// Vrai si une ambiance joue (fondu d'entrée inclus).
  bool get isPlaying => _playing;

  /// Volume d'ambiance courant (0..1).
  double get volume => _volume;

  Future<AudioPlayer> _player(int index) async {
    final existing = _players[index];
    if (existing != null) return existing;
    final player = AudioPlayer();
    await player.setPlayerMode(PlayerMode.mediaPlayer);
    await player.setReleaseMode(ReleaseMode.loop);
    _players[index] = player;
    return player;
  }

  /// Joue [ambience] en boucle. Si c'est déjà l'ambiance en cours, ajuste
  /// seulement le volume. Sinon fondu d'entrée, ou crossfade depuis
  /// l'ambiance précédente. Ne lève jamais d'exception.
  Future<void> play(PremiumAmbience ambience, {double? volume}) async {
    if (_disposed) return;
    if (volume != null) _volume = volume.clamp(0.0, 1.0).toDouble();
    if (_playing && _current == ambience) {
      await setVolume(_volume);
      return;
    }
    final generation = ++_generation;
    final nextIndex = 1 - _active;
    try {
      final next = await _player(nextIndex);
      if (generation != _generation || _disposed) return;
      await next.setVolume(0.0);
      _playerVolumes[nextIndex] = 0.0;
      await next.play(AssetSource(ambience.assetPath));
      if (generation != _generation || _disposed) {
        // Un stop/play plus récent a pris la main : ne pas laisser ce
        // lecteur démarrer dans le dos du nouvel état.
        try {
          await next.stop();
        } catch (_) {}
        return;
      }
      final previousIndex = _active;
      _active = nextIndex;
      _current = ambience;
      _playing = true;
      final hadPrevious = _players[previousIndex] != null &&
          _playerVolumes[previousIndex] > 0.0;
      await _fade(
        generation,
        hadPrevious ? crossfadeDuration : fadeInDuration,
        fadeInIndex: nextIndex,
        fadeOutIndexes: [previousIndex],
      );
      if (generation == _generation) {
        try {
          await _players[previousIndex]?.stop();
        } catch (_) {}
        _playerVolumes[previousIndex] = 0.0;
      }
    } catch (_) {
      // Audio indisponible : on reste silencieux, état cohérent.
      if (generation == _generation) {
        _playing = false;
        _current = null;
      }
    }
  }

  /// Arrête l'ambiance avec un fondu de sortie, puis stoppe les lecteurs
  /// (les deux, au cas où un crossfade était en cours). Sans effet si
  /// rien ne joue. Ne lève jamais d'exception.
  Future<void> stop({Duration fade = fadeOutDuration}) async {
    final generation = ++_generation;
    _playing = false;
    _current = null;
    if (_players.every((p) => p == null)) return;
    await _fade(generation, fade, fadeOutIndexes: [0, 1]);
    if (generation != _generation) return;
    for (var i = 0; i < _players.length; i++) {
      try {
        await _players[i]?.stop();
      } catch (_) {}
      _playerVolumes[i] = 0.0;
    }
  }

  /// Règle le volume (0..1, borné) : immédiat si une ambiance joue,
  /// mémorisé sinon. Pendant un fondu d'entrée/crossfade, le fondu vise
  /// la nouvelle valeur. Ne lève jamais d'exception.
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0).toDouble();
    if (!_playing || _disposed) return;
    _playerVolumes[_active] = _volume;
    try {
      await _players[_active]?.setVolume(_volume);
    } catch (_) {}
  }

  /// Libère les deux lecteurs. [play] devient ensuite un no-op.
  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    _playing = false;
    _current = null;
    for (var i = 0; i < _players.length; i++) {
      try {
        await _players[i]?.dispose();
      } catch (_) {}
      _players[i] = null;
      _playerVolumes[i] = 0.0;
    }
  }

  /// Rampe de volume douce (courbe smoothstep) : [fadeInIndex] monte de
  /// son volume actuel vers [_volume] (lu à chaque pas, donc
  /// [setVolume] pendant le fondu est honoré), chaque index de
  /// [fadeOutIndexes] descend vers 0. Abandonne dès qu'une opération
  /// plus récente incrémente la génération.
  Future<void> _fade(
    int generation,
    Duration duration, {
    int? fadeInIndex,
    List<int> fadeOutIndexes = const [],
  }) async {
    final starts = List<double>.of(_playerVolumes);
    final steps = (duration.inMilliseconds / _fadeStep.inMilliseconds)
        .ceil()
        .clamp(1, 1000);
    for (var step = 1; step <= steps; step++) {
      if (generation != _generation || _disposed) return;
      await Future<void>.delayed(_fadeStep);
      if (generation != _generation || _disposed) return;
      final t = step / steps;
      final smooth = t * t * (3.0 - 2.0 * t);
      if (fadeInIndex != null) {
        final target =
            starts[fadeInIndex] + (_volume - starts[fadeInIndex]) * smooth;
        await _applyVolume(fadeInIndex, target);
      }
      for (final index in fadeOutIndexes) {
        if (index == fadeInIndex) continue;
        await _applyVolume(index, starts[index] * (1.0 - smooth));
      }
    }
  }

  Future<void> _applyVolume(int index, double volume) async {
    final clamped = volume.clamp(0.0, 1.0).toDouble();
    _playerVolumes[index] = clamped;
    try {
      await _players[index]?.setVolume(clamped);
    } catch (_) {}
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
