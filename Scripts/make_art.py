#!/usr/bin/env python3
"""Procedural pixel art for Neon Skyway. Every pixel is drawn here from code (seeded RNG); no third-party art.
Outputs native-resolution PNGs into NeonSkyway/Resources/Art (SpriteKit scales them with nearest filtering)
and the 1024 app icon."""
import random, math, os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Art")
ICON = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(OUT, exist_ok=True)
R = random.Random(7)
def hexc(h, a=255): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)
def save(img, name): img.save(os.path.join(OUT, name + ".png"))

# ---------------- car (original hover-pod design, facing right)
CAR = [
"..oo............................",
".ofo............................",
".offo.......ooooooo.............",
".offfo....oogggGGGgoo...........",
"..offooooogggggGGGGggoo.........",
"..ohhhhhhhhhhhhhhhhhhhhhoooo....",
".ohhbbbbbbbbbbbbbbbbbbbbbbbbhoo.",
"otbbbbbbbbbbbbbbbbbbbbbbbbbbbbll",
"otnnnnnnnnnnnnnnnnnnnnnnnnnnnnlo",
".osssssssssssssssssssssssssssso.",
"..oosssssssssssssssssssssssoo...",
"....ooomppmoooooooooompmmoo.....",
"......ompmo.........ompmo.......",
".......ooo...........ooo........",
]
SKINS = {  # body, highlight, shadow, neon stripe, fin, glass
 "aurora":  ("#b9c3d6", "#eef3ff", "#6f7a94", "#35f2ff", "#8a93ad", "#2a3b66"),
 "ember":   ("#e2533b", "#ffb08a", "#8c2a25", "#ffd23f", "#b33a2c", "#2b1830"),
 "mint":    ("#2fd3b0", "#a8ffe9", "#17806f", "#ff4fd8", "#1fa58a", "#1b2c48"),
 "royal":   ("#6b3fd4", "#b79cff", "#3a1f80", "#ffcc33", "#5230a8", "#1a1040"),
 "phantom": ("#23212e", "#4a4660", "#0f0e16", "#ff2bd6", "#2f2c3f", "#3cf0ff"),
 "falcon":  ("#f2f2ea", "#ffffff", "#9aa39a", "#1fbf5f", "#16804a", "#14382a"),
}
for sid, (b, h, s, n, f, g) in SKINS.items():
    pal = {"o": hexc("#120d1f"), "b": hexc(b), "h": hexc(h), "s": hexc(s), "n": hexc(n), "f": hexc(f),
           "g": hexc(g), "G": hexc("#9fe9ff") if sid != "phantom" else hexc("#ffffff"), "l": hexc("#fff3a8"),
           "t": hexc("#ff3b6b"), "p": hexc("#3a3f55"), "m": hexc("#8790aa")}
    img = Image.new("RGBA", (32, 14), (0, 0, 0, 0))
    for y, row in enumerate(CAR):
        for x, c in enumerate(row.ljust(32, ".")[:32]):
            if c in pal: img.putpixel((x, y), pal[c])
    save(img, f"car_{sid}")

# ---------------- pylon: segment 24x32 (tileable), cap 28x8, beam 4x32
seg = Image.new("RGBA", (24, 32)); d = ImageDraw.Draw(seg)
d.rectangle([0, 0, 23, 31], fill=hexc("#0f5d66"))
d.rectangle([1, 0, 6, 31], fill=hexc("#1c8f95")); d.rectangle([17, 0, 22, 31], fill=hexc("#167a82"))
d.line([(1, 0), (1, 31)], fill=hexc("#5fe6e0")); d.line([(22, 0), (22, 31)], fill=hexc("#0a3f48"))
d.rectangle([8, 0, 15, 31], fill=hexc("#081a2a"))  # core slot
for y in (2, 18):
    d.rectangle([2, y, 5, y + 10], fill=hexc("#137076")); d.point([(3, y + 1), (3, y + 9)], fill=hexc("#a9fff6"))
    d.rectangle([18, y, 21, y + 10], fill=hexc("#11666d")); d.point([(20, y + 1), (20, y + 9)], fill=hexc("#a9fff6"))
d.line([(7, 0), (7, 31)], fill=hexc("#04101c")); d.line([(16, 0), (16, 31)], fill=hexc("#04101c"))
d.line([(0, 15), (23, 15)], fill=hexc("#0a4650"))
save(seg, "pylon_seg")
cap = Image.new("RGBA", (28, 8)); d = ImageDraw.Draw(cap)
d.rectangle([0, 0, 27, 7], fill=hexc("#0c4d57")); d.rectangle([1, 1, 26, 3], fill=hexc("#2bb7b5"))
d.line([(1, 1), (26, 1)], fill=hexc("#9ffff4"))
for x in range(2, 26, 4): d.rectangle([x, 5, x + 1, 6], fill=hexc("#ff4fd8"))
save(cap, "pylon_cap")
beam = Image.new("RGBA", (4, 32))
for y in range(32):
    for x in range(4):
        k = 1 - abs(x - 1.5) / 2.2
        flick = 0.75 + 0.25 * math.sin(y * 1.3)
        beam.putpixel((x, y), (int(150 + 105 * k), int(255 * k * flick), 255, int(255 * k)))
save(beam, "pylon_beam")

# ---------------- pickups / fx
cell = Image.new("RGBA", (8, 12)); d = ImageDraw.Draw(cell)
d.rectangle([2, 0, 5, 1], fill=hexc("#9fffef")); d.rectangle([0, 2, 7, 11], fill=hexc("#0b2b3a"))
d.rectangle([1, 3, 6, 10], fill=hexc("#22e6ff")); d.rectangle([1, 3, 2, 10], fill=hexc("#c9ffff"))
d.polygon([(5, 4), (3, 7), (5, 7), (3, 10)], outline=hexc("#ffffff")); save(cell, "cell")
sh = Image.new("RGBA", (14, 14)); d = ImageDraw.Draw(sh)
d.regular_polygon((7, 7, 6.5), 6, fill=hexc("#3a1a6e"), outline=hexc("#c8a6ff"))
d.regular_polygon((7, 7, 4), 6, fill=hexc("#8a5cff")); d.point([(5, 5), (6, 4)], fill=hexc("#ffffff")); save(sh, "shield")
bo = Image.new("RGBA", (14, 14)); d = ImageDraw.Draw(bo)
d.ellipse([0, 0, 13, 13], fill=hexc("#5a1a10"), outline=hexc("#ffb347"))
d.polygon([(4, 3), (8, 7), (4, 11), (5, 7)], fill=hexc("#ffe066")); d.polygon([(7, 3), (11, 7), (7, 11), (8, 7)], fill=hexc("#ff7a2f")); save(bo, "boost")
spark = Image.new("RGBA", (8, 8))
for y in range(8):
    for x in range(8):
        r = math.hypot(x - 3.5, y - 3.5) / 4; spark.putpixel((x, y), (255, 255, 255, int(255 * max(0, 1 - r) ** 1.5)))
save(spark, "spark")
glow = Image.new("RGBA", (64, 64))
for y in range(64):
    for x in range(64):
        r = math.hypot(x - 31.5, y - 31.5) / 32; glow.putpixel((x, y), (255, 255, 255, int(255 * max(0, 1 - r) ** 2)))
save(glow, "glow")
bubble = Image.new("RGBA", (44, 44)); d = ImageDraw.Draw(bubble)
d.ellipse([0, 0, 43, 43], outline=hexc("#b08cff", 230), width=2); d.ellipse([3, 3, 40, 40], fill=hexc("#8a5cff", 40))
d.arc([6, 6, 37, 37], 200, 250, fill=hexc("#ffffff", 200), width=2); save(bubble, "bubble")

# ---------------- sky gradients (1x128), sun, moon
def grad(stops, n=128):
    img = Image.new("RGBA", (1, n))
    for y in range(n):
        t = y / (n - 1)
        for i in range(len(stops) - 1):
            (a, ca), (b2, cb) = stops[i], stops[i + 1]
            if a <= t <= b2:
                k = (t - a) / (b2 - a); A, B = hexc(ca), hexc(cb)
                img.putpixel((0, y), tuple(int(A[j] + (B[j] - A[j]) * k) for j in range(4))); break
    return img
save(grad([(0, "#2b1d63"), (0.45, "#8e3b8f"), (0.75, "#f0645a"), (1, "#ffb357")]), "sky_dusk")
save(grad([(0, "#050414"), (0.55, "#1a0f3d"), (0.85, "#3d1458"), (1, "#5c1f5e")]), "sky_night")
sun = Image.new("RGBA", (48, 48))
for y in range(48):
    for x in range(48):
        if math.hypot(x - 23.5, y - 23.5) <= 23.5:
            t = y / 47
            if y > 26 and (y // 3) % 2 == 0 and y < 46: continue  # synth stripes
            sun.putpixel((x, y), (255, int(230 - 120 * t), int(120 - 60 * t), 255))
save(sun, "sun")
moon = Image.new("RGBA", (20, 20)); d = ImageDraw.Draw(moon)
d.ellipse([0, 0, 19, 19], fill=hexc("#f4f1ff")); d.ellipse([6, -2, 24, 16], fill=(0, 0, 0, 0))
d.point([(4, 9), (6, 13)], fill=hexc("#c9c2e6")); save(moon, "moon")

# ---------------- skyline layers (256 wide, tileable) + their night lights
def skyline(name, h, base, edge, win_cols, w_range, h_range, density, antennas, signs):
    body = Image.new("RGBA", (256, h)); lights = Image.new("RGBA", (256, h))
    db, dl = ImageDraw.Draw(body), ImageDraw.Draw(lights)
    x = -8
    while x < 256:
        w = R.randint(*w_range); th = R.randint(*h_range); top = h - th
        for ox in (0, 256) if x + w > 256 or x < 0 else (0,):
            pass
        for shift in (0, -256, 256):
            xx = x + shift
            db.rectangle([xx, top, xx + w - 1, h - 1], fill=hexc(base)); db.line([(xx, top), (xx, h - 1)], fill=hexc(edge))
            db.line([(xx, top), (xx + w - 1, top)], fill=hexc(edge))
        if antennas and R.random() < 0.5:
            ax = x + w // 2
            for shift in (0, -256, 256):
                db.line([(ax + shift, top - R.randint(4, 10)), (ax + shift, top)], fill=hexc(edge))
                dl.point((ax + shift, top - 10 if False else top - 4), fill=hexc("#ff3b6b"))
        for wy in range(top + 3, h - 2, 4):
            for wx in range(x + 2, x + w - 2, 3):
                if R.random() < density:
                    c = hexc(R.choice(win_cols))
                    for shift in (0, -256, 256): dl.rectangle([wx + shift, wy, wx + shift + 1, wy + 1], fill=c)
        if signs and R.random() < 0.35 and w > 10:
            sy = top + R.randint(4, max(5, th // 2)); c = hexc(R.choice(["#ff2bd6", "#35f2ff", "#ffcc33"]))
            for shift in (0, -256, 256):
                dl.rectangle([x + 2 + shift, sy, x + w - 3 + shift, sy + 3], fill=c)
                dl.rectangle([x + 3 + shift, sy + 1, x + w - 4 + shift, sy + 2], fill=hexc("#ffffff", 200))
        x += w + R.randint(0, 4)
    save(body, f"city_{name}"); save(lights, f"city_{name}_lights")
skyline("far", 150, "#3b2a78", "#5a44a8", ["#7f6bd6", "#b18cff"], (10, 26), (40, 140), 0.18, True, False)
skyline("mid", 120, "#1d3f63", "#2f8a9a", ["#ff4fd8", "#35f2ff", "#ffe08a"], (14, 30), (40, 110), 0.33, True, True)
skyline("near", 80, "#120d26", "#2a1f4f", ["#35f2ff", "#ff4fd8"], (18, 36), (20, 70), 0.22, False, True)

# ---------------- floor tile 32x24
fl = Image.new("RGBA", (32, 24)); d = ImageDraw.Draw(fl)
d.rectangle([0, 0, 31, 23], fill=hexc("#2b2f45")); d.rectangle([0, 0, 31, 2], fill=hexc("#35f2ff"))
d.line([(0, 3), (31, 3)], fill=hexc("#0d6f86")); d.rectangle([0, 4, 31, 9], fill=hexc("#5b627e"))
d.line([(0, 4), (31, 4)], fill=hexc("#9aa3c4"))
for x in (3, 19): d.point([(x, 7)], fill=hexc("#d7defa"))
for x in range(0, 32, 8): d.polygon([(x, 12), (x + 4, 12), (x + 8, 20), (x + 4, 20)], fill=hexc("#ffcc33"))
d.rectangle([0, 21, 31, 23], fill=hexc("#16182a")); save(fl, "floor")

# ---------------- app icon: 64x64 pixel scene upscaled x16
ic = Image.new("RGBA", (64, 64))
sky = Image.open(os.path.join(OUT, "sky_dusk.png")).resize((64, 64))
ic.paste(sky, (0, 0))
s = Image.open(os.path.join(OUT, "sun.png")).resize((36, 36), Image.NEAREST); ic.alpha_composite(s, (14, 16))
for nm, y in (("far", 18), ("mid", 30), ("near", 44)):
    for layer in ("", "_lights"):
        L = Image.open(os.path.join(OUT, f"city_{nm}{layer}.png")).crop((40, 0, 104, Image.open(os.path.join(OUT, f"city_{nm}.png")).height))
        L = L.crop((0, max(0, L.height - (64 - y)), 64, L.height)); ic.alpha_composite(L, (0, 64 - L.height))
segi = Image.open(os.path.join(OUT, "pylon_seg.png")).resize((10, 14), Image.NEAREST)
capi = Image.open(os.path.join(OUT, "pylon_cap.png")).resize((12, 4), Image.NEAREST)
ic.alpha_composite(segi, (53, 0)); ic.alpha_composite(capi, (52, 14))
ic.alpha_composite(segi, (53, 50)); ic.alpha_composite(capi, (52, 46))
car = Image.open(os.path.join(OUT, "car_aurora.png")).resize((44, 19), Image.NEAREST)
fd = ImageDraw.Draw(ic)
for fx in (17, 37):
    fd.polygon([(fx - 2, 44), (fx + 2, 44), (fx, 52)], fill=hexc("#ff7a2f")); fd.polygon([(fx - 1, 44), (fx + 1, 44), (fx, 48)], fill=hexc("#ffe066"))
ic.alpha_composite(car, (6, 27))
for (cx, cy) in ((50, 34),):
    c = Image.open(os.path.join(OUT, "cell.png")); ic.alpha_composite(c, (cx - 4, cy - 6))
ic.convert("RGB").resize((1024, 1024), Image.NEAREST).save(os.path.join(ICON, "AppIcon-1024.png"))
print("art ok")
