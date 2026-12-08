#!/usr/bin/env python3
"""App icon + menu logo from Khalid's artwork in art-src/.
Icon: crop the rendered rounded-square icon to the inner artwork (no white corners, shadow or pre-rounded mask),
then resize to a 1024 opaque RGB PNG. Logo: trim transparent margins."""
import os
import numpy as np
from PIL import Image
ROOT = os.path.join(os.path.dirname(__file__), "..")
src = Image.open(os.path.join(ROOT, "art-src/khalid_icon.jpg")).convert("RGB")
a = np.asarray(src).astype(int); m = (a.max(2) - a.min(2)) > 40
ys, xs = np.where(m); L, R, T, B = xs.min(), xs.max(), ys.min(), ys.max()
k = next(k for k in range(1, 300) if np.where(m[T + k])[0].min() <= L + k - 6 and np.where(m[T + k])[0].max() >= R - k + 6
         and np.where(m[B - k])[0].max() >= R - k + 6) + 4
c = src.crop((L + k, T + k, R - k, B - k)); s = min(c.size)
c = c.crop(((c.size[0] - s) // 2, (c.size[1] - s) // 2, (c.size[0] - s) // 2 + s, (c.size[1] - s) // 2 + s))
c.resize((1024, 1024), Image.LANCZOS).convert("RGB").save(os.path.join(ROOT, "NeonSkyway/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"))
lg = Image.open(os.path.join(ROOT, "art-src/khalid_logo.png")).convert("RGBA")
lg = lg.crop(lg.split()[-1].point(lambda v: 255 if v > 8 else 0).getbbox())
lg.thumbnail((720, 720), Image.LANCZOS)
lg.save(os.path.join(ROOT, "NeonSkyway/Resources/Art/logo.png"), optimize=True)
print("icon+logo ok", lg.size)
