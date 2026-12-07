# Neon Skyway · طريق النيون

One-tap arcade flyer for iPhone (SwiftUI shell + SpriteKit, Swift 6, iOS 18+, iPhone-only). Arabic + English.

Pilot an original hover-pod through a living neon city that drifts from dusk to deep night.

- **Energy cells** to collect → spend in the **Garage** on 6 paint jobs (no IAP).
- **Shield** power-up (absorbs one hit, shatters the pylon) and **Boost** (2.5 s hyperlane autopilot, smashes pylons, double points).
- **PERFECT** bonus for flying dead-center through a gap.
- Gradual difficulty: speed ramps, gaps narrow, pylons start moving after 15.
- Parallax skyline ×3, sun/moon + stars, particles, screen shake, slow-mo crash, haptics, synthesized SFX + music.

Build: `xcodegen generate` then open `NeonSkyway.xcodeproj`. CI (macOS) runs only on manual dispatch or commits containing `[ci]`
and uploads simulator screenshots as an artifact. Proposed bundle id: `com.khalidsaif.neonskyway` (not registered).
