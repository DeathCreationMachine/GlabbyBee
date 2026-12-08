import math, os
from PIL import Image
S = 4
Wc, Hc = 40, 36
def hexc(h, a=255): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)
OUTL = "#241509"
CX, CY, A, B, ANG = 20.5, 22.5, 15.0, 11.8, -12.0
TH = math.radians(ANG)
def body_uv(x, y):
    dx, dy = x + .5 - CX, y + .5 - CY
    return dx * math.cos(TH) + dy * math.sin(TH), -dx * math.sin(TH) + dy * math.cos(TH)
def rot(px, py, deg):
    t = math.radians(deg); return px * math.cos(t) - py * math.sin(t), px * math.sin(t) + py * math.cos(t)

def wing(img, cx, cy, rx, ry, deg, fill, edge, vein):
    px = img.load()
    for y in range(Hc):
        for x in range(Wc):
            u, v = rot(x + .5 - cx, y + .5 - cy, -deg)
            r = (u / rx) ** 2 + (v / ry) ** 2
            if r <= 1.0:
                e = (u / (rx - 1.0)) ** 2 + (v / (ry - 1.0)) ** 2
                px[x, y] = hexc(edge) if e > 1.0 else hexc(fill)
    # veins
    for k, ln in ((-0.25, 0.75), (0.15, 0.8), (0.45, 0.6)):
        for t in range(0, 40):
            f = t / 40 * ln
            u, v = rx * f, ry * k * f * 2
            wx, wy = rot(u, v, deg)
            X, Y = int(cx + wx), int(cy + wy)
            if 0 <= X < Wc and 0 <= Y < Hc and px[X, Y][:3] == hexc(fill)[:3]: px[X, Y] = hexc(vein)

WINGS = {  # (back wing, front wing): (cx, cy, rx, ry, deg)
 0: ((13.5, 9.5, 9.5, 4.6, -150), (20.0, 7.0, 10.5, 5.0, -120)),   # up
 1: ((12.0, 12.0, 9.5, 4.4, -172), (17.0, 8.5, 10.5, 4.8, -150)),  # mid
 2: ((11.0, 15.0, 9.5, 4.2, 172), (14.0, 11.5, 10.5, 4.6, -176)),  # down
}
def draw_wings(frame):
    img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0))
    b, f = WINGS[frame]
    wing(img, *b, "#cfe3f2", "#6f87a6", "#a9c4dc")
    wing(img, *f, "#eaf6ff", "#6f87a6", "#bcd6ea")
    d = img.load()
    # motion swoosh lines behind the wings
    sw = {0: [(2, 4, 5), (1, 8, 4)], 1: [(1, 6, 5), (2, 11, 4)], 2: [(1, 9, 5), (3, 14, 4)]}[frame]
    for x0, y0, n in sw:
        for i in range(n):
            if d[x0 + i, y0][3] == 0: d[x0 + i, y0] = hexc("#eaf6ff", 200)
    return img

ANT = [  # antennae with round tips (front-top of head)
".........................oo.oo..........",
"........................o..o..o.........",
".........................oo.oo..........",
"..........................o.o...........",
".........................o..o...........",
".........................o.o............",
"........................o..o............",
]
EYES = [  # two big googly eyes, pupils up-forward
".....................oooo.oooo..........",
"....................oeeeweeweeo.........",
"...................oeeeppweeppeo........",
"...................oeepppweeppeo........",
"...................oeepppweeppeo........",
"....................oepppeoeppeo........",
"....................oeeeeoeeeeo.........",
".....................oooo.oooo..........",
]
STINGER = ["oo......", ".oo.....", "..ooo...", "....oo.."]

def body(skin):
    base, shade, light, stripe = skin
    img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0)); px = img.load()
    inside = [[False] * Wc for _ in range(Hc)]
    for y in range(Hc):
        for x in range(Wc):
            u, v = body_uv(x, y)
            if (u / A) ** 2 + (v / B) ** 2 <= 1: inside[y][x] = True
    for y in range(Hc):
        for x in range(Wc):
            if not inside[y][x]: continue
            edge = any(not (0 <= x + dx < Wc and 0 <= y + dy < Hc and inside[y + dy][x + dx])
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            u, v = body_uv(x, y)
            col = base
            if v > 4.5: col = shade
            if v < -4.5 and u < 3: col = light
            uu = u - 0.22 * v * v / 10
            for c in (-8.0, -2.5, 3.0):
                if abs(uu - c) < 1.25 and u < 9.5: col = stripe
            if edge: col = OUTL
            px[x, y] = hexc(col)
    return img

def stamp(img, rows, x0, y0, pal):
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != "." and 0 <= x0 + x < Wc and 0 <= y0 + y < Hc: img.putpixel((x0 + x, y0 + y), pal[c])

SKINS = {  # base, shade, light highlight, stripe
 "aurora":  ("#f7c52b", "#d99a12", "#ffe27a", "#1c1208"),   # classic gold
 "ember":   ("#ff78b9", "#d9438c", "#ffb3d6", "#3a1226"),   # pink
 "mint":    ("#6fe0ae", "#34a87c", "#b6f5d8", "#0f3326"),   # mint
 "royal":   ("#a57cff", "#6c46cc", "#cdb6ff", "#22104a"),   # lavender
 "phantom": ("#ffd23f", "#d99a12", "#ffe89a", "#1c1208"),   # rainbow (stripes recoloured)
 "falcon":  ("#f2b21c", "#c98a0c", "#ffe08a", "#2a1a08"),   # royal with crown
 "devil":   ("#d8262f", "#8e1219", "#ff6a5e", "#1a0608"),   # devil: horns, arrow tail, pitchfork
}
RAINBOW = ["#ff4f5e", "#ff9a2e", "#5fdc6a"]
CROWN = ["y.y.y.y", "yyyyyyy", "oyyyyyo", "ooooooo"]

def compose(sid, frame):
    img = draw_wings(frame)
    b = body(SKINS[sid])
    img.alpha_composite(b)
    o = hexc(OUTL)
    # stinger at back (left)
    stamp(img, STINGER, 1, 27, {"o": o})
    stamp(img, ANT, 0, 0, {"o": o})
    stamp(img, EYES, 0, 7, {"o": o, "e": hexc("#ffffff"), "w": hexc("#ffffff"), "p": hexc("#14100c")})
    px = img.load()
    # rosy cheek + small goofy smile on the front of the face
    for (x, y) in ((35, 20), (36, 20), (35, 21), (36, 21)): px[x, y] = hexc("#ff8f8f")
    for (x, y) in ((32, 23), (33, 24), (34, 24), (35, 23)): px[x, y] = o
    if sid == "phantom":  # rainbow stripes
        # recolour stripe pixels: find stripe color pixels
        st = hexc(SKINS[sid][3])[:3]
        bands = {}
        for y in range(Hc):
            for x in range(Wc):
                if px[x, y][:3] == st:
                    u, v = body_uv(x, y); uu = u - 0.22 * v * v / 10
                    k = min(range(3), key=lambda i: abs(uu - (-8.0, -2.5, 3.0)[i]))
                    px[x, y] = hexc(RAINBOW[k])
    if sid == "devil":
        red, dark, gold = hexc("#ff3b30"), hexc("#2a0306"), hexc("#ffb000")
        # two curved horns on the top of the head (outlined, 5px tall)
        HL = ["o...", "ro..", "rro.", ".rro", ".orr"]
        HR = ["...o", "..or", ".orr", "orr.", "rro."]
        for hx, hy, HORN in ((18, 3, HL), (31, 3, HR)):
            for y, row in enumerate(HORN):
                for x, c in enumerate(row):
                    if c != "." and 0 <= hx + x < Wc: px[hx + x, hy + y] = red if c == "r" else dark
        # pointed arrow tail at the back
        for (x, y) in ((0, 29), (1, 29), (2, 30), (0, 30), (1, 30), (0, 31), (1, 31), (3, 30)):
            px[x, y] = dark
        px[0, 28] = red; px[0, 32] = red
        # tiny pitchfork held at the front
        for y in range(22, 35): px[38, y] = dark
        for x in (36, 38): px[x, 20] = gold; px[x, 21] = dark
        px[39, 21] = dark; px[39, 20] = gold; px[37, 22] = dark; px[39, 22] = dark
    if sid == "falcon":
        stamp(img, CROWN, 24, 1, {"y": hexc("#ffd23f"), "o": hexc("#7a4a08")})
        px[27, 2] = hexc("#ff4f7a")
    return img
