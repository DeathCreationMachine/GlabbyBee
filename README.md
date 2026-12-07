# Glabby Bee · النحلة جلابي

One-tap arcade flyer for iPhone (SwiftUI shell + SpriteKit, Swift 6, iOS 18+, iPhone-only). Arabic + English.
(Repository: peacewinup/GlabbyBee, formerly NeonSkyway. Some internal paths/identifiers keep the old "NeonSkyway" name.)

Fly a chubby bee through a giant flower garden at golden hour, which slowly turns to a firefly-lit twilight.

- **Honey drops** to collect → spend in the **Hive** on 6 colourful bees (no IAP).
- **Bubble** power-up (absorbs one hit, breaks the flower stalk) and **Nectar rush** (2.5 s autopilot, smashes stalks, double points).
- **PERFECT** bonus for flying dead-center through a gap.
- Gradual difficulty: speed ramps, gaps narrow, stalks start moving after 15.
- Parallax garden ×3, sun/moon + fireflies, pollen trail, screen shake, slow-mo crash, haptics, synthesized buzzy SFX + music.

Build: `xcodegen generate` then open `NeonSkyway.xcodeproj`. CI (macOS) runs only on manual dispatch or commits containing `[ci]`.
Proposed bundle id: `com.khalidsaif.glabbybee` (not registered).
