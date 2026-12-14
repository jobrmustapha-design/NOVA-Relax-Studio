#!/usr/bin/env python3
"""Génère l'icône originale NOVA Relax Studio (orbe cyan, anneau or, bleu nuit).

100 % code (PIL), aucun asset externe. Palette alignée sur
lib/core/nova_theme.dart : deepNavy #050E1F, navy #0A1B33,
surface #102642, cyan #22D3EE, gold #E8B84B.

Sorties dans android/app/src/main/res/ :
- mipmap-*/ic_launcher.png            (legacy, fond bleu nuit plein cadre)
- mipmap-*/ic_launcher_foreground.png (premier plan adaptive, fond transparent)
- mipmap-anydpi-v26/ic_launcher.xml   (adaptive icon + monochrome)
- drawable/ic_launcher_background.xml (dégradé bleu nuit de l'adaptive icon)

Usage : python3 tools/generate_icon.py [--preview /tmp/apercu.png]
"""

import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android" / "app" / "src" / "main" / "res"

DEEP_NAVY = (5, 14, 31)       # #050E1F
NAVY = (10, 27, 51)           # #0A1B33
SURFACE = (16, 38, 66)        # #102642
CYAN = (34, 211, 238)         # #22D3EE
CYAN_DEEP = (0, 107, 125)     # #006B7D
CYAN_PALE = (207, 250, 254)   # #CFFAFE
GOLD = (232, 184, 75)         # #E8B84B
GOLD_PALE = (247, 220, 154)   # #F7DC9A
WHITE = (255, 255, 255)

BASE = 2048  # canvas maître, réduit ensuite en LANCZOS (anti-aliasing)

# densités : (dossier, taille legacy 48dp, taille foreground 108dp)
DENSITIES = [
    ("mipmap-mdpi", 48, 108),
    ("mipmap-hdpi", 72, 162),
    ("mipmap-xhdpi", 96, 216),
    ("mipmap-xxhdpi", 144, 324),
    ("mipmap-xxxhdpi", 192, 432),
]


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def orb_color(t):
    """t=0 bord de l'orbe -> t=1 cœur lumineux."""
    if t < 0.55:
        return lerp(CYAN_DEEP, CYAN, t / 0.55)
    return lerp(CYAN, CYAN_PALE, (t - 0.55) / 0.45)


def background(size):
    """Dégradé vertical bleu nuit + halo central + étoiles discrètes."""
    col = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / (size - 1)
        col.putpixel((0, y), lerp(DEEP_NAVY, SURFACE, t) if t > 0.45
                     else lerp(DEEP_NAVY, NAVY, t / 0.45))
    img = col.resize((size, size)).convert("RGBA")

    halo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(halo)
    r = size * 0.46
    c = size / 2
    d.ellipse([c - r, c - r, c + r, c + r], fill=SURFACE + (150,))
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(size * 0.10)))

    rng = random.Random(20261214)  # déterministe
    stars = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(stars)
    placed = 0
    while placed < 110:
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        if math.hypot(x - c, y - c) < size * 0.43:
            continue  # garder l'orbe et l'anneau dégagés
        r = rng.uniform(1.2, 3.6) * size / BASE
        color = rng.choice([WHITE, CYAN, GOLD_PALE])
        d.ellipse([x - r, y - r, x + r, y + r],
                  fill=color + (rng.randint(50, 170),))
        placed += 1
    img.alpha_composite(stars.filter(ImageFilter.GaussianBlur(1.2)))
    return img


def orb_layer(size, scale):
    """Orbe + anneau or + satellite, fond transparent.

    scale=1.0 pour l'icône legacy ; ~0.72 pour le foreground adaptive
    (contenu dans la zone sûre centrale de 66/108).
    """
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    c = size / 2
    radius = size * 0.295 * scale          # orbe
    ring_r = size * 0.375 * scale          # anneau
    ring_w = max(2.0, size * 0.020 * scale)

    # Halo cyan diffus derrière l'orbe.
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    gr = radius * 1.5
    d.ellipse([c - gr, c - gr, c + gr, c + gr], fill=CYAN + (95,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(radius * 0.38)))

    # Trajectoire orbitale fantôme (cercle complet très discret).
    d = ImageDraw.Draw(img)
    d.ellipse([c - ring_r, c - ring_r, c + ring_r, c + ring_r],
              outline=GOLD + (55,), width=max(1, round(ring_w * 0.5)))

    # Orbe : cercles concentriques décalés vers le reflet (haut-gauche).
    steps = 380
    for i in range(steps + 1):
        t = i / steps
        r = radius * (1 - t)
        cx = c - radius * 0.34 * t
        cy = c - radius * 0.38 * t
        d.ellipse([cx - r, cy - r, cx + r, cy + r],
                  fill=orb_color(t) + (255,))

    # Reflet spéculaire + ombre basse, masqués par l'orbe.
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse(
        [c - radius, c - radius, c + radius, c + radius], fill=255)
    shine = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shine)
    sx, sy = c - radius * 0.36, c - radius * 0.44
    sd.ellipse([sx - radius * 0.30, sy - radius * 0.17,
                sx + radius * 0.30, sy + radius * 0.17],
               fill=WHITE + (165,))
    sd.ellipse([c - radius * 0.85, c + radius * 0.45,
                c + radius * 0.85, c + radius * 1.25],
               fill=DEEP_NAVY + (80,))
    shine = shine.filter(ImageFilter.GaussianBlur(radius * 0.09))
    shine.putalpha(Image.composite(shine.getchannel("A"),
                                   Image.new("L", (size, size), 0), mask))
    img.alpha_composite(shine)

    # Anneau or principal, interrompu en haut à droite pour le satellite.
    d = ImageDraw.Draw(img)
    d.arc([c - ring_r, c - ring_r, c + ring_r, c + ring_r],
          start=-8, end=292, fill=GOLD + (240,), width=round(ring_w))
    # Extrémités arrondies de l'arc.
    for ang in (-8, 292):
        x = c + ring_r * math.cos(math.radians(ang))
        y = c + ring_r * math.sin(math.radians(ang))
        rr = ring_w / 2
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=GOLD + (240,))

    # Satellite doré dans l'ouverture de l'anneau, avec halo.
    ang = math.radians(-38)
    px, py = c + ring_r * math.cos(ang), c + ring_r * math.sin(ang)
    pr = size * 0.033 * scale
    sat_glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(sat_glow).ellipse(
        [px - pr * 2.4, py - pr * 2.4, px + pr * 2.4, py + pr * 2.4],
        fill=GOLD + (130,))
    img.alpha_composite(sat_glow.filter(ImageFilter.GaussianBlur(pr * 0.9)))
    d = ImageDraw.Draw(img)
    d.ellipse([px - pr, py - pr, px + pr, py + pr], fill=GOLD + (255,))
    d.ellipse([px - pr * 0.45, py - pr * 0.55,
               px + pr * 0.25, py + pr * 0.15], fill=GOLD_PALE + (255,))
    return img


def render_legacy():
    img = background(BASE)
    img.alpha_composite(orb_layer(BASE, scale=1.0))
    return img.convert("RGB")


def render_foreground():
    return orb_layer(BASE, scale=0.72)


ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Adaptive icon NOVA Relax Studio, générée par tools/generate_icon.py. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""

BACKGROUND_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Fond adaptive icon : dégradé bleu nuit du thème NOVA. -->
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <gradient
        android:angle="270"
        android:startColor="#050E1F"
        android:centerColor="#0A1B33"
        android:endColor="#102642" />
</shape>
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", help="chemin PNG d'aperçu 512px (optionnel)")
    args = parser.parse_args()

    if not RES.is_dir():
        raise SystemExit(f"Dossier introuvable : {RES}")

    legacy = render_legacy()
    foreground = render_foreground()

    for folder, legacy_px, fg_px in DENSITIES:
        out = RES / folder
        out.mkdir(parents=True, exist_ok=True)
        legacy.resize((legacy_px, legacy_px), Image.LANCZOS).save(
            out / "ic_launcher.png")
        foreground.resize((fg_px, fg_px), Image.LANCZOS).save(
            out / "ic_launcher_foreground.png")
        print(f"{folder}: ic_launcher.png {legacy_px}px, "
              f"ic_launcher_foreground.png {fg_px}px")

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(ADAPTIVE_XML, encoding="utf-8")
    (RES / "drawable" / "ic_launcher_background.xml").write_text(
        BACKGROUND_XML, encoding="utf-8")
    print("mipmap-anydpi-v26/ic_launcher.xml + "
          "drawable/ic_launcher_background.xml")

    if args.preview:
        legacy.resize((512, 512), Image.LANCZOS).save(args.preview)
        print(f"Aperçu : {args.preview}")


if __name__ == "__main__":
    main()
