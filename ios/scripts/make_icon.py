"""Renders the Tadabbur app icon (dawn over the horizon) as a 1024x1024 PNG.

Usage: python3 ios/scripts/make_icon.py <output.png>
iOS applies the rounded-corner mask itself, so the tile is a full square.
"""
import sys
from PIL import Image, ImageDraw

SCALE = 4  # supersample for smooth edges
SIZE = 1024
S = SIZE * SCALE / 100  # brand mark is drawn on a 100-unit grid

INK = (0x1F, 0x2A, 0x2E, 255)
AMBER = (0xC8, 0x87, 0x4A, 255)
PARCHMENT = (0xF5, 0xEF, 0xE3)


def line(draw, x1, x2, y, width, opacity):
    w = width * S
    color = PARCHMENT + (int(255 * opacity),)
    draw.line([(x1 * S, y * S), (x2 * S, y * S)], fill=color, width=int(w))
    r = w / 2
    for x in (x1 * S, x2 * S):  # round caps
        draw.ellipse([x - r, y * S - r, x + r, y * S + r], fill=color)


def main(out_path):
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), INK)
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    # Rising half-sun: centre (50, 58), radius 18, upper half only
    draw.pieslice([32 * S, 40 * S, 68 * S, 76 * S], start=180, end=360, fill=AMBER)
    line(draw, 22, 78, 58, 3, 1.0)
    line(draw, 32, 68, 68, 2.5, 0.45)
    line(draw, 40, 60, 76, 2.5, 0.25)

    img = Image.alpha_composite(img, overlay).convert("RGB")
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    img.save(out_path, "PNG")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "AppIcon-1024.png")
