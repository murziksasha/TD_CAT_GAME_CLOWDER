#!/usr/bin/env python3
"""Generate Round 2 raster art for Clowder: Alley Siege:
- Cuts out AI-generated Honey cat portrait -> presentation/art/cats/honey.png & honey_sheet.png (10 frames, 1280x128)
- Renders supersampled painterly storybook sprites for hats, collars, bases, skin emblems, and mouse role badges.
"""
import math
import os
import sys
from PIL import Image, ImageDraw, ImageFilter

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HONEY_SRC = "/cursor/stores/user/grok-bot/agents/c0ea524f-acb7-4fd2-844b-9318087dd516/assets/bd0fc1d8e28652f23463c8267b835b3c4dfaf7102dcf3d139e834441cd0c355c.jpg"

CATS_DIR = os.path.join(REPO, "presentation", "art", "cats")
COSM_DIR = os.path.join(REPO, "presentation", "art", "cosmetics")
BADGE_DIR = os.path.join(REPO, "presentation", "art", "badges")
os.makedirs(COSM_DIR, exist_ok=True)
os.makedirs(BADGE_DIR, exist_ok=True)

OUTLINE = (72, 40, 22, 255)


def cutout_chromakey_green(src_path: str) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    px = im.load()

    # Step 1: Flood-fill from corners to find pure background green pixels
    from collections import deque
    visited = [[False] * w for _ in range(h)]
    q = deque()
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        q.append((sx, sy))
        visited[sy][sx] = True

    def is_bg_green(r, g, b):
        return g > 110 and g > r * 1.25 and g > b * 1.25

    bg_mask = [[False] * w for _ in range(h)]
    while q:
        x, y = q.popleft()
        r, g, b, a = px[x, y]
        if is_bg_green(r, g, b):
            bg_mask[y][x] = True
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Step 2: Apply transparency + soft edge despill
    for y in range(h):
        for x in range(w):
            if bg_mask[y][x]:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b, a = px[x, y]
                # Check if near background for green despill
                near_bg = False
                for dy in (-2, -1, 0, 1, 2):
                    for dx in (-2, -1, 0, 1, 2):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and bg_mask[ny][nx]:
                            near_bg = True
                            break
                    if near_bg:
                        break
                if near_bg:
                    excess = g - max(r, b)
                    if excess > 10:
                        # Despill green channel and feather alpha
                        new_g = max(r, b)
                        alpha = max(0, min(255, int(255 - excess * 2.4)))
                        px[x, y] = (r, new_g, b, alpha)
                else:
                    # Also handle any enclosed green pockets (e.g. between tail and body)
                    if g > 155 and g > r * 1.45 and g > b * 1.45:
                        px[x, y] = (0, 0, 0, 0)

    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    return im


def build_honey_assets():
    cut = cutout_chromakey_green(HONEY_SRC)

    # 1. Portrait honey.png (168x245 matching biscuit.png)
    pw, ph = 168, 245
    portrait = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    scale = min((pw - 12) / cut.width, (ph - 12) / cut.height)
    rw, rh = int(cut.width * scale), int(cut.height * scale)
    resized = cut.resize((rw, rh), Image.Resampling.LANCZOS)
    portrait.alpha_composite(resized, ((pw - rw) // 2, ph - rh - 4))
    portrait.save(os.path.join(CATS_DIR, "honey.png"))

    # 2. 10-frame animated sprite sheet honey_sheet.png (1280x128, 10 x 128x128)
    sheet = Image.new("RGBA", (1280, 128), (0, 0, 0, 0))
    # Frame specs: (scale_x, scale_y, offset_y, angle_deg, honey_splash_stage)
    # 0-3: idle bob, 4-5: windup crouch, 6-7: attack leap + honey splash, 8-9: recover
    frames = [
        (1.00, 1.00, 0, 0.0, 0),
        (1.02, 0.98, 1, -0.8, 0),
        (0.99, 1.01, -1, 0.5, 0),
        (1.01, 0.99, 0, 0.8, 0),
        (1.06, 0.92, 4, -4.5, 1),   # windup crouch
        (1.08, 0.89, 5, -6.0, 1),   # deep windup
        (0.94, 1.09, -9, 6.5, 2),   # attack leap + honey toss
        (0.96, 1.05, -5, 4.0, 3),   # follow-through splash
        (1.04, 0.95, 2, -1.5, 0),   # land squash
        (1.00, 1.00, 0, 0.0, 0),    # settle
    ]

    base_h = 104
    base_scale = base_h / cut.height
    base_w = int(cut.width * base_scale)

    for idx, (sx, sy, dy, ang, splash) in enumerate(frames):
        frame = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        fw = max(1, int(base_w * sx))
        fh = max(1, int(base_h * sy))
        sprite = cut.resize((fw, fh), Image.Resampling.LANCZOS)
        if abs(ang) > 0.01:
            sprite = sprite.rotate(ang, resample=Image.Resampling.BICUBIC, expand=True)
        px_x = (128 - sprite.width) // 2 - 4
        px_y = 122 - sprite.height + dy
        frame.alpha_composite(sprite, (px_x, px_y))

        draw = ImageDraw.Draw(frame)
        if splash == 1:
            # Glowing honey drop gathering on dipper
            draw.ellipse((86, 46, 98, 58), fill=(255, 206, 56, 235), outline=OUTLINE, width=2)
            draw.ellipse((89, 49, 93, 53), fill=(255, 248, 196, 255))
        elif splash == 2:
            # Big golden honey glob arcing forward
            draw.ellipse((90, 26, 114, 48), fill=(248, 184, 34, 245), outline=OUTLINE, width=2)
            draw.ellipse((95, 30, 103, 37), fill=(255, 245, 180, 255))
            draw.ellipse((80, 44, 90, 54), fill=(255, 208, 60, 225), outline=OUTLINE, width=1)
            # Little sparkle lines
            draw.line((102, 16, 108, 22), fill=(255, 242, 150, 240), width=2)
            draw.line((114, 24, 121, 20), fill=(255, 242, 150, 240), width=2)
        elif splash == 3:
            # Honey splash droplets
            draw.ellipse((98, 42, 116, 58), fill=(245, 178, 30, 230), outline=OUTLINE, width=2)
            draw.ellipse((102, 45, 108, 50), fill=(255, 242, 170, 240))
            draw.ellipse((88, 60, 98, 68), fill=(255, 202, 54, 210), outline=OUTLINE, width=1)
            draw.ellipse((110, 62, 119, 70), fill=(255, 202, 54, 190), outline=OUTLINE, width=1)

        sheet.alpha_composite(frame, (idx * 128, 0))

    sheet.save(os.path.join(CATS_DIR, "honey_sheet.png"))
    print("Saved honey.png and honey_sheet.png")


def make_ss(size=64, scale=4):
    im = Image.new("RGBA", (size * scale, size * scale), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im), scale


def save_ss(im, path, size=64):
    out = im.resize((size, size), Image.Resampling.LANCZOS)
    out.save(path)


def draw_hats():
    # 1. Crown of Yarn & Milestone Crown
    for fname, gem_col, body_col in [
        ("hat_crown_yarn.png", (228, 48, 66, 255), (250, 204, 52, 255)),
        ("hat_crown_milestone.png", (62, 176, 245, 255), (255, 216, 78, 255)),
    ]:
        im, d, s = make_ss(64)
        pts = [(10*s, 46*s), (8*s, 20*s), (22*s, 32*s), (32*s, 14*s), (42*s, 32*s), (56*s, 20*s), (54*s, 46*s)]
        d.polygon(pts, fill=body_col, outline=OUTLINE)
        d.line(pts + [pts[0]], fill=OUTLINE, width=3*s, joint="curve")
        # Rim band
        d.rounded_rectangle((10*s, 40*s, 54*s, 50*s), radius=4*s, fill=(232, 168, 28, 255), outline=OUTLINE, width=3*s)
        # Gemstones
        d.ellipse((27*s, 33*s, 37*s, 43*s), fill=gem_col, outline=OUTLINE, width=2*s)
        d.ellipse((29*s, 35*s, 33*s, 38*s), fill=(255, 240, 240, 230))
        d.ellipse((15*s, 37*s, 21*s, 43*s), fill=(255, 244, 170, 255), outline=OUTLINE, width=2*s)
        d.ellipse((43*s, 37*s, 49*s, 43*s), fill=(255, 244, 170, 255), outline=OUTLINE, width=2*s)
        # Crown tip pearls
        for px, py in [(8, 19), (32, 13), (56, 19)]:
            d.ellipse(((px-3)*s, (py-3)*s, (px+3)*s, (py+3)*s), fill=(255, 248, 214, 255), outline=OUTLINE, width=2*s)
        save_ss(im, os.path.join(COSM_DIR, fname))

    # 2. Captain's Tricorne
    im, d, s = make_ss(64)
    pts = [(6*s, 44*s), (16*s, 26*s), (32*s, 14*s), (48*s, 26*s), (58*s, 44*s), (32*s, 48*s)]
    d.polygon(pts, fill=(40, 52, 78, 255))
    d.line(pts + [pts[0]], fill=OUTLINE, width=3*s, joint="curve")
    # Gold trim
    d.line([(8*s, 43*s), (32*s, 46*s), (56*s, 43*s)], fill=(246, 206, 78, 255), width=4*s)
    # Brass anchor/button badge
    d.ellipse((28*s, 29*s, 36*s, 37*s), fill=(244, 196, 68, 255), outline=OUTLINE, width=2*s)
    save_ss(im, os.path.join(COSM_DIR, "hat_tricorne.png"))

    # 3. Royal Feathered Beret
    im, d, s = make_ss(64)
    # Feather plume
    d.polygon([(40*s, 26*s), (58*s, 8*s), (56*s, 20*s), (44*s, 32*s)], fill=(252, 244, 218, 255), outline=OUTLINE)
    d.line([(40*s, 26*s), (58*s, 8*s)], fill=OUTLINE, width=2*s)
    # Beret body
    d.ellipse((10*s, 18*s, 52*s, 48*s), fill=(172, 34, 68, 255), outline=OUTLINE, width=3*s)
    d.ellipse((16*s, 22*s, 40*s, 34*s), fill=(208, 60, 96, 180))
    # Gold band
    d.rounded_rectangle((12*s, 41*s, 50*s, 49*s), radius=3*s, fill=(242, 198, 72, 255), outline=OUTLINE, width=2*s)
    save_ss(im, os.path.join(COSM_DIR, "hat_royal_beret.png"))

    # 4. Astral Wizard Hat
    im, d, s = make_ss(64)
    # Brim
    d.ellipse((4*s, 38*s, 60*s, 54*s), fill=(58, 44, 138, 255), outline=OUTLINE, width=3*s)
    # Cone
    cone = [(14*s, 44*s), (34*s, 6*s), (50*s, 44*s)]
    d.polygon(cone, fill=(68, 52, 158, 255))
    d.line(cone + [cone[0]], fill=OUTLINE, width=3*s, joint="curve")
    # Gold star & crescent
    d.ellipse((28*s, 24*s, 36*s, 32*s), fill=(255, 228, 96, 255), outline=OUTLINE, width=2*s)
    d.ellipse((20*s, 35*s, 25*s, 40*s), fill=(255, 238, 140, 255))
    d.ellipse((40*s, 32*s, 44*s, 36*s), fill=(255, 238, 140, 255))
    save_ss(im, os.path.join(COSM_DIR, "hat_wizard_astral.png"))

    # 5. Winter Solstice: Frost Beanie
    im, d, s = make_ss(64)
    # Pom-pom
    d.ellipse((24*s, 6*s, 40*s, 22*s), fill=(246, 248, 252, 255), outline=OUTLINE, width=3*s)
    # Knit dome
    d.chord((12*s, 14*s, 52*s, 54*s), 180, 360, fill=(198, 48, 58, 255), outline=OUTLINE, width=3*s)
    # Snow stripe
    d.line([(16*s, 32*s), (48*s, 32*s)], fill=(235, 245, 255, 220), width=4*s)
    # Fluffy white cuff
    d.rounded_rectangle((10*s, 38*s, 54*s, 50*s), radius=6*s, fill=(244, 246, 252, 255), outline=OUTLINE, width=3*s)
    save_ss(im, os.path.join(COSM_DIR, "hat_winter_beanie.png"))

    # 6. Lantern Festival Cap
    im, d, s = make_ss(64)
    d.rounded_rectangle((12*s, 20*s, 52*s, 48*s), radius=10*s, fill=(214, 52, 38, 255), outline=OUTLINE, width=3*s)
    d.rounded_rectangle((10*s, 40*s, 54*s, 50*s), radius=4*s, fill=(248, 200, 62, 255), outline=OUTLINE, width=3*s)
    d.ellipse((26*s, 12*s, 38*s, 24*s), fill=(252, 212, 78, 255), outline=OUTLINE, width=2*s)
    # Glowing lantern tassel
    d.line([(50*s, 36*s), (57*s, 52*s)], fill=(248, 198, 58, 255), width=3*s)
    d.ellipse((53*s, 49*s, 61*s, 57*s), fill=(255, 224, 102, 255), outline=OUTLINE, width=2*s)
    save_ss(im, os.path.join(COSM_DIR, "hat_lantern_cap.png"))

    # 7. Royal Bloom: Floral Diadem
    im, d, s = make_ss(64)
    # Leaf vine band
    d.arc((10*s, 26*s, 54*s, 52*s), 180, 360, fill=(68, 152, 76, 255), width=5*s)
    # Three storybook blossoms
    for cx, cy, col in [(18, 34, (250, 148, 178, 255)), (32, 26, (255, 218, 86, 255)), (46, 34, (242, 134, 168, 255))]:
        for a in range(5):
            ang = a * math.tau / 5.0
            px = cx + math.cos(ang) * 5.5
            py = cy + math.sin(ang) * 5.5
            d.ellipse(((px-4)*s, (py-4)*s, (px+4)*s, (py+4)*s), fill=col, outline=OUTLINE, width=2*s)
        d.ellipse(((cx-3.5)*s, (cy-3.5)*s, (cx+3.5)*s, (cy+3.5)*s), fill=(255, 244, 180, 255), outline=OUTLINE, width=2*s)
    save_ss(im, os.path.join(COSM_DIR, "hat_floral_diadem.png"))


def draw_collars_and_bases():
    # Red Collar with brass bell
    im, d, s = make_ss(64)
    d.rounded_rectangle((10*s, 22*s, 54*s, 36*s), radius=6*s, fill=(214, 38, 46, 255), outline=OUTLINE, width=3*s)
    d.ellipse((25*s, 30*s, 39*s, 44*s), fill=(252, 208, 58, 255), outline=OUTLINE, width=3*s)
    d.ellipse((28*s, 33*s, 33*s, 37*s), fill=(255, 248, 200, 255))
    save_ss(im, os.path.join(COSM_DIR, "pip_red_collar.png"))

    # Striped Scarf
    im, d, s = make_ss(64)
    # Tail end
    d.rounded_rectangle((38*s, 28*s, 52*s, 54*s), radius=4*s, fill=(46, 112, 192, 255), outline=OUTLINE, width=3*s)
    d.rectangle((40*s, 38*s, 50*s, 44*s), fill=(248, 232, 184, 255))
    # Neck wrap
    d.rounded_rectangle((8*s, 20*s, 56*s, 36*s), radius=7*s, fill=(46, 112, 192, 255), outline=OUTLINE, width=3*s)
    for sx in (18, 30, 42):
        d.rectangle((sx*s, 22*s, (sx+5)*s, 34*s), fill=(248, 232, 184, 255))
    save_ss(im, os.path.join(COSM_DIR, "nibs_striped_scarf.png"))

    # Base: Velvet Cushion (96x64)
    im = Image.new("RGBA", (96*4, 64*4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = 4
    d.ellipse((6*s, 14*s, 90*s, 56*s), fill=(142, 28, 54, 245), outline=OUTLINE, width=3*s)
    d.ellipse((12*s, 18*s, 84*s, 50*s), fill=(176, 42, 74, 255), outline=(246, 202, 80, 255), width=3*s)
    # Corner tassels
    for tx, ty in [(10, 34), (86, 34), (48, 54)]:
        d.ellipse(((tx-5)*s, (ty-5)*s, (tx+5)*s, (ty+5)*s), fill=(246, 202, 80, 255), outline=OUTLINE, width=2*s)
    im.resize((96, 64), Image.Resampling.LANCZOS).save(os.path.join(COSM_DIR, "base_velvet_cushion.png"))

    # Base: Marble Plinth (96x64)
    im = Image.new("RGBA", (96*4, 64*4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((6*s, 18*s, 90*s, 54*s), radius=8*s, fill=(214, 212, 206, 248), outline=OUTLINE, width=3*s)
    d.rounded_rectangle((12*s, 14*s, 84*s, 46*s), radius=6*s, fill=(238, 236, 230, 255), outline=(146, 142, 134, 255), width=2*s)
    d.line([(20*s, 22*s), (42*s, 36*s), (68*s, 28*s)], fill=(185, 182, 174, 180), width=2*s)
    im.resize((96, 64), Image.Resampling.LANCZOS).save(os.path.join(COSM_DIR, "base_marble_plinth.png"))

    # Base: Golden Lotus (96x64)
    im = Image.new("RGBA", (96*4, 64*4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(8):
        ang = i * math.tau / 8.0
        px = 48 + math.cos(ang) * 28
        py = 34 + math.sin(ang) * 16
        d.ellipse(((px-14)*s, (py-10)*s, (px+14)*s, (py+10)*s), fill=(248, 202, 66, 238), outline=OUTLINE, width=2*s)
    d.ellipse((24*s, 20*s, 72*s, 48*s), fill=(255, 232, 128, 250), outline=OUTLINE, width=3*s)
    im.resize((96, 64), Image.Resampling.LANCZOS).save(os.path.join(COSM_DIR, "base_golden_lotus.png"))


def draw_skin_emblems():
    # Painterly brooch/mantle crest rendered for mythic & hero skins
    skins = [
        ("pip_golden_dandy", (250, 208, 68, 255), (178, 36, 56, 255)),
        ("duchess_bazaar_empress", (236, 170, 56, 255), (56, 176, 132, 255)),
        ("baron_storm_captain", (62, 102, 176, 255), (244, 206, 86, 255)),
        ("pebble_zen_keeper", (112, 198, 152, 255), (255, 236, 156, 255)),
        ("sable_velvet_phantom", (114, 72, 186, 255), (248, 214, 98, 255)),
        ("goldie_imperial_banker", (252, 196, 48, 255), (214, 86, 42, 255)),
        ("bub_alchemist_monarch", (96, 194, 84, 255), (250, 212, 72, 255)),
        ("mittens_winter_coat", (116, 182, 234, 255), (246, 248, 255, 255)),
        ("duchess_ember_eyes", (236, 102, 46, 255), (255, 216, 84, 255)),
    ]
    for skin_id, primary, accent in skins:
        im, d, s = make_ss(64)
        # Ornate diamond crest
        pts = [(32*s, 8*s), (52*s, 32*s), (32*s, 56*s), (12*s, 32*s)]
        d.polygon(pts, fill=primary)
        d.line(pts + [pts[0]], fill=OUTLINE, width=3*s, joint="curve")
        d.ellipse((21*s, 21*s, 43*s, 43*s), fill=accent, outline=OUTLINE, width=2*s)
        d.ellipse((25*s, 25*s, 31*s, 31*s), fill=(255, 250, 235, 220))
        save_ss(im, os.path.join(COSM_DIR, f"{skin_id}.png"))


def draw_mouse_badges():
    # 1. Healer badge (emerald heart/cross medallion)
    im, d, s = make_ss(48)
    d.ellipse((6*s, 6*s, 42*s, 42*s), fill=(48, 184, 88, 245), outline=OUTLINE, width=3*s)
    d.rounded_rectangle((20*s, 13*s, 28*s, 35*s), radius=2*s, fill=(246, 255, 246, 255))
    d.rounded_rectangle((13*s, 20*s, 35*s, 28*s), radius=2*s, fill=(246, 255, 246, 255))
    save_ss(im, os.path.join(BADGE_DIR, "badge_healer.png"), 48)

    # 2. Banner badge (crimson war pennant on brass pole)
    im, d, s = make_ss(48)
    d.line([(12*s, 42*s), (12*s, 6*s)], fill=(218, 174, 72, 255), width=4*s)
    d.ellipse((9*s, 4*s, 15*s, 10*s), fill=(252, 216, 86, 255), outline=OUTLINE, width=2*s)
    pennant = [(14*s, 9*s), (42*s, 16*s), (34*s, 21*s), (42*s, 27*s), (14*s, 31*s)]
    d.polygon(pennant, fill=(224, 52, 46, 255))
    d.line(pennant + [pennant[0]], fill=OUTLINE, width=2*s, joint="curve")
    d.line([(16*s, 19*s), (30*s, 19*s)], fill=(255, 214, 78, 255), width=3*s)
    save_ss(im, os.path.join(BADGE_DIR, "badge_banner.png"), 48)

    # 3. Shield badge (azure steel buckler)
    im, d, s = make_ss(48)
    shield = [(10*s, 10*s), (38*s, 10*s), (38*s, 26*s), (24*s, 42*s), (10*s, 26*s)]
    d.polygon(shield, fill=(72, 164, 232, 250))
    d.line(shield + [shield[0]], fill=OUTLINE, width=3*s, joint="curve")
    inner = [(15*s, 15*s), (33*s, 15*s), (33*s, 25*s), (24*s, 35*s), (15*s, 25*s)]
    d.polygon(inner, fill=(142, 214, 255, 240))
    save_ss(im, os.path.join(BADGE_DIR, "badge_shield.png"), 48)

    # 4. Golden Courier badge (shimmering gold coin/star)
    im, d, s = make_ss(48)
    d.ellipse((6*s, 6*s, 42*s, 42*s), fill=(252, 206, 48, 250), outline=OUTLINE, width=3*s)
    d.ellipse((12*s, 12*s, 36*s, 36*s), fill=(255, 234, 118, 255), outline=(196, 142, 24, 255), width=2*s)
    save_ss(im, os.path.join(BADGE_DIR, "badge_golden_courier.png"), 48)


if __name__ == "__main__":
    build_honey_assets()
    draw_hats()
    draw_collars_and_bases()
    draw_skin_emblems()
    draw_mouse_badges()
    print("All Round 2 raster assets generated successfully.")
