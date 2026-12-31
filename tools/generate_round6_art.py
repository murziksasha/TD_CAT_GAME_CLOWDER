#!/usr/bin/env python3
"""Fallback generator for the Round 6 (2027 trends) art in presentation/art/round6/.

The 14 Round 6 PNGs are painted storybook art (repainted to match the cat
portraits). This script only draws the old flat placeholder shapes, so by default
it NEVER overwrites an existing file: it writes a placeholder only when the file
is missing. Pass --force to regenerate placeholders anyway (this destroys the
painted art, so don't).
"""
import os
import sys

FORCE = "--force" in sys.argv[1:]
SKIPPED = []
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "presentation", "art", "round6")
os.makedirs(OUT_DIR, exist_ok=True)


def _save(img, filename: str) -> None:
    path = os.path.join(OUT_DIR, filename)
    if os.path.exists(path) and not FORCE:
        SKIPPED.append(filename)
        return
    img.save(path)


def make_card_frame(filename: str, border_rgb, accent_rgb):
    img = Image.new("RGBA", (128, 176), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Rounded wooden frame with transparent outer corners
    d.rounded_rectangle([4, 4, 123, 171], radius=14, fill=(44, 34, 26, 235), outline=border_rgb + (255,), width=4)
    d.rounded_rectangle([12, 12, 115, 102], radius=8, fill=(240, 228, 204, 255), outline=accent_rgb + (255,), width=2)
    d.rounded_rectangle([12, 110, 115, 163], radius=6, fill=(60, 48, 38, 230), outline=accent_rgb + (180,), width=2)
    # Corner rivets
    for cx, cy in [(12, 12), (115, 12), (12, 163), (115, 163)]:
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=accent_rgb + (255,))
    _save(img, filename)


def make_relic_icon(filename: str, primary, secondary, shape: str):
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 6, 58, 58], fill=(38, 30, 24, 220), outline=primary + (255,), width=3)
    if shape == "bell":
        d.pieslice([16, 16, 48, 50], 180, 360, fill=primary + (255,))
        d.rectangle([16, 32, 48, 44], fill=primary + (255,))
        d.ellipse([27, 43, 37, 52], fill=secondary + (255,))
    elif shape == "crown":
        d.polygon([(14, 44), (18, 22), (27, 34), (32, 18), (37, 34), (46, 22), (50, 44)], fill=primary + (255,), outline=secondary + (255,))
        d.rectangle([14, 42, 50, 48], fill=secondary + (255,))
    elif shape == "yarn":
        d.ellipse([16, 16, 48, 48], fill=primary + (255,), outline=secondary + (255,), width=2)
        d.arc([18, 20, 46, 44], 20, 200, fill=secondary + (255,), width=2)
        d.arc([20, 24, 44, 48], 200, 360, fill=secondary + (255,), width=2)
    else:
        d.line([(16, 32), (48, 22)], fill=primary + (255,), width=3)
        d.line([(16, 36), (48, 36)], fill=secondary + (255,), width=3)
        d.line([(16, 40), (48, 48)], fill=primary + (255,), width=3)
    _save(img, filename)


def make_yard_building(filename: str, roof_rgb, wall_rgb, accent_rgb):
    img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Soft ground shadow
    d.ellipse([14, 70, 82, 88], fill=(20, 16, 12, 95))
    # Walls
    d.rounded_rectangle([20, 42, 76, 80], radius=6, fill=wall_rgb + (255,), outline=(48, 34, 24, 255), width=2)
    # Pitched cozy roof
    d.polygon([(12, 46), (48, 16), (84, 46)], fill=roof_rgb + (255,), outline=(48, 34, 24, 255))
    # Door & warm window
    d.rounded_rectangle([40, 56, 56, 80], radius=4, fill=(84, 54, 34, 255))
    d.rectangle([26, 52, 36, 62], fill=accent_rgb + (255,), outline=(48, 34, 24, 255))
    d.rectangle([60, 52, 70, 62], fill=accent_rgb + (255,), outline=(48, 34, 24, 255))
    _save(img, filename)


make_card_frame("card_frame_cat.png", (217, 140, 74), (245, 208, 122))
make_card_frame("card_frame_spell.png", (130, 96, 210), (206, 178, 255))
make_card_frame("card_frame_building.png", (82, 168, 118), (168, 232, 190))

make_relic_icon("relic_brass_bell.png", (232, 185, 49), (160, 110, 30), "bell")
make_relic_icon("relic_crown_of_clowder.png", (245, 205, 78), (210, 82, 82), "crown")
make_relic_icon("relic_yarn_spool.png", (214, 108, 142), (245, 224, 186), "yarn")
make_relic_icon("relic_lucky_whisker.png", (245, 236, 214), (232, 185, 49), "whisker")

make_yard_building("yard_cafe.png", (186, 82, 58), (238, 218, 186), (255, 224, 130))
make_yard_building("yard_cushions.png", (200, 90, 110), (244, 224, 206), (255, 210, 140))
make_yard_building("yard_workshop.png", (96, 122, 146), (214, 202, 186), (255, 208, 110))
make_yard_building("yard_fish_pond.png", (61, 148, 184), (176, 222, 234), (255, 166, 77))
make_yard_building("yard_yarn_fountain.png", (166, 116, 206), (232, 224, 240), (255, 220, 150))
make_yard_building("yard_lantern_tree.png", (76, 148, 86), (146, 102, 68), (255, 224, 96))
make_yard_building("yard_royal_gazebo.png", (232, 185, 49), (246, 238, 216), (255, 240, 170))

if SKIPPED:
    print("Kept %d existing painted Round 6 PNG(s) (use --force to overwrite): %s" % (len(SKIPPED), ", ".join(SKIPPED)))
print("Done. Round 6 art dir:", os.path.normpath(OUT_DIR))
