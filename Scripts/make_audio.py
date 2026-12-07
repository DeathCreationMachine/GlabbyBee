#!/usr/bin/env python3
"""Synthesizes all Glabby Bee SFX and the music loop from math (numpy). No samples, no third-party audio."""
import numpy as np, wave, os, subprocess
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(5)
def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=0.1):
    e = np.ones(n); ai = max(1, int(a * SR)); e[:ai] = np.linspace(0, 1, ai)
    ri = min(n, int(r * SR)); e[-ri:] *= np.linspace(1, 0, ri) ** 2; return e
def buzz(f0, f1, d, wobble=28, depth=0.35):
    """Wing-flap buzz: sawtooth whose pitch is wobbled by a wing-beat LFO."""
    x = t(d); f = np.linspace(f0, f1, len(x)) * (1 + depth * np.sin(2 * np.pi * wobble * x))
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    return saw * (0.6 + 0.4 * np.sin(2 * np.pi * wobble * x) ** 2), x
def tone(f, d, kind="pluck"):
    x = t(d); y = np.sin(2 * np.pi * f * x) + 0.4 * np.sin(4 * np.pi * f * x) + 0.15 * np.sin(6 * np.pi * f * x)
    return y * np.exp(-x * (9 if kind == "pluck" else 3))
def marimba(f, d):
    x = t(d); return (np.sin(2 * np.pi * f * x) + 0.25 * np.sin(2 * np.pi * f * 3.9 * x) * np.exp(-x * 30)) * np.exp(-x * 7)
# ---- SFX

def write(name, y, vol=0.6):
    y = np.clip(y / (np.max(np.abs(y)) + 1e-9) * vol, -1, 1)
    p = os.path.join(OUT, name + ".wav")
    with wave.open(p, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype(np.int16).tobytes())
    return p
# Flap: short buzzy wing beat with an upward lift
y, x = buzz(150, 230, 0.15, 36, 0.3); write("thrust", y * env(len(x), .004, .09), .4)
# Honey drop: sticky "bloop" + sparkle
x = t(.22); f = 500 + 700 * np.exp(-x * 25); ph = np.cumsum(f) / SR
bloop = np.sin(2 * np.pi * ph) * np.exp(-x * 12)
write("cell", bloop + 0.35 * tone(2100, .22) * np.exp(-x * 6), .45)
# Bubble shield: soft shimmering bubble
x = t(.4); f = 700 + 500 * x / .4 + 40 * np.sin(2 * np.pi * 9 * x)
write("shield", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(x), .02, .25), .4)
# Nectar rush: rising buzz zoom
y, x = buzz(120, 420, .6, 30, 0.25); write("boost", y * env(len(x), .03, .25), .45)
# Crash: soft thud in flowers + falling buzz
x = t(.6); thud = np.sin(2 * np.pi * np.cumsum(np.linspace(160, 50, len(x))) / SR) * np.exp(-x * 9)
fall, _ = buzz(260, 90, .6, 22, 0.4)
write("crash", thud * 1.2 + fall * 0.5 * np.exp(-x * 3) + rng.uniform(-.25, .25, len(x)) * np.exp(-x * 25), .7)
# Perfect: bright marimba arpeggio (C E G C)
write("perfect", np.concatenate([marimba(f, .07) for f in (1047, 1319, 1568)] + [marimba(2093, .16)]), .4)
# UI tap: tiny wood tick
x = t(.04); write("tap", np.sin(2 * np.pi * 1400 * x) * np.exp(-x * 80), .3)
# Pop: bubble pop
x = t(.18); f = 900 - 500 * x / .18
write("pop", np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 22), .5)
# New best: happy ukulele-ish phrase
write("newbest", np.concatenate([tone(f, .11) for f in (784, 988, 1175, 1568)] + [tone(1976, .35)]), .45)
# ---- Music: sunny 124 bpm garden groove in C major, 8 bars, ukulele-style plucks + glockenspiel + buzz bass
bpm = 124; beat = 60 / bpm; bar = beat * 4; total = bar * 8; N = int(SR * total); mix = np.zeros(N)
def add(sig, start):
    s = int(start * SR); e = min(N, s + len(sig)); mix[s:e] += sig[:e - s]
mid = lambda m: 440 * 2 ** ((m - 69) / 12)
prog = [(48, [60, 64, 67]), (53, [60, 65, 69]), (57, [60, 64, 69]), (55, [59, 62, 67])] * 2  # C F Am G
for i, (root, notes) in enumerate(prog):
    b0 = i * bar
    for k in range(8):  # bouncy bass: root, fifth
        f = mid(root + (7 if k % 2 else 0)); d = beat / 2; x = t(d)
        add((np.sin(2 * np.pi * f * x) + .3 * np.sin(4 * np.pi * f * x)) * np.exp(-x * 8) * .5, b0 + k * d)
    strum = [0, .5, 1.5, 2, 2.5, 3.5]  # ukulele skank
    for k in strum:
        for m in notes: add(tone(mid(m + 12), .25) * .12, b0 + k * beat)
    for k in (1, 3):  # soft clap
        x = t(.1); add(rng.uniform(-1, 1, len(x)) * np.exp(-x * 35) * .18, b0 + k * beat)
    for k in range(4):  # kick
        x = t(.18); add(np.sin(2 * np.pi * np.cumsum(np.linspace(110, 45, len(x))) / SR) * np.exp(-x * 16) * .5, b0 + k * beat)
    for k in range(8):  # shaker
        x = t(.05); add(rng.uniform(-1, 1, len(x)) * np.exp(-x * 70) * .06, b0 + k * beat / 2)
melody = [72, 76, 79, 76, 74, 77, 81, 77, 72, 76, 81, 79, 74, 71, 74, 79]  # glockenspiel, one note per half-beat-ish
for j, m in enumerate(melody):
    add(marimba(mid(m + 12), .4) * .22, j * beat / 2 * 2)
p = write("music", mix, .55)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "aac", "-b:a", "64k", p.replace(".wav", ".m4a")], check=True)
os.remove(p); print("audio ok")
