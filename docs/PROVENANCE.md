# Art & audio provenance

All game art and audio is original and generated from code in this repo. No third-party assets, fonts, samples or AI images.

- `Scripts/make_art.py` draws every sprite pixel by pixel with Pillow (seeded RNG): the hover-pod car and its 6 paint jobs
  (an original design — not based on any real vehicle), pylons, pickups, skyline layers, sky gradients, sun/moon, floor, FX
  sprites and the 1024 app icon.
- `Scripts/make_audio.py` synthesizes every sound effect and the 110 bpm music loop with numpy (square/saw/sine oscillators
  and noise), then encodes the music to AAC with ffmpeg.
- Fonts: Apple system fonts only (SF Rounded / Avenir Next).

Regenerate: `python3 Scripts/make_art.py && python3 Scripts/make_audio.py`.
