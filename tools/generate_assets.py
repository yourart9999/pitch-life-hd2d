#!/usr/bin/env python3
"""Generates cohesive, crisp pixel-art spritesheets (32x32 x 4 frames),
HD-2D stadium & town textures, 16x16 item icons, and 192x192 app icon."""

import math
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES_DIR = os.path.join(ROOT, "assets/sprites")
TEXTURES_DIR = os.path.join(ROOT, "assets/textures")
ICONS_DIR = os.path.join(ROOT, "assets/icons")
os.makedirs(SPRITES_DIR, exist_ok=True)
os.makedirs(TEXTURES_DIR, exist_ok=True)
os.makedirs(ICONS_DIR, exist_ok=True)


def darken(c, f=0.68):
    return (int(c[0] * f), int(c[1] * f), int(c[2] * f), c[3] if len(c) > 3 else 255)


def lighten(c, f=1.22):
    return (min(255, int(c[0] * f)), min(255, int(c[1] * f)), min(255, int(c[2] * f)), c[3] if len(c) > 3 else 255)


def draw_character_frame(img, ox, skin, hair, jersey, shorts, accent, is_suit=False, has_cap=False, frame=0):
    px = img.load()

    def p(x, y, col):
        if 0 <= x < 32 and 0 <= y < 32:
            px[ox + x, y] = col

    def rect(x0, y0, x1, y1, col):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                p(x, y, col)

    outline = (18, 20, 28, 255)
    hair_d = darken(hair, 0.72)
    skin_d = darken(skin, 0.85)
    jersey_d = darken(jersey, 0.75)
    jersey_l = lighten(jersey, 1.18)
    shorts_d = darken(shorts, 0.75)

    # Bob offset for walk/kick animation
    bob = -1 if frame in (1, 3) else 0
    leg_l = 0
    leg_r = 0
    arm_l = 0
    arm_r = 0
    if frame == 1:
        leg_l, leg_r = -1, 1
        arm_l, arm_r = 1, -1
    elif frame == 2:
        leg_l, leg_r = 1, -1
        arm_l, arm_r = -1, 1
    elif frame == 3: # Kick / action
        leg_l, leg_r = 0, -2
        arm_l, arm_r = -1, 1

    # Head outline & fill (y: 4..13)
    rect(11, 4 + bob, 20, 13 + bob, outline)
    rect(12, 5 + bob, 19, 12 + bob, skin)
    rect(12, 11 + bob, 19, 12 + bob, skin_d)

    # Hair or Cap
    if has_cap:
        rect(10, 3 + bob, 21, 6 + bob, outline)
        rect(11, 4 + bob, 20, 6 + bob, accent)
        rect(12, 6 + bob, 22, 7 + bob, darken(accent, 0.8))
    else:
        rect(11, 3 + bob, 20, 7 + bob, outline)
        rect(12, 4 + bob, 19, 6 + bob, hair)
        rect(12, 4 + bob, 14, 5 + bob, lighten(hair, 1.25))
        p(12, 7 + bob, hair_d)
        p(19, 7 + bob, hair_d)

    # Eyes (expressive pixel eyes)
    p(14, 9 + bob, outline)
    p(17, 9 + bob, outline)
    p(14, 8 + bob, (255, 255, 255, 255))
    p(17, 8 + bob, (255, 255, 255, 255))

    # Torso / Jersey or Suit (y: 14..22)
    rect(10, 14 + bob, 21, 22 + bob, outline)
    rect(11, 15 + bob, 20, 21 + bob, jersey)
    rect(11, 15 + bob, 13, 21 + bob, jersey_l)
    rect(18, 15 + bob, 20, 21 + bob, jersey_d)

    if is_suit:
        # White shirt V + tie
        rect(15, 15 + bob, 16, 19 + bob, (240, 244, 248, 255))
        rect(15, 16 + bob, 16, 20 + bob, accent)
    else:
        # Football jersey chest stripe & collar
        rect(11, 17 + bob, 20, 18 + bob, accent)
        rect(14, 14 + bob, 17, 15 + bob, accent)

    # Arms
    rect(8, 15 + bob + arm_l, 10, 20 + bob + arm_l, outline)
    rect(9, 16 + bob + arm_l, 9, 19 + bob + arm_l, jersey_l)
    p(9, 20 + bob + arm_l, skin)

    rect(21, 15 + bob + arm_r, 23, 20 + bob + arm_r, outline)
    rect(22, 16 + bob + arm_r, 22, 19 + bob + arm_r, jersey_d)
    p(22, 20 + bob + arm_r, skin)

    # Shorts / Trousers (y: 22..25)
    rect(11, 22 + bob, 20, 25 + bob, outline)
    rect(12, 22 + bob, 19, 24 + bob, shorts)
    rect(16, 22 + bob, 19, 24 + bob, shorts_d)

    # Legs & Boots cleanly connected to shorts (y: 24+bob .. 30)
    ly_top = 24 + bob
    ly_bot = min(30, 29 + bob + leg_l)
    rect(11, ly_top, 14, ly_bot, outline)
    rect(12, ly_top + 1, 13, max(ly_top + 1, ly_bot - 2), skin if not is_suit else shorts)
    rect(12, max(ly_top + 1, ly_bot - 2), 13, max(ly_top + 1, ly_bot - 1), accent if not is_suit else shorts_d)
    rect(12, ly_bot, 14, ly_bot, (30, 32, 38, 255))

    ry_top = 24 + bob
    ry_bot = min(30, 29 + bob + leg_r)
    rx_shift = 2 if frame == 3 else 0
    rect(17 + rx_shift, ry_top, 20 + rx_shift, ry_bot, outline)
    rect(18 + rx_shift, ry_top + 1, 19 + rx_shift, max(ry_top + 1, ry_bot - 2), skin if not is_suit else shorts)
    rect(18 + rx_shift, max(ry_top + 1, ry_bot - 2), 19 + rx_shift, max(ry_top + 1, ry_bot - 1), accent if not is_suit else shorts_d)
    rect(18 + rx_shift, ry_bot, 20 + rx_shift, ry_bot, (30, 32, 38, 255))


def make_character_sheet(filename, **kwargs):
    img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        draw_character_frame(img, f * 32, frame=f, **kwargs)
    img.save(os.path.join(SPRITES_DIR, filename))


def generate_characters():
    skin_a = (242, 198, 162, 255)
    skin_b = (224, 174, 138, 255)
    skin_c = (248, 212, 182, 255)

    # Hero Player (White/Gold trim - cleanly modulated by club jersey or crisp default azure)
    make_character_sheet("player.png", skin=skin_a, hair=(34, 26, 24, 255),
                         jersey=(38, 128, 236, 255), shorts=(24, 42, 86, 255), accent=(250, 210, 62, 255))
    make_character_sheet("teammate_a.png", skin=skin_b, hair=(52, 34, 22, 255),
                         jersey=(48, 142, 232, 255), shorts=(26, 48, 92, 255), accent=(240, 244, 252, 255))
    make_character_sheet("teammate_b.png", skin=skin_c, hair=(28, 24, 30, 255),
                         jersey=(48, 142, 232, 255), shorts=(26, 48, 92, 255), accent=(240, 244, 252, 255))
    make_character_sheet("rival.png", skin=skin_a, hair=(130, 44, 32, 255),
                         jersey=(48, 142, 232, 255), shorts=(26, 48, 92, 255), accent=(255, 160, 48, 255))
    make_character_sheet("gk.png", skin=skin_b, hair=(36, 30, 26, 255),
                         jersey=(240, 192, 36, 255), shorts=(30, 34, 42, 255), accent=(42, 180, 96, 255))
    make_character_sheet("opponent.png", skin=skin_a, hair=(44, 32, 24, 255),
                         jersey=(220, 52, 58, 255), shorts=(46, 20, 26, 255), accent=(252, 246, 240, 255))
    make_character_sheet("opponent_gk.png", skin=skin_c, hair=(26, 28, 36, 255),
                         jersey=(46, 188, 132, 255), shorts=(22, 38, 34, 255), accent=(245, 245, 245, 255))
    # Coach (Dark tracksuit + gold whistle accent + cap)
    make_character_sheet("coach.png", skin=skin_b, hair=(110, 114, 122, 255),
                         jersey=(42, 54, 72, 255), shorts=(28, 34, 46, 255), accent=(244, 186, 44, 255), has_cap=True)
    # Board Director (Tailored navy suit + crimson tie)
    make_character_sheet("board.png", skin=skin_c, hair=(145, 148, 156, 255),
                         jersey=(36, 44, 66, 255), shorts=(28, 32, 48, 255), accent=(206, 42, 52, 255), is_suit=True)
    # Family Member (Warm terracotta/cream home attire)
    make_character_sheet("family.png", skin=skin_a, hair=(62, 42, 32, 255),
                         jersey=(218, 124, 82, 255), shorts=(86, 62, 54, 255), accent=(250, 232, 196, 255))
    # Shopkeeper (Green apron + cap)
    make_character_sheet("shop.png", skin=skin_b, hair=(72, 66, 60, 255),
                         jersey=(46, 134, 88, 255), shorts=(54, 46, 40, 255), accent=(238, 198, 92, 255), has_cap=True)


def generate_ball_and_props():
    # Crisp 16x16 Football
    ball = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(ball)
    d.ellipse((1, 1, 14, 14), fill=(246, 248, 252, 255), outline=(22, 24, 30, 255))
    # Classic pentagon patches
    for cx, cy in [(8, 8), (4, 5), (12, 5), (5, 12), (11, 12)]:
        d.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=(32, 36, 44, 255))
    d.point((6, 4), fill=(255, 255, 255, 255))
    ball.save(os.path.join(SPRITES_DIR, "ball.png"))

    # Pixel Tree 32x48 for HD-2D Town
    tree = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    td = ImageDraw.Draw(tree)
    td.rectangle((13, 30, 18, 46), fill=(116, 76, 48, 255), outline=(26, 20, 18, 255))
    td.ellipse((3, 6, 28, 32), fill=(38, 122, 64, 255), outline=(18, 42, 26, 255))
    td.ellipse((6, 9, 24, 25), fill=(62, 158, 84, 255))
    td.ellipse((9, 10, 19, 18), fill=(96, 188, 104, 255))
    tree.save(os.path.join(SPRITES_DIR, "tree.png"))

    # Blob Shadow 64x64 soft radial disc
    sh = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    spx = sh.load()
    for y in range(64):
        for x in range(64):
            dx = (x - 31.5) / 28.0
            dy = (y - 31.5) / 28.0
            dist = math.sqrt(dx * dx + dy * dy)
            if dist < 1.0:
                alpha = int(155 * (1.0 - dist * dist))
                spx[x, y] = (10, 14, 22, alpha)
    sh.save(os.path.join(TEXTURES_DIR, "blob_shadow.png"))


def generate_world_textures():
    # 1. Crisp Pixel-Art Football Pitch (512x256) with alternating mowed grass stripes & white lines
    w, h = 512, 256
    pitch = Image.new("RGBA", (w, h), (38, 128, 56, 255))
    d = ImageDraw.Draw(pitch)
    stripe_w = 32
    for i in range(0, w, stripe_w):
        col = (44, 142, 62, 255) if (i // stripe_w) % 2 == 0 else (36, 124, 52, 255)
        d.rectangle((i, 0, i + stripe_w - 1, h - 1), fill=col)
    # Subtle pixel grass texture speckles
    px = pitch.load()
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if ((x * 37 + y * 17) % 19) == 0:
                c = px[x, y]
                px[x, y] = (min(255, c[0] + 10), min(255, c[1] + 12), min(255, c[2] + 8), 255)
    # White field markings
    line = (242, 248, 244, 255)
    pad = 16
    d.rectangle((pad, pad, w - pad, h - pad), outline=line, width=3)
    d.line((w // 2, pad, w // 2, h - pad), fill=line, width=3)
    d.ellipse((w // 2 - 36, h // 2 - 36, w // 2 + 36, h // 2 + 36), outline=line, width=3)
    d.ellipse((w // 2 - 4, h // 2 - 4, w // 2 + 4, h // 2 + 4), fill=line)
    # Penalty boxes
    d.rectangle((pad, h // 2 - 58, pad + 68, h // 2 + 58), outline=line, width=3)
    d.rectangle((pad, h // 2 - 28, pad + 26, h // 2 + 28), outline=line, width=2)
    d.rectangle((w - pad - 68, h // 2 - 58, w - pad, h // 2 + 58), outline=line, width=3)
    d.rectangle((w - pad - 26, h // 2 - 28, w - pad, h // 2 + 28), outline=line, width=2)
    pitch.save(os.path.join(TEXTURES_DIR, "pitch_grass.png"))

    # 2. Pixel-Art Town Ground (256x256 cobblestone + main avenue + crosswalk)
    tw, th = 256, 256
    town = Image.new("RGBA", (tw, th), (62, 70, 82, 255))
    td = ImageDraw.Draw(town)
    # Sidewalk tiles top & bottom
    for y in range(0, th, 16):
        for x in range(0, tw, 16):
            c = (84, 92, 102, 255) if ((x // 16 + y // 16) % 2 == 0) else (76, 84, 94, 255)
            td.rectangle((x, y, x + 15, y + 15), fill=c, outline=(60, 66, 76, 255))
    # Main asphalt road across center
    td.rectangle((0, 96, tw, 160), fill=(44, 48, 56, 255))
    td.line((0, 96, tw, 96), fill=(190, 194, 200, 255), width=2)
    td.line((0, 160, tw, 160), fill=(190, 194, 200, 255), width=2)
    for x in range(8, tw, 28):
        td.rectangle((x, 126, x + 14, 130), fill=(238, 198, 72, 255))
    town.save(os.path.join(TEXTURES_DIR, "town_ground.png"))

    # 3. Pixel-Art Building Facade (128x128 bricks + warm glowing windows)
    bw, bh = 128, 128
    bldg = Image.new("RGBA", (bw, bh), (170, 174, 184, 255))
    bd = ImageDraw.Draw(bldg)
    for y in range(0, bh, 8):
        off = 8 if (y // 8) % 2 == 1 else 0
        for x in range(-8, bw, 16):
            bd.rectangle((x + off, y, x + off + 15, y + 7), outline=(130, 134, 146, 255))
    # Glowing warm pixel windows
    for wy in (18, 56):
        for wx in (16, 52, 88):
            bd.rectangle((wx, wy, wx + 22, wy + 24), fill=(255, 224, 146, 255), outline=(48, 52, 66, 255), width=2)
            bd.line((wx + 11, wy, wx + 11, wy + 24), fill=(48, 52, 66, 255), width=2)
            bd.line((wx, wy + 12, wx + 22, wy + 12), fill=(48, 52, 66, 255), width=2)
    # Shop/home door
    bd.rectangle((48, 92, 80, 127), fill=(86, 54, 38, 255), outline=(34, 24, 20, 255), width=2)
    bd.rectangle((72, 108, 76, 112), fill=(242, 204, 72, 255))
    bldg.save(os.path.join(TEXTURES_DIR, "building_wall.png"))

    # 4. Pixel Stadium Crowd (256x64 colorful cheering fans)
    cw, ch = 256, 64
    crowd = Image.new("RGBA", (cw, ch), (34, 40, 54, 255))
    cd = ImageDraw.Draw(crowd)
    shirt_cols = [
        (228, 66, 68, 255), (56, 142, 236, 255), (244, 202, 58, 255),
        (72, 192, 112, 255), (238, 240, 246, 255), (232, 122, 54, 255),
    ]
    for row in range(4):
        y0 = 6 + row * 14
        cd.rectangle((0, y0 + 8, cw, y0 + 13), fill=(48, 54, 70, 255))
        for i in range(0, cw, 10):
            col = shirt_cols[((i // 10) * 7 + row * 3) % len(shirt_cols)]
            cd.rectangle((i + 2, y0, i + 7, y0 + 4), fill=(240, 198, 166, 255), outline=(22, 24, 32, 255))
            cd.rectangle((i + 1, y0 + 4, i + 8, y0 + 10), fill=col, outline=(22, 24, 32, 255))
    crowd.save(os.path.join(TEXTURES_DIR, "stadium_crowd.png"))


def generate_icons():
    specs = {
        "coffee": ((118, 72, 42, 255), (240, 236, 224, 255)),
        "book": ((46, 108, 208, 255), (246, 212, 74, 255)),
        "food": ((236, 134, 58, 255), (248, 226, 152, 255)),
        "basket": ((184, 116, 56, 255), (84, 184, 92, 255)),
        "gear": ((58, 178, 214, 255), (240, 246, 252, 255)),
        "watch": ((244, 198, 56, 255), (52, 58, 72, 255)),
        "music": ((166, 72, 218, 255), (248, 204, 88, 255)),
        "lamp": ((252, 214, 102, 255), (96, 76, 56, 255)),
        "drink": ((56, 204, 142, 255), (244, 250, 248, 255)),
        "scarf": ((218, 54, 62, 255), (252, 212, 68, 255)),
    }
    for name, (c1, c2) in specs.items():
        ic = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(ic)
        d.rounded_rectangle((1, 1, 14, 14), radius=3, fill=c1, outline=(20, 24, 32, 255))
        d.rectangle((4, 4, 11, 11), fill=c2, outline=(28, 32, 42, 255))
        d.rectangle((6, 6, 9, 9), fill=lighten(c1, 1.25))
        ic.save(os.path.join(ICONS_DIR, f"{name}.png"))


def generate_app_icon():
    # 192x192 crisp HD-2D Stadium Floodlight + Pixel Football launcher icon
    img = Image.new("RGBA", (192, 192), (16, 24, 42, 255))
    d = ImageDraw.Draw(img)
    # Night sky gradient + floodlight glow beams
    for y in range(192):
        t = y / 191.0
        r = int(16 + t * 18)
        g = int(24 + t * 44)
        b = int(48 + t * 30)
        d.line((0, y, 191, y), fill=(r, g, b, 255))
    # Green pitch bottom half
    for i in range(6):
        c = (38, 134, 62, 255) if i % 2 == 0 else (30, 114, 52, 255)
        d.rectangle((i * 32, 116, (i + 1) * 32, 192), fill=c)
    # Floodlight glow beams
    beam = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    bd = ImageDraw.Draw(beam)
    bd.polygon([(24, 24), (112, 175), (60, 175)], fill=(255, 232, 150, 72))
    bd.polygon([(168, 24), (132, 175), (80, 175)], fill=(255, 232, 150, 72))
    img = Image.alpha_composite(img, beam)
    d = ImageDraw.Draw(img)
    # Floodlight heads
    d.rectangle((14, 16, 38, 30), fill=(255, 244, 188, 255), outline=(36, 42, 58, 255), width=3)
    d.rectangle((154, 16, 178, 30), fill=(255, 244, 188, 255), outline=(36, 42, 58, 255), width=3)
    # Center giant crisp football
    d.ellipse((52, 54, 140, 142), fill=(246, 248, 252, 255), outline=(20, 24, 34, 255), width=5)
    for cx, cy in [(96, 98), (72, 76), (120, 76), (76, 120), (116, 120)]:
        d.polygon([(cx, cy - 11), (cx + 11, cy - 3), (cx + 7, cy + 10), (cx - 7, cy + 10), (cx - 11, cy - 3)],
                  fill=(28, 34, 46, 255))
    # Gold border
    d.rounded_rectangle((4, 4, 187, 187), radius=24, outline=(248, 204, 68, 255), width=5)
    img.save(os.path.join(ROOT, "icon.png"))


UI_ICON_PALETTE = {
    ".": (0, 0, 0, 0),
    "O": (14, 18, 28, 255),      # 1px crisp dark outline for dark & bright backgrounds
    "W": (244, 248, 255, 255),   # Pure highlight white
    "S": (182, 198, 222, 255),   # Silver / cool light slate
    "D": (92, 108, 138, 255),    # Steel / mid slate
    "N": (34, 46, 72, 255),      # Deep obsidian navy
    "G": (30, 200, 120, 255),    # Emerald (#1EC878 - Player)
    "g": (122, 242, 180, 255),   # Light emerald highlight
    "E": (16, 122, 74, 255),     # Deep emerald shadow
    "B": (42, 139, 242, 255),    # Tactical Cyan (#2A8BF2 - Coach)
    "b": (132, 200, 255, 255),   # Light sky cyan highlight
    "U": (24, 82, 158, 255),     # Deep cobalt shadow
    "Y": (247, 201, 64, 255),    # Bright gold (#F7C940)
    "y": (255, 240, 162, 255),   # Pale gold specular
    "A": (232, 155, 38, 255),    # Royal Amber/Gold (#E89B26 - Board)
    "K": (152, 94, 22, 255),     # Deep bronze shadow
    "R": (229, 68, 77, 255),     # Crimson danger (#E5444D)
    "r": (255, 142, 148, 255),   # Light coral highlight
    "M": (142, 34, 44, 255),     # Dark crimson shadow
    "T": (166, 108, 60, 255),    # Leather / wood mid
    "t": (102, 62, 32, 255),     # Leather / wood dark
    "P": (242, 234, 214, 255),   # Parchment / cream
    "p": (200, 188, 162, 255),   # Parchment shadow
}


def draw_pixel_grid(rows, palette=UI_ICON_PALETTE):
    assert len(rows) == 16, f"Expected 16 rows, got {len(rows)}"
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        assert len(row) == 16, f"Row {y} expected length 16, got {len(row)}: {row!r}"
        for x, ch in enumerate(row):
            px[x, y] = palette[ch]
    return img


def generate_ui_icons():
    """Generates 33 crisp 16x16 pixel-art UI icons (assets/icons/ui_<key>.png)
    with 1px dark outlines for sharp legibility on dark cards and bright buttons."""
    icons = {
        "play": [
            "................",
            "..OO............",
            "..OgOO..........",
            "..OgGOO.........",
            "..OggGGOO.......",
            "..OgggGGGOO.....",
            "..OggGGGGWGO....",
            "..OggGGGGGGGO...",
            "..OggGGGGGGGO...",
            "..OggGGGGEEO....",
            "..OgGGGEEOO.....",
            "..OgGEEOO.......",
            "..OGEOO.........",
            "..OO............",
            "................",
            "................",
        ],
        "settings": [
            "......OOOO......",
            "......OWSO......",
            "..OO..OSSO..OO..",
            ".OWSOOSSSSOOSDO.",
            ".OSSWSSSSSSSDDO.",
            "..OSSSSOOSSSDDO.",
            "OOSSSOO..OOSSSOO",
            "OWSSSO....OSSSDO",
            "OSSSSO....OSSDDO",
            "OODSSOO..OOSDDOO",
            "..ODSSSOOSSDDO..",
            ".OSSDSSSSDDSDO..",
            ".ODSOODDSOODDO..",
            "..OO..ODDO..OO..",
            "......ODDO......",
            "......OOOO......",
        ],
        "audio": [
            "................",
            "......OO...OO...",
            ".....OWO....ObO.",
            "....OWSO.OO..ObO",
            ".OOOWSSO..ObO.Ob",
            "OWWWSSSO...ObO.O",
            "OWSSSSSO.O..ObOO",
            "OWSSSSSO.bO.ObOO",
            "OWSSSSSO.bO.ObOO",
            "OWSSDDDO.O..ObOO",
            "OODDDDDO...ObO.O",
            ".OOODDDO..ObO.Ob",
            "....ODDO.OO..ObO",
            ".....ODO....ObO.",
            "......OO...OO...",
            "................",
        ],
        "mute": [
            "................",
            "......OO........",
            ".....OWO........",
            "....OWSO........",
            ".OOOWSSO.OO..OO.",
            "OWWWSSSO.OrOOrO.",
            "OWSSSSSO..OrRO..",
            "OWSSSSSO...ORO..",
            "OWSSSSSO..ORMO..",
            "OWSSDDDO.ORMOMO.",
            "OODDDDDO.OO..OO.",
            ".OOODDDO........",
            "....ODDO........",
            ".....ODO........",
            "......OO........",
            "................",
        ],
        "ball": [
            "....OOOOOOOO....",
            "...OOWWWWWWO....",
            "..OWWWOOOOOWO...",
            ".OWWWOONNOOWWO..",
            ".OWOOWWNNWWOWO..",
            "OWOOWWWNNWWWOWO.",
            "OWOOWWOOOOOWOWO.",
            "OWWWWOONNNOWWWO.",
            "OWWWWOONNNOWSWO.",
            "OWOOWWOOOOOWSWO.",
            "OSOOWWWNNWWWSDO.",
            ".OSOOWWNNWWOSO..",
            ".OSSSOONNOOSSO..",
            "..OSSSOOOODDO...",
            "...OODDDDDDO....",
            "....OOOOOOOO....",
        ],
        "tactics": [
            "....OOOOOOOO....",
            "...OOYYYYYYOO...",
            ".OOOWWWWWWWWOOO.",
            ".OOGGGGGGGGGGOO.",
            ".OGGWWGGGGbbGGO.",
            ".OGGOWOGGbOOOGO.",
            ".OGGWWGGGbGGOO..",
            ".OGGGGGGGbGGGO..",
            ".OGGbbGGGbGGGO..",
            ".OGbOObGGGGGGO..",
            ".OGbOObGWWGGGO..",
            ".OGGbbGGWOGGGO..",
            ".OGGGGGGGGGGGO..",
            ".OEEEEEEEEEEEO..",
            ".OOOOOOOOOOOOO..",
            "................",
        ],
        "scout": [
            "....OOOOOO......",
            "..OOYYYYYYOO....",
            ".OYObbbbbbOYO...",
            ".OYbWWbbbbBYO...",
            "OYObWbbbbBBBYO..",
            "OYObbbbBBBBBYO..",
            "OYObbbBBBBUBYO..",
            "OYOBBBBBBUUBYO..",
            ".OYOBBBUUUBYO...",
            ".OYOOUUUUOOYO...",
            "..OOYYYYYYOYOO..",
            "....OOOOOO.OYTO.",
            "............OTtO",
            ".............OTt",
            "..............OO",
            "................",
        ],
        "finance": [
            "..........OOOO..",
            "...........OYYO.",
            "..........OYyYO.",
            ".........OYYOYO.",
            "........OYYO.OO.",
            ".......OYYO.....",
            "......OYYO.OOOO.",
            ".....OYYO..OyYO.",
            ".OO..OYO.OOOYAO.",
            ".O.O.OO..OgGYAO.",
            ".O.O.OOO.OgGYAO.",
            ".O.O.ObB.OgGYAO.",
            ".O.O.ObB.OgGYAO.",
            ".O.O.OUB.OEGYKO.",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
        "contract": [
            "..OOOOOOOOOO....",
            ".OWPPPPPPPPWO...",
            ".OPPPDDDDPPPO...",
            ".OPPPPPPPPPPO...",
            ".OPPDDDDDDPPO...",
            ".OPPPPPPPPPPO...",
            ".OPPDDDDPPPOO...",
            ".OPPPPPPPPObO...",
            ".OPPPYYPPObBO...",
            ".OPPYyyYObBO....",
            ".OPPYAAYbBO.....",
            ".OPPPYYbBO......",
            ".OPpppOWO.......",
            ".OppppOO........",
            "..OOOOO.........",
            "................",
        ],
        "trophy": [
            "...OOOOOOOOOO...",
            "..OYyyyyyyyyYO..",
            "OOOYyYYYYYYAYOOO",
            "OYOOYYYYYYYYOOYO",
            "OYO.OYWYYYYO.OYO",
            "OYO.OYYYYAYO.OYO",
            ".OYOOYYYYAO.OYO.",
            "..OO.OYYAAO.OO..",
            "......OYYO......",
            "......OAAO......",
            ".....OOYYOO.....",
            "....OYYYYYYO....",
            "...OONNNNNNOO...",
            "..ONNYYYYYYNNO..",
            "..ONNNNNNNNNNO..",
            "..OOOOOOOOOOOO..",
        ],
        "home": [
            ".......OO.......",
            "......ORRO......",
            ".....ORrrRO.....",
            "....ORrrrrRO....",
            "...ORRRRRRRRO...",
            "..ORRRRRRRRRRO..",
            ".ORRRMMMMMMMRRO.",
            "OOOOPPPPPPPPOOOO",
            "..OPPPYYYYPPPO..",
            "..OPPYyOOyYPPO..",
            "..OPPYyOOyYPPO..",
            "..OPPPOOOOPPPO..",
            "..OPPOTTTOPPPO..",
            "..OPPOTTTOPPPO..",
            "..OOpOTtTOppOO..",
            "..OOOOOOOOOOOO..",
        ],
        "team": [
            "......OOOO......",
            ".....OYYYYO.....",
            "..OOOOYyyYOOOO..",
            ".ObbbbOYYObbbbO.",
            ".ObWWbOOOObbWWb.",
            ".ObbbbOggObbbbO.",
            "..OOOOgGGgOOOO..",
            ".ObbbbgGGgbbbbO.",
            "ObBBBBgGGgBBBBbO",
            "ObBBBBgGGgBBBBbO",
            "OUBBBBgEEgBBBBUO",
            "OUBBBBOEEOBBBBUO",
            "OUBBBBOEEOBBBBUO",
            ".OOOOO.OO.OOOOO.",
            "................",
            "................",
        ],
        "dice": [
            "..OOOOOOOOOOOO..",
            ".OWWWWWWWWWWWWO.",
            ".OWWWWWWWWWWWWO.",
            ".OWWNWWWWWWNNWO.",
            ".OWWNWWWWWWNNWO.",
            ".OWWWWWWWWWWWWO.",
            ".OWWWWWNNWWWWWO.",
            ".OWWWWWNNWWWWWO.",
            ".OWWWWWWWWWWWWO.",
            ".OWWNWWWWWWNNWO.",
            ".OWWNWWWWWWNNWO.",
            ".OWWWWWWWWWWWWO.",
            ".OSSSSSSSSSSSSO.",
            ".ODDDDDDDDDDDDO.",
            "..OOOOOOOOOOOO..",
            "................",
        ],
        "back": [
            "................",
            "......OO........",
            ".....OWO........",
            "....OWWO........",
            "...OWWWO........",
            "..OWWWOOOOOOOO..",
            ".OWWWWWWWWWWWWO.",
            "OWWWWWWWWWWWWWWO",
            "OSSSSSSSSSSSSSSO",
            ".OSSSSOOOOOOOO..",
            "..OSSDDO........",
            "...OSDDO........",
            "....ODDO........",
            ".....ODO........",
            "......OO........",
            "................",
        ],
        "check": [
            "................",
            "............OO..",
            "...........OgGO.",
            "..........OgGGO.",
            ".........OgGGGO.",
            "..OO....OgGGGO..",
            ".OgGO..OgGGGO...",
            "OgGGGOOgGGGO....",
            "OGGGGGGGGGO.....",
            ".OGGGGGGGGO.....",
            "..OGGGGGGGO.....",
            "...OGEEEEO......",
            "....OEEEO.......",
            ".....OEO........",
            "......O.........",
            "................",
        ],
        "warn": [
            ".......OO.......",
            "......OYYO......",
            ".....OYyyYO.....",
            ".....OYYYYO.....",
            "....OYyOOyYO....",
            "....OYYOOYYO....",
            "...OYyYOOYYYO...",
            "...OYYYOOYYAO...",
            "..OYyYYOOYYAAO..",
            "..OYYYYOOYAAAO..",
            ".OYyYYYYYYAAAAO.",
            ".OYYYYYOOYAAAAO.",
            "OYYYYYYOOYAAAAAO",
            "OAAAAAKKKKAAAAAO",
            "OOOOOOOOOOOOOOOO",
            "................",
        ],
        "star": [
            ".......OO.......",
            "......OYYO......",
            "......OyYO......",
            ".....OYyyYO.....",
            ".OOOOOYYYYOOOOO.",
            "OYYYYyYYYYYYYYYO",
            ".OYYyYYYYYYYAAO.",
            "..OYYYYYYYYAAO..",
            "...OYYYYYYAAO...",
            "...OYYYYYAAAO...",
            "..OYYYYAAYAAAO..",
            "..OYYAO..OAAKO..",
            ".OYYO......OKKO.",
            ".OO..........OO.",
            "................",
            "................",
        ],
        "stadium": [
            ".OO..........OO.",
            "OyyO........OyyO",
            "OYYO........OYYO",
            ".OO.OOOOOOOO.OO.",
            ".OOOWWWWWWWWOOO.",
            ".OOWSSSSSSSSWOO.",
            ".OOWSOOOOOOSWOO.",
            ".OOWSOGGGGSOWOO.",
            ".OOWOGgGGgGOWOO.",
            ".OOWOGGGGGgOWOO.",
            ".OOWOGgWWgGOWOO.",
            ".OOWOGGGGGgOWOO.",
            ".OONNEEEEEEENNO.",
            ".ONNNNNNNNNNNNO.",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
        "whistle": [
            "................",
            "..........OOOO..",
            ".........OWWWWO.",
            "....OOOOOWWSSWO.",
            "...OWWWWWSSbbWO.",
            "..OWWWWWWSSBBWO.",
            ".OWWOOOOSSBBBWO.",
            "OWWO.OO.OSSSSSO.",
            "OWO..O...ODSSDO.",
            "OWWO.OO..ODDDO..",
            ".OWWOOOOODDDDO..",
            "..OWWWWWDDDDO...",
            "...OODDDDDDO....",
            ".....OOOOOO.....",
            "................",
            "................",
        ],
        "briefcase": [
            "................",
            ".....OOOOOO.....",
            "....OTTTTTTO....",
            "....OTO..OTO....",
            ".OOOOOOOOOOOOOO.",
            "OTTTTTTTTTTTTTTO",
            "OTTTTTTTTTTTTTTO",
            "OTTTTYYYYYYTTTTO",
            "OttttYyyyyYttttO",
            "OOTTTTYYYYTTTTOO",
            "OTTTTTTYYTTTTTTO",
            "OTTTTTTTTTTTTTTO",
            "OttttttttttttttO",
            "OttttttttttttttO",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
        "calendar": [
            "...OO......OO...",
            "..OSSO....OSSO..",
            ".OORROOOOOORROO.",
            "ORRRRRRRRRRRRRRO",
            "ORrRRRRRRRRRRMrO",
            "OOMMMMMMMMMMMMOO",
            "OWWWWWWWWWWWWWWO",
            "OWWDDWDDWDDWDDWO",
            "OWWWWWWWWWWWWWWO",
            "OWWDDWGGWDDWDDWO",
            "OWWWWWGGWWWWWWWO",
            "OWWDDWDDWDDWDDWO",
            "OWWWWWWWWWWWWWWO",
            "OSSSSSSSSSSSSSSO",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
        "speed": [
            "................",
            "................",
            "..OO.....OO.....",
            "..ObO....OYO....",
            "..ObBO...OYyO...",
            "..ObbBO..OYYyO..",
            "..ObBBBO.OYYYYO.",
            "..ObBBBBOOYyYYYO",
            "..ObBBBBOOYAAAYO",
            "..OUBBBO.OAAAAO.",
            "..OUBBO..OAAAO..",
            "..OUBO...OAAO...",
            "..OUO....OKO....",
            "..OO.....OO.....",
            "................",
            "................",
        ],
        "pause": [
            "................",
            "..OOOO....OOOO..",
            ".OWWWWO..OWWWWO.",
            ".OWbbWO..OWbbWO.",
            ".OWbbWO..OWbbWO.",
            ".OWBBWO..OWBBWO.",
            ".OWBBWO..OWBBWO.",
            ".OWBBWO..OWBBWO.",
            ".OWBBWO..OWBBWO.",
            ".OWBBWO..OWBBWO.",
            ".OSBBWO..OSBBWO.",
            ".OSUUWO..OSUUWO.",
            ".OSUUWO..OSUUWO.",
            ".ODDDDO..ODDDDO.",
            "..OOOO....OOOO..",
            "................",
        ],
        "save": [
            ".OOOOOOOOOOOO...",
            "OBBOSSSSSSOOBO..",
            "OBBOSWWWNSOOBBO.",
            "OBBOSWWWNSOOBBBO",
            "OBBOSWWWNSOOBBBO",
            "OBBOOOOOOOOBBBBO",
            "OBBBBBBBBBBBBBBO",
            "OBBBOOOOOOOOBBBO",
            "OBBOWWWWWWWWOBBO",
            "OBBOWDDDDDDWOBBO",
            "OBBOWWWWWWWWOBBO",
            "OBBOWDDDDDDWOBBO",
            "OUUOWWWWWWWWOUUO",
            "OUUOOOOOOOOOOUUO",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
        "train": [
            "................",
            "................",
            "..OO........OO..",
            ".OSSO......OSSO.",
            "OSWSSO....OSSWSO",
            "OSWSDOOOOOODSWSO",
            "OSWSDBWWWWBDSWSO",
            "OSWSDBSSSSBDSWSO",
            "OSWSDBDDDDDBSWSO",
            "OSDSDOOOOOODSDSO",
            "OSSDDO....ODDSSO",
            ".ODDO......ODDO.",
            "..OO........OO..",
            "................",
            "................",
            "................",
        ],
        "shop": [
            "..OOOOOOOOOOOO..",
            ".ORRWWRRWWRRWWO.",
            "ORRWWRRWWRRWWRO.",
            "ORRWWRRWWRRWWRO.",
            "OOMMOOOMMOOOMMO.",
            ".OOWWWWWWWWWWOO.",
            ".OWWbbbbbbWWWWO.",
            ".OWWbWWbbbWWWWO.",
            ".OWWbbbbbbOTTO..",
            ".OWWBBBBBBOTTO..",
            ".OWWWWWWWWOTTO..",
            ".OSSSSSSSSOTYO..",
            ".OSSSSSSSSOTTO..",
            ".ODDDDDDDDOttO..",
            ".OOOOOOOOOOOOO..",
            "................",
        ],
        "sleep": [
            "......OOOO......",
            "....OOYYYYO.....",
            "...OYYyyYO...OO.",
            "..OYyyYYO...ObBO",
            ".OYYyYYO.....ObO",
            ".OYYYYO.....ObO.",
            ".OYYYYO....ObBO.",
            ".OYYYYO....OOOO.",
            ".OYYYYO..OO.....",
            ".OYYYYYOWWO.....",
            "..OYYYYyYYO.....",
            "..OYYYYYYYYO....",
            "...OYYYYYYAAO...",
            "....OOAAAAOO....",
            "......OOOO......",
            "................",
        ],
        "shower": [
            "........OOOOOO..",
            ".......OSSSSSSO.",
            "......OSSSSSSDO.",
            ".....OWWOOOOSSO.",
            "....OWWWSSSO.OO.",
            "...OWWSSSSDO....",
            "..OOODDDDDDO....",
            "...ObO.ObO.OO...",
            "..ObO..ObO.ObO..",
            "..OO..ObO..OO...",
            ".ObO..OO..ObO...",
            ".OO..ObO..OO....",
            "....ObO..ObO....",
            "....OO...OO.....",
            "................",
            "................",
        ],
        "money": [
            "....OOOOOOOO....",
            "..OOYYYYYYYYOO..",
            ".OYyyyyYYYYAAYO.",
            ".OYYyYYYYYYAAYO.",
            "OYyYYOYYYYOYYAYO",
            "OYYYYOyyyyOYYAYO",
            "OYYYYOYOOYOYYAYO",
            "OYYYYOyyyyOYYAYO",
            "OYYYYOYYYYOYYAYO",
            "OYYYYOYYYYOYYAYO",
            ".OYYAAYYYYAAKYO.",
            ".OYAAAAAAAAKKYO.",
            "..OOAAKKKKAAOO..",
            "....OOOOOOOO....",
            "................",
            "................",
        ],
        "energy": [
            "........OOOO....",
            ".......OYYYO....",
            "......OYyyYO....",
            ".....OYyYYO.....",
            "....OYyYYO......",
            "...OYyYYOOOOO...",
            "..OYyYYYYYYYO...",
            "..OYYYYyYYYAO...",
            "..OOOOOYYAAO....",
            "......OYYAO.....",
            ".....OYYAO......",
            "....OYYAO.......",
            "...OYAAO........",
            "...OAAO.........",
            "...OOO..........",
            "................",
        ],
        "player": [
            "..OOOOOOOOOOOO..",
            ".OGggggggggggGO.",
            ".OGgWWGGGGWWgGO.",
            ".OGGGgWWWWgGGGO.",
            ".OGGGGgWWgGGGGO.",
            ".OGGGGGGGGGGgGO.",
            ".OGGggggggggGGO.",
            ".OGGGGGGGGGGGGO.",
            "..OGGggWWggGGO..",
            "..OGGGGWWGGGGO..",
            "...OGGGWWGGGO...",
            "...OGGGEEGGGO...",
            "....OEEEEEEO....",
            ".....OEEEEO.....",
            "......OEEO......",
            ".......OO.......",
        ],
        "coach": [
            "....OOOOOOOO....",
            "...ObbbbbbbbO...",
            "..ObBBBBBBBBbO..",
            ".ObBBBBWWBBBBbO.",
            "OOBBBBBBBBBBBBOO",
            "OOUUUUUUUUUUUUOO",
            "..OOOOOOOOOOOO..",
            "...ObO....ObO...",
            "..ObBBO..ObBBO..",
            "..OUBBBOOBBBUO..",
            "...OUBBBBBBUO...",
            "....OUBBBBUO....",
            "...ObOUBBUObO...",
            "..OUBBOUUOBBUO..",
            "...OOUUUUUUOO...",
            ".....OOOOOO.....",
        ],
        "board": [
            "................",
            ".......OO.......",
            ".OO...OYYO...OO.",
            "OYYO..OyYO..OYYO",
            "OyyO.OYYYYO.OyyO",
            ".OYOOYYyyYYOOYO.",
            ".OYYYYYYYYYYYYO.",
            ".OYYRYYWWYYRYYO.",
            ".OYYRYYWWYYRYYO.",
            ".OYYYYYYYYYYYYO.",
            ".OAAAAAAAAAAAAO.",
            ".OAAKKKKKKKKAAO.",
            ".OYYYYYYYYYYYYO.",
            ".OAAAAAAAAAAAAO.",
            ".OOOOOOOOOOOOOO.",
            "................",
        ],
    }
    assert len(icons) == 33, f"Expected 33 UI icons, got {len(icons)}"
    for key, rows in icons.items():
        img = draw_pixel_grid(rows)
        img.save(os.path.join(ICONS_DIR, f"ui_{key}.png"))
    print(f"Generated {len(icons)} crisp 16x16 UI pixel icons in {ICONS_DIR}")


if __name__ == "__main__":
    generate_characters()
    generate_ball_and_props()
    generate_world_textures()
    generate_icons()
    generate_ui_icons()
    generate_app_icon()
    print("Generated all HD-2D pixel art sprites, textures, icons, UI icons, and icon.png successfully!")

