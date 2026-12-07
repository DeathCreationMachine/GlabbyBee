import AVFoundation
import UIKit

@MainActor
enum Haptics {
    static var enabled = true
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, _ intensity: CGFloat = 1) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
    }
    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// Plays the synthesized SFX (Scripts/make_audio.py) and the music loop.
@MainActor
final class SoundFX {
    static let shared = SoundFX()
    var enabled = true
    private var pools: [String: [AVAudioPlayer]] = [:]
    private var music: AVAudioPlayer?

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for name in ["thrust", "cell", "shield", "boost", "crash", "perfect", "tap", "pop", "newbest"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { continue }
            pools[name] = (0..<3).compactMap { _ in
                let player = try? AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                return player
            }
        }
    }

    func play(_ name: String, volume: Float = 1) {
        guard enabled, let pool = pools[name], !pool.isEmpty else { return }
        let player = pool.first { !$0.isPlaying } ?? pool[0]
        player.currentTime = 0
        player.volume = volume
        player.play()
    }

    func setMusic(_ on: Bool) {
        if on {
            if music == nil, let url = Bundle.main.url(forResource: "music", withExtension: "m4a") {
                music = try? AVAudioPlayer(contentsOf: url)
                music?.numberOfLoops = -1
                music?.volume = 0.4
            }
            music?.play()
        } else {
            music?.pause()
        }
    }
}
