#!/usr/bin/env python3
"""Generate assets/Izuru.icns in the tile-pastel style (icon-foundry):
dark plate #1a1920 (full-bleed, rx~18/144), inset pastel tile (15px inset,
rx~24/144), single-colour ink glyph (#1a1920) — here a tomato silhouette.

Run: python3 scripts/make-icon.py
Requires Pillow. Output: assets/Izuru.icns + assets/Izuru.iconset/ (sources).
"""
import math
import pathlib
import subprocess

from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets"
INK = (26, 25, 32, 255)          # #1a1920
PASTEL = (242, 179, 167, 255)    # soft tomato red, cf. feishin maroon #e6b0b0


def draw_icon(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = size / 144.0  # design units are the foundry 144px grid

    # dark plate, full bleed
    d.rounded_rectangle([0, 0, size, size], radius=54 * s, fill=INK)
    # inset pastel tile
    d.rounded_rectangle([15 * s, 15 * s, 129 * s, 129 * s], radius=64 * s, fill=PASTEL)

    # tomato glyph in ink: body circle + calyx star + stem.
    # Glyph box roughly centred in the tile, cf. foundry glyph scaling.
    cx, cy = 72 * s, 78 * s
    r = 34 * s
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=INK)
    # calyx star (10-point, flattened vertically like the foundry glyphs' fit)
    pts = []
    for i in range(10):
        ang = math.pi / 2 + i * math.pi / 5
        rad = (31 if i % 2 == 0 else 14) * s
        pts.append((cx + rad * math.cos(ang), (cy - r * 0.94) + rad * math.sin(ang) * 0.55))
    d.polygon(pts, fill=INK)
    d.rectangle([cx - 2.2 * s, cy - r - 13 * s, cx + 2.2 * s, cy - r + 3 * s], fill=INK)
    return img


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    master = draw_icon(1024)
    master.save(OUT / "icon-1024.png")
    iconset = OUT / "Izuru.iconset"
    iconset.mkdir(parents=True, exist_ok=True)
    specs = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]
    for name, px in specs:
        master.resize((px, px), Image.LANCZOS).save(iconset / name)
    subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(OUT / "Izuru.icns")], check=True)
    print(f"wrote {OUT / 'Izuru.icns'}")


if __name__ == "__main__":
    main()
