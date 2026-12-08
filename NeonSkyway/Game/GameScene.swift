import SpriteKit
import UIKit

enum PickupKind { case cell, shield, boost }

@MainActor
final class Pylon {
    let node = SKNode()
    let top = SKNode()
    let bottom = SKNode()
    var gap: CGFloat
    var baseGapY: CGFloat
    var gapY: CGFloat
    var amp: CGFloat = 0
    var phase: CGFloat = 0
    var passed = false
    var broken = false
    var pickup: SKSpriteNode?
    var kind: PickupKind?

    init(gap: CGFloat, gapY: CGFloat) {
        self.gap = gap; baseGapY = gapY; self.gapY = gapY
        node.addChild(top); node.addChild(bottom)
        layout()
    }

    func layout() {
        top.position.y = gapY + gap / 2
        bottom.position.y = gapY - gap / 2
        pickup?.position.y = gapY
    }
}

/// The whole game world is drawn in a 180-pixel-wide pixel-art space (`world`), scaled up with
/// nearest-neighbour filtering. Labels live in `fx`, unscaled, so text stays sharp.
@MainActor
final class GameScene: SKScene {
    private unowned let session: GameSession
    private let world = SKNode()
    private let fx = SKNode()
    private var k: CGFloat = 1
    private let W: CGFloat = 180
    private var H: CGFloat = 390
    private let floorH: CGFloat = 24
    private let carX: CGFloat = 54
    /// Circular hitbox, a bit smaller than the drawn body (~22x18 px) so grazes feel fair.
    private let hitR: CGFloat = 7.5
    private let gravity: CGFloat = 700
    private let flapV: CGFloat = 205
    private var textures: [String: SKTexture] = [:]

    private var skyNight = SKSpriteNode()
    private var sun = SKSpriteNode()
    private var moon = SKSpriteNode()
    private var stars: [(SKSpriteNode, CGFloat)] = []
    private var layers: [(body: [SKSpriteNode], lights: [SKSpriteNode], factor: CGFloat, lightMin: CGFloat)] = []
    private var floorTiles: [SKSpriteNode] = []
    private let car = SKSpriteNode()
    private var flames: [SKEmitterNode] = []
    private let bubble = SKSpriteNode()

    private var pylons: [Pylon] = []
    private var carY: CGFloat = 200
    private var vy: CGFloat = 0
    private var lastTime: TimeInterval = 0
    private var clock: CGFloat = 0
    private var distance: CGFloat = 0
    private var progress: CGFloat = 0
    private var sinceSpawn: CGFloat = 0
    private var lastGapY: CGFloat?
    private var spawned = 0
    private var nextPowerAt = 6
    private var shield = false
    private var boostT: CGFloat = 0
    private var invuln: CGFloat = 0
    private var flameKick: CGFloat = 0
    private var timeScale: CGFloat = 1
    private var dyingTime: CGFloat = 0
    private var runTime: CGFloat = 0

    init(size: CGSize, session: GameSession) {
        self.session = session
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = UIColor(red: 0.95, green: 0.7, blue: 0.4, alpha: 1)
        build()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Setup

    private func tex(_ name: String, pixel: Bool = true) -> SKTexture {
        if let t = textures[name] { return t }
        let t = SKTexture(imageNamed: name)
        t.filteringMode = pixel ? .nearest : .linear
        textures[name] = t
        return t
    }

    private func sprite(_ name: String, pixel: Bool = true) -> SKSpriteNode {
        SKSpriteNode(texture: tex(name, pixel: pixel))
    }

    private func build() {
        k = max(size.width, 1) / W
        H = size.height / k
        world.setScale(k)
        addChild(world)
        fx.zPosition = 100
        addChild(fx)

        let dusk = sprite("sky_dusk", pixel: false)
        dusk.size = CGSize(width: W, height: H); dusk.position = CGPoint(x: W / 2, y: H / 2); dusk.zPosition = -100
        world.addChild(dusk)
        skyNight = sprite("sky_night", pixel: false)
        skyNight.size = dusk.size; skyNight.position = dusk.position; skyNight.zPosition = -99
        world.addChild(skyNight)
        for _ in 0..<60 {
            let s = SKSpriteNode(color: UIColor(red: 1, green: 0.95, blue: 0.45, alpha: 1), size: CGSize(width: .random(in: 1...1.6), height: .random(in: 1...1.6)))
            s.blendMode = .add
            s.position = CGPoint(x: .random(in: 0...W), y: .random(in: H * 0.25...H))
            s.zPosition = -98
            world.addChild(s)
            stars.append((s, .random(in: 0.3...1)))
        }
        sun = sprite("sun"); sun.zPosition = -95; world.addChild(sun)
        moon = sprite("moon"); moon.zPosition = -95; world.addChild(moon)

        let specs: [(String, CGFloat, CGFloat, CGFloat)] = [("far", 0.12, floorH + 18, 0.15), ("mid", 0.3, floorH + 4, 0.25), ("near", 0.6, floorH - 4, 0.3)]
        for (i, spec) in specs.enumerated() {
            var bodies: [SKSpriteNode] = [], lights: [SKSpriteNode] = []
            for j in 0..<(Int(W / 256) + 2) {
                let b = sprite("garden_\(spec.0)"); b.anchorPoint = .zero
                b.position = CGPoint(x: CGFloat(j) * 256, y: spec.2); b.zPosition = CGFloat(-90 + i * 10)
                b.color = .black
                let l = sprite("garden_\(spec.0)_lights"); l.anchorPoint = .zero
                l.position = b.position; l.zPosition = b.zPosition + 1; l.blendMode = .add
                world.addChild(b); world.addChild(l)
                bodies.append(b); lights.append(l)
            }
            layers.append((bodies, lights, spec.1, spec.3))
        }
        let base = SKSpriteNode(color: UIColor(red: 0.35, green: 0.23, blue: 0.14, alpha: 1), size: CGSize(width: W, height: floorH))
        base.anchorPoint = .zero; base.zPosition = 19; world.addChild(base)
        for j in 0..<(Int(W / 32) + 2) {
            let f = sprite("floor"); f.anchorPoint = .zero
            f.position = CGPoint(x: CGFloat(j) * 32, y: 0); f.zPosition = 20
            world.addChild(f); floorTiles.append(f)
        }

        car.texture = tex("bee_\(session.selectedSkin)_0")
        car.size = CGSize(width: 30, height: 27)  // 40x36 art at 0.75
        car.anchorPoint = CGPoint(x: 20.5 / 40, y: 1 - 22.5 / 36)  // anchor = body centre
        car.zPosition = 10
        world.addChild(car)
        for x in [CGFloat(-15)] {
            let e = makeFlame()
            e.position = CGPoint(x: x, y: -2)
            e.zPosition = -1
            car.addChild(e); flames.append(e)
        }
        bubble.texture = tex("bubble"); bubble.size = CGSize(width: 44, height: 44)
        bubble.alpha = 0; bubble.zPosition = 2
        bubble.run(.repeatForever(.sequence([.scale(to: 1.06, duration: 0.4), .scale(to: 0.96, duration: 0.4)])))
        car.addChild(bubble)
        resetRun()
    }

    private func flameColors(boost: Bool) -> SKKeyframeSequence {
        let colors: [UIColor] = boost
            ? [UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1), UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1), UIColor(red: 1, green: 0.45, blue: 0.55, alpha: 1)]
            : [UIColor(red: 1, green: 0.97, blue: 0.75, alpha: 1), UIColor(red: 1, green: 0.86, blue: 0.4, alpha: 1), UIColor(red: 0.95, green: 0.7, blue: 0.25, alpha: 1)]
        return SKKeyframeSequence(keyframeValues: colors, times: [0, 0.35, 1])
    }

    private func makeFlame() -> SKEmitterNode {
        let e = SKEmitterNode()
        e.particleTexture = tex("spark", pixel: false)
        e.particleBirthRate = 12
        e.particleLifetime = 0.5; e.particleLifetimeRange = 0.1
        e.emissionAngle = .pi - 0.25; e.emissionAngleRange = 0.7
        e.particleSpeed = 40; e.particleSpeedRange = 15
        e.particleScale = 0.3; e.particleScaleSpeed = -0.4
        e.particleAlphaSpeed = -1.8
        e.particleColorBlendFactor = 1
        e.particleColorSequence = flameColors(boost: false)
        e.particleBlendMode = .add
        e.targetNode = world
        return e
    }

    // MARK: - Ads

    /// Freeze the scene while a full-screen ad is up.
    func pauseForAd() { isPaused = true }

    /// Always called when an ad attempt ends (completed, skipped, failed, no fill, timeout): the scene must render again.
    func resumeAfterAd() {
        isPaused = false
        view?.isPaused = false
        lastTime = 0        // avoid a huge dt on the first frame back
        view?.setNeedsDisplay()
    }

    // MARK: - Run control

    func resetRun(continuing: Bool = false) {
        for p in pylons { p.node.removeFromParent() }
        pylons = []
        carY = H * 0.56; vy = 0
        shield = session.startShield
        bubble.alpha = shield ? 0.9 : 0
        boostT = 0; invuln = 0; timeScale = 1; dyingTime = 0; runTime = 0
        progress = continuing ? 0 : CGFloat(session.startProgress)
        sinceSpawn = CGFloat(Difficulty.spacing(score: 0)) - 70
        lastGapY = nil; spawned = 0; nextPowerAt = Int.random(in: 4...6)
        car.removeAllActions(); car.zRotation = 0; car.alpha = 1
        for f in flames { f.particleColorSequence = flameColors(boost: false); f.particleBirthRate = 50 }
        applySkin()
        if continuing {
            shield = false; bubble.alpha = 0
            invuln = 2.0
            popup(String(localized: "fx.continue"), at: CGPoint(x: carX, y: carY + 18), color: UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1))
        }
    }

    func applySkin() {
        let id = session.selectedSkin
        let frames = [0, 1, 2, 1].map { tex("bee_\(id)_\($0)") }
        car.texture = frames[0]
        car.run(.repeatForever(.animate(with: frames, timePerFrame: 0.045)), withKey: "wings")
    }

    func activateBoost(seconds: CGFloat) {
        boostT = seconds
        for f in flames { f.particleColorSequence = flameColors(boost: true) }
        SoundFX.shared.play("boost")
        Haptics.impact(.heavy, 0.8)
        shake(2.5, 0.25)
    }

    private func endBoost() {
        boostT = 0; session.boostLeft = 0; invuln = 0.6
        for f in flames { f.particleColorSequence = flameColors(boost: false) }
    }

    private func flap() {
        vy = flapV; flameKick = 1
        SoundFX.shared.play("thrust", volume: 0.55)
        Haptics.impact(.light, 0.5)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        switch session.phase {
        case .ready:
            session.phase = .playing; flap()
        case .playing:
            if boostT <= 0 { flap() }
        default: break
        }
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        let raw = CGFloat(lastTime == 0 ? 1.0 / 60 : min(currentTime - lastTime, 1.0 / 30))
        lastTime = currentTime
        let dt = raw * timeScale
        clock += raw
        var scroll: CGFloat = 38
        car.isHidden = session.phase == .menu  // the logo already shows the bee on the menu
        switch session.phase {
        case .menu, .ready:
            carY = H * 0.56 + sin(clock * 3) * 4
            car.zRotation = sin(clock * 3) * 0.05
            car.position = CGPoint(x: session.phase == .menu ? W * 0.5 : carX, y: carY)
        case .playing:
            scroll = step(dt)
        case .dying:
            scroll = 0; stepDying(dt, raw)
        case .over:
            scroll = 12
        }
        distance += scroll * dt
        updateBackground(dt)
    }

    private func nextGapY() -> CGFloat {
        pylons.first { !$0.broken && $0.node.position.x + 12 > carX - 10 }?.gapY ?? H * 0.56
    }

    private func step(_ dt: CGFloat) -> CGFloat {
        runTime += dt
        let score = session.difficultyScore
        var speed = CGFloat(Difficulty.speed(score: session.difficultyScore))
        if boostT > 0 {
            speed *= 1.7
            boostT -= dt
            session.boostLeft = Double(min(1, boostT / 2.5))
            if boostT <= 0 { endBoost() }
            if Int.random(in: 0..<2) == 0 { speedLine() }
        }
        if invuln > 0 {
            invuln -= dt
            car.alpha = invuln > 0 ? (Int(invuln * 20) % 2 == 0 ? 0.4 : 1) : 1
        }
        if boostT > 0 {
            vy = (nextGapY() - carY) * 6
        } else {
            if session.autopilot, carY < nextGapY() - 8, vy < 10 { flap() }
            vy = max(vy - gravity * dt, -330)
        }
        carY += vy * dt
        if carY > H - 10 { carY = H - 10; vy = min(vy, 0) }
        if carY - hitR < floorH {
            if session.godMode || boostT > 0 || invuln > 0 {
                carY = floorH + hitR; vy = flapV * 0.7
            } else {
                crash(); return 0
            }
        }
        car.position = CGPoint(x: carX, y: carY)
        car.zRotation = max(-0.55, min(0.35, vy / 520))
        if let after = session.crashAfter, runTime > CGFloat(after) { session.crashAfter = nil; crash(); return 0 }

        sinceSpawn += speed * dt
        if sinceSpawn >= CGFloat(Difficulty.spacing(score: score)) { sinceSpawn = 0; spawnPylon() }

        for p in pylons {
            p.node.position.x -= speed * dt
            if p.amp > 0 { p.phase += dt * 1.4; p.gapY = p.baseGapY + sin(p.phase) * p.amp; p.layout() }
            let px = p.node.position.x
            if let pk = p.pickup, abs(px - carX) < 12, abs(p.gapY - carY) < 14 { collect(p, pk) }
            if !p.broken, hits(p) {
                hit(p)
                if session.phase != .playing { return 0 }
            }
            if !p.passed, px + 12 < carX - 10 { p.passed = true; pass(p) }
        }
        pylons.removeAll { p in
            guard p.node.position.x < -30 else { return false }
            p.node.removeFromParent(); return true
        }
        progress += speed * dt / 110
        return speed
    }

    /// Circle (radius hitR) vs the two stalk rectangles: half-width 11 (the flower-cap overhang is forgiven),
    /// running from the gap edge away from the gap.
    private func hits(_ p: Pylon) -> Bool {
        let dx = max(0, abs(p.node.position.x - carX) - 11)
        let top = p.gapY + p.gap / 2, bottom = p.gapY - p.gap / 2
        let dyTop = max(0, top - carY)        // vertical distance to the top stalk
        let dyBottom = max(0, carY - bottom)  // vertical distance to the bottom stalk
        return hypot(dx, dyTop) < hitR || hypot(dx, dyBottom) < hitR
    }


    private func stepDying(_ dt: CGFloat, _ raw: CGFloat) {
        dyingTime += raw
        if dyingTime > 0.45 { timeScale = 1 }
        vy -= gravity * dt
        carY += vy * dt
        if carY < floorH + hitR { carY = floorH + hitR; vy = 0; car.removeAction(forKey: "spin") }
        car.position.y = carY
        if dyingTime > 1.25 { session.finishRun() }
    }

    // MARK: - Spawning

    private func spawnPylon() {
        let score = session.difficultyScore
        let gap = CGFloat(Difficulty.gap(score: score))
        let minY = floorH + gap / 2 + 16, maxY = H - gap / 2 - 26
        var y = CGFloat.random(in: minY...max(minY, maxY))
        if let last = lastGapY { y = min(max(y, last - 110), last + 110) }
        lastGapY = y
        let p = Pylon(gap: gap, gapY: y)
        buildPart(p.top, up: true)
        buildPart(p.bottom, up: false)
        p.node.position = CGPoint(x: W + 20, y: 0)
        p.node.zPosition = 0
        if Difficulty.moving(score: score), Double.random(in: 0...1) < 0.45 {
            p.amp = min(20, (maxY - minY) / 2)
            p.baseGapY = min(max(y, minY + p.amp), maxY - p.amp)
            p.phase = .random(in: 0...(2 * .pi))
        }
        spawned += 1
        var kind: PickupKind?
        if spawned >= nextPowerAt {
            kind = Bool.random() ? .shield : .boost
            nextPowerAt += Int.random(in: 9...13)
        } else if Double.random(in: 0...1) < 0.6 {
            kind = .cell
        }
        if let kind {
            let name = kind == .cell ? "cell" : (kind == .shield ? "shield" : "boost")
            let pk = sprite(name)
            pk.zPosition = 5
            let glow = sprite("glow", pixel: false)
            glow.size = CGSize(width: 30, height: 30); glow.blendMode = .add; glow.alpha = 0.55
            glow.color = kind == .cell ? UIColor(red: 1, green: 0.7, blue: 0.2, alpha: 1) : (kind == .shield ? UIColor(red: 0.75, green: 0.92, blue: 1, alpha: 1) : UIColor(red: 1, green: 0.62, blue: 0.1, alpha: 1)); glow.colorBlendFactor = 1
            glow.zPosition = -1
            pk.addChild(glow)
            pk.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 0.35), .scale(to: 0.95, duration: 0.35)])))
            p.node.addChild(pk)
            p.pickup = pk; p.kind = kind
        }
        p.layout()
        world.addChild(p.node)
        pylons.append(p)
    }

    private func buildPart(_ part: SKNode, up: Bool) {
        let dir: CGFloat = up ? 1 : -1
        let cap = sprite("pylon_cap"); cap.anchorPoint = CGPoint(x: 0.5, y: 0); cap.yScale = dir; cap.zPosition = 2
        part.addChild(cap)
        let beams = SKNode(); beams.zPosition = 1
        part.addChild(beams)
        for i in 0..<(Int(H / 32) + 2) {
            let seg = sprite("pylon_seg"); seg.anchorPoint = CGPoint(x: 0.5, y: 0); seg.yScale = dir
            seg.position.y = dir * (8 + CGFloat(i) * 32)
            part.addChild(seg)
            let beam = sprite("pylon_beam"); beam.anchorPoint = CGPoint(x: 0.5, y: 0); beam.yScale = dir
            beam.position = seg.position; beam.blendMode = .add
            beams.addChild(beam)
        }
        let glow = sprite("glow", pixel: false)
        glow.size = CGSize(width: 44, height: 18); glow.position.y = dir * 3
        glow.color = UIColor(red: 1, green: 0.8, blue: 0.35, alpha: 1); glow.colorBlendFactor = 1; glow.blendMode = .add; glow.alpha = 0.4; glow.zPosition = 3
        part.addChild(glow)
        let a = CGFloat.random(in: 0.05...0.12)
        beams.run(.repeatForever(.sequence([.fadeAlpha(to: 0.45, duration: a), .fadeAlpha(to: 1, duration: 0.1),
                                            .wait(forDuration: .random(in: 0.2...0.9))])))
    }

    // MARK: - Events

    private func pass(_ p: Pylon) {
        var points = boostT > 0 ? 2 : 1
        if boostT <= 0, !p.broken, abs(carY - p.gapY) < 7 {
            points += 1
            session.perfects += 1
            popup(String(localized: "fx.perfect"), at: CGPoint(x: carX, y: carY + 14), color: UIColor(red: 1, green: 0.45, blue: 0.7, alpha: 1))
            SoundFX.shared.play("perfect", volume: 0.7)
            Haptics.impact(.medium, 0.6)
        } else {
            SoundFX.shared.play("tap", volume: 0.35)
        }
        session.score += points
    }

    private func collect(_ p: Pylon, _ pk: SKSpriteNode) {
        let at = CGPoint(x: p.node.position.x, y: p.gapY)
        pk.removeFromParent(); p.pickup = nil
        switch p.kind {
        case .cell:
            session.cellsRun += 1
            SoundFX.shared.play("cell", volume: 0.7)
            Haptics.impact(.soft, 0.6)
            burst(at: at, color: UIColor(red: 1, green: 0.72, blue: 0.2, alpha: 1), count: 18)
            popup("+1 🍯", at: CGPoint(x: at.x, y: at.y + 12), color: UIColor(red: 1, green: 0.82, blue: 0.3, alpha: 1))
        case .shield:
            shield = true; session.shieldOn = true
            bubble.run(.fadeAlpha(to: 0.9, duration: 0.15))
            SoundFX.shared.play("shield")
            Haptics.impact(.medium)
            burst(at: at, color: UIColor(red: 0.8, green: 0.93, blue: 1, alpha: 1), count: 26)
            popup(String(localized: "fx.shield"), at: CGPoint(x: at.x, y: at.y + 14), color: UIColor(red: 0.75, green: 0.6, blue: 1, alpha: 1))
        case .boost:
            activateBoost(seconds: 2.5)
            burst(at: at, color: UIColor(red: 1, green: 0.62, blue: 0.1, alpha: 1), count: 26)
            popup(String(localized: "fx.boost"), at: CGPoint(x: at.x, y: at.y + 14), color: .orange)
        case nil: break
        }
    }

    private func hit(_ p: Pylon) {
        if boostT > 0 {
            shatter(p); SoundFX.shared.play("pop", volume: 0.6); shake(2, 0.15)
        } else if invuln > 0 || session.godMode {
            return
        } else if shield {
            shield = false; session.shieldOn = false
            bubble.run(.fadeOut(withDuration: 0.1))
            burst(at: car.position, color: UIColor(red: 0.8, green: 0.93, blue: 1, alpha: 1), count: 40)
            shatter(p); invuln = 1.0
            SoundFX.shared.play("pop"); Haptics.impact(.heavy, 0.8); shake(3.5, 0.25)
            popup(String(localized: "fx.saved"), at: CGPoint(x: carX, y: carY + 16), color: UIColor(red: 0.75, green: 0.6, blue: 1, alpha: 1))
        } else {
            crash()
        }
    }

    private func shatter(_ p: Pylon) {
        p.broken = true
        let x = p.node.position.x
        burst(at: CGPoint(x: x, y: p.gapY + p.gap / 2), color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1), count: 30)
        burst(at: CGPoint(x: x, y: p.gapY - p.gap / 2), color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1), count: 30)
        p.top.run(.group([.moveBy(x: 0, y: 50, duration: 0.4), .fadeOut(withDuration: 0.4)]))
        p.bottom.run(.group([.moveBy(x: 0, y: -50, duration: 0.4), .fadeOut(withDuration: 0.4)]))
    }

    private func crash() {
        session.crashed()
        SoundFX.shared.play("crash")
        Haptics.impact(.heavy)
        burst(at: car.position, color: UIColor(red: 1, green: 0.75, blue: 0.25, alpha: 1), count: 90, speed: 90)
        burst(at: car.position, color: .white, count: 30, speed: 50)
        shake(6, 0.5)
        timeScale = 0.35
        vy = 130; dyingTime = 0
        bubble.alpha = 0; car.alpha = 1
        for f in flames { f.particleBirthRate = 0 }
        car.run(.repeatForever(.rotate(byAngle: -7, duration: 1)), withKey: "spin")
    }

    // MARK: - FX

    private func burst(at p: CGPoint, color: UIColor, count: Int, speed: CGFloat = 60) {
        let e = SKEmitterNode()
        e.particleTexture = tex("spark", pixel: false)
        e.particleBirthRate = 4000; e.numParticlesToEmit = count
        e.particleLifetime = 0.55; e.particleLifetimeRange = 0.25
        e.emissionAngleRange = 2 * .pi
        e.particleSpeed = speed; e.particleSpeedRange = speed * 0.7
        e.particleScale = 0.45; e.particleScaleRange = 0.2; e.particleScaleSpeed = -0.6
        e.particleAlphaSpeed = -1.7
        e.particleColor = color; e.particleColorBlendFactor = 1
        e.particleBlendMode = .add
        e.position = p; e.zPosition = 30
        world.addChild(e)
        e.run(.sequence([.wait(forDuration: 1.5), .removeFromParent()]))
    }

    private func speedLine() {
        let s = SKSpriteNode(color: UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 0.8), size: CGSize(width: .random(in: 3...7), height: 2))
        s.position = CGPoint(x: W + 15, y: .random(in: floorH + 4...H)); s.zPosition = 8; s.blendMode = .add
        world.addChild(s)
        s.run(.sequence([.moveBy(x: -W - 50, y: 0, duration: 0.28), .removeFromParent()]))
    }

    private func popup(_ text: String, at p: CGPoint, color: UIColor) {
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text; label.fontSize = 20; label.fontColor = color
        label.position = CGPoint(x: p.x * k, y: p.y * k)
        label.setScale(0.4)
        fx.addChild(label)
        label.run(.sequence([
            .group([.scale(to: 1.1, duration: 0.12), .moveBy(x: 0, y: 24, duration: 0.6),
                    .sequence([.wait(forDuration: 0.35), .fadeOut(withDuration: 0.3)])]),
            .removeFromParent(),
        ]))
    }

    private func shake(_ amount: CGFloat, _ duration: TimeInterval) {
        world.removeAction(forKey: "shake")
        let n = max(2, Int(duration / 0.03))
        var steps: [SKAction] = (0..<n).map { i in
            let a = amount * k * CGFloat(n - i) / CGFloat(n)
            return .move(to: CGPoint(x: .random(in: -a...a), y: .random(in: -a...a)), duration: 0.03)
        }
        steps.append(.move(to: .zero, duration: 0.03))
        world.run(.sequence(steps), withKey: "shake")
    }

    private func updateBackground(_ dt: CGFloat) {
        let night = CGFloat(Difficulty.night(progress: Double(progress)))
        skyNight.alpha = night
        sun.position = CGPoint(x: W * 0.68, y: floorH + 78 - night * 100)
        sun.alpha = 1 - night * 0.75
        moon.position = CGPoint(x: W * 0.24, y: H * 0.6 + (1 - night) * 60)
        moon.alpha = night
        for (s, tw) in stars { s.alpha = (0.15 + 0.85 * night) * tw * (0.6 + 0.4 * sin(clock * 3 + tw * 9)) }
        for layer in layers {
            let off = (distance * layer.factor).truncatingRemainder(dividingBy: 256)
            for (i, b) in layer.body.enumerated() {
                b.position.x = CGFloat(i) * 256 - off
                b.colorBlendFactor = night * 0.45
                layer.lights[i].position.x = b.position.x
                layer.lights[i].alpha = layer.lightMin + (1 - layer.lightMin) * night
            }
        }
        let off = distance.truncatingRemainder(dividingBy: 32)
        for (i, f) in floorTiles.enumerated() { f.position.x = CGFloat(i) * 32 - off }
        flameKick = max(0, flameKick - dt * 4)
        if session.phase != .dying {
            let boost: CGFloat = boostT > 0 ? 180 : 0
            for f in flames {
                f.particleBirthRate = 12 + 90 * flameKick + boost * 0.6
                f.particleSpeed = 25 + 30 * flameKick + boost * 0.3
            }
        }
    }
}
