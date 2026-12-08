# Art & audio provenance

All game art and audio for Glabby Bee (النحلة جلابي) is original and generated from code in this repo.
No third-party assets, fonts, samples, AI images or other games' art are used.

- `Scripts/make_art.py` draws every sprite pixel by pixel with Pillow (seeded RNG):
  - the player bee, redrawn in Khalid's own design (round egg body, 3 curved stripes, googly eyes, antennae, veined wings, stinger) with 3 wing-flap frames, in 6 colours, drawn by `Scripts/bee_design.py`; (classic gold, pink, mint, lavender, rainbow, royal with a crown);
  - vine-wrapped honeycomb stem segments with sunflower-head caps;
  - the honey drop, bubble and nectar-jar pickups and the bubble shield;
  - the giant flower-garden parallax layers (sunflowers, tulips, layered petals, dew drops, fireflies);
  - the golden-hour and twilight sky gradients, the sun and the crescent moon;
  - the mossy garden-wall / soil ground strip and the 1024 app icon.
- `Scripts/make_audio.py` synthesizes every sound with numpy:
  - the buzzy wing-flap;
  - the honey "bloop", bubble shimmer, nectar-rush zoom, crash, perfect, pop and new-best jingles;
  - a sunny ukulele-style garden music loop at 124 bpm.
  It encodes the music to AAC with ffmpeg.
- Fonts: Apple system fonts only (SF Rounded / Avenir Next).

Regenerate: `python3 Scripts/make_art.py && python3 Scripts/make_audio.py`.

## Khalid's artwork (supplied by the owner)
- `art-src/khalid_icon.jpg` → app icon (cropped to the inner artwork, full-bleed, opaque 1024 PNG) by `Scripts/make_icon.py`.
- `art-src/khalid_logo.png` → menu logo `Resources/Art/logo.png` (trimmed) by `Scripts/make_icon.py`.
- The Devil Bee skin (horns, arrow tail, pitchfork) is drawn in code in `Scripts/bee_design.py` like the other bees.
