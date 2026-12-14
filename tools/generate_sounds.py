#!/usr/bin/env python3
"""Synthèse originale des 6 sons doux de NOVA Relax Studio V3 Pro.

Stdlib uniquement (wave / math / struct). Chaque son est construit à partir
de sinus enveloppés (attaque et relâchement en cosinus surélevé, donc début
et fin à zéro : aucun clic), en mono 16-bit à 44100 Hz. Le pic de chaque
son est normalisé vers une cible modeste (<= 0.45), donc aucun clipping.

Usage : python3 tools/generate_sounds.py
Sortie : assets/sounds/{tap,pop,chime,breath,ripple,soft}.wav
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 44100


def envelope(t, duration, attack, release):
    """Enveloppe douce : montée/descente en cosinus surélevé, plateau entre."""
    if t < 0.0 or t >= duration:
        return 0.0
    if attack > 0.0 and t < attack:
        return 0.5 - 0.5 * math.cos(math.pi * t / attack)
    remaining = duration - t
    if release > 0.0 and remaining < release:
        return 0.5 - 0.5 * math.cos(math.pi * remaining / release)
    return 1.0


def tone(freq, t, duration, attack, release, decay=0.0, phase=0.0):
    """Sinus pur enveloppé, avec décroissance exponentielle optionnelle."""
    env = envelope(t, duration, attack, release)
    if decay > 0.0:
        env *= math.exp(-decay * t)
    return env * math.sin(2.0 * math.pi * freq * t + phase)


def render(duration, sample_fn):
    count = int(round(duration * SAMPLE_RATE))
    return [sample_fn(i / SAMPLE_RATE) for i in range(count)]


# --- Les 6 sons (compositions originales, fréquences choisies à la main) ---

def tap():
    # Petit contact feutré : fondamentale grave + harmonique discrète, très court.
    def sample(t):
        return (
            0.85 * tone(523.25, t, 0.14, 0.004, 0.12, decay=22.0)
            + 0.25 * tone(1046.50, t, 0.14, 0.004, 0.10, decay=30.0)
        )
    return 0.14, sample, 0.32


def pop():
    # Bulle douce : la hauteur glisse vers le haut pendant que le son s'éteint.
    duration = 0.20

    def sample(t):
        # Phase intégrée d'un glissement 380 -> 760 Hz (montée exponentielle).
        k = math.log(760.0 / 380.0) / duration
        phase = 2.0 * math.pi * 380.0 * (math.exp(k * t) - 1.0) / k
        env = envelope(t, duration, 0.006, 0.16) * math.exp(-9.0 * t)
        return env * math.sin(phase)
    return duration, sample, 0.36


def chime():
    # Carillon clair : fondamentale + harmoniques qui s'éteignent plus vite.
    duration = 1.10

    def sample(t):
        return (
            0.70 * tone(1046.50, t, duration, 0.005, 0.55, decay=3.2)
            + 0.28 * tone(2093.00, t, duration, 0.005, 0.40, decay=5.5)
            + 0.12 * tone(3139.96, t, duration, 0.005, 0.25, decay=8.0)
            + 0.18 * tone(523.25, t, duration, 0.005, 0.60, decay=2.6)
        )
    return duration, sample, 0.34


def breath():
    # Souffle lent : deux sinus graves en gonflement sinusoïdal (inspire/expire).
    duration = 1.60

    def sample(t):
        swell = math.sin(math.pi * t / duration) ** 2  # 0 -> 1 -> 0, très doux
        return swell * (
            0.65 * math.sin(2.0 * math.pi * 196.00 * t)
            + 0.35 * math.sin(2.0 * math.pi * 293.66 * t)
            + 0.15 * math.sin(2.0 * math.pi * 392.00 * t)
        )
    return duration, sample, 0.30


def ripple():
    # Trois gouttes descendantes qui se chevauchent, comme des ronds dans l'eau.
    duration = 0.95
    drops = [(0.00, 880.00), (0.16, 659.25), (0.34, 523.25)]

    def sample(t):
        total = 0.0
        for start, freq in drops:
            local = t - start
            if local >= 0.0:
                total += 0.70 * tone(freq, local, 0.60, 0.005, 0.45, decay=6.0)
                total += 0.18 * tone(freq * 2.0, local, 0.60, 0.005, 0.30, decay=9.0)
        return total
    return duration, sample, 0.34


def soft():
    # Accord chaud et rond (do-mi-sol) en fondu lent, confirmation apaisée.
    duration = 0.70

    def sample(t):
        return (
            0.45 * tone(261.63, t, duration, 0.06, 0.45)
            + 0.35 * tone(329.63, t, duration, 0.06, 0.45)
            + 0.30 * tone(392.00, t, duration, 0.06, 0.45)
        )
    return duration, sample, 0.30


SOUNDS = {
    "tap": tap,
    "pop": pop,
    "chime": chime,
    "breath": breath,
    "ripple": ripple,
    "soft": soft,
}


def write_wav(path, samples, peak_target):
    peak = max((abs(s) for s in samples), default=0.0)
    gain = (peak_target / peak) if peak > 0.0 else 0.0
    frames = b"".join(
        struct.pack("<h", max(-32767, min(32767, int(round(s * gain * 32767)))))
        for s in samples
    )
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)       # mono
        wav.setsampwidth(2)       # 16-bit
        wav.setframerate(SAMPLE_RATE)
        wav.writeframes(frames)
    return peak * gain


def main():
    project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = os.path.join(project_root, "assets", "sounds")
    os.makedirs(out_dir, exist_ok=True)
    for name, builder in SOUNDS.items():
        duration, sample_fn, peak_target = builder()
        samples = render(duration, sample_fn)
        path = os.path.join(out_dir, name + ".wav")
        final_peak = write_wav(path, samples, peak_target)
        print(
            f"{name}.wav : {duration:.2f}s, {len(samples)} échantillons, "
            f"pic {final_peak:.3f}, {os.path.getsize(path)} octets"
        )


if __name__ == "__main__":
    main()
