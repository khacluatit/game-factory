import SpriteKit
import UIKit

/// Chỉ vẽ và báo chạm. Mọi luật nằm trong GameLogic.
final class CampScene: SKScene {
    weak var model: GameModel?

    private let ground = SKSpriteNode(imageNamed: "ground")
    private let fire = SKSpriteNode(texture: Art.texture("fire_burn1"))
    private let glow = SKSpriteNode(texture: Art.glow)
    private let deep = Ink3D.active
    var is3D: Bool { deep != nil }
    private let hero = Actor("hero", twin: Ink3D.active == nil ? nil : Body3D(.hero, model: Ink3D.suit ? "minhvip" : "minh", size: Ink3D.active?.size("minh", tall: CampScene.heroTall) ?? 1))
    private var looks: [Int: (model: String, hp: Double)] = [:]
    /// Mọi thứ nằm trong đây để rung cả màn mà không lệch toạ độ chạm.
    private let stage = SKNode()
    private let target = SKShapeNode(circleOfRadius: 15)
    private var slotNodes: [SKSpriteNode] = []
    private var buildNodes: [SKSpriteNode?] = [nil, nil, nil, nil]
    private var badges: [Int: SKSpriteNode] = [:]
    private var bars: [SKNode?] = [nil, nil, nil, nil]
    private var cracks: [SKSpriteNode?] = [nil, nil, nil, nil]
    private var shownRatio: [Double] = [-1, -1, -1, -1]
    private var pickupNodes: [SKSpriteNode] = []
    private var arrowNodes: [SKSpriteNode] = []
    private var arrows: [SKNode] = []
    private var enemyNodes: [Int: Actor] = [:]
    private var lastPos: [Int: Vec] = [:]
    private var lastHero: Vec?
    private var stepDust: CGFloat = 0
    private var shakeLeft: CGFloat = 0
    private var shakePower: CGFloat = 0
    private var fireClock: CGFloat = 0
    private var fireOut = false
    private var smokeTimer: CGFloat = 0
    private var lastTime: TimeInterval = 0

    static func make() -> CampScene { CampScene(size: CGSize(width: 390, height: 844)) }

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = deep != nil ? .clear : UIColor(red: 0.812, green: 0.89, blue: 0.651, alpha: 1)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    // MARK: - Đổi toạ độ

    private var sx: CGFloat { size.width / 390 }
    private var sy: CGFloat { size.height / 844 }
    /// Hệ số hình: máy thấp (iPhone SE) thì hình nhỏ lại để không chồng nhau.
    private var unit: CGFloat { min(sx, sy * 1.08) }

    private func point(_ v: Vec) -> CGPoint { CGPoint(x: CGFloat(v.x) * sx, y: size.height - CGFloat(v.y) * sy) }
    private func world(_ p: CGPoint) -> Vec { Vec(x: Double(p.x / sx), y: Double((size.height - p.y) / sy)) }

    /// Cỡ hiển thị so với tranh gốc (điểm ở màn rộng 390). Hai tư thế của một nhân vật dùng chung hệ số nên không bị phình.
    private static let art: [String: CGFloat] = [
        "tower": 1.05, "tower_hurt": 1.05, "fence": 0.88, "fence_hurt": 0.86, "rubble": 0.86,
        "fire_burn1": 1.0, "logs": 1.1, "gear": 0.3, "log": 0.42, "wood": 0.62, "wreck": 0.94, "slot": 0.88, "slot_on": 0.88, "boom": 0.42, "badge2": 0.72,
    ]

    private func setup(_ n: SKSpriteNode, _ name: String, foot: CGFloat = 0.06) {
        let t = SKTexture(imageNamed: name)
        let k = (Self.art[name] ?? 1) * unit
        let flip: CGFloat = n.xScale < 0 ? -1 : 1
        n.setScale(1)
        n.texture = t
        n.size = CGSize(width: t.size().width * k, height: t.size().height * k)
        n.anchorPoint = CGPoint(x: 0.5, y: foot)
        n.xScale = flip
        // Bản 3D: giữ nút để chạy hoạt ảnh, còn hình thì lớp dưới vẽ
        if deep != nil, Self.solid.contains(name) { n.texture = nil; n.color = .clear; n.colorBlendFactor = 0 }
    }
    private static let solid: Set<String> = ["tower", "tower_hurt", "fence", "fence_hurt", "rubble", "wood", "wreck", "slot", "slot_on"]

    /// Chiều cao trên màn rộng 390 điểm, dùng chung cho 2D và 3D. Người lớn khoảng 80; mọi thứ khác đo theo đó.
    private static let heroTall: CGFloat = 80
    private static let tall: [EnemyKind: CGFloat] = [.shambler: 77, .runner: 77, .blanket: 72, .sneezer: 60, .stilts: 108, .rider: 66, .gate: 130, .market: 142]
    /// Chiều cao phần có hình trong tranh gốc, tính bằng điểm.
    private static let drawn: [EnemyKind: CGFloat] = [.shambler: 92.7, .runner: 100.7, .blanket: 84, .sneezer: 88.3, .stilts: 97.3, .rider: 77, .gate: 82.7, .market: 91]
    private static let actorScale: [EnemyKind: CGFloat] = tall.reduce(into: [:]) { $0[$1.key] = $1.value / (drawn[$1.key] ?? 90) }
    private static let actorName: [EnemyKind: String] = [.shambler: "sham", .runner: "run"]
    private var heroScale: CGFloat { Self.heroTall / 106.5 * unit }

    // MARK: - Dựng cảnh

    override func didMove(to view: SKView) {
        guard slotNodes.isEmpty, let g = model?.game else { return }
        Art.preload()
        if let d = deep {
            d.reset()
            d.owner = self
            d.backdrop = "ground_\(model?.wild ?? 1)"
            d.night = duskGoal
            d.actors = [hero]
            ground.isHidden = true
            fire.isHidden = true
            glow.isHidden = true
        }
        addChild(stage)
        ground.texture = SKTexture(imageNamed: "ground_\(model?.wild ?? 1)")
        ground.anchorPoint = .zero
        ground.zPosition = -10
        stage.addChild(ground)
        for _ in GameLogic.slots {
            let n = SKSpriteNode(imageNamed: "slot")
            n.zPosition = 1
            slotNodes.append(n)
            stage.addChild(n)
        }
        for p in g.pickups {
            let n = SKSpriteNode(imageNamed: p.info.kind)
            pickupNodes.append(n)
            n.isHidden = p.taken
            stage.addChild(n)
            let a = SKSpriteNode(texture: Art.arrow)
            a.zPosition = 300
            a.isHidden = true
            arrowNodes.append(a)
            stage.addChild(a)
        }
        for _ in 0..<2 {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 24)); path.addLine(to: CGPoint(x: 0, y: -20))
            path.move(to: CGPoint(x: -14, y: -4)); path.addLine(to: CGPoint(x: 0, y: -20)); path.addLine(to: CGPoint(x: 14, y: -4))
            let a = SKShapeNode(path: path)
            a.strokeColor = UIColor(red: 0.839, green: 0.231, blue: 0.204, alpha: 1)
            a.lineWidth = 7
            a.lineCap = .round
            a.lineJoin = .round
            let holder = SKNode()
            holder.zPosition = 900
            holder.addChild(a)
            a.run(.repeatForever(.sequence([.moveBy(x: 0, y: -9, duration: 0.4), .moveBy(x: 0, y: 9, duration: 0.4)])))
            arrows.append(holder)
            stage.addChild(holder)
        }
        stage.addChild(fire)
        stage.addChild(hero.root)
        glow.blendMode = .add
        glow.zPosition = 3
        stage.addChild(glow)
        target.strokeColor = deep != nil ? .clear : UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1)
        target.lineWidth = 5
        target.isHidden = true
        target.zPosition = 2
        stage.addChild(target)
        if deep == nil, model?.prologue == true || model?.night != nil {
            // Gác đêm sáng hơn đêm đầu để đánh lâu không mỏi mắt
            if model?.night != nil { dark.texture = Art.nightSoft }
            dark.blendMode = .multiply
            dark.zPosition = 700
            stage.addChild(dark)
        }
        dressWild()
        layout()
        syncBuildings()
        syncPhase()
        if model?.shot == "sizes" { lineUp() }
        if model?.shot == "fx" { lineUp(); showcase() }
    }

    // MARK: - Cảnh ngoài trại

    /// Vật cảnh theo chương: tên, chỗ đứng, cỡ. Chỉ để nhìn, không cản đường.
    private static let wilds: [[(String, Double, Double, CGFloat)]] = [
        [("w_claw", 12, 236, 1.15), ("w_eyes", 380, 262, 0.8), ("w_face", 384, 398, 1.1), ("w_thorn", 6, 372, 0.8), ("w_stump", 14, 506, 0.8), ("w_log", 384, 500, 0.75), ("w_crows", 196, 470, 0.62), ("w_claw", 382, 806, 1.1), ("w_eyes", 8, 800, 0.85)],
        [("w_bus", 4, 262, 1.2), ("w_car", 386, 250, 1), ("w_lamp", 376, 390, 0.95), ("w_house", 0, 420, 1.1), ("w_tires", 386, 506, 0.75), ("w_eyes", 8, 526, 0.7), ("w_barb", 196, 466, 0.62), ("w_tent", 384, 812, 1), ("w_car", 6, 806, 1)],
        [("w_tires", 10, 236, 1), ("w_barb", 382, 250, 0.9), ("w_house", 388, 396, 1.15), ("w_bus", 2, 398, 1.15), ("w_lamp", 12, 520, 0.8), ("w_car", 386, 512, 0.85), ("w_sign", 196, 466, 0.66), ("w_eyes", 384, 806, 0.9), ("w_barb", 8, 806, 0.95)],
        [("w_face", 8, 250, 1.2), ("w_claw", 382, 250, 1.2), ("w_eyes", 6, 392, 0.85), ("w_crows", 380, 384, 0.85), ("w_claw", 8, 520, 0.95), ("w_eyes", 386, 512, 0.8), ("w_log", 196, 468, 0.58), ("w_face", 384, 812, 1.1), ("w_thorn", 6, 806, 1)],
    ]
    private var wildNodes: [(SKSpriteNode, Double, Double, CGFloat)] = []
    private var mists: [SKSpriteNode] = []
    private let edge = SKSpriteNode(texture: Art.edge)

    private func dressWild() {
        let k = (model?.wild ?? 1) - 1, still = UIAccessibility.isReduceMotionEnabled
        for (i, w) in Self.wilds[k].enumerated() {
            let n = SKSpriteNode(imageNamed: w.0)
            n.anchorPoint = CGPoint(x: 0.5, y: 0.06)
            n.color = UIColor(red: 0.2, green: 0.22, blue: 0.32, alpha: 1)
            n.colorBlendFactor = w.0 == "w_eyes" ? 0 : 0.22
            n.isHidden = deep != nil
            if deep != nil { n.name = w.0 }
            wildNodes.append((n, w.1, w.2, w.3))
            stage.addChild(n)
            guard !still else { continue }
            if w.0 == "w_eyes" {
                // Bụi rình: thỉnh thoảng rung lên rồi im
                n.run(.repeatForever(.sequence([.wait(forDuration: 3.5 + Double(i) * 0.7, withRange: 3), .rotate(toAngle: 0.05, duration: 0.06), .rotate(toAngle: -0.05, duration: 0.09), .rotate(toAngle: 0.03, duration: 0.07), .rotate(toAngle: 0, duration: 0.08)])))
            } else if ["w_claw", "w_face", "w_thorn"].contains(w.0) {
                n.run(.repeatForever(.sequence([.rotate(toAngle: 0.018, duration: 1.7 + Double(i) * 0.13), .rotate(toAngle: -0.018, duration: 1.9)])))
            }
        }
        for i in 0..<4 {
            let m = SKSpriteNode(texture: Art.mist)
            m.alpha = (i == 0 ? 0.5 : 0.34) * (deep == nil ? 1 : 0.6)
            m.zPosition = i == 0 ? 236 : 9
            if k == 3 { m.color = UIColor(red: 0.75, green: 0.85, blue: 1, alpha: 1); m.colorBlendFactor = 0.5 }
            mists.append(m)
            stage.addChild(m)
        }
        // Bản 3D tự vẽ sương và viền tối
        if deep != nil { mists.forEach { $0.isHidden = true }; edge.isHidden = true }
        edge.zPosition = 235
        stage.addChild(edge)
    }

    private func layoutWild() {
        for (n, x, y, s) in wildNodes {
            let f: CGFloat = x > 300 ? -1 : 1
            let o = n.texture?.size() ?? .zero
            n.size = CGSize(width: o.width * s * unit, height: o.height * s * unit)
            n.xScale = f * abs(n.xScale)
            place(n, Vec(x: x, y: y))
        }
        for (i, m) in mists.enumerated() {
            m.removeAction(forKey: "drift")
            m.size = CGSize(width: size.width * 1.5, height: (i == 0 ? 170 : 130) * unit)
            let y = [150.0, 262, 372, 500][i], a = point(Vec(x: i % 2 == 0 ? 90 : 300, y: y)), b = point(Vec(x: i % 2 == 0 ? 300 : 90, y: y + 14))
            m.position = a
            guard !UIAccessibility.isReduceMotionEnabled else { continue }
            let t = 11.0 + Double(i) * 2.5, go = SKAction.move(to: b, duration: t), back = SKAction.move(to: a, duration: t)
            go.timingMode = .easeInEaseOut
            back.timingMode = .easeInEaseOut
            m.run(.repeatForever(.sequence([go, back])), withKey: "drift")
        }
        edge.size = CGSize(width: size.width + 24, height: size.height + 24)
        edge.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dressDeep()
    }

    /// Chiều cao từng món cảnh 3D, tính bằng điểm trên màn rộng 390, và hướng quay khi đứng bên trái.
    private static let wildSize: [String: (CGFloat, Float)] = [
        "w_claw": (112, 0.2), "w_face": (98, 0.25), "w_eyes": (64, 0.15), "w_thorn": (58, 0), "w_stump": (62, 0.1), "w_log": (46, -0.35), "w_crows": (64, 0), "w_bus": (86, 0.6),
        "w_house": (100, 0.4), "w_lamp": (94, 0), "w_tires": (52, 0), "w_barb": (44, 0), "w_sign": (72, 0), "w_tent": (74, 0.35), "w_car": (58, 0.35),
    ]
    /// Xếp cảnh 3D: món lớn hai bên, cỏ và đá rải ngoài lối đi.
    private func dressDeep() {
        guard let d = deep, d.owner === self, size.width > 10 else { return }
        d.fit(size)
        var out: [Ink3D.Thing] = []
        for (n, x, y, s) in wildNodes {
            guard let name = n.name, let w = Self.wildSize[name] else { continue }
            let right = x > 300, k = d.size(name, tall: w.0 * s)
            var yaw = right ? -w.1 : w.1
            if name == "w_lamp", right { yaw = .pi }
            out.append(Ink3D.Thing(model: name, at: d.land(point(Vec(x: x, y: y))), yaw: yaw, scale: SIMD3(repeating: k)))
        }
        // Cùng một chương thì cỏ mọc đúng chỗ cũ
        var seed = UInt64(7 + (model?.wild ?? 1) * 131)
        func r(_ a: Double, _ b: Double) -> Double { seed = (seed * 16807) % 2147483647; return a + (b - a) * Double(seed) / 2147483647 }
        for i in 0..<54 {
            let x = r(0, 390), y = r(120, 836), turn = r(0, 6.28), big = r(13, 21)
            if y < 490, abs(x - 110) < 36 || abs(x - 280) < 36 { continue }
            if y > 450, y < 580, abs(x - 195) < 125 { continue }
            if hypot(x - 195, (y - 620) * 1.2) < 112 { continue }
            let name = i % 5 == 0 ? "stone" : i % 3 == 0 ? "weed" : "grass"
            out.append(Ink3D.Thing(model: name, at: d.land(point(Vec(x: x, y: y))), yaw: Float(turn), scale: SIMD3(repeating: d.size(name, tall: name == "stone" ? 10 : CGFloat(big)))))
        }
        d.scenery = out
    }

    /// Trời tối theo diễn biến: chiều tà lúc chuẩn bị, đêm xuống khi zombie tới.
    private var duskGoal: Float {
        if model?.prologue == true { return 1 }
        if model?.night != nil { return 0.95 }
        if case .prep = model?.game.phase ?? .prep { return 0.3 }
        return 0.92
    }

    /// Đêm đầu tiên: phủ tối, chỉ sáng quanh lửa.
    private let dark = SKSpriteNode(texture: Art.night)
    /// Nhích vào một chút khi hạ con cuối.
    func punch() {
        let p = CGPoint(x: size.width / 2, y: size.height / 2)
        stage.run(.sequence([.group([.scale(to: 1.05, duration: 0.12), .move(to: CGPoint(x: -p.x * 0.05, y: -p.y * 0.05), duration: 0.12)]), .wait(forDuration: 0.3), .group([.scale(to: 1, duration: 0.25), .move(to: .zero, duration: 0.25)])]))
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if !slotNodes.isEmpty { layout() }
    }

    private func layout() {
        guard let g = model?.game, size.width > 10 else { return }
        // Dư mỗi mép 10 điểm để khi rung không hở nền
        ground.size = CGSize(width: size.width + 20, height: size.height + 20)
        ground.position = CGPoint(x: -10, y: -10)
        layoutWild()
        for (i, n) in slotNodes.enumerated() {
            setup(n, n.name == "on" ? "slot_on" : "slot", foot: 0.5)
            n.position = point(GameLogic.slots[i])
        }
        for (i, n) in pickupNodes.enumerated() {
            setup(n, g.pickups[i].info.kind, foot: 0.4)
            place(n, g.pickups[i].pos)
        }
        for a in arrowNodes { a.setScale(unit) }
        for (i, a) in arrows.enumerated() { a.position = point(Vec(x: GameLogic.laneX(i), y: 200)) }
        setup(fire, fireOut ? "logs" : "fire_burn1", foot: 0.2)
        place(fire, GameLogic.fire)
        glow.position = CGPoint(x: fire.position.x, y: fire.position.y + 14 * unit)
        glow.setScale(1)
        glow.size = CGSize(width: 250 * unit, height: 210 * unit)
        dark.size = CGSize(width: size.height * 2.5, height: size.height * 2.5)
        dark.position = fire.position
        hero.layout(scale: heroScale)
        for i in buildNodes.indices { shownRatio[i] = -1 }
        syncBuildings()
        for n in enemyNodes.values { n.root.removeFromParent() }
        enemyNodes.removeAll()
        lastPos.removeAll()
    }

    /// Vật ở dưới vẽ đè lên vật ở trên.
    private func place(_ n: SKNode, _ v: Vec) {
        n.position = point(v)
        n.zPosition = 10 + CGFloat(v.y) / 10
    }

    // MARK: - Mỗi khung hình

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(currentTime - lastTime, 0.1)
        lastTime = currentTime
        guard let m = model else { return }
        let stop = m.paused
        if isPausedLook != stop {
            isPausedLook = stop
            stage.isPaused = stop
        }
        let k = m.timeScale
        if dt > 0 { m.tick(dt) }
        draw(m, stop ? 0 : CGFloat(dt * max(k, 0.001)))
    }

    private var isPausedLook = false
    private var wasWalking = false

    private func draw(_ m: GameModel, _ dt: CGFloat) {
        let g = m.game
        drawHero(g, dt)
        drawAlly(g, dt)
        drawEnemies(g, dt)
        drawFire(g, dt)
        // Đã xây mà còn đồ, hoặc chỉ còn một hai đống: chỉ chỗ cho người chơi
        let loot = g.pickups.filter { !$0.taken }.count
        let point = loot > 0 && (g.balance.loot == true || (g.phase == .prep && (loot <= 2 || g.standing > 0)))
        for (i, a) in arrowNodes.enumerated() {
            a.isHidden = !point || g.pickups[i].taken
            let p = pickupNodes[i].position
            // Đống ở sát trên thì mũi tên nằm dưới, chỉ ngược lên, để không bị HUD che
            let below = g.pickups[i].pos.y < 300
            a.yScale = below ? -unit : unit
            a.position = CGPoint(x: p.x, y: p.y + (below ? -1 : 1) * (54 + 7 * abs(sin(fireClock * 4))) * unit)
        }
        // Rung màn
        if shakeLeft > 0 {
            shakeLeft -= dt
            let p = shakePower * max(0, shakeLeft / 0.28)
            stage.position = shakeLeft > 0 ? CGPoint(x: .random(in: -p...p), y: .random(in: -p...p)) : .zero
        }
        for (i, n) in slotNodes.enumerated() {
            let empty = g.canBuild(at: i)
            // Ô có đống đổ nát thì khung chọn nằm trên đống đó
            n.zPosition = g.buildings[i] == nil ? 1 : -9 + CGFloat(GameLogic.slots[i].y) / 10
            n.alpha = g.buildings[i] == nil ? 1 : 0.8
            if n.isHidden == empty { n.isHidden = !empty }
            let want = m.selectedSlot == i
            if (n.name == "on") != want {
                n.name = want ? "on" : nil
                if deep == nil { n.texture = SKTexture(imageNamed: want ? "slot_on" : "slot") }
            }
        }
        let showArrows = g.phase == .prep && g.standing > 0 && g.allCollected && m.selectedSlot == nil
        for a in arrows where a.isHidden == showArrows { a.isHidden = !showArrows }
        syncBuildings()
        for (a, v) in parade { place(a.root, v); if dt > 0 { a.update(dt, moved: 0, cycle: 50, idle: ["walk2", "walk5"]) } }
        sync3D(g, dt)
    }

    /// Màn "-shot sizes": mọi loại đứng cạnh nhau để soi tỉ lệ.
    private var parade: [(Actor, Vec)] = []
    private func lineUp() {
        let row: [(EnemyKind, Double, Double)] = [(.shambler, 55, 235), (.runner, 135, 235), (.blanket, 215, 235), (.sneezer, 335, 235), (.stilts, 195, 375), (.rider, 195, 470), (.gate, 80, 590), (.market, 318, 590)]
        for (i, r) in row.enumerated() {
            let n = Actor(Self.actorName[r.0] ?? r.0.rawValue, twin: twin(r.0, i))
            n.layout(scale: (Self.actorScale[r.0] ?? 0.8) * unit)
            deep?.actors.append(n)
            stage.addChild(n.root)
            parade.append((n, Vec(x: r.1, y: r.2)))
        }
    }

    /// Màn "-shot fx": bung mọi hiệu ứng rồi dừng hình đúng lúc đẹp để soi.
    private func showcase() {
        guard let d = deep else { return }
        func at(_ x: Double, _ y: Double) -> SIMD3<Float> { let g = d.land(point(Vec(x: x, y: y))); return SIMD3(g.x, 0, g.y) }
        run(.sequence([.wait(forDuration: 3), .run { [weak self] in
            guard let self = self else { return }
            self.held = false
            d.sparks.rise(at(195, 160), k: 0.9)
            if self.parade.count > 4 { self.parade[1].0.fall(dx: -10, up: 20); self.parade[1].0.twin?.flash = 0.8 }
        }, .wait(forDuration: 0.72), .run { [weak self] in
            guard let self = self else { return }
            self.hero.play([("atk1", 0.05), ("atk3", 0.2), ("atk4", 0.3)])
            let h = self.hero.root.position, c = CGPoint(x: h.x, y: h.y + 40 * self.unit)
            self.hero.twin?.look(at: d.land(CGPoint(x: h.x + 80, y: h.y + 10)))
            d.sparks.swing(d.air(c, up: 40 * self.unit), angle: 0.1, flip: false, size: 1.75, wait: 0.05)
            d.sparks.hit(d.air(CGPoint(x: c.x + 66 * self.unit, y: c.y), up: 40 * self.unit), dir: SIMD2(1, 0.2), k: 1)
            d.sparks.bolt(from: at(110, 440) + SIMD3(0, 2.4, 0.7), to: at(215, 250) + SIMD3(0, 1, 0), time: 0.24)
            d.sparks.slam(at(318, 600), k: 1)
        }, .wait(forDuration: 0.15), .run { [weak self] in self?.held = true }]))
    }
    private var held = false

    /// Chuyển trạng thái của màn 2D sang lớp khối bên dưới rồi vẽ.
    private func sync3D(_ g: GameLogic, _ dt: CGFloat) {
        guard let d = deep, d.owner === self else { return }
        d.fit(size)
        if d.scenery.isEmpty { dressDeep() }
        d.night += (duskGoal - d.night) * min(1, Float(dt) * 1.3)
        d.fireAt = point(GameLogic.fire)
        d.fire = fireOut ? 0 : Float(max(0.12, g.fireHP / g.balance.fireHP))
        d.target = target.isHidden ? nil : (target.position, 15 * target.xScale)
        let k = stage.xScale, p = stage.position
        d.shake = SIMD4(Float(k), Float(k), Float(2 * p.x / size.width + k - 1), Float(2 * p.y / size.height + k - 1))
        d.decals = slotNodes.compactMap { n in n.isHidden ? nil : Ink3D.Decal(image: n.name == "on" ? "slot_on" : "slot", center: n.position, size: CGSize(width: abs(n.size.width), height: abs(n.size.height)), alpha: Float(n.alpha)) }
        var things: [Ink3D.Thing] = []
        for (i, n) in buildNodes.enumerated() {
            guard let n = n, let l = looks[i] else { continue }
            let hurt: Float = Float(max(0, 0.8 - l.hp)), left: Float = GameLogic.slots[i].x < 195 ? 1 : -1
            let bent: Float = l.model == "rubble" ? 0 : hurt * 0.12 * left, dull: Float = l.model == "rubble" ? 0.1 : hurt * 0.45
            let slim: Float = l.model == "fence" ? 0.84 : 1
            let tall = SIMD3<Float>(Float(n.xScale) * slim, Float(n.yScale), Float(n.xScale))
            let s: Float = d.size(l.model, tall: l.model == "tower" ? 117 : l.model == "fence" ? 60 : 36)
            things.append(Ink3D.Thing(model: l.model, at: d.land(n.position), yaw: l.model == "tower" ? left * 0.3 : 0,
                                      scale: tall * s, lean: Float(n.zRotation) + bent, dim: dull))
        }
        for (i, n) in pickupNodes.enumerated() where (!n.isHidden && n.alpha > 0.2 && !g.pickups[i].taken) || n.hasActions() {
            let wood = g.pickups[i].info.kind == "wood", s = Float(abs(n.xScale)) * d.size(wood ? "wood" : "wreck", tall: wood ? 28 : 52)
            things.append(Ink3D.Thing(model: wood ? "wood" : "wreck", at: d.land(n.position), yaw: wood ? 0.75 : g.pickups[i].pos.x < 195 ? 2.5 : 0.65, scale: SIMD3(repeating: n.isHidden ? 0 : s)))
        }
        d.things = things
        var cards: [Ink3D.Card] = []
        if let f = friend, let n = f.name { cards.append(Ink3D.Card(image: n, foot: f.position, size: CGSize(width: abs(f.size.width), height: abs(f.size.height)), flip: f.xScale < 0, turn: f.zRotation, dim: 1 + 0.9 * d.night)) }
        d.cards = cards
        d.render(held ? 0 : Float(dt))
    }

    /// Thân 3D cho từng loại; loại chưa dựng khối thì tạm đứng bằng tranh.
    private func twin(_ kind: EnemyKind, _ id: Int) -> Body3D? {
        guard let d = deep else { return nil }
        let high = Self.tall[kind] ?? 80
        switch kind {
        case .shambler: return Body3D(.walker, model: "lude\(id % 2)", size: d.size("lude\(id % 2)", tall: high * 1.06))
        case .runner: return Body3D(.runner, model: "runner", size: d.size("runner", tall: high * 1.1))
        case .gate: return Body3D(.boss, model: "gate", size: d.size("gate", tall: high * 0.92))
        case .blanket: return Body3D(.blanket, model: "blanket", size: d.size("blanket", tall: high))
        case .sneezer: return Body3D(.kid, model: "sneezer", size: d.size("sneezer", tall: high))
        case .stilts: return Body3D(.stilts, model: "stilts", size: d.size("stilts", tall: high))
        case .rider: return Body3D(.rider, model: "rider", size: d.size("rider", tall: high))
        case .market: return Body3D(.market, model: "market", size: d.size("market", tall: high))
        }
    }

    private func drawHero(_ g: GameLogic, _ dt: CGFloat) {
        let moved = lastHero.map { CGFloat($0.distance(to: g.heroPos)) } ?? 0
        if let old = lastHero, !hero.busy, abs(g.heroPos.x - old.x) > 0.25 { hero.face(CGFloat(g.heroPos.x - old.x)) }
        // Bắt đầu đi thì rướn, dừng lại thì lún nhẹ
        let walking = moved > 0.01
        if walking != wasWalking, dt > 0 {
            hero.bump(walking ? 1.6 : -2.2)
            if !walking { target.isHidden = true }
            wasWalking = walking
        }
        lastHero = g.heroPos
        place(hero.root, g.heroPos)
        guard dt > 0 else { return }
        hero.update(dt, moved: moved, cycle: 82, idle: ["idle1", "idle2"])
        if walking {
            stepDust += moved
            if stepDust > 41 {
                stepDust = 0
                puff(at: CGPoint(x: hero.root.position.x, y: hero.root.position.y + 2), z: hero.root.zPosition - 0.6, scale: 0.55)
                Sound.play("step", volume: 0.35)
            }
        }
    }

    private func drawEnemies(_ g: GameLogic, _ dt: CGFloat) {
        var alive = Set<Int>()
        for e in g.enemies {
            alive.insert(e.id)
            let n = enemyNodes[e.id] ?? spawnNode(e)
            place(n.root, e.pos)
            // Cùng một lối thì đứng lệch nhau cho dễ nhìn
            n.root.position.x += CGFloat((e.id * 2) % 5 - 2) * 6 * unit
            n.root.zPosition += CGFloat(e.id % 7) * 0.01
            let moved = lastPos[e.id].map { CGFloat($0.distance(to: e.pos)) } ?? 0
            if let old = lastPos[e.id], abs(e.pos.x - old.x) > 0.05 { n.face(CGFloat(e.pos.x - old.x)) }
            lastPos[e.id] = e.pos
            guard dt > 0 else { continue }
            let spec = g.info(e.kind)
            // Đánh: lấy đà trước đòn, đập, rồi cúi theo đà
            var pose: String?
            if e.attacking, let d = deep, let b = n.twin {
                var spots: [Vec] = [GameLogic.fire, g.heroPos]
                for case let h? in g.buildings where h.alive { spots.append(GameLogic.slots[h.slot]) }
                let near = spots.min { $0.distance(to: e.pos) < $1.distance(to: e.pos) }
                if let q = near { b.look(at: d.land(point(q))) }
            }
            if e.attacking {
                let since = spec.interval - e.cooldown
                if e.cooldown <= spec.windup * 0.45 { pose = "atk2" }
                else if e.cooldown <= spec.windup { pose = "atk1" }
                else if since < 0.14 { pose = "atk3" }
                else if since < 0.36 { pose = "atk4" }
            }
            // Trùm báo trước bằng dáng giơ tay, đập xong thì thở
            if e.warn > 0 { pose = e.warn > 0.55 ? "atk1" : "atk2" } else if e.tired > 2.2 { pose = "atk3" } else if e.tired > 1.2 { pose = "atk4" }
            n.mood(e.stun > 0 ? .stun : e.burn > 0 ? .burn : e.slow > 0 ? .slow : .none)
            if e.burn > 0, Int.random(in: 0..<14) == 0 { ember(at: CGPoint(x: n.root.position.x, y: n.root.position.y + 44 * unit)) }
            n.update(dt, moved: moved, cycle: e.kind == .runner || e.kind == .rider ? 74 : e.kind == .stilts ? 82 : 50, idle: ["walk2", "walk5"], pose: pose)
        }
        for (id, n) in enemyNodes where !alive.contains(id) {
            enemyNodes[id] = nil
            lastPos[id] = nil
            n.root.zPosition = max(4, n.root.zPosition - 8)
            let away: CGFloat = n.root.position.x < hero.root.position.x ? -1 : 1
            n.fall(dx: away * 26 * unit, up: 30 * unit)
            let p = CGPoint(x: n.root.position.x + away * 26 * unit, y: n.root.position.y), z = n.root.zPosition
            // Tan thành đốm sáng và lá
            if deep == nil { fx("fx_soul", at: CGPoint(x: p.x, y: p.y + 30 * unit), z: 230, from: 0.55, to: 1.15, life: 0.9, rise: 52, wait: 1.05) }
            run(.sequence([.wait(forDuration: 0.32), .run { [weak self] in
                self?.puff(at: CGPoint(x: p.x - 16, y: p.y), z: z + 0.5, scale: 0.8)
                self?.puff(at: CGPoint(x: p.x + 18, y: p.y), z: z + 0.5, scale: 0.7)
            }]))
        }
    }

    private func drawFire(_ g: GameLogic, _ dt: CGFloat) {
        guard dt > 0 else { return }
        fireClock += dt
        smokeTimer -= dt
        if fireOut {
            glow.alpha = max(0, glow.alpha - dt * 2)
            if smokeTimer <= 0 { smokeTimer = 0.45; smoke(at: CGPoint(x: fire.position.x, y: fire.position.y + 26 * unit)) }
            return
        }
        if deep == nil { fire.texture = Art.texture("fire_burn\(Int(fireClock * 7.5) % 4 + 1)") }
        let r = CGFloat(g.fireHP / g.balance.fireHP)
        let low = r < 0.35
        let flick = 0.86 + 0.1 * sin(fireClock * 9) + 0.06 * sin(fireClock * 23)
        glow.alpha = flick * (0.45 + 0.55 * r)
        glow.setScale(0.8 + 0.25 * r + 0.03 * sin(fireClock * 13))
        // Yếu thì nháy đỏ
        fire.color = UIColor(red: 0.85, green: 0.12, blue: 0.1, alpha: 1)
        fire.colorBlendFactor = low ? 0.28 + 0.28 * sin(fireClock * 9) : 0
        // Công trình sắp sập thì bốc khói
        if smokeTimer <= 0 {
            smokeTimer = 0.7
            for b in g.buildings.compactMap({ $0 }) where b.alive && b.hp / b.maxHP <= 0.35 {
                let p = point(GameLogic.slots[b.slot])
                smoke(at: CGPoint(x: p.x + .random(in: -14...14), y: p.y + (b.kind == .tower ? 50 : 24) * unit))
            }
        }
    }

    private func spawnNode(_ e: Enemy) -> Actor {
        let n = Actor(Self.actorName[e.kind] ?? e.kind.rawValue, twin: twin(e.kind, e.id))
        deep?.actors.append(n)
        n.layout(scale: (Self.actorScale[e.kind] ?? 0.8) * unit)
        n.face(e.lane == 1 ? -1 : 1)
        // Đất đội lên rồi zombie trồi khỏi mặt đất
        n.root.alpha = 0
        n.root.yScale = 0.12
        let up = SKAction.scaleY(to: 1, duration: 0.3)
        up.timingMode = .easeOut
        if let d = deep {
            up.duration = 0.42
            n.root.run(.sequence([.wait(forDuration: 0.12), .group([.fadeIn(withDuration: 0.02), up])]))
            let g = d.land(point(e.pos))
            d.sparks.rise(SIMD3(g.x, 0.05, g.y), k: max(0.8, (n.twin?.size ?? 0.8) * 1.15))
            enemyNodes[e.id] = n
            stage.addChild(n.root)
            return n
        }
        n.root.run(.sequence([.wait(forDuration: 0.12), .group([.fadeIn(withDuration: 0.08), up])]))
        let q = point(e.pos)
        fx("fx_rise", at: CGPoint(x: q.x, y: q.y + 10 * unit), z: 11 + CGFloat(e.pos.y) / 10, from: 0.4, to: 1.05, life: 0.75)
        enemyNodes[e.id] = n
        stage.addChild(n.root)
        return n
    }

    private func syncBuildings() {
        guard let g = model?.game else { return }
        for i in g.buildings.indices {
            guard let b = g.buildings[i] else { continue }
            let ratio = b.hp / b.maxHP + Double(b.level) * 10
            if ratio == shownRatio[i] { continue }
            shownRatio[i] = ratio
            let hp = b.hp / b.maxHP
            let base = b.kind == .tower ? "tower" : "fence"
            looks[i] = (b.alive ? base : "rubble", b.alive ? hp : 1)
            let name = !b.alive ? "rubble" : hp <= 0.5 ? base + "_hurt" : base
            let n = buildNodes[i] ?? {
                let n = SKSpriteNode(imageNamed: name)
                buildNodes[i] = n
                stage.addChild(n)
                return n
            }()
            // Neo để giữa công trình nằm đúng tâm ô
            setup(n, name, foot: b.kind == .tower && b.alive ? 0.26 : 0.45)
            n.position = point(GameLogic.slots[i])
            n.zPosition = 10 + CGFloat(GameLogic.slots[i].y) / 10 + (b.alive ? 2 : -20)
            badges[i]?.removeFromParent()
            badges[i] = nil
            if b.alive, b.level > 1 {
                let s = SKSpriteNode(imageNamed: "badge2")
                setup(s, "badge2", foot: 0.5)
                s.position = CGPoint(x: n.position.x - 34 * unit, y: n.position.y - 12 * unit)
                s.zPosition = n.zPosition + 1
                stage.addChild(s)
                badges[i] = s
            }
            // Vết nứt hiện rõ dần theo máu
            if b.alive, hp < 0.8, deep == nil {
                let c = cracks[i] ?? {
                    let c = SKSpriteNode(imageNamed: "fx_crack")
                    cracks[i] = c
                    stage.addChild(c)
                    return c
                }()
                setup(c, "fx_crack", foot: 0.5)
                c.position = CGPoint(x: n.position.x, y: n.position.y + (b.kind == .tower ? 16 : 6) * unit)
                c.zPosition = n.zPosition + 0.4
                c.alpha = CGFloat(min(0.95, 0.25 + (0.8 - hp) * 1.1))
            } else {
                cracks[i]?.removeFromParent()
                cracks[i] = nil
            }
            bars[i]?.removeFromParent()
            bars[i] = nil
            if b.alive {
                let bar = makeBar(hp)
                // Ô trước: thanh máu nằm sát chân để không đè lên mái Tháp phía sau
                bar.position = CGPoint(x: n.position.x, y: n.position.y - (b.kind == .fence ? 27 : 36) * unit)
                bar.zPosition = 300
                stage.addChild(bar)
                bars[i] = bar
            }
        }
    }

    private func makeBar(_ ratio: Double) -> SKNode {
        let w = 54 * unit, h = 7 * unit
        let root = SKNode()
        func strip(_ width: CGFloat, _ height: CGFloat, _ x: CGFloat, _ c: UIColor) {
            let s = SKShapeNode(rect: CGRect(x: x, y: -height / 2, width: max(width, height), height: height), cornerRadius: height / 2)
            s.fillColor = c
            s.lineWidth = 0
            root.addChild(s)
        }
        strip(w + 6, h + 6, -w / 2 - 3, UIColor(red: 0.169, green: 0.204, blue: 0.259, alpha: 1))
        strip(w, h, -w / 2, UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1))
        strip(w * CGFloat(max(0, min(1, ratio))), h, -w / 2, ratio > 0.5 ? UIColor(red: 0.31, green: 0.604, blue: 0.227, alpha: 1) : UIColor(red: 0.91, green: 0.392, blue: 0.106, alpha: 1))
        return root
    }

    // MARK: - Sự kiện từ luật chơi

    func apply(_ events: [GameEvent]) {
        guard !slotNodes.isEmpty, let g = model?.game else { return }
        for e in events {
            switch e {
            case .collected(let i, let w, let s): collect(i, wood: w, scrap: s, at: g.pickups[i].pos)
            case .built(let i):
                syncBuildings()
                assemble(i)
            case .repaired(let i):
                syncBuildings()
                if let n = buildNodes[i] {
                    n.run(.sequence([.scaleY(to: 0.9, duration: 0.07), .scaleY(to: 1.08, duration: 0.1), .scaleY(to: 1, duration: 0.1)]))
                    puff(at: n.position, z: n.zPosition + 1, scale: 0.9)
                    floatText("+\(Int(g.balance.repairHP))", at: GameLogic.slots[i], color: UIColor(red: 0.2, green: 0.5, blue: 0.16, alpha: 1))
                }
            case .upgraded(let i):
                syncBuildings()
                if let n = buildNodes[i] {
                    n.run(.sequence([.group([.scaleX(to: 1.12, duration: 0.09), .scaleY(to: 0.8, duration: 0.09)]),
                                     .group([.scaleX(to: 0.94, duration: 0.11), .scaleY(to: 1.14, duration: 0.11)]), .scale(to: 1, duration: 0.12)]))
                    for dx in [-32, 0, 32] as [CGFloat] { puff(at: CGPoint(x: n.position.x + dx * unit, y: n.position.y - 14 * unit), z: n.zPosition + 3, scale: 1) }
                    for _ in 0..<7 { ember(at: CGPoint(x: n.position.x, y: n.position.y + 30 * unit)) }
                    fx("fx_shine", at: CGPoint(x: n.position.x, y: n.position.y + 26 * unit), z: n.zPosition - 0.5, from: 0.5, to: 1.5, life: 0.6)
                    if let b = badges[i] {
                        b.setScale(0.1)
                        b.run(.sequence([.wait(forDuration: 0.12), .scale(to: 1.7, duration: 0.14), .scale(to: 1, duration: 0.16)]))
                    }
                    floatText(T("Cấp 2!", "Level 2!"), at: GameLogic.slots[i], color: Art.ink)
                }
            case .towerShot(let i, let id, let at): shoot(from: i, enemy: id, to: at)
            case .heroSwing(let at):
                hero.face(at.x < g.heroPos.x ? -1 : 1)
                if let d = deep { hero.twin?.look(at: d.land(point(at))) }
                hero.play([("atk1", 0.08), ("atk2", 0.08), ("atk3", 0.12), ("atk4", 0.18)])
                hero.bump(-1.8)
                // Vung gậy: chỉ một vệt mảnh theo tay
                let side: CGFloat = at.x < g.heroPos.x ? -1 : 1, h = hero.root.position
                if let d = deep {
                    let q = point(at)
                    swings += 1
                    d.sparks.swing(d.air(CGPoint(x: h.x, y: h.y + 40 * unit), up: 40 * unit), angle: Float(atan2(q.y - h.y, q.x - h.x)), flip: (side < 0) != (swings % 2 == 0), size: 1.75, wait: 0.1)
                    break
                }
                fx("fx_swing", at: CGPoint(x: h.x + side * 26 * unit, y: h.y + 40 * unit), z: hero.root.zPosition + 1, from: 0.75, to: 1.05, life: 0.18, angle: side * -0.35, mirror: side < 0, wait: 0.13)
            case .heroHit(let id, let at):
                hero.bump(2.4)
                let dir: CGFloat = at.x < g.heroPos.x ? -1 : 1
                enemyNodes[id]?.knock(dx: dir * 170 * unit, dy: 120 * unit)
                let hp = hitPoint(at)
                if let d = deep {
                    let h = hero.root.position, a = atan2(hp.y - 40 * unit - h.y, hp.x - h.x)
                    d.sparks.hit(d.air(CGPoint(x: hp.x - cos(a) * 8 * unit, y: hp.y), up: 40 * unit), dir: SIMD2(Float(cos(a)), Float(sin(a))), k: 1)
                    shake(2.4, 0.13)
                    break
                }
                fx("fx_impact", at: CGPoint(x: hp.x + dir * 20 * unit, y: hp.y), z: 201, from: 0.55, to: 1.1, life: 0.2, mirror: dir < 0)
                shake(1.6, 0.12)
            case .enemyHit(let id, let damage):
                guard let n = enemyNodes[id] else { break }
                n.flash()
                n.bump(-2.6)
                n.knock(dx: 0, dy: 90 * unit)
                if let z = g.enemies.first(where: { $0.id == id }) {
                    if !z.attacking { n.play([("hurt1", 0.17)]) }
                    n.showHP(CGFloat(z.hp / z.maxHP))
                }
                let p = n.root.position
                number("\(damage)", at: CGPoint(x: p.x, y: p.y + 84 * unit))
            case .buildingHit(let i):
                jolt(buildNodes[i])
                let p = self.point(GameLogic.slots[i])
                if let d = deep {
                    let q = d.air(CGPoint(x: p.x + .random(in: -14...14) * unit, y: p.y + 30 * unit), up: 30 * unit)
                    d.sparks.chips(q, 6, tint: Spark3D.wood, power: 3.6, size: 0.1, long: 2.2)
                    d.sparks.sparks(q + SIMD3(0, 0, 0.6), 5, dir: SIMD2(0, 1), wide: 1.4, power: 5)
                    break
                }
                for s in [-1, 1] as [CGFloat] {
                    let n = SKSpriteNode(texture: Art.plank)
                    n.setScale(.random(in: 0.35...0.55) * unit)
                    n.zPosition = 240
                    toss(n, from: CGPoint(x: p.x + s * 8, y: p.y + 24 * unit), dx: s * .random(in: 14...34) * unit, up: .random(in: 12...26) * unit, down: 20 * unit, time: 0.4)
                }
            case .buildingDown(let i): collapse(i)
            case .fireHit:
                jolt(fire)
                shake(5, 0.28)
                if let d = deep {
                    let q = d.air(CGPoint(x: fire.position.x, y: fire.position.y + 30 * unit), up: 30 * unit)
                    d.sparks.embers(q, 22, spread: 0.9, rise: 4.5, life: 1.1)
                    d.sparks.sparks(q, 14, dir: SIMD2(0, 1), wide: 1.3, power: 9)
                    d.sparks.ring(q, to: 2.8, SIMD4(1.5, 0.35, 0.08, 1), life: 0.45)
                    d.sparks.lamp(q, SIMD3(1.6, 0.35, 0.1), 9, 1.2, 0.4)
                    break
                }
                let c = CGPoint(x: fire.position.x, y: fire.position.y + 24 * unit)
                for _ in 0..<5 { ember(at: c) }
            case .phase: syncPhase()
            case .enemyDown(let id):
                // Chỉ khi hạ gục mới nổ lớn
                guard let n = enemyNodes[id] else { break }
                let p = CGPoint(x: n.root.position.x, y: n.root.position.y + 40 * unit)
                if let d = deep {
                    d.sparks.kill(d.air(p, up: 40 * unit), k: g.enemies.isEmpty ? 1.25 : 1)
                    shake(4, 0.18)
                    break
                }
                fx("fx_ko", at: p, z: 205, from: 0.45, to: 1.25, life: 0.34, angle: .random(in: -0.3...0.3))
                for _ in 0..<5 { ember(at: p) }
                shake(3, 0.16)
            case .stripped(let id): if let n = enemyNodes[id] { word(T("Tuột mền!", "Unwrapped!"), at: n.root.position); puff(at: n.root.position, z: n.root.zPosition + 1, scale: 1.4); n.bump(4) }
            case .burning(let id): if let n = enemyNodes[id] { for _ in 0..<4 { ember(at: CGPoint(x: n.root.position.x, y: n.root.position.y + 40 * unit)) } }
            case .crit(let id): if let n = enemyNodes[id] { fx("fx_ko", at: CGPoint(x: n.root.position.x, y: n.root.position.y + 44 * unit), z: 204, from: 0.3, to: 0.7, life: 0.22); word(T("Chí mạng!", "Critical!"), at: n.root.position) }
            case .sneeze(let id, let to):
                if let n = enemyNodes[id] {
                    let p = point(to), a = CGPoint(x: n.root.position.x, y: n.root.position.y + 50 * unit)
                    if let d = deep {
                        let s0 = d.air(a, up: 42 * unit), s1 = d.air(CGPoint(x: p.x, y: p.y + 20 * unit), up: 20 * unit)
                        for _ in 0..<16 {
                            let t = Float.random(in: 0.3...0.5), e = s1 + SIMD3(.random(in: -0.6...0.6), .random(in: -0.2...0.7), .random(in: -0.4...0.4))
                            d.sparks.add(Spark3D.Bit(look: .puff, p: s0, v: (e - s0) / t, size: 0.12, grow: 0.9, tint: SIMD4(0.45, 0.85, 0.35, 1), life: t + 0.25, age: -.random(in: 0...0.16), drag: 0.8, rot: .random(in: 0...6), cover: 0.85))
                        }
                        break
                    }
                    for j in 0..<4 {
                        let s = SKSpriteNode(texture: Art.dust)
                        s.color = UIColor(red: 0.75, green: 0.95, blue: 0.7, alpha: 1); s.colorBlendFactor = 0.6
                        s.position = a; s.zPosition = 210; s.setScale(0.3 * unit)
                        stage.addChild(s)
                        s.run(.sequence([.wait(forDuration: Double(j) * 0.05), .group([.move(to: CGPoint(x: p.x + .random(in: -20...20), y: p.y + .random(in: 0...40)), duration: 0.35), .scale(to: 1.1 * unit, duration: 0.35)]), .fadeOut(withDuration: 0.2), .removeFromParent()]))
                    }
                }
            case .bossWarn(let id):
                if let n = enemyNodes[id] { n.bump(5); ringMark(at: n.root.position, 125, 1.1) }
            case .bossSlam(let id, let at):
                let p = point(at)
                if let n = enemyNodes[id], hypot(n.root.position.x - p.x, n.root.position.y - p.y) > 60 {
                    // Bà Chợ Nổi ném trái cây
                    let s = SKSpriteNode(texture: Art.texture("a_10"))
                    s.setScale(1.1 * unit); s.zPosition = 260
                    s.position = CGPoint(x: n.root.position.x, y: n.root.position.y + 90 * unit)
                    stage.addChild(s)
                    s.run(.sequence([.group([.move(to: p, duration: 0.22), .rotate(byAngle: 6, duration: 0.22)]), .removeFromParent()]))
                }
                shake(9, 0.4)
                if let d = deep {
                    let q = d.land(p)
                    // Trái cây còn bay thì chờ tới nơi mới nổ
                    let far = enemyNodes[id].map { hypot($0.root.position.x - p.x, $0.root.position.y - p.y) > 60 } ?? false
                    run(.sequence([.wait(forDuration: far ? 0.2 : 0.02), .run { d.sparks.slam(SIMD3(q.x, 0, q.y), k: 1) }]))
                    break
                }
                fx("fx_smoke", at: CGPoint(x: p.x, y: p.y + 14 * unit), z: 238, from: 0.5, to: 1.6, life: 0.9, wait: 0.12)
                fx("fx_ko", at: CGPoint(x: p.x, y: p.y + 20 * unit), z: 239, from: 0.5, to: 1.3, life: 0.3, wait: 0.1)
            case .bossCall(let id): if let n = enemyNodes[id] { word(T("Huýt! Ra đây!", "Tweet! Come out!"), at: CGPoint(x: n.root.position.x, y: n.root.position.y + 60 * unit)) }
            case .drop(let at, let w, let s):
                let p = point(at)
                if w > 0 { fly("log", from: p, toX: size.width - 130) }
                if s > 0 { fly("gear", from: p, toX: size.width - 48) }
            case .healed(let i): if let n = buildNodes[i] { fx("fx_shine", at: CGPoint(x: n.position.x, y: n.position.y + 24 * unit), z: n.zPosition + 2, from: 0.4, to: 1.2, life: 0.6); syncBuildings() }
            case .allyShot(let look, _, let at): throwAlly(look, to: at)
            case .allySkill(let look, let at): showSkill(look, at: at)
            case .reward, .spawned: break
            }
        }
    }

    /// Đồng đội đi cùng: tranh đứng nhún theo bước, ném đồ nghề của mình.
    private var friend: SKSpriteNode?
    private var friendTime: CGFloat = 0
    private func drawAlly(_ g: GameLogic, _ dt: CGFloat) {
        guard let a = g.ally else { return }
        let n = friend ?? {
            let n = SKSpriteNode(imageNamed: a.look == 0 ? "tu_walk2" : "p_\(a.look)")
            n.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            // Mọi người vẽ cùng một tỉ lệ, nên trẻ con vẫn thấp hơn người lớn
            let k = 0.73 * unit
            n.size = CGSize(width: n.size.width * k, height: n.size.height * k)
            let s = SKSpriteNode(texture: Art.shadow)
            s.size = CGSize(width: 46 * unit, height: 14 * unit)
            s.zPosition = -0.5
            n.addChild(s)
            n.name = a.look == 0 ? "tu_walk2" : "p_\(a.look)"
            n.isHidden = deep != nil
            stage.addChild(n)
            friend = n
            return n
        }()
        let old = n.position
        place(n, a.pos)
        let moved = hypot(n.position.x - old.x, n.position.y - old.y)
        friendTime += dt * (moved > 0.1 ? 13 : 3)
        n.position.y += abs(sin(friendTime)) * (moved > 0.1 ? 4 : 1) * unit
        n.zRotation = moved > 0.1 ? sin(friendTime) * 0.07 : 0
        if let e = g.mostDangerous { n.xScale = e.pos.x < a.pos.x ? -1 : 1 }
    }

    private func throwAlly(_ look: Int, to v: Vec) {
        guard let f = friend else { return }
        let s = SKSpriteNode(texture: Art.texture("a_\(look)")), b = hitPoint(v)
        s.setScale(0.42 * unit)
        s.zPosition = 205
        s.position = CGPoint(x: f.position.x, y: f.position.y + 44 * unit)
        stage.addChild(s)
        let d = max(0.1, Double(hypot(b.x - s.position.x, b.y - s.position.y) / unit) / 620)
        s.run(.sequence([.group([.move(to: b, duration: d), .rotate(byAngle: 7, duration: d)]), .removeFromParent()]))
        run(.sequence([.wait(forDuration: d), .run { [weak self] in self?.fx("fx_impact", at: b, z: 201, from: 0.35, to: 0.7, life: 0.18) }]))
        f.run(.sequence([.scaleY(to: 0.92, duration: 0.05), .scaleY(to: 1, duration: 0.12)]))
    }

    private func showSkill(_ look: Int, at v: Vec) {
        let p = point(v)
        if let f = friend {
            fx("fx_shine", at: CGPoint(x: f.position.x, y: f.position.y + 44 * unit), z: f.zPosition - 0.5, from: 0.5, to: 1.7, life: 0.6)
            word(AllyBook.skillName(look), at: CGPoint(x: f.position.x, y: f.position.y + 40 * unit))
            let s = SKSpriteNode(texture: Art.texture("a_\(look)"))
            s.setScale(0.5 * unit); s.zPosition = 262
            s.position = CGPoint(x: f.position.x, y: f.position.y + 70 * unit)
            stage.addChild(s)
            s.run(.sequence([.scale(to: 1.5 * unit, duration: 0.16), .wait(forDuration: 0.25), .group([.move(to: CGPoint(x: p.x, y: p.y + 40 * unit), duration: 0.2), .scale(to: 0.8 * unit, duration: 0.2)]), .removeFromParent()]))
        }
        if [0, 5, 7, 8].contains(look) {
            fx("fx_ko", at: CGPoint(x: p.x, y: p.y + 30 * unit), z: 206, from: 0.5, to: 1.6, life: 0.35, wait: 0.55)
            run(.sequence([.wait(forDuration: 0.55), .run { [weak self] in self?.ringMark(at: p, 105, 0.45); self?.shake(5, 0.25) }]))
        }
        if look == 4 { ringMark(at: CGPoint(x: p.x, y: p.y), 420, 0.8) }
    }

    /// Vòng tròn báo vùng trúng đòn.
    private func ringMark(at p: CGPoint, _ r: CGFloat, _ time: TimeInterval) {
        if let d = deep {
            let g = d.land(p), q = SIMD3<Float>(g.x, 0, g.y), big = Float(r) / 40, oval = SIMD3<Float>(1, 1, 1.34)
            // Đúng vùng trúng đòn ngay từ đầu: nền đỏ và viền đứng yên, sóng lan bên trong
            d.sparks.add(Spark3D.Bit(look: .ring, p: SIMD3(q.x, 0.03, q.z), size: big * 1.19, tint: SIMD4(1.7, 0.35, 0.06, 1), life: Float(time) * 1.3, cover: 0.3, shape: oval, fade: false))
            d.sparks.add(Spark3D.Bit(look: .disc, p: SIMD3(q.x, 0.03, q.z), size: big, tint: SIMD4(0.75, 0.08, 0.02, 0.55), life: Float(time), cover: 0.25, shape: oval))
            for i in 0..<3 { d.sparks.ring(q, to: big, SIMD4(1.7, 0.4, 0.08, 1), life: Float(time) * 0.45, wait: Float(time) * 0.27 * Float(i)) }
            return
        }
        let n = SKShapeNode(ellipseOf: CGSize(width: r * 2 * unit, height: r * 1.5 * unit))
        n.strokeColor = UIColor(red: 0.95, green: 0.35, blue: 0.2, alpha: 0.9)
        n.fillColor = UIColor(red: 1, green: 0.45, blue: 0.2, alpha: 0.16)
        n.lineWidth = 4
        n.position = p
        n.zPosition = 8
        n.setScale(0.2)
        stage.addChild(n)
        n.run(.sequence([.scale(to: 1, duration: time * 0.7), .fadeOut(withDuration: time * 0.3), .removeFromParent()]))
    }

    private func word(_ t: String, at p: CGPoint) {
        let l = SKLabelNode()
        l.attributedText = NSAttributedString(string: t, attributes: [.font: UIFont(name: "Baloo2-ExtraBold", size: 19) ?? .boldSystemFont(ofSize: 19), .foregroundColor: UIColor(red: 1, green: 0.86, blue: 0.4, alpha: 1), .strokeColor: Art.ink, .strokeWidth: -8])
        l.position = CGPoint(x: min(max(p.x, 70), size.width - 70), y: p.y + 92 * unit)
        l.zPosition = 410
        l.setScale(0.4)
        stage.addChild(l)
        l.run(.sequence([.scale(to: 1.15, duration: 0.1), .scale(to: 1, duration: 0.08), .wait(forDuration: 0.5), .group([.moveBy(x: 0, y: 18, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
    }

    private func syncPhase() {
        guard let g = model?.game else { return }
        if case .lost = g.phase, !fireOut {
            fireOut = true
            fire.removeAllActions()
            fire.colorBlendFactor = 0
            setup(fire, "logs", foot: 0.22)
            shake(7, 0.28)
            for i in 0..<6 {
                puff(at: CGPoint(x: fire.position.x + CGFloat(i - 3) * 13, y: fire.position.y + CGFloat(i % 2) * 16), z: 95, scale: 1.3)
            }
        }
    }

    // MARK: - Hiệu ứng

    private func hitPoint(_ v: Vec) -> CGPoint { let p = point(v); return CGPoint(x: p.x, y: p.y + 40 * unit) }

    private func shake(_ power: CGFloat, _ time: CGFloat) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        if power >= shakePower || shakeLeft <= 0 { shakePower = power; shakeLeft = time }
    }

    private func puff(at p: CGPoint, z: CGFloat, scale: CGFloat) {
        if let d = deep {
            let g = d.land(p), k = Float(scale)
            d.sparks.dust(SIMD3(g.x, 0, g.y), scale < 0.7 ? 2 : 4, spread: 0.35 * k, size: 0.34 * k)
            return
        }
        let n = SKSpriteNode(texture: Art.dust)
        n.position = p
        n.zPosition = z
        n.setScale(scale * 0.4 * unit)
        n.zRotation = .random(in: -0.5...0.5)
        stage.addChild(n)
        n.run(.sequence([.group([.scale(to: scale * unit, duration: 0.18), .moveBy(x: .random(in: -9...9), y: 7 * unit, duration: 0.42),
                                 .sequence([.wait(forDuration: 0.16), .fadeOut(withDuration: 0.26)])]), .removeFromParent()]))
    }

    private func smoke(at p: CGPoint) {
        if let d = deep {
            d.sparks.add(Spark3D.Bit(look: .puff, p: d.air(p, up: 40 * unit), v: SIMD3(.random(in: -0.3...0.3), 1.5, 0), size: 0.24, grow: 0.5, tint: SIMD4(0.16, 0.15, 0.18, 1), life: 1.3, rot: .random(in: 0...6), spin: 0.6, cover: 0.9))
            return
        }
        let n = SKSpriteNode(texture: Art.dust)
        n.color = UIColor(white: 0.35, alpha: 1)
        n.colorBlendFactor = 0.6
        n.position = p
        n.zPosition = 260
        n.alpha = 0.75
        n.setScale(0.4 * unit)
        stage.addChild(n)
        n.run(.sequence([.group([.scale(to: 0.95 * unit, duration: 0.9), .moveBy(x: .random(in: -14...14), y: 46 * unit, duration: 0.9), .fadeOut(withDuration: 0.9)]), .removeFromParent()]))
    }

    /// Ném một vật theo đường vòng cung.
    private func toss(_ n: SKSpriteNode, from p: CGPoint, dx: CGFloat, up: CGFloat, down: CGFloat, time: TimeInterval) {
        n.position = p
        stage.addChild(n)
        let rise = SKAction.moveBy(x: 0, y: up, duration: time * 0.42)
        rise.timingMode = .easeOut
        let drop = SKAction.moveBy(x: 0, y: -up - down, duration: time * 0.58)
        drop.timingMode = .easeIn
        n.run(.sequence([.group([.moveBy(x: dx, y: 0, duration: time), .sequence([rise, drop]), .rotate(byAngle: dx > 0 ? -7 : 7, duration: time)]),
                         .fadeOut(withDuration: 0.25), .removeFromParent()]))
    }

    private func ember(at p: CGPoint) {
        if let d = deep { d.sparks.embers(d.air(p, up: 40 * unit), 3, spread: 0.35, rise: 2.4); return }
        let n = SKSpriteNode(texture: Art.pellet)
        n.setScale(.random(in: 0.35...0.6))
        n.zPosition = 250
        toss(n, from: p, dx: .random(in: -46...46), up: .random(in: 26...58), down: 26, time: 0.55)
    }

    /// Một tranh hiệu ứng: bật ra thật nhanh, giữ một nhịp rồi tan.
    private func fx(_ name: String, at p: CGPoint, z: CGFloat, from a: CGFloat, to b: CGFloat, life: TimeInterval, angle: CGFloat = 0, mirror: Bool = false, rise: CGFloat = 0, wait: TimeInterval = 0) {
        if let d = deep { deepFx(d, name, p, Float(b), Float(wait)); return }
        let n = SKSpriteNode(texture: Art.texture(name)), s: CGFloat = mirror ? -1 : 1
        n.position = p
        n.zPosition = z
        n.zRotation = angle
        n.xScale = a * unit * s
        n.yScale = a * unit
        n.alpha = 0
        stage.addChild(n)
        let pop = SKAction.group([.scaleX(to: b * unit * s, duration: life * 0.35), .scaleY(to: b * unit, duration: life * 0.35)])
        pop.timingMode = .easeOut
        n.run(.sequence([.wait(forDuration: wait), .fadeAlpha(to: 1, duration: 0.001),
                         .group([pop, .moveBy(x: 0, y: rise * unit, duration: life), .sequence([.wait(forDuration: life * 0.5), .fadeOut(withDuration: life * 0.5)])]), .removeFromParent()]))
    }

    private var swings = 0
    /// Bản 3D của từng tranh hiệu ứng.
    private func deepFx(_ d: Ink3D, _ name: String, _ p: CGPoint, _ k: Float, _ wait: Float) {
        let c = d.sparks, q = d.air(p, up: 30 * unit)
        switch name {
        case "fx_shine": c.cheer(SIMD3(q.x, 0, q.z), wait: wait)
        case "fx_smoke": c.dust(SIMD3(q.x, 0, q.z), 8, spread: 1.1 * k, size: 0.55 * k, tint: SIMD4(0.4, 0.36, 0.34, 1), up: 1.1, life: 1, wait: wait)
        case "fx_planks": c.crash(SIMD3(q.x, 0, q.z))
        case "fx_soul": c.wisps(q, 8, spread: 0.4)
        case "fx_rise": c.rise(SIMD3(q.x, 0.05, q.z), k: k)
        case "fx_ko":
            c.add(Spark3D.Bit(look: .star, p: q, size: 0.9 * k, grow: 2.4 * k, life: 0.22, age: -wait, rot: .random(in: 0...6), cover: 0.95))
            c.sparks(q, 14, dir: SIMD2(0, 1), wide: 3.1, power: 9 * k, wait: wait)
        default:
            c.add(Spark3D.Bit(look: .star, p: q, size: 0.6 * k, grow: 1.8 * k, life: 0.15, age: -wait, rot: .random(in: 0...6), cover: 0.95))
            c.sparks(q, 7, dir: SIMD2(0, 1), wide: 3.1, power: 6 * k, wait: wait)
        }
    }

    private func number(_ text: String, at p: CGPoint) {
        let l = SKLabelNode()
        l.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont(name: "Baloo2-ExtraBold", size: 22) ?? .boldSystemFont(ofSize: 22),
            .foregroundColor: UIColor(red: 1, green: 0.95, blue: 0.72, alpha: 1),
            .strokeColor: Art.ink, .strokeWidth: -9,
        ])
        l.position = CGPoint(x: p.x + .random(in: -10...10), y: p.y)
        l.zPosition = 390
        l.setScale(0.5)
        stage.addChild(l)
        let up = SKAction.moveBy(x: 0, y: 26, duration: 0.5)
        up.timingMode = .easeOut
        l.run(.sequence([.group([up, .sequence([.scale(to: 1.2, duration: 0.09), .scale(to: 1, duration: 0.1)]),
                                 .sequence([.wait(forDuration: 0.32), .fadeOut(withDuration: 0.2)])]), .removeFromParent()]))
    }

    /// Nhặt đồ: nảy lên rồi bay về ô đếm ở góc trên.
    private func collect(_ i: Int, wood: Int, scrap: Int, at v: Vec) {
        let n = pickupNodes[i]
        n.run(.sequence([.scale(to: 1.22, duration: 0.09), .group([.scale(to: 0.3, duration: 0.14), .fadeOut(withDuration: 0.14)]), .hide()]))
        puff(at: CGPoint(x: n.position.x, y: n.position.y - 6), z: n.zPosition + 1, scale: 1)
        hero.bump(2)
        var parts: [String] = []
        if wood > 0 { parts.append("+\(wood) \(woodName)"); fly("log", from: n.position, toX: size.width - 130) }
        if scrap > 0 { parts.append("+\(scrap) \(scrapName)"); fly("gear", from: n.position, toX: size.width - 48) }
        floatText(parts.joined(separator: "  "), at: v, color: Art.ink)
    }

    private func fly(_ name: String, from p: CGPoint, toX: CGFloat) {
        for j in 0..<3 {
            let n = SKSpriteNode(imageNamed: name)
            setup(n, name, foot: 0.5)
            n.position = p
            n.zPosition = 420
            n.setScale(0)
            stage.addChild(n)
            let out = SKAction.moveBy(x: CGFloat(j - 1) * 26, y: 30, duration: 0.16)
            out.timingMode = .easeOut
            let go = SKAction.move(to: CGPoint(x: toX, y: size.height - 118), duration: 0.42)
            go.timingMode = .easeIn
            n.run(.sequence([.wait(forDuration: Double(j) * 0.05), .group([out, .scale(to: 1, duration: 0.14)]),
                             .group([go, .scale(to: 0.6, duration: 0.42)]), .removeFromParent()]))
        }
    }

    /// Lắp ráp: ván gỗ bay vào ô rồi công trình bật lên.
    private func assemble(_ i: Int) {
        guard let n = buildNodes[i] else { return }
        let c = CGPoint(x: n.position.x, y: n.position.y + 14 * unit)
        for j in 0..<6 {
            let p = SKSpriteNode(texture: Art.plank)
            let a = CGFloat(j) / 6 * 2 * .pi + 0.4
            p.position = CGPoint(x: c.x + cos(a) * 78 * unit, y: c.y + sin(a) * 62 * unit)
            p.zRotation = a
            p.zPosition = n.zPosition + 2
            p.setScale(1.1 * unit)
            p.alpha = 0
            stage.addChild(p)
            let go = SKAction.move(to: c, duration: 0.2)
            go.timingMode = .easeIn
            p.run(.sequence([.wait(forDuration: Double(j) * 0.025), .fadeIn(withDuration: 0.05), .group([go, .rotate(byAngle: 2.6, duration: 0.2)]), .removeFromParent()]))
        }
        n.removeAllActions()
        n.setScale(0.01)
        bars[i]?.alpha = 0
        bars[i]?.run(.sequence([.wait(forDuration: 0.6), .fadeIn(withDuration: 0.15)]))
        n.run(.sequence([.wait(forDuration: 0.24),
                         .group([.scaleX(to: 1.16, duration: 0.09), .scaleY(to: 0.72, duration: 0.09)]),
                         .group([.scaleX(to: 0.92, duration: 0.1), .scaleY(to: 1.16, duration: 0.1)]),
                         .group([.scaleX(to: 1.03, duration: 0.09), .scaleY(to: 0.96, duration: 0.09)]),
                         .scale(to: 1, duration: 0.08)]))
        run(.sequence([.wait(forDuration: 0.3), .run { [weak self] in
            guard let self = self else { return }
            if let d = self.deep {
                let q = d.land(n.position)
                d.sparks.cheer(SIMD3(q.x, 0, q.y)); d.sparks.dust(SIMD3(q.x, 0, q.y), 9, spread: 1.5, size: 0.6)
                d.sparks.chips(SIMD3(q.x, 0.3, q.y), 8, tint: Spark3D.wood, power: 3.4, size: 0.1, long: 2.2)
                return
            }
            for dx in [-34, 0, 34] as [CGFloat] { self.puff(at: CGPoint(x: n.position.x + dx * self.unit, y: n.position.y - 14 * self.unit), z: n.zPosition + 3, scale: 1.05) }
        }]))
    }

    private func collapse(_ i: Int) {
        syncBuildings()
        let p = point(GameLogic.slots[i])
        if let d = deep {
            let q = d.land(p)
            d.sparks.crash(SIMD3(q.x, 0, q.y))
            shake(8, 0.34)
            return
        }
        for j in 0..<10 {
            let n = SKSpriteNode(texture: Art.plank)
            n.setScale(.random(in: 0.7...1.2) * unit)
            n.zPosition = 240
            n.zRotation = .random(in: 0...3)
            let dx = (CGFloat(j) - 4.5) * 15 * unit
            toss(n, from: CGPoint(x: p.x + dx * 0.3, y: p.y + .random(in: 8...50) * unit), dx: dx, up: .random(in: 30...74) * unit, down: .random(in: 20...52) * unit, time: .random(in: 0.5...0.75))
        }
        for dx in [-30, 0, 30] as [CGFloat] { puff(at: CGPoint(x: p.x + dx * unit, y: p.y), z: 239, scale: 1.5) }
        fx("fx_planks", at: CGPoint(x: p.x, y: p.y + 34 * unit), z: 241, from: 0.4, to: 1.5, life: 0.45)
        fx("fx_smoke", at: CGPoint(x: p.x, y: p.y + 22 * unit), z: 238, from: 0.5, to: 1.5, life: 1.1, rise: 16)
        shake(7, 0.32)
    }

    func showTarget(_ v: Vec) {
        target.isHidden = false
        target.position = point(v)
        target.setScale(1.5)
        target.run(.scale(to: 1, duration: 0.15))
    }

    private func jolt(_ n: SKNode?) {
        guard let n = n, n.action(forKey: "jolt") == nil else { return }
        n.run(.sequence([.rotate(toAngle: 0.06, duration: 0.04), .rotate(toAngle: -0.05, duration: 0.06), .rotate(toAngle: 0, duration: 0.06)]), withKey: "jolt")
    }

    /// Tháp giật lùi, đạn bay tới zombie rồi nổ nhỏ.
    private func shoot(from slot: Int, enemy: Int, to v: Vec) {
        let base = point(GameLogic.slots[slot])
        let a = CGPoint(x: base.x, y: base.y + 58 * unit)
        let b = hitPoint(v)
        let len = max(1, hypot(b.x - a.x, b.y - a.y))
        let dir = CGVector(dx: (b.x - a.x) / len, dy: (b.y - a.y) / len)
        if let n = buildNodes[slot], n.action(forKey: "recoil") == nil {
            n.run(.sequence([.group([.moveBy(x: -dir.dx * 5, y: -dir.dy * 5, duration: 0.04), .scaleY(to: 0.94, duration: 0.04)]),
                             .group([.move(to: base, duration: 0.14), .scaleY(to: 1, duration: 0.14)])]), withKey: "recoil")
        }
        if let d = deep {
            let t = max(0.07, Double(len / unit) / 1150)
            d.sparks.bolt(from: d.air(CGPoint(x: base.x, y: base.y + 74 * unit), up: 74 * unit) + SIMD3(0, 0, 0.7), to: d.air(b, up: 40 * unit), time: Float(t))
            run(.sequence([.wait(forDuration: t), .run { Sound.play("pebble", volume: 0.6) }]))
            return
        }
        fx("fx_muzzle", at: CGPoint(x: a.x + dir.dx * 20 * unit, y: a.y + dir.dy * 20 * unit), z: 199, from: 0.5, to: 0.95, life: 0.13, angle: atan2(dir.dy, dir.dx))
        let time = max(0.05, Double(len / unit) / 1500)
        for j in 0..<4 {
            let s = SKSpriteNode(texture: Art.pellet)
            s.setScale((j == 0 ? 1 : 0.75 - CGFloat(j) * 0.15) * unit)
            s.alpha = j == 0 ? 1 : 0.55 - CGFloat(j) * 0.12
            s.position = a
            s.zPosition = 200 - CGFloat(j)
            stage.addChild(s)
            s.run(.sequence([.wait(forDuration: Double(j) * 0.014), .move(to: b, duration: time), .removeFromParent()]))
        }
        run(.sequence([.wait(forDuration: time), .run { [weak self] in
            self?.fx("fx_pebble", at: b, z: 201, from: 0.35, to: 0.8, life: 0.28)
            Sound.play("pebble", volume: 0.6)
        }]))
    }

    private func floatText(_ text: String, at v: Vec, color: UIColor) {
        let l = SKLabelNode()
        l.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont(name: "Baloo2-ExtraBold", size: 20) ?? .boldSystemFont(ofSize: 20),
            .foregroundColor: color, .strokeColor: UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1), .strokeWidth: -6,
        ])
        l.position = CGPoint(x: min(max(point(v).x, 70), size.width - 70), y: point(v).y + 30)
        l.zPosition = 400
        stage.addChild(l)
        l.run(.sequence([.moveBy(x: 0, y: 34, duration: 0.7), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    // MARK: - Chạm

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        model?.tapWorld(world(t.location(in: self)))
    }

    /// Giữ và kéo cũng dẫn được nhân vật, tiện khi chơi một tay.
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let m = model, m.selectedSlot == nil, m.game.heroTarget != nil else { return }
        m.dragWorld(world(t.location(in: self)))
    }
}
