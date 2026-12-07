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
    var garage: Garage
    var selectedSkin: String
    var showGarage = false
    var soundOn: Bool { didSet { SoundFX.shared.enabled = soundOn; save() } }
    var musicOn: Bool { didSet { SoundFX.shared.setMusic(musicOn); save() } }
    var hapticsOn: Bool { didSet { Haptics.enabled = hapticsOn; save() } }

    @ObservationIgnored weak var scene: GameScene?
    @ObservationIgnored let scenario: String?
    @ObservationIgnored var autopilot = false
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
        garage = Garage(cells: store.integer(forKey: "cells"), owned: Set(store.stringArray(forKey: "owned") ?? []))
        selectedSkin = store.string(forKey: "skin") ?? "aurora"
        soundOn = store.object(forKey: "sound") as? Bool ?? true
        musicOn = store.object(forKey: "music") as? Bool ?? true
        hapticsOn = store.object(forKey: "haptics") as? Bool ?? true
        if let scenario { configure(scenario) }
        SoundFX.shared.enabled = soundOn
        Haptics.enabled = hapticsOn
    }

    private func configure(_ s: String) {
        best = 42
        garage = Garage(cells: 135, owned: ["ember"])
        musicOn = false
        switch s {
        case "play":
            autopilot = true; godMode = true; startProgress = 30; startShield = true; startScore = 18
            selectedSkin = "ember"
        case "boost":
            autopilot = true; godMode = true; startProgress = 22; startScore = 31
            selectedSkin = "mint"
        case "over":
            autopilot = true; startProgress = 26; startScore = 46; crashAfter = 3.2
            selectedSkin = "royal"
        case "garage":
            garage = Garage(cells: 265, owned: ["ember", "mint"]); selectedSkin = "mint"
        default: break
        }
    }

    /// Called once the scene exists.
    func boot() {
        SoundFX.shared.setMusic(musicOn)
        guard let scenario else { return }
        switch scenario {
        case "play", "over": start()
        case "boost": start(); scene?.activateBoost(seconds: 999)
        case "garage": showGarage = true
        default: break
        }
    }

    func start() {
        score = startScore; cellsRun = 0; perfects = 0; newBest = false; boostLeft = 0
        shieldOn = startShield
        phase = autopilot ? .playing : .ready
        scene?.resetRun()
        SoundFX.shared.play("tap", volume: 0.6)
    }

    func crashed() { phase = .dying }

    func finishRun() {
        garage.cells += cellsRun
        if score > best {
            best = score; newBest = true
            SoundFX.shared.play("newbest"); Haptics.success()
        }
        phase = .over
        save()
    }

    func goToMenu() { phase = .menu; scene?.resetRun() }

    func select(_ skin: Skin) {
        if garage.owns(skin) {
            selectedSkin = skin.id
        } else if garage.buy(skin) {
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
        store.set(garage.cells, forKey: "cells")
        store.set(Array(garage.owned), forKey: "owned")
        store.set(selectedSkin, forKey: "skin")
        store.set(soundOn, forKey: "sound")
        store.set(musicOn, forKey: "music")
        store.set(hapticsOn, forKey: "haptics")
    }
}
