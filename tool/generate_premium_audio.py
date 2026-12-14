#!/usr/bin/env python3
"""Synthèse originale des 4 ambiances premium de NOVA Relax Studio V4.

Aucun échantillon externe : tout est synthétisé ici (bruits filtrés par FFT,
gouttes, chants d'oiseaux en chirps FM, vagues modulées, grillons pulsés,
chouette lointaine), avec une petite réverbération à convolution générée
elle aussi en code. Graines fixes : la sortie est reproductible à l'identique.

Format : WAV mono 16-bit, 22050 Hz (fichiers ~1 Mo, utilisables hors ligne).
Boucles sans clic : chaque ambiance est rendue sur `durée + crossfade`,
puis la queue est repliée sur la tête en fondu égal-puissance (sin/cos) ;
les modulations lentes sont périodiques sur la durée de boucle et les
événements (gouttes, oiseaux…) qui franchissent la fin réapparaissent au
début, donc la jonction est continue en amplitude et en texture.

Niveaux : normalisation RMS modeste par ambiance (voir RMS_TARGETS_DB),
plafond de crête 0.55 — aucun clipping, volumes doux par construction.

Dépendance : numpy (synthèse vectorisée). Le reste est stdlib (wave).

Usage : python3 tool/generate_premium_audio.py
Sortie : assets/sounds/ambience_{rain,forest,waves,night}.wav
"""

import os
import sys
import wave

try:
    import numpy as np
except ImportError:  # pragma: no cover
    sys.exit("numpy est requis : pip install numpy")

SAMPLE_RATE = 22050
CROSSFADE_S = 2.0          # queue repliée sur la tête (fondu égal-puissance)
PEAK_CAP = 0.55            # plafond de crête après normalisation

# Durées de boucle (s) et niveau RMS cible (dBFS) par ambiance.
AMBIENCES = {
    "rain":   {"duration": 24.0, "rms_db": -21.0, "seed": 20261214},
    "forest": {"duration": 28.0, "rms_db": -24.0, "seed": 20261215},
    "waves":  {"duration": 24.0, "rms_db": -21.0, "seed": 20261216},
    "night":  {"duration": 24.0, "rms_db": -25.0, "seed": 20261217},
}


# --------------------------------------------------------------------------
# Briques de synthèse
# --------------------------------------------------------------------------

def _freqs(n):
    return np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)


def lowpass_mag(f, cutoff, order=2):
    return 1.0 / np.sqrt(1.0 + (f / cutoff) ** (2 * order))


def highpass_mag(f, cutoff, order=2):
    return 1.0 / np.sqrt(1.0 + (cutoff / np.maximum(f, 1e-6)) ** (2 * order))


def shaped_noise(rng, n, mag):
    """Bruit gaussien stationnaire de spectre `mag` (phases aléatoires).

    Normalisé à RMS 1. Le filtrage par FFT rend le signal périodique sur
    sa longueur, ce qui aide la boucle.
    """
    phase = rng.uniform(0.0, 2.0 * np.pi, size=mag.shape)
    spectrum = mag * np.exp(1j * phase)
    spectrum[0] = 0.0  # pas de composante continue
    x = np.fft.irfft(spectrum, n=n)
    rms = np.sqrt(np.mean(x ** 2))
    return x / rms if rms > 0 else x


def pink_noise(rng, n, alpha=0.6, lp=None, hp=None):
    """Bruit « rose » doux : pente spectrale 1/f^alpha + filtres optionnels."""
    f = _freqs(n)
    mag = 1.0 / np.power(f + 60.0, alpha)
    if lp:
        mag = mag * lowpass_mag(f, lp)
    if hp:
        mag = mag * highpass_mag(f, hp)
    return shaped_noise(rng, n, mag)


def band_noise(rng, n, lo, hi, order=2):
    f = _freqs(n)
    mag = highpass_mag(f, lo, order) * lowpass_mag(f, hi, order)
    return shaped_noise(rng, n, mag)


def slow_envelope(rng, n, cutoff_hz=0.25):
    """Enveloppe aléatoire très lente, normalisée dans ~[-1, 1]."""
    f = _freqs(n)
    x = shaped_noise(rng, n, lowpass_mag(f, cutoff_hz, order=3))
    return np.clip(x / 2.2, -1.0, 1.0)


def periodic_lfo(t, duration, cycles, phase=0.0):
    """Sinus dont la période divise la boucle : continu à la jonction."""
    return np.sin(2.0 * np.pi * cycles * t / duration + phase)


def add_event(buf, start_s, signal):
    """Additionne `signal` dans `buf` à partir de `start_s` (tronqué aux bords)."""
    start = int(round(start_s * SAMPLE_RATE))
    end = min(len(buf), start + len(signal))
    if start < 0 or end <= start:
        return
    buf[start:end] += signal[: end - start]


def raised_env(n, power=1.5):
    """Enveloppe en cloche douce (0 aux deux bouts) de longueur n."""
    if n <= 1:
        return np.zeros(max(n, 0))
    u = np.arange(n) / (n - 1)
    return np.sin(np.pi * u) ** power


def chirp(freq_start, freq_end, duration_s, amp, vibrato_hz=0.0,
          vibrato_depth=0.0, harmonic=0.0):
    """Glissement de fréquence enveloppé (syllabe d'oiseau, goutte, chouette)."""
    n = max(2, int(round(duration_s * SAMPLE_RATE)))
    t = np.arange(n) / SAMPLE_RATE
    u = t / duration_s
    freq = freq_start + (freq_end - freq_start) * u
    if vibrato_hz > 0:
        freq = freq * (1.0 + vibrato_depth * np.sin(2 * np.pi * vibrato_hz * t))
    phase = 2.0 * np.pi * np.cumsum(freq) / SAMPLE_RATE
    env = np.sin(np.pi * np.power(u, 0.75)) ** 2  # attaque un peu plus vive
    x = np.sin(phase)
    if harmonic > 0:
        x = x + harmonic * np.sin(2.0 * phase)
    return amp * env * x


def add_reverb(rng, x, wet=0.25, decay_s=0.5, lp_hz=3200.0):
    """Réverbération d'espace : convolution avec un bruit décroissant filtré."""
    ir_n = int(decay_s * SAMPLE_RATE)
    f = _freqs(ir_n)
    ir = shaped_noise(rng, ir_n, lowpass_mag(f, lp_hz))
    ir *= np.exp(-np.arange(ir_n) / (0.16 * SAMPLE_RATE))
    size = 1 << int(np.ceil(np.log2(len(x) + ir_n)))
    wet_sig = np.fft.irfft(
        np.fft.rfft(x, size) * np.fft.rfft(ir, size), size
    )[: len(x)]
    dry_rms = np.sqrt(np.mean(x ** 2)) or 1.0
    wet_rms = np.sqrt(np.mean(wet_sig ** 2)) or 1.0
    return x + wet_sig * (wet * dry_rms / wet_rms)


def cap_peak(x, cap):
    """Plafonne la crête d'une couche d'événements (évite tout éclat dur)."""
    peak = np.max(np.abs(x)) if len(x) else 0.0
    return x * (cap / peak) if peak > cap else x


def loop_fold(x, duration_s):
    """Replie la queue (crossfade) sur la tête : boucle sans clic.

    `x` couvre durée + CROSSFADE_S. À l'échantillon 0 on entend la suite
    naturelle du dernier échantillon (x[n]) ; le fondu égal-puissance
    bascule ensuite vers la tête, donc ni saut d'amplitude ni trou.
    """
    n = int(round(duration_s * SAMPLE_RATE))
    xf = int(round(CROSSFADE_S * SAMPLE_RATE))
    out = x[:n].copy()
    w = np.arange(xf) / xf
    out[:xf] = (x[:xf] * np.sin(0.5 * np.pi * w)
                + x[n:n + xf] * np.cos(0.5 * np.pi * w))
    return out


# --------------------------------------------------------------------------
# Les 4 ambiances (compositions originales)
# --------------------------------------------------------------------------

def rain(rng, duration):
    """Pluie douce : fond rose feutré, crépitement de gouttes, plinks rares."""
    total = duration + CROSSFADE_S
    n = int(round(total * SAMPLE_RATE))
    t = np.arange(n) / SAMPLE_RATE

    # Fond : bruit rose passe-bas, respiration lente périodique.
    base = pink_noise(rng, n, alpha=0.55, lp=900.0, hp=170.0)
    swell = 0.88 + 0.16 * periodic_lfo(t, duration, 2, 0.7) \
        + 0.08 * periodic_lfo(t, duration, 5, 2.1)
    mix = 1.00 * base * swell

    # Crépitement : bruit aigu modulé vite et irrégulièrement (gouttes).
    patter = band_noise(rng, n, 1700.0, 6500.0)
    patter_env = 0.55 + 0.45 * slow_envelope(rng, n, cutoff_hz=9.0)
    mix += 0.58 * patter * patter_env * swell

    # Rumeur grave très discrète (pluie au loin).
    mix += 0.08 * pink_noise(rng, n, alpha=1.1, lp=160.0)

    # Gouttes individuelles : éclats de bruit filtrés + plink sinusoïdal doux.
    drops = np.zeros(n)
    plinks = np.zeros(n)
    for _ in range(130):
        start = rng.uniform(0.0, duration)
        dur = rng.uniform(0.03, 0.08)
        m = int(dur * SAMPLE_RATE)
        burst = rng.standard_normal(m) * np.exp(-np.arange(m) / (0.012 * SAMPLE_RATE))
        add_event(drops, start, rng.uniform(0.10, 0.30) * burst)
        if rng.random() < 0.35:
            f0 = rng.uniform(2200.0, 3400.0)
            add_event(plinks, start,
                      chirp(f0, f0 * 0.55, rng.uniform(0.05, 0.10),
                            rng.uniform(0.02, 0.05)))
    # Le filtrage de la couche gouttes évite tout éclat agressif.
    f = _freqs(n)
    drops = shaped_filter(drops, highpass_mag(f, 1100.0) * lowpass_mag(f, 7000.0))
    mix += 0.9 * cap_peak(drops, 0.35) + add_reverb(rng, plinks, wet=0.30, decay_s=0.4)
    return mix


def shaped_filter(x, mag):
    """Filtre un signal existant par réponse en magnitude (phase nulle)."""
    spectrum = np.fft.rfft(x) * mag
    spectrum[0] = 0.0
    return np.fft.irfft(spectrum, n=len(x))


def forest(rng, duration):
    """Forêt : feuillage en houle lente, oiseaux discrets, ruisseau lointain."""
    total = duration + CROSSFADE_S
    n = int(round(total * SAMPLE_RATE))
    t = np.arange(n) / SAMPLE_RATE

    # Feuillage : bruit rose en bande moyenne, houles périodiques.
    leaves = pink_noise(rng, n, alpha=0.5, lp=2200.0, hp=320.0)
    swell = 0.80 + 0.22 * periodic_lfo(t, duration, 2, 1.3) \
        + 0.12 * periodic_lfo(t, duration, 3, 4.0)
    mix = 0.85 * leaves * swell

    # Ruisseau lointain + air aigu très léger.
    mix += 0.13 * pink_noise(rng, n, alpha=0.35, hp=2400.0)
    mix += 0.06 * band_noise(rng, n, 5000.0, 9000.0) * swell

    # Frissons de feuilles : bouffées de bruit enveloppées.
    rustles = np.zeros(n)
    for _ in range(12):
        dur = rng.uniform(0.35, 0.9)
        m = int(dur * SAMPLE_RATE)
        add_event(rustles, rng.uniform(0.0, duration),
                  rng.standard_normal(m) * raised_env(m, 1.8))
    f = _freqs(n)
    rustles = shaped_filter(rustles, highpass_mag(f, 900.0) * lowpass_mag(f, 5200.0))
    rustle_rms = np.sqrt(np.mean(rustles ** 2)) or 1.0
    mix += cap_peak(rustles * (0.16 / rustle_rms), 0.35)

    # Oiseaux : phrases de 2 à 5 syllabes chirpées, espacées, niveau discret,
    # avec une touche d'espace (réverbération) pour la profondeur.
    birds = np.zeros(n)
    phrase_starts = [1.4, 5.6, 10.1, 14.8, 18.4, 22.7, 26.2]
    for start in phrase_starts:
        start += rng.uniform(-0.5, 0.5)
        base_f = rng.uniform(2900.0, 4500.0)
        amp = rng.uniform(0.17, 0.27)
        pattern = rng.integers(0, 3)  # 0 montant, 1 descendant, 2 trille
        cursor = start
        for _ in range(int(rng.integers(2, 6))):
            dur = rng.uniform(0.09, 0.19)
            if pattern == 0:
                f0, f1 = base_f, base_f * rng.uniform(1.12, 1.30)
            elif pattern == 1:
                f0, f1 = base_f * rng.uniform(1.10, 1.25), base_f * 0.92
            else:
                f0 = base_f * rng.uniform(0.96, 1.08)
                f1 = base_f * rng.uniform(0.96, 1.08)
            add_event(birds, cursor,
                      chirp(f0, f1, dur, amp, vibrato_hz=rng.uniform(18, 30),
                            vibrato_depth=0.012, harmonic=0.18))
            cursor += dur + rng.uniform(0.07, 0.22)
    mix += add_reverb(rng, birds, wet=0.35, decay_s=0.55)
    return mix


def waves(rng, duration):
    """Vagues : houle grave asymétrique, écume retardée, crépitement d'écume."""
    total = duration + CROSSFADE_S
    n = int(round(total * SAMPLE_RATE))
    t = np.arange(n) / SAMPLE_RATE

    # 3 vagues par boucle (8 s), montée plus vive que la descente,
    # amplitude différente à chaque vague (modulation périodique lente).
    u = (t % 8.0) / 8.0
    swell = np.sin(np.pi * np.power(u, 0.72)) ** 2
    wave_gain = 0.92 + 0.16 * periodic_lfo(t, duration, 1, 1.0)
    body_env = (0.40 + 0.60 * swell) * wave_gain

    # Corps de la vague + grondement grave.
    mix = 1.00 * pink_noise(rng, n, alpha=0.85, lp=520.0) * np.power(body_env, 1.2)
    mix += 0.35 * pink_noise(rng, n, alpha=1.2, lp=130.0) * body_env

    # Écume : bande aiguë qui culmine après la crête puis s'étale.
    u_foam = (u - 0.14) % 1.0
    foam = np.sin(np.pi * np.power(u_foam, 0.55)) ** 3
    foam_env = (0.20 + 0.80 * foam) * wave_gain
    mix += 0.62 * band_noise(rng, n, 650.0, 4600.0) * foam_env

    # Crépitement des bulles d'écume, dense seulement quand l'écume est là.
    ticks = np.zeros(n)
    for _ in range(260):
        start = rng.uniform(0.0, duration)
        idx = min(n - 1, int(start * SAMPLE_RATE))
        if rng.random() > foam_env[idx]:
            continue
        m = int(rng.uniform(0.008, 0.025) * SAMPLE_RATE)
        burst = rng.standard_normal(m) * np.exp(-np.arange(m) / (0.004 * SAMPLE_RATE))
        add_event(ticks, start, rng.uniform(0.05, 0.16) * burst)
    f = _freqs(n)
    ticks = shaped_filter(ticks, highpass_mag(f, 1800.0) * lowpass_mag(f, 8000.0))
    mix += 0.8 * cap_peak(ticks, 0.30)
    return mix


def night(rng, duration):
    """Nuit : grillons doux pulsés, air grave, chouette très lointaine."""
    total = duration + CROSSFADE_S
    n = int(round(total * SAMPLE_RATE))
    t = np.arange(n) / SAMPLE_RATE

    # Air nocturne grave + feuillage à peine audible.
    swell = 0.85 + 0.18 * periodic_lfo(t, duration, 2, 2.6)
    mix = 0.45 * pink_noise(rng, n, alpha=1.05, lp=280.0) * swell
    mix += 0.16 * pink_noise(rng, n, alpha=0.55, lp=1900.0, hp=380.0) * swell

    # Grillons : 3 voix, porteuses aiguës pulsées, phrases qui s'allument
    # et s'éteignent lentement. Amplitudes faibles : fond, pas solo.
    crickets = np.zeros(n)
    voices = [
        # (fréquence, pulsations/s, amplitude crête, phrases (début, durée))
        (4150.0, 21.0, 0.130, [(0.0, 9.0), (11.0, 13.5)]),
        (4620.0, 17.0, 0.100, [(3.5, 8.0), (15.0, 9.5)]),
        (3780.0, 25.0, 0.085, [(6.0, 7.5), (18.5, 6.0)]),
    ]
    for freq, rate, amp, phrases in voices:
        wobble = 1.0 + 0.004 * np.sin(2 * np.pi * 0.7 * t + freq)
        carrier = np.sin(2 * np.pi * freq * np.cumsum(wobble) / SAMPLE_RATE)
        pulses = (0.5 + 0.5 * np.sin(2 * np.pi * rate * t + freq)) ** 3
        gate = np.zeros(n)
        for start, dur in phrases:
            m = int(dur * SAMPLE_RATE)
            add_event(gate, start, raised_env(m, 1.2))
        crickets += amp * carrier * pulses * np.clip(gate, 0.0, 1.0)
    mix += crickets

    # Chouette lointaine : deux hululements doux, puis un seul plus faible.
    owl = np.zeros(n)
    add_event(owl, 7.2, chirp(335.0, 288.0, 0.38, 0.20, harmonic=0.25))
    add_event(owl, 8.15, chirp(325.0, 282.0, 0.44, 0.17, harmonic=0.25))
    add_event(owl, 18.6, chirp(330.0, 286.0, 0.40, 0.11, harmonic=0.25))
    mix += add_reverb(rng, owl, wet=0.45, decay_s=0.7, lp_hz=1400.0)
    return mix


BUILDERS = {"rain": rain, "forest": forest, "waves": waves, "night": night}


# --------------------------------------------------------------------------
# Normalisation et écriture
# --------------------------------------------------------------------------

def normalize(x, rms_db):
    """Gain vers le RMS cible, sans jamais dépasser le plafond de crête."""
    # Limiteur doux (tanh) : dompte les crêtes rares des vagues/gouttes
    # pour un niveau perçu homogène entre ambiances, sans pompage audible.
    rms0 = np.sqrt(np.mean(x ** 2)) or 1.0
    knee = 3.0 * rms0
    x = knee * np.tanh(x / knee)
    rms = np.sqrt(np.mean(x ** 2)) or 1.0
    peak = np.max(np.abs(x)) or 1.0
    gain = min((10.0 ** (rms_db / 20.0)) / rms, PEAK_CAP / peak)
    return x * gain


def write_wav(path, x):
    frames = (np.clip(x, -1.0, 1.0) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)        # mono
        wav.setsampwidth(2)        # 16-bit
        wav.setframerate(SAMPLE_RATE)
        wav.writeframes(frames)


def main():
    project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = os.path.join(project_root, "assets", "sounds")
    os.makedirs(out_dir, exist_ok=True)
    print(f"{'fichier':<24}{'durée':>7}{'taille':>11}{'RMS':>9}{'crête':>8}"
          f"{'saut boucle':>13}")
    for name, cfg in AMBIENCES.items():
        rng = np.random.default_rng(cfg["seed"])
        rendered = BUILDERS[name](rng, cfg["duration"])
        loop = normalize(loop_fold(rendered, cfg["duration"]), cfg["rms_db"])
        path = os.path.join(out_dir, f"ambience_{name}.wav")
        write_wav(path, loop)
        rms_db = 20.0 * np.log10(np.sqrt(np.mean(loop ** 2)))
        jump = abs(loop[0] - loop[-1])
        print(f"{os.path.basename(path):<24}{cfg['duration']:>6.1f}s"
              f"{os.path.getsize(path):>10}o{rms_db:>7.1f}dB"
              f"{np.max(np.abs(loop)):>8.3f}{jump:>13.5f}")


if __name__ == "__main__":
    main()
