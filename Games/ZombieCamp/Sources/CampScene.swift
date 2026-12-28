import SpriteKit
import UIKit

/// Chỉ vẽ và báo chạm. Mọi luật nằm trong GameLogic.
final class CampScene: SKScene {
    weak var model: GameModel?

    private let ground = SKSpriteNode(imageNamed: "ground")
    private let fire = SKSpriteNode(imageNamed: "fire")
    private let hero = SKSpriteNode(imageNamed: "hero")
    private let target = SKShapeNode(circleOfRadius: 15)
    private var slotNodes: [SKSpriteNode] = []
    private var buildNodes: [SKSpriteNode?] = [nil, nil, nil, nil]
    private var bars: [SKNode?] = [nil, nil, nil, nil]
    private var shownRatio: [Double] = [-1, -1, -1, -1]
    private var pickupNodes: [SKSpriteNode] = []
    private var arrows: [SKNode] = []
    private var enemyNodes: [Int: SKSpriteNode] = [:]
    private var poses: [Int: String] = [:]
    private var lastTime: TimeInterval = 0
    private var heroWalking = false
    private var fireLevel = 3

    static func make() -> CampScene { CampScene(size: CGSize(width: 390, height: 844)) }

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = UIColor(red: 0.812, green: 0.89, blue: 0.651, alpha: 1)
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
        "hero": 0.8, "hero_hit": 0.8, "sham": 0.76, "sham_hit": 0.76, "run": 0.72, "run_hit": 0.72,
        "tower": 0.98, "tower_hurt": 0.98, "fence": 1.02, "fence_hurt": 1.0, "rubble": 0.95,
        "fire": 1.1, "logs": 1.1, "wood": 0.76, "wreck": 0.86, "slot": 0.88, "slot_on": 0.88, "boom": 0.42,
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
    }

    // MARK: - Dựng cảnh

    override func didMove(to view: SKView) {
        guard slotNodes.isEmpty, let g = model?.game else { return }
        ground.anchorPoint = .zero
        ground.zPosition = -10
        addChild(ground)
        for _ in GameLogic.slots {
            let n = SKSpriteNode(imageNamed: "slot")
            n.zPosition = 1
            slotNodes.append(n)
            addChild(n)
        }
        for p in g.pickups {
            let n = SKSpriteNode(imageNamed: p.info.kind)
            pickupNodes.append(n)
            n.isHidden = p.taken
            addChild(n)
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
            addChild(holder)
        }
        addChild(fire)
        addChild(hero)
        target.strokeColor = UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1)
        target.lineWidth = 5
        target.isHidden = true
        target.zPosition = 2
        addChild(target)
        fire.run(.repeatForever(.sequence([.scaleY(to: 1.05, duration: 0.28), .scaleY(to: 0.97, duration: 0.28)])), withKey: "flicker")
        layout()
        syncBuildings()
        syncPhase()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if !slotNodes.isEmpty { layout() }
    }

    private func layout() {
        guard let g = model?.game, size.width > 10 else { return }
        ground.size = size
        for (i, n) in slotNodes.enumerated() {
            setup(n, n.name == "on" ? "slot_on" : "slot", foot: 0.5)
            n.position = point(GameLogic.slots[i])
        }
        for (i, n) in pickupNodes.enumerated() {
            setup(n, g.pickups[i].info.kind, foot: 0.4)
            place(n, g.pickups[i].pos)
        }
        for (i, a) in arrows.enumerated() { a.position = point(Vec(x: GameLogic.laneX(i), y: 190)) }
        setup(fire, "fire", foot: 0.22)
        place(fire, GameLogic.fire)
        setup(hero, "hero")
        for i in buildNodes.indices { shownRatio[i] = -1 }
        syncBuildings()
        for n in enemyNodes.values { n.removeFromParent() }
        enemyNodes.removeAll()
        poses.removeAll()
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
            for c in children { c.isPaused = stop }
        }
        if dt > 0 { m.tick(dt) }
        draw(m)
    }

    private var isPausedLook = false

    private func draw(_ m: GameModel) {
        let g = m.game
        // Nhân vật
        place(hero, g.heroPos)
        let walking = g.heroTarget != nil
        if walking != heroWalking {
            heroWalking = walking
            hero.removeAction(forKey: "walk")
            hero.zRotation = 0
            if walking {
                hero.run(.repeatForever(.sequence([.rotate(toAngle: 0.1, duration: 0.13), .rotate(toAngle: -0.1, duration: 0.13)])), withKey: "walk")
            } else {
                target.isHidden = true
            }
        }
        if let t = g.heroTarget, abs(t.x - g.heroPos.x) > 4 { hero.xScale = t.x < g.heroPos.x ? -1 : 1 }
        // Zombie
        var alive = Set<Int>()
        for e in g.enemies {
            alive.insert(e.id)
            let n = enemyNodes[e.id] ?? spawnNode(e)
            place(n, e.pos)
            let base = e.kind == .runner ? "run" : "sham"
            // Vừa ra đòn thì giữ tư thế đánh một nhịp rồi trở lại
            let period = e.kind == .runner ? g.balance.runner.interval : g.balance.shambler.interval
            let pose = e.attacking && e.cooldown > period * 0.5 ? base + "_hit" : base
            if poses[e.id] != pose {
                poses[e.id] = pose
                setup(n, pose)
            }
        }
        for (id, n) in enemyNodes where !alive.contains(id) {
            enemyNodes[id] = nil
            poses[id] = nil
            n.removeAllActions()
            n.zPosition = 9
            n.run(.sequence([.group([.rotate(toAngle: 1.5, duration: 0.22), .scale(to: 0.85, duration: 0.22)]),
                             .wait(forDuration: 0.25), .fadeOut(withDuration: 0.25), .removeFromParent()]))
        }
        for (i, n) in slotNodes.enumerated() {
            let empty = g.phase == .prep && g.buildings[i] == nil
            if n.isHidden == empty { n.isHidden = !empty }
            let want = m.selectedSlot == i
            if (n.name == "on") != want {
                n.name = want ? "on" : nil
                n.texture = SKTexture(imageNamed: want ? "slot_on" : "slot")
            }
        }
        let showArrows = g.phase == .prep && g.standing > 0 && m.selectedSlot == nil
        for a in arrows where a.isHidden == showArrows { a.isHidden = !showArrows }
        syncBuildings()
    }

    private func spawnNode(_ e: Enemy) -> SKSpriteNode {
        let n = SKSpriteNode(imageNamed: e.kind == .runner ? "run" : "sham")
        if e.lane == 1 { n.xScale = -1 }
        setup(n, e.kind == .runner ? "run" : "sham")
        let a: CGFloat = e.kind == .runner ? 0.14 : 0.09
        let d = e.kind == .runner ? 0.1 : 0.3
        n.run(.repeatForever(.sequence([.rotate(toAngle: a, duration: d), .rotate(toAngle: -a, duration: d)])), withKey: "walk")
        enemyNodes[e.id] = n
        addChild(n)
        return n
    }

    private func syncBuildings() {
        guard let g = model?.game else { return }
        for i in g.buildings.indices {
            guard let b = g.buildings[i] else { continue }
            let ratio = b.hp / b.maxHP
            if ratio == shownRatio[i] { continue }
            shownRatio[i] = ratio
            let base = b.kind == .tower ? "tower" : "fence"
            let name = !b.alive ? "rubble" : ratio <= 0.5 ? base + "_hurt" : base
            let n = buildNodes[i] ?? {
                let n = SKSpriteNode(imageNamed: name)
                buildNodes[i] = n
                addChild(n)
                return n
            }()
            // Neo để giữa công trình nằm đúng tâm ô
            setup(n, name, foot: b.kind == .tower && b.alive ? 0.26 : 0.45)
            n.position = point(GameLogic.slots[i])
            n.zPosition = 10 + CGFloat(GameLogic.slots[i].y) / 10 + (b.alive ? 2 : -20)
            bars[i]?.removeFromParent()
            bars[i] = nil
            if b.alive {
                let bar = makeBar(ratio)
                bar.position = CGPoint(x: n.position.x, y: n.position.y + (b.kind == .tower ? 90 : 52) * unit)
                bar.zPosition = 300
                addChild(bar)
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
            case .collected(let i, let w, let s):
                let n = pickupNodes[i]
                n.run(.sequence([.group([.scale(to: 0.2, duration: 0.2), .fadeOut(withDuration: 0.2)]), .hide()]))
                var parts: [String] = []
                if w > 0 { parts.append("+\(w) Wood") }
                if s > 0 { parts.append("+\(s) Scrap") }
                floatText(parts.joined(separator: "  "), at: g.pickups[i].pos)
            case .built(let i), .repaired(let i):
                syncBuildings()
                buildNodes[i]?.run(.sequence([.scale(to: 1.15, duration: 0.09), .scale(to: 1, duration: 0.12)]))
            case .towerShot(let i, _, let at): shoot(from: i, to: at)
            case .heroHit(_, let at): swing(at: at)
            case .enemyHit(let id):
                enemyNodes[id]?.run(.sequence([.colorize(with: .white, colorBlendFactor: 0.8, duration: 0.03), .colorize(withColorBlendFactor: 0, duration: 0.14)]))
            case .buildingHit(let i): shake(buildNodes[i])
            case .buildingDown: syncBuildings()
            case .fireHit: shake(fire)
            case .phase: syncPhase()
            case .enemyDown: break
            }
        }
    }

    private func syncPhase() {
        guard let g = model?.game else { return }
        if case .lost = g.phase {
            fire.removeAllActions()
            setup(fire, "logs", foot: 0.22)
        }
    }

    func showTarget(_ v: Vec) {
        target.isHidden = false
        target.position = point(v)
        target.setScale(1.5)
        target.run(.scale(to: 1, duration: 0.15))
    }

    private func shake(_ n: SKNode?) {
        guard let n = n, n.action(forKey: "shake") == nil else { return }
        n.run(.sequence([.moveBy(x: 4, y: 0, duration: 0.03), .moveBy(x: -8, y: 0, duration: 0.05), .moveBy(x: 4, y: 0, duration: 0.03)]), withKey: "shake")
    }

    private func shoot(from slot: Int, to v: Vec) {
        let a = CGPoint(x: point(GameLogic.slots[slot]).x, y: point(GameLogic.slots[slot]).y + 62 * unit)
        let foot = point(v)
        let b = CGPoint(x: foot.x, y: foot.y + 34 * unit)
        let path = CGMutablePath()
        path.move(to: a)
        path.addLine(to: b)
        let line = SKShapeNode(path: path.copy(dashingWithPhase: 0, lengths: [14, 9]))
        line.strokeColor = UIColor(red: 0.961, green: 0.514, blue: 0.165, alpha: 1)
        line.lineWidth = 5
        line.lineCap = .round
        line.zPosition = 200
        addChild(line)
        line.run(.sequence([.fadeOut(withDuration: 0.16), .removeFromParent()]))
        let boom = SKSpriteNode(imageNamed: "boom")
        setup(boom, "boom", foot: 0.5)
        boom.position = b
        boom.zPosition = 201
        addChild(boom)
        boom.run(.sequence([.scale(to: 1.25, duration: 0.08), .fadeOut(withDuration: 0.12), .removeFromParent()]))
    }

    private func swing(at v: Vec) {
        let dir: CGFloat = CGFloat(v.x) < CGFloat(model?.game.heroPos.x ?? 0) ? -1 : 1
        hero.xScale = dir
        setup(hero, "hero_hit")
        hero.xScale = dir
        hero.run(.sequence([.wait(forDuration: 0.3), .run { [weak self] in
            guard let self = self else { return }
            self.setup(self.hero, "hero")
        }]), withKey: "swing")
    }

    private func floatText(_ text: String, at v: Vec) {
        let l = SKLabelNode()
        l.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont(name: "Baloo2-ExtraBold", size: 20) ?? .boldSystemFont(ofSize: 20),
            .foregroundColor: UIColor(red: 0.169, green: 0.204, blue: 0.259, alpha: 1),
        ])
        l.position = CGPoint(x: min(max(point(v).x, 70), size.width - 70), y: point(v).y + 30)
        l.zPosition = 400
        addChild(l)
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
