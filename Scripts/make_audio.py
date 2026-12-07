#!/usr/bin/env python3
"""Synthesizes all Neon Skyway SFX and the music loop from math (numpy). No samples, no third-party audio."""
import numpy as np, wave, os, subprocess
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "NeonSkyway", "Resources", "Audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)
def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=0.1):
    e = np.ones(n); ai = max(1, int(a * SR)); e[:ai] = np.linspace(0, 1, ai)
    ri = min(n, int(r * SR)); e[-ri:] *= np.linspace(1, 0, ri) ** 2; return e
def sq(f, x, duty=0.5): return np.where((np.cumsum(f / SR * np.ones_like(x)) % 1) < duty, 1.0, -1.0)
def sweep(f0, f1, d, kind="sq"):
    x = t(d); f = np.linspace(f0, f1, len(x)); ph = np.cumsum(f) / SR
    return (np.where(ph % 1 < .5, 1., -1.) if kind == "sq" else np.sin(2 * np.pi * ph)), x
def write(name, y, vol=0.6):
    y = np.clip(y / (np.max(np.abs(y)) + 1e-9) * vol, -1, 1)
    p = os.path.join(OUT, name + ".wav")
    with wave.open(p, "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype(np.int16).tobytes())
    return p
# SFX
y, x = sweep(180, 520, 0.12, "sin"); n = rng.uniform(-1, 1, len(x)) * np.exp(-x * 30)
write("thrust", (y * 0.6 + n * 0.5) * env(len(x), .002, .08), .45)
a, _ = sweep(880, 880, .06); b, _ = sweep(1320, 1320, .1); write("cell", np.concatenate([a * env(len(a), .001, .03), b * env(len(b), .001, .09)]), .35)
y, x = sweep(300, 1200, .35, "sin"); write("shield", (y + .3 * np.sin(2 * np.pi * 6 * x) * y) * env(len(x), .01, .2), .5)
y, x = sweep(120, 900, .5); write("boost", y * env(len(x), .01, .25) + rng.uniform(-.4, .4, len(x)) * env(len(x), .01, .4), .45)
x = t(.7); noise = rng.uniform(-1, 1, len(x)); boom = np.sin(2 * np.pi * np.cumsum(np.linspace(140, 35, len(x))) / SR)
write("crash", (noise * np.exp(-x * 6) + boom * np.exp(-x * 4)) , .8)
seq = [523, 659, 784, 1047]; write("perfect", np.concatenate([sq(f, t(.055)) * env(int(SR * .055), .001, .03) for f in seq]), .3)
y, x = sweep(600, 900, .05); write("tap", y * env(len(x), .001, .04), .3)
y, x = sweep(700, 200, .3, "sin"); write("pop", y * env(len(x), .001, .25) + rng.uniform(-.3, .3, len(x)) * np.exp(-x * 20), .5)
y = np.concatenate([sq(f, t(.09), .25) * env(int(SR * .09), .002, .06) for f in (523, 659, 784, 1047, 1319)]); write("newbest", y, .35)
# Music: 110 bpm synthwave, Am F C G, 8 bars
bpm = 110; beat = 60 / bpm; bar = beat * 4; total = bar * 8; N = int(SR * total); mix = np.zeros(N)
def add(sig, start):
    s = int(start * SR); e = min(N, s + len(sig)); mix[s:e] += sig[:e - s]
chords = [(57, [69, 72, 76]), (53, [65, 69, 72]), (48, [64, 67, 72]), (55, [67, 71, 74])] * 2
mid = lambda m: 440 * 2 ** ((m - 69) / 12)
for i, (root, notes) in enumerate(chords):
    b0 = i * bar
    for k in range(8):  # driving 8th bass
        f = mid(root - 12 + (12 if k % 2 else 0)); d = beat / 2; x = t(d)
        saw = 2 * ((f * x) % 1) - 1; add(saw * env(len(x), .003, .08) * .35, b0 + k * d)
    x = t(bar); pad = sum(np.sin(2 * np.pi * mid(m) * x) + .3 * np.sin(2 * np.pi * mid(m) * 1.005 * x) for m in notes)
    add(pad * env(len(x), .3, .4) * .09, b0)
    for k in range(16):  # arp 16ths
        m = notes[k % 3] + (12 if (k // 3) % 2 else 0); d = beat / 4; x = t(d)
        add(sq(mid(m), x, .25) * env(len(x), .002, .05) * .07, b0 + k * d)
    for k in range(4):
        x = t(.25); kick = np.sin(2 * np.pi * np.cumsum(np.linspace(120, 40, len(x))) / SR) * np.exp(-x * 14); add(kick * .7, b0 + k * beat)
        if k % 2: x = t(.18); add(rng.uniform(-1, 1, len(x)) * np.exp(-x * 22) * .3, b0 + k * beat)
        x = t(.04); add(rng.uniform(-1, 1, len(x)) * np.exp(-x * 90) * .12, b0 + k * beat + beat / 2)
p = write("music", mix, .55)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "aac", "-b:a", "64k", p.replace(".wav", ".m4a")], check=True)
os.remove(p); print("audio ok")
