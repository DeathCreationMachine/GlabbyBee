import Foundation
import Observation

enum Phase: Equatable { case menu, ready, playing, dying, over }

/// Shared state between the SpriteKit scene and the SwiftUI overlays.
@MainActor @Observable
final class GameSession {
    var phase: Phase = .menu
    var score = 0
    var cellsRun = 0
    var perfects = 0
    var shieldOn = false
    var boostLeft: Double = 0
    var newBest = false
    var best: Int
    var hive: Hive
    var selectedSkin: String
    var showHive = false
    /// Paid continue: used once per run; `diffBase` makes the world restart easy while the score is kept.
    var continuedThisRun = false
    @ObservationIgnored var diffBase = 0
    @ObservationIgnored private var cellsBanked = 0
    let shop = Store()
    var difficultyScore: Int { max(0, score - diffBase) }
    var soundOn: Bool { didSet { SoundFX.shared.enabled = soundOn; save() } }
    var musicOn: Bool { didSet { SoundFX.shared.setMusic(musicOn); save() } }
    var hapticsOn: Bool { didSet { Haptics.enabled = hapticsOn; save() } }

    @ObservationIgnored weak var scene: GameScene?
    @ObservationIgnored let scenario: String?
    @ObservationIgnored var autoFly = false
    @ObservationIgnored var godMode = false
    @ObservationIgnored var startProgress: Double = 0
    @ObservationIgnored var startShield = false
    @ObservationIgnored var startScore = 0
    @ObservationIgnored var crashAfter: Double?
    @ObservationIgnored private let persist: Bool
    @ObservationIgnored private let store = UserDefaults.standard

    init() {
        scenario = UserDefaults.standard.string(forKey: "ui-scenario")
        persist = scenario == nil
        best = store.integer(forKey: "best")
        hive = Hive(cells: store.integer(forKey: "cells"), owned: Set(store.stringArray(forKey: "owned") ?? []))
        selectedSkin = store.string(forKey: "skin") ?? "aurora"
        soundOn = store.object(forKey: "sound") as? Bool ?? true
        musicOn = store.object(forKey: "music") as? Bool ?? true
        hapticsOn = store.object(forKey: "haptics") as? Bool ?? true
        if let scenario { configure(scenario) }
        Ads.shared.disabled = scenario != nil
        SoundFX.shared.enabled = soundOn
        Haptics.enabled = hapticsOn
    }

    private func configure(_ s: String) {
        best = 42
        hive = Hive(cells: 135, owned: ["ember"])
        musicOn = false
        switch s {
        case "play":
            autoFly = true; godMode = true; startProgress = 30; startShield = true; startScore = 18
            selectedSkin = "ember"
        case "boost":
            autoFly = true; godMode = true; startProgress = 22; startScore = 31
            selectedSkin = "mint"
        case "over":
            autoFly = true; startProgress = 26; startScore = 46; crashAfter = 3.2
            selectedSkin = "royal"
        case "hive":
            hive = Hive(cells: 265, owned: ["ember", "mint", "devil"]); selectedSkin = "devil"
        default: break
        }
    }

    /// Called once the scene exists.
    func boot() {
        SoundFX.shared.setMusic(musicOn)
        Ads.shared.session = self
        Ads.shared.startIfNeeded()
        guard let scenario else { return }
        switch scenario {
        case "play", "over": start()
        case "boost": start(); scene?.activateBoost(seconds: 999)
        case "hive": showHive = true
        default: break
        }
    }

    func start() {
        score = startScore; cellsRun = 0; perfects = 0; newBest = false; boostLeft = 0
        continuedThisRun = false; diffBase = 0; cellsBanked = 0
        shieldOn = startShield
        phase = autoFly ? .playing : .ready
        scene?.resetRun()
        SoundFX.shared.play("tap", volume: 0.6)
    }

    func crashed() { phase = .dying }

    func finishRun() {
        hive.cells += cellsRun - cellsBanked
        cellsBanked = cellsRun
        if score > best {
            best = score; newBest = true
            SoundFX.shared.play("newbest"); Haptics.success()
        }
        phase = .over
        save()
        let noAds = shop.noAds
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            Ads.shared.gameOver(noAds: noAds)
        }
    }

    /// Paid continue: keep the score, restart the world from an easy start, short invulnerability.
    func continueRun() {
        guard !continuedThisRun else { return }
        continuedThisRun = true
        diffBase = score
        newBest = false; boostLeft = 0; shieldOn = false
        phase = .ready
        scene?.resetRun(continuing: true)
    }

    func buyContinue() {
        Task { @MainActor in
            if await shop.buy(shop.continueRun) { continueRun() }
        }
    }

    func buyRemoveAds() {
        Task { @MainActor in
            if await shop.buy(shop.removeAds) { SoundFX.shared.play("newbest"); Haptics.success() }
        }
    }

    func owns(_ skin: Skin) -> Bool { shop.noAds || hive.owns(skin) }

    /// Called after any ad attempt (completed, skipped, failed, no fill, timeout): make sure the UI is usable.
    func adFinished() {
        if phase == .dying { phase = .over }   // never leave the run in a half-finished state
    }

    func goToMenu() { phase = .menu; scene?.resetRun() }

    func select(_ skin: Skin) {
        if owns(skin) {
            selectedSkin = skin.id
        } else if hive.buy(skin) {
            selectedSkin = skin.id
            SoundFX.shared.play("newbest"); Haptics.success()
        } else {
            Haptics.impact(.rigid, 0.6); return
        }
        SoundFX.shared.play("tap")
        scene?.applySkin()
        save()
    }

    private func save() {
        guard persist else { return }
        store.set(best, forKey: "best")
        store.set(hive.cells, forKey: "cells")
        store.set(Array(hive.owned), forKey: "owned")
        store.set(selectedSkin, forKey: "skin")
        store.set(soundOn, forKey: "sound")
        store.set(musicOn, forKey: "music")
        store.set(hapticsOn, forKey: "haptics")
    }
}
