import SpriteKit
import SwiftUI

enum Neon { // honey & blossom palette (kept the old name to avoid churn)
    static let pink = Color(red: 0.95, green: 0.38, blue: 0.55)
    static let cyan = Color(red: 1, green: 0.78, blue: 0.25)
    static let gold = Color(red: 1, green: 0.8, blue: 0.2)
    static let violet = Color(red: 0.85, green: 0.45, blue: 0.15)
    static func font(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .rounded) }
}

func carImage(_ id: String) -> Image {
    Image(uiImage: UIImage(named: "car_\(id)") ?? UIImage()).interpolation(.none).resizable()
}

struct RootView: View {
    @State private var session = GameSession()
    @State private var scene: GameScene?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let scene {
                    SpriteView(scene: scene, preferredFramesPerSecond: 60)
                } else {
                    Color.black.onAppear {
                        let s = GameScene(size: geo.size, session: session)
                        session.scene = s
                        scene = s
                        session.boot()
                    }
                }
                overlay
            }
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .onChange(of: scenePhase) { _, phase in
            // Safety net: returning from a full-screen ad (or the background) must never leave the scene paused.
            if phase == .active, !Ads.shared.flow.inFlight {
                scene?.resumeAfterAd()
                Ads.shared.removeLeftoverAdViews()   // a black Unity ad view left behind after the ad ended
            }
        }
        .sheet(isPresented: $session.showGarage) { GarageView(session: session) }
    }

    @ViewBuilder private var overlay: some View {
        switch session.phase {
        case .menu: MenuOverlay(session: session).transition(.opacity)
        case .ready, .playing, .dying: HUDView(session: session).allowsHitTesting(false)
        case .over: GameOverView(session: session).transition(.scale(scale: 0.85).combined(with: .opacity))
        }
    }
}

struct NeonButton: View {
    let title: LocalizedStringKey
    var icon: String? = nil
    var colors: [Color] = [Neon.pink, Neon.violet]
    var big = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title)
            }
            .font(Neon.font(big ? 26 : 17))
            .foregroundStyle(.white)
            .padding(.horizontal, big ? 44 : 20).padding(.vertical, big ? 16 : 11)
            .background(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 2))
            .shadow(color: colors[0].opacity(0.8), radius: 12)
        }
        .buttonStyle(.plain)
    }
}

struct MenuOverlay: View {
    @Bindable var session: GameSession
    var body: some View {
        VStack(spacing: 14) {
            Spacer().frame(height: 52)
            Image(uiImage: UIImage(named: "logo") ?? UIImage())
                .resizable().scaledToFit()
                .frame(maxWidth: 300, maxHeight: 250)
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
                .accessibilityLabel(Text("app.name"))
                .accessibilityIdentifier("logo")
            Text("menu.tagline").font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center).padding(.horizontal, 30)
            HStack(spacing: 12) {
                StatChip(icon: "trophy.fill", label: "menu.best", value: session.best, color: Neon.gold)
                StatChip(icon: "drop.fill", label: "menu.cells", value: session.garage.cells, color: Neon.cyan)
            }
            Spacer()
            NeonButton(title: "menu.play", icon: "play.fill", big: true) { session.start() }
                .accessibilityIdentifier("playButton")
            HStack(spacing: 12) {
                NeonButton(title: "menu.garage", icon: "hexagon.fill", colors: [Neon.cyan.opacity(0.8), Neon.violet]) { session.showGarage = true }
                    .accessibilityIdentifier("garageButton")
                ToggleIcon(on: $session.soundOn, onIcon: "speaker.wave.2.fill", offIcon: "speaker.slash.fill", label: "settings.sound")
                ToggleIcon(on: $session.musicOn, onIcon: "music.note", offIcon: "music.note.list", label: "settings.music")
                ToggleIcon(on: $session.hapticsOn, onIcon: "iphone.radiowaves.left.and.right", offIcon: "iphone.slash", label: "settings.haptics")
            }
            NoAdsButton(session: session)
            Text("menu.tip").font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 18)
            BannerSlot(noAds: session.shop.noAds)
            Spacer().frame(height: 24)
        }
    }
}

struct StatChip: View {
    let icon: String, label: LocalizedStringKey, value: Int, color: Color
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(color)
            Text(label).foregroundStyle(.white.opacity(0.8))
            Text("\(value)").foregroundStyle(.white)
        }
        .font(.system(size: 15, weight: .bold, design: .rounded))
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(.black.opacity(0.45), in: Capsule())
        .overlay(Capsule().stroke(color.opacity(0.7), lineWidth: 1))
    }
}

struct ToggleIcon: View {
    @Binding var on: Bool
    let onIcon: String, offIcon: String, label: LocalizedStringKey
    var body: some View {
        Button { on.toggle() } label: {
            Image(systemName: on ? onIcon : offIcon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(on ? Neon.cyan : .white.opacity(0.4))
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.45), in: Circle())
                .overlay(Circle().stroke(Neon.cyan.opacity(on ? 0.7 : 0.2), lineWidth: 1))
        }
        .accessibilityLabel(Text(label))
    }
}

struct HUDView: View {
    let session: GameSession
    var body: some View {
        VStack(spacing: 6) {
            Spacer().frame(height: 64)
            Text("\(session.score)")
                .font(Neon.font(64)).foregroundStyle(.white)
                .shadow(color: Neon.pink, radius: 8).shadow(color: .black, radius: 2)
                .contentTransition(.numericText())
                .animation(.snappy, value: session.score)
                .accessibilityIdentifier("hudScore")
            HStack(spacing: 10) {
                Label("\(session.cellsRun)", systemImage: "drop.fill").foregroundStyle(Neon.cyan)
                if session.shieldOn { Image(systemName: "circle.circle").foregroundStyle(Neon.violet) }
                if session.boostLeft > 0 {
                    Capsule().fill(.white.opacity(0.2)).frame(width: 70, height: 8)
                        .overlay(alignment: .leading) { Capsule().fill(Color.orange).frame(width: 70 * session.boostLeft, height: 8) }
                }
            }
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.black.opacity(0.35), in: Capsule())
            Spacer()
            if session.phase == .ready {
                Text("hud.tap").font(Neon.font(22)).foregroundStyle(.white)
                    .shadow(color: Neon.cyan, radius: 8)
                    .padding(.bottom, 150)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct GameOverView: View {
    let session: GameSession
    @State private var shown = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("over.title").font(Neon.font(40))
                    .foregroundStyle(LinearGradient(colors: [Neon.gold, Neon.pink], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Neon.pink, radius: 12)
                VStack(spacing: 2) {
                    Text("\(shown)").font(Neon.font(76)).foregroundStyle(.white)
                        .contentTransition(.numericText()).shadow(color: Neon.cyan, radius: 10)
                    if session.newBest {
                        Text("over.newbest").font(Neon.font(15)).foregroundStyle(.black)
                            .padding(.horizontal, 12).padding(.vertical, 4).background(Neon.gold, in: Capsule())
                    }
                    Text(LocalizedStringKey(Difficulty.rankKey(score: session.score)))
                        .font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(Neon.cyan)
                        .padding(.top, 6)
                }
                HStack(spacing: 10) {
                    OverStat(icon: "trophy.fill", label: "over.best", value: "\(session.best)", color: Neon.gold)
                    OverStat(icon: "drop.fill", label: "over.cells", value: "+\(session.cellsRun)", color: Neon.cyan)
                    OverStat(icon: "sparkles", label: "over.perfects", value: "\(session.perfects)", color: Neon.pink)
                }
                if !session.continuedThisRun, session.score > 0 {
                    Button { session.buyContinue() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "heart.fill")
                            Text("over.continue")
                            Text(session.shop.continueRun?.displayPrice ?? "$0.99")
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(.white.opacity(0.25), in: Capsule())
                        }
                        .font(Neon.font(17)).foregroundStyle(.black.opacity(0.85))
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .background(LinearGradient(colors: [Neon.gold, Neon.cyan], startPoint: .leading, endPoint: .trailing), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.8), lineWidth: 2))
                    }
                    .buttonStyle(.plain).disabled(session.shop.busy)
                    .accessibilityIdentifier("continueButton").padding(.top, 4)
                    Text("over.continueHint").font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
                }
                NeonButton(title: "over.retry", icon: "arrow.clockwise", big: true) { session.start() }
                    .accessibilityIdentifier("retryButton").padding(.top, 2)
                HStack(spacing: 12) {
                    NeonButton(title: "menu.garage", icon: "hexagon.fill", colors: [Neon.cyan.opacity(0.8), Neon.violet]) { session.showGarage = true }
                    NeonButton(title: "over.menu", icon: "house.fill", colors: [Color.gray.opacity(0.7), Color.black.opacity(0.7)]) { session.goToMenu() }
                }
            }
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 28).fill(Color(red: 0.2, green: 0.11, blue: 0.06).opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(LinearGradient(colors: [Neon.pink, Neon.cyan], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 3))
            .shadow(color: Neon.pink.opacity(0.5), radius: 24)
            .padding(.horizontal, 22)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gameOverCard")
            VStack { Spacer(); BannerSlot(noAds: session.shop.noAds) }
        }
        .task {
            let target = session.score
            let steps = min(target, 30)
            for i in 0...max(steps, 0) {
                try? await Task.sleep(for: .milliseconds(28))
                withAnimation(.snappy) { shown = steps == 0 ? target : target * i / steps }
            }
        }
    }
}

struct OverStat: View {
    let icon: String, label: LocalizedStringKey, value: String, color: Color
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).font(Neon.font(20)).foregroundStyle(.white)
            Text(label).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct GarageView: View {
    let session: GameSession
    @Environment(\.dismiss) private var dismiss
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("garage.title").font(Neon.font(30)).foregroundStyle(.white)
                Spacer()
                StatChip(icon: "drop.fill", label: "menu.cells", value: session.garage.cells, color: Neon.cyan)
            }
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Skin.all) { skin in card(skin) }
                }
                .accessibilityIdentifier("garageGrid")
            }
            NoAdsButton(session: session)
            Button { Task { await session.shop.restore() } } label: {
                Label("store.restore", systemImage: "arrow.clockwise.circle")
                    .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            }
            .accessibilityIdentifier("restoreButton")
            Text("garage.hint").font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            NeonButton(title: "garage.done", colors: [Neon.cyan.opacity(0.8), Neon.violet]) { dismiss() }
        }
        .padding(20)
        .background(LinearGradient(colors: [Color(red: 0.32, green: 0.18, blue: 0.08), Color(red: 0.12, green: 0.06, blue: 0.03)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .presentationDetents([.large])
    }

    private func card(_ skin: Skin) -> some View {
        let owned = session.owns(skin)
        let selected = session.selectedSkin == skin.id
        return Button { session.select(skin) } label: {
            VStack(spacing: 8) {
                carImage(skin.id).aspectRatio(40 / 36, contentMode: .fit).frame(height: 60)
                    .padding(.top, 10).opacity(owned ? 1 : 0.55)
                Text(LocalizedStringKey(skin.nameKey)).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Group {
                    if selected { Label("garage.equipped", systemImage: "checkmark.circle.fill").foregroundStyle(Neon.cyan) }
                    else if owned { Text("garage.equip").foregroundStyle(.white.opacity(0.8)) }
                    else { Label("\(skin.cost)", systemImage: session.garage.cells >= skin.cost ? "drop.fill" : "lock.fill").foregroundStyle(Neon.gold) }
                }
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .padding(.bottom, 10)
            }
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 18).fill(.white.opacity(selected ? 0.14 : 0.06)))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? Neon.cyan : .white.opacity(0.15), lineWidth: selected ? 2.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("skin_\(skin.id)")
    }
}

/// "No Ads + All Bees" (non-consumable). Shows a thank-you chip once owned.
struct NoAdsButton: View {
    let session: GameSession
    var body: some View {
        if session.shop.noAds {
            Label("store.owned", systemImage: "checkmark.seal.fill")
                .font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(Neon.gold)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(.black.opacity(0.45), in: Capsule())
        } else {
            Button { session.buyRemoveAds() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "nosign")
                    VStack(alignment: .leading, spacing: 0) {
                        Text("store.noAds").font(Neon.font(16))
                        Text("store.noAdsSub").font(.system(size: 11, weight: .semibold, design: .rounded)).opacity(0.85)
                    }
                    Text(session.shop.removeAds?.displayPrice ?? "$2.99")
                        .font(Neon.font(15)).padding(.horizontal, 9).padding(.vertical, 3)
                        .background(.white.opacity(0.25), in: Capsule())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(LinearGradient(colors: [Color(red: 0.55, green: 0.3, blue: 0.95), Neon.pink], startPoint: .leading, endPoint: .trailing), in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.75), lineWidth: 2))
                .shadow(color: Neon.pink.opacity(0.6), radius: 8)
            }
            .buttonStyle(.plain).disabled(session.shop.busy)
            .accessibilityIdentifier("noAdsButton")
        }
    }
}
