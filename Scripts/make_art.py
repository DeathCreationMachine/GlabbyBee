#!/usr/bin/env python3
"""Procedural pixel art for Glabby Bee. Every pixel is drawn here from code (seeded RNG); no third-party art.
Outputs native-resolution PNGs into NeonSkyway/Resources/Art (SpriteKit scales them with nearest filtering)
and the 1024 app icon. (The Art/Resources folder keeps its old path; only the content is bee-themed.)"""
import random, math, os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Art")
ICON = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(OUT, exist_ok=True)
R = random.Random(11)
def hexc(h, a=255): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)
def save(img, name): img.save(os.path.join(OUT, name + ".png"))
T = (0, 0, 0, 0)

def from_ascii(rows, pal, w):
    img = Image.new("RGBA", (w, len(rows)), T)
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != "." and c in pal: img.putpixel((x, y), pal[c])
    return img

# ---------------- the bee, facing right (32 wide)
BEE = [
".....oo........o................",
"....oWWo......o.o...............",
"...oWWWWo....o.o................",
"...oWWWWo..oo.o.oo..............",
"....oWWwoooBBBooBBoo............",
".....ooooBBBBBBBBBBoo...........",
"..oooobobBBBBBBBBBBBBoo.........",
".oBBBBobBBBBssBBBBssBBbo........",
"oBBBBBBoBBBBssBBBssBBBbbbbo.....",
"oBBBBBBobbBBssBBBssBBbbewbbo....",
".oBBBBobbbBssBBBssBBbbbbepbbo...",
"..oooooobbBssBBBssBBbbbbbbbo....",
"....oPPPPPBssPPBssPPPPkPkbo.....",
"....oPPPPPPssPPssPPPPkkkbbo.....",
".....oPPPPPPsPPsPPPPPbbbbo......",
"......ooPPPPPPPPoooobooo........",
"........oooooooo.oololo.........",
"..................olo...........",
]
SKINS = {  # body, body-shadow, stripe, pollen basket, basket-shadow
 "aurora":  ("#ffc93c", "#e39a1f", "#3a2416", "#ffd23f", "#d9941c"),   # classic gold
 "ember":   ("#ff6fb5", "#d43f86", "#5a1438", "#ffd23f", "#d9941c"),   # pink
 "mint":    ("#6fe3b0", "#33a97c", "#12402f", "#ffd23f", "#d9941c"),   # mint
 "royal":   ("#a77bff", "#6d45c9", "#2a1652", "#ffd23f", "#d9941c"),   # purple
 "phantom": ("#ff8a3d", "#d4561d", "#3d1a55", "#7fe6ff", "#3aa9d6"),   # rainbow (per-column stripes)
 "falcon":  ("#ffd23f", "#d99a12", "#4a2a0a", "#fff1b0", "#d9b84a"),   # royal, with crown
}
RAINBOW = ["#ff5a5a", "#ff9a3d", "#ffe14a", "#5fdc7a", "#4fb8ff", "#b06bff"]
for sid, (b, s, st, p, ps) in SKINS.items():
    pal = {"o": hexc("#2a1a12"), "b": hexc(b), "B": hexc(b), "s": hexc(st), "p": hexc(p), "P": hexc(p),
           "W": hexc("#e8f6ff", 215), "w": hexc("#a9dcff", 225), "e": hexc("#ffffff"), "k": hexc("#ff8aa6"),
           "l": hexc("#3a2416")}
    img = from_ascii(BEE, pal, 32)
    # lower-body shading
    for y in range(12, 17):
        for x in range(32):
            if BEE[y][x] in "bB" and y >= 14: img.putpixel((x, y), hexc(s))
    if sid == "phantom":  # rainbow stripes along the body
        for x in range(32):
            col = hexc(RAINBOW[(x // 2) % len(RAINBOW)])
            for y in range(5, 17):
                if BEE[y][x] in "bB": img.putpixel((x, y), col)
    if sid == "falcon":
        for y, row in enumerate(["...y.y.y...", "..yyyyyyy..", ".yyyyyyyyy.", ".oyyyyyyyo.", ".ooooooooo."]):
            for x, c in enumerate(row):
                if c == "y": img.putpixel((19 + x, y), hexc("#ffd23f"))
                elif c == "o": img.putpixel((19 + x, y), hexc("#7a4a08"))
        img.putpixel((24, 3), hexc("#ff4f7a"))
    save(img, f"car_{sid}")

# ---------------- obstacles: vine-wrapped flower-stem segments 24x32 + flower-head cap 30x16
seg = Image.new("RGBA", (24, 32)); d = ImageDraw.Draw(seg)
d.rectangle([0, 0, 23, 31], fill=hexc("#3f7f2e"))
d.rectangle([2, 0, 7, 31], fill=hexc("#5aa63f")); d.line([(3, 0), (3, 31)], fill=hexc("#8fd45e"))
d.rectangle([18, 0, 23, 31], fill=hexc("#2c5e22"))
d.line([(0, 0), (0, 31)], fill=hexc("#1c3d16")); d.line([(23, 0), (23, 31)], fill=hexc("#1c3d16"))
# honeycomb patches on the stem
def hexagon(cx, cy, r, fill, edge):
    pts = [(cx + r * math.cos(math.radians(60 * i + 30)), cy + r * math.sin(math.radians(60 * i + 30))) for i in range(6)]
    d.polygon(pts, fill=hexc(fill), outline=hexc(edge))
for (cx, cy) in ((13, 6), (13, 22), (8, 14), (18, 14)):
    hexagon(cx, cy, 5, "#f2b53a", "#9a6410")
    hexagon(cx, cy, 2.6, "#ffd968", "#c98a1c")
# wrapping vine spiralling, with little leaves
for y in range(32):
    x = 12 + int(round(8 * math.sin(y * math.pi / 16)))
    for dx in (0, 1):
        if 0 < x + dx < 23: seg.putpixel((x + dx, y), hexc("#2f6b2a"))
for (lx, ly, flip) in ((5, 9, -1), (19, 25, 1)):
    d.polygon([(lx, ly), (lx + 4 * flip, ly - 3), (lx + 5 * flip, ly + 1)], fill=hexc("#7ccf52"), outline=hexc("#1c3d16"))
save(seg, "pylon_seg")

cap = Image.new("RGBA", (30, 16)); d = ImageDraw.Draw(cap)
# sunflower-style flower head that faces the gap
d.ellipse([0, 0, 29, 15], fill=hexc("#f6b425"), outline=hexc("#7a4a08"))
for i in range(12):
    a = i * math.pi / 6
    x = 14.5 + 12 * math.cos(a); y = 7.5 + 5.5 * math.sin(a)
    d.ellipse([x - 2.5, y - 2, x + 2.5, y + 2], fill=hexc("#ffd23f"), outline=hexc("#c98a1c"))
d.ellipse([8, 3, 21, 12], fill=hexc("#6b3a14"), outline=hexc("#3d1f08"))
for (x, y) in ((11, 6), (15, 5), (18, 7), (12, 9), (17, 10)):
    d.point([(x, y)], fill=hexc("#a9652a"))
# pink petal tips at both ends
for x in (1, 26): d.ellipse([x, 5, x + 3, 10], fill=hexc("#ff8fc0"), outline=hexc("#b0416f"))
save(cap, "pylon_cap")

honeyglow = Image.new("RGBA", (4, 32))  # warm honey sheen drifting on the stem (replaces the electric beam)
for y in range(32):
    a = int(150 * max(0, math.sin(y / 32 * math.pi)) ** 1.5)
    for x in range(4): honeyglow.putpixel((x, y), (255, 214, 110, int(a * (1 - abs(x - 1.5) / 2.2))))
save(honeyglow, "pylon_beam")

# ---------------- pickups
hd = Image.new("RGBA", (10, 14)); d = ImageDraw.Draw(hd)
d.polygon([(5, 0), (1, 7), (0, 9), (9, 9), (8, 7)], fill=hexc("#f5a623"))
d.ellipse([0, 5, 9, 13], fill=hexc("#f5a623"), outline=hexc("#9a5a08"))
d.ellipse([2, 6, 3, 8], fill=hexc("#fff3b0")); save(hd, "cell")   # honey drop
sh = Image.new("RGBA", (14, 14)); d = ImageDraw.Draw(sh)
d.ellipse([0, 0, 13, 13], fill=hexc("#d8f2ff", 120), outline=hexc("#ffffff", 230))
d.arc([3, 3, 10, 10], 200, 260, fill=hexc("#ffffff"), width=2)
d.point([(10, 3)], fill=hexc("#ffc0e0")); save(sh, "shield")      # bubble
bo = Image.new("RGBA", (14, 14)); d = ImageDraw.Draw(bo)
d.polygon([(7, 0), (2, 7), (3, 12), (11, 12), (12, 7)], fill=hexc("#ff9f1c"), outline=hexc("#8a3f05"))
d.rectangle([4, 8, 10, 11], fill=hexc("#ffd166"))
d.ellipse([5, 3, 7, 5], fill=hexc("#fff1b0")); save(bo, "boost")  # nectar jar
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
d.ellipse([0, 0, 43, 43], fill=hexc("#bfe9ff", 45), outline=hexc("#eaf8ff", 230), width=2)
d.arc([5, 5, 38, 38], 195, 250, fill=hexc("#ffffff", 230), width=2)
d.arc([6, 6, 37, 37], 20, 40, fill=hexc("#ffc0e0", 200), width=1); save(bubble, "bubble")

# ---------------- skies: golden hour -> twilight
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
save(grad([(0, "#ffd27a"), (0.45, "#ffab5e"), (0.75, "#ff8a6b"), (1, "#f7c98a")]), "sky_dusk")
save(grad([(0, "#1d1442"), (0.5, "#4a2a6e"), (0.8, "#8a3d72"), (1, "#c9607a")]), "sky_night")
sun = Image.new("RGBA", (56, 56))
for y in range(56):
    for x in range(56):
        r = math.hypot(x - 27.5, y - 27.5)
        if r <= 20: sun.putpixel((x, y), hexc("#fff1b0"))
        elif r <= 27.5: sun.putpixel((x, y), (255, 225, 140, int(120 * (27.5 - r) / 7.5)))
save(sun, "sun")
moon = Image.new("RGBA", (18, 18)); d = ImageDraw.Draw(moon)
d.ellipse([0, 0, 17, 17], fill=hexc("#fdf3d6")); d.ellipse([5, -2, 22, 15], fill=T)
save(moon, "moon")

# ---------------- giant garden layers (256 wide, tileable). "_lights" = fireflies / dew sparkle
def stem(d, x, y0, y1, col, w=3): d.rectangle([x, y1, x + w - 1, y0], fill=col)
def leaf(d, x, y, flip, col, edge):
    d.polygon([(x, y), (x + 14 * flip, y - 8), (x + 18 * flip, y - 2), (x + 6 * flip, y + 3)], fill=col, outline=edge)
def sunflower(d, cx, cy, r, petal, center):
    for i in range(12):
        a = i * math.pi / 6
        px, py = cx + r * 0.85 * math.cos(a), cy + r * 0.85 * math.sin(a)
        d.ellipse([px - r * 0.42, py - r * 0.42, px + r * 0.42, py + r * 0.42], fill=petal)
    d.ellipse([cx - r * 0.55, cy - r * 0.55, cx + r * 0.55, cy + r * 0.55], fill=center)
def tulip(d, cx, cy, w, h, col, shade):
    d.polygon([(cx - w, cy - h * 0.3), (cx - w, cy + h * 0.4), (cx, cy + h * 0.55), (cx + w, cy + h * 0.4), (cx + w, cy - h * 0.3),
               (cx + w * 0.45, cy - h * 0.1), (cx, cy - h * 0.55), (cx - w * 0.45, cy - h * 0.1)], fill=col)
    d.line([(cx, cy - h * 0.1), (cx, cy + h * 0.45)], fill=shade)
def bigpetal(d, cx, cy, rx, ry, col, edge):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col, outline=edge)

def garden(name, h, scale, cols, factor_fireflies):
    body = Image.new("RGBA", (256, h), T); lights = Image.new("RGBA", (256, h), T)
    d, dl = ImageDraw.Draw(body), ImageDraw.Draw(lights)
    def wrap(fn):
        for shift in (0, -256, 256): fn(shift)
    # giant layered petals forming rolling flower mounds
    x = -20
    while x < 256:
        rx = R.randint(26, 48) * scale; ry = R.randint(18, 40) * scale
        col = hexc(R.choice(cols["petal"])); edge = hexc(cols["petal_edge"])
        cx = x + rx
        wrap(lambda s, cx=cx, rx=rx, ry=ry, col=col, edge=edge: bigpetal(d, cx + s, h + ry * 0.15, rx, ry, col, edge))
        x += rx * 1.3
    # sunflowers / tulips on tall stems
    x = R.randint(0, 30)
    while x < 256:
        kind = R.choice(["sun", "tulip", "tulip"])
        top = R.randint(int(h * 0.05), int(h * 0.5))
        stemc = hexc(cols["stem"])
        wrap(lambda s, x=x, top=top: stem(d, x + s, h, top, stemc, 3 if scale > 0.8 else 2))
        wrap(lambda s, x=x, top=top: leaf(d, x + 2 + s, top + R.randint(18, 40), R.choice([-1, 1]), hexc(cols["leaf"]), hexc(cols["stem"])))
        if kind == "sun":
            r = R.randint(11, 17) * scale
            wrap(lambda s, x=x, top=top, r=r: sunflower(d, x + 1 + s, top, r, hexc(cols["sun_petal"]), hexc(cols["sun_center"])))
        else:
            w = R.randint(8, 12) * scale; hh = R.randint(16, 22) * scale
            col = hexc(R.choice(cols["tulip"]))
            wrap(lambda s, x=x, top=top, w=w, hh=hh, col=col: tulip(d, x + 1 + s, top, w, hh, col, hexc(cols["stem"])))
        x += R.randint(34, 60)
    # dew drops
    for _ in range(8):
        x, y = R.randint(0, 255), R.randint(int(h * 0.4), h - 4)
        wrap(lambda s, x=x, y=y: d.ellipse([x + s, y, x + s + 3, y + 4], fill=hexc("#e6f7ff", 190)))
    # fireflies / sparkles (additive layer, visible at twilight)
    for _ in range(int(22 * factor_fireflies)):
        x, y = R.randint(0, 255), R.randint(0, h - 6)
        dl.ellipse([x, y, x + 2, y + 2], fill=hexc("#fff27a", 255))
        dl.ellipse([x - 2, y - 2, x + 4, y + 4], fill=hexc("#d8ff6a", 70))
    save(body, f"garden_{name}"); save(lights, f"garden_{name}_lights")

garden("far", 150, 1.0, dict(petal=["#e8879a", "#f0a070"], petal_edge="#d06a80", stem="#b8616f", leaf="#c9737f",
                             sun_petal="#f6c15a", sun_center="#b5652a", tulip=["#ee8aa8", "#f4a3b8"]), 0.6)
garden("mid", 120, 0.9, dict(petal=["#8e4f7a", "#a85a78"], petal_edge="#6f3a60", stem="#5e3350", leaf="#6e3d5c",
                             sun_petal="#f0a33a", sun_center="#6b3a14", tulip=["#d94f7a", "#c9418a", "#e0653f"]), 1.0)
garden("near", 80, 0.8, dict(petal=["#4a2a4a", "#3e2440"], petal_edge="#2c1830", stem="#35203a", leaf="#3e2644",
                             sun_petal="#c97c2a", sun_center="#4a260c", tulip=["#9c3560", "#8a2f55"]), 1.4)

# ---------------- ground: garden-wall / soil strip 32x24 (tileable)
fl = Image.new("RGBA", (32, 24)); d = ImageDraw.Draw(fl)
d.rectangle([0, 0, 31, 4], fill=hexc("#5fa83a"))          # mossy grass top
for x in range(0, 32, 3): d.line([(x, 0), (x + 1, 2)], fill=hexc("#8fd45e"))
d.rectangle([0, 5, 31, 8], fill=hexc("#8a6a4a"))          # wall coping
for x in range(0, 32, 8): d.line([(x, 5), (x, 8)], fill=hexc("#5e4630"))
d.rectangle([0, 9, 31, 23], fill=hexc("#5a3a24"))         # soil
for y, off in ((9, 0), (16, 4)):
    d.line([(0, y), (31, y)], fill=hexc("#3d2516"))
    for x in range(off, 32, 8): d.line([(x, y), (x, y + 6)], fill=hexc("#3d2516"))
for _ in range(14):
    x, y = R.randint(0, 31), R.randint(10, 23); fl.putpixel((x, y), hexc(R.choice(["#7a5236", "#3a2314", "#9c7a52"])))
d.line([(4, 12), (6, 18), (5, 22)], fill=hexc("#c9b48a"))  # little root
save(fl, "floor")

# ---------------- app icon
ic = Image.new("RGBA", (64, 64))
ic.paste(Image.open(os.path.join(OUT, "sky_dusk.png")).resize((64, 64)), (0, 0))
ic.alpha_composite(Image.open(os.path.join(OUT, "sun.png")).resize((34, 34), Image.NEAREST), (28, 4))
for nm, y in (("far", 10), ("mid", 22), ("near", 36)):
    L = Image.open(os.path.join(OUT, f"garden_{nm}.png")).crop((30, 0, 94, Image.open(os.path.join(OUT, f"garden_{nm}.png")).height))
    ic.alpha_composite(L, (0, 64 - L.height))
fl_t = Image.open(os.path.join(OUT, "floor.png"))
for j in range(2): ic.alpha_composite(fl_t, (j * 32, 56))
capi = Image.open(os.path.join(OUT, "pylon_cap.png")).resize((30, 16), Image.NEAREST)
segi = Image.open(os.path.join(OUT, "pylon_seg.png")).resize((24, 32), Image.NEAREST)
ic.alpha_composite(segi, (50, 40)); ic.alpha_composite(capi, (47, 30))
ic.alpha_composite(Image.open(os.path.join(OUT, "cell.png")), (44, 14))
bee = Image.open(os.path.join(OUT, "car_aurora.png")).resize((40, 22), Image.NEAREST)
ic.alpha_composite(bee, (4, 14))
ic.convert("RGB").resize((1024, 1024), Image.NEAREST).save(os.path.join(ICON, "AppIcon-1024.png"))
print("art ok")
