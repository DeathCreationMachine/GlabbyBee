import Foundation

/// A car paint job. `cost` is in energy cells collected while flying (no real money).
struct Skin: Identifiable, Hashable, Sendable {
    let id: String
    let cost: Int
    var nameKey: String { "skin.\(id)" }

    static let all: [Skin] = [
        Skin(id: "aurora", cost: 0), Skin(id: "ember", cost: 40), Skin(id: "mint", cost: 90),
        Skin(id: "royal", cost: 160), Skin(id: "phantom", cost: 250), Skin(id: "falcon", cost: 400),
        Skin(id: "devil", cost: 600),
    ]
}

/// Cells wallet and owned skins. Pure value type so it is easy to test.
struct Garage: Equatable, Sendable {
    var cells: Int
    var owned: Set<String>

    func owns(_ skin: Skin) -> Bool { skin.cost == 0 || owned.contains(skin.id) }

    mutating func buy(_ skin: Skin) -> Bool {
        guard !owns(skin), cells >= skin.cost else { return false }
        cells -= skin.cost
        owned.insert(skin.id)
        return true
    }
}

/// Gradual difficulty: everything eases in, then caps so the game stays fair.
enum Difficulty {
    static func speed(score: Int) -> Double { min(62 + Double(score) * 1.0, 100) }
    static func gap(score: Int) -> Double { max(104 - Double(score) * 0.7, 80) }
    static func spacing(score: Int) -> Double { max(120 - Double(score) * 0.5, 100) }
    static func moving(score: Int) -> Bool { score >= 15 }
    /// 0 = dusk, 1 = deep night. One full dusk→night→dawn cycle every 70 pylons of distance.
    static func night(progress: Double) -> Double { (1 - cos(2 * .pi * progress / 70)) / 2 }
    static func rankKey(score: Int) -> String {
        switch score {
        case ..<10: "rank.rookie"
        case ..<25: "rank.pilot"
        case ..<50: "rank.ace"
        default: "rank.legend"
        }
    }
}
