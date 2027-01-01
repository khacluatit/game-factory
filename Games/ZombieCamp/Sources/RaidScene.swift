import SpriteKit
import UIKit

/// Một người, một món hoặc một zombie trong trận đột kích. Toạ độ và cỡ tính theo đơn vị của luật.
private final class RaidDoll {
    let root = SKNode()
    let body: SKSpriteNode
    let actor: Actor?
    let tall: CGFloat
    private let art: CGSize
    private let hpFill: SKSpriteNode, shieldFill: SKSpriteNode, bar = SKNode()
    private static let wide: CGFloat = 46
    private var clock = CGFloat.random(in: 0..<3)
    private var shown: CGFloat = 1
    var facing: CGFloat = 1
    /// Thanh máu chỉ hiện khi bị thương (zombie, rào, tháp).
    let quiet: Bool
    private let foe: Bool
    let walker: Bool
    private var mark: SKNode?

    init(_ u: RaidUnit, captain: Int, temper: Temper) {
        let mine = u.side == 0
        // Trưởng trại Cầu Sắt và Chợ Nổi có hình riêng, các trại khác to hơn người thường
        let chief = u.look == -2 ? (temper == .iron ? "gate" : temper == .market ? "market" : nil) : nil
        walker = u.walks
        switch u.look {
        case -1: actor = Actor("hero"); tall = 80; actor?.layout(scale: 80 / 106.5); art = .zero; body = actor!.body
        case -3: actor = Actor("sham"); tall = 74; actor?.layout(scale: 74 / 92.7); art = .zero; body = actor!.body
        case -2 where chief != nil:
            tall = chief == "gate" ? 118 : 126
            actor = Actor(chief!)
            actor?.layout(scale: tall / (chief == "gate" ? 116 : 166))
            art = .zero
            body = actor!.body
        default:
            actor = nil
            let n = u.look == -4 ? "tower" : u.look == -5 ? "fence" : u.look == -6 ? "a_10" : RaidArt.person(u.look == -2 ? captain : u.look)
            let k: CGFloat = u.look == -4 ? 0.9 : u.look == -5 ? 0.88 : u.look == -6 ? 1.05 : u.look == -2 ? 1.02 : u.look == Roster.boot ? 0.95 : 0.73
            let t = Art.texture(n)
            art = CGSize(width: t.size().width * k, height: t.size().height * k)
            body = SKSpriteNode(texture: t, size: art)
            body.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            tall = art.height * 0.95
        }
        quiet = u.side == 2 || !u.walks
        foe = u.side == 1 && u.walks
        let c = mine ? UIColor(red: 0.35, green: 0.68, blue: 0.26, alpha: 1) : UIColor(red: 0.84, green: 0.23, blue: 0.2, alpha: 1)
        if u.side != 2 && u.walks {
            // Vòng dưới chân: xanh là mình, đỏ là bên kia
            let ring = SKShapeNode(ellipseOf: u.look == -2 ? CGSize(width: 78, height: 32) : CGSize(width: 54, height: 22))
            ring.strokeColor = u.look == -1 ? UIColor(red: 1, green: 0.82, blue: 0.3, alpha: 1) : c
            ring.fillColor = ring.strokeColor.withAlphaComponent(0.28)
            ring.lineWidth = 3.5
            ring.zPosition = -0.8
            ring.position = CGPoint(x: 0, y: 2)
            root.addChild(ring)
            mark = ring
        } else if u.walks == false {
            let s = SKSpriteNode(texture: Art.shadow, size: CGSize(width: art.width * 0.95, height: 20))
            s.zPosition = -0.8
            root.addChild(s)
        }
        if let a = actor { root.addChild(a.root) } else { root.addChild(body) }
        let w = RaidDoll.wide
        let back = SKSpriteNode(color: Art.ink, size: CGSize(width: w + 4, height: 10))
        let empty = SKSpriteNode(color: UIColor(white: 0.97, alpha: 1), size: CGSize(width: w, height: 6))
        hpFill = SKSpriteNode(color: c, size: CGSize(width: w, height: 6))
        shieldFill = SKSpriteNode(color: UIColor(red: 0.35, green: 0.66, blue: 0.95, alpha: 1), size: CGSize(width: w, height: 3))
        for (i, n) in [back, empty, hpFill, shieldFill].enumerated() { n.zPosition = CGFloat(i) * 0.1; bar.addChild(n) }
        for n in [hpFill, shieldFill] { n.anchorPoint = CGPoint(x: 0, y: 0.5); n.position = CGPoint(x: -w / 2, y: n === hpFill ? 0 : 1.5) }
        bar.position = CGPoint(x: 0, y: tall + 8)
        bar.zPosition = 180
        root.addChild(bar)
        facing = mine ? 1 : -1
        if u.look == -2 {
            // Sao vàng trên đầu để nhận ra trưởng trại
            let n = SKSpriteNode(texture: Art.texture("star_on"))
            n.size = CGSize(width: 24, height: 24)
            n.position = CGPoint(x: 0, y: 18)
            n.run(.repeatForever(.sequence([.scale(to: 1.18, duration: 0.5), .scale(to: 1, duration: 0.5)])))
            bar.addChild(n)
        }
        refresh(u)
    }

    func refresh(_ u: RaidUnit) {
        hpFill.xScale = max(0, CGFloat(u.hp / u.maxHP))
        shieldFill.isHidden = u.shield <= 0
        shieldFill.xScale = min(1, max(0, CGFloat(u.shield / u.maxHP) * 3))
        bar.isHidden = quiet && u.hp >= u.maxHP
        if u.look == -4 || u.look == -5, u.hp < u.maxHP * 0.5 { body.texture = Art.texture(u.look == -4 ? "tower_hurt" : "fence_hurt") }
        let m: Actor.Mood = u.stun > 0 || u.open > 0 ? .stun : u.slow > 0 ? .slow : .none
        if let a = actor { a.mood(m) } else if body.action(forKey: "flash") == nil {
            switch m {
            case .stun: body.color = UIColor(red: 1, green: 0.9, blue: 0.4, alpha: 1); body.colorBlendFactor = 0.45
            case .slow: body.color = UIColor(red: 0.45, green: 0.7, blue: 1, alpha: 1); body.colorBlendFactor = 0.4
            default:
                // Người bên kia ám đỏ nhẹ để không lẫn với người mình khi trùng mặt
                body.color = u.rage > 0 ? UIColor(red: 1, green: 0.55, blue: 0.15, alpha: 1) : UIColor(red: 0.8, green: 0.2, blue: 0.2, alpha: 1)
                body.colorBlendFactor = u.rage > 0 ? 0.25 : foe ? 0.34 : 0
            }
        }
    }

    func update(_ dt: CGFloat, moved: CGFloat, look: Int, stunned: Bool) {
        clock += dt
        if let a = actor {
            a.face(facing)
            a.update(dt, moved: moved, cycle: look == -1 ? 82 : 50, idle: look == -1 ? ["idle1", "idle2"] : ["walk2", "walk5"])
            return
        }
        guard walker else { return }
        shown += (facing - shown) * min(1, dt * 18)
        let go = moved > 0.05, t = clock * (go ? 13 : 3.2)
        if look == 0 { body.texture = Art.texture(go ? "tu_walk\(Int(clock * 9) % 4 + 1)" : "tu_walk2") }
        body.xScale = abs(shown) < 0.15 ? 0.15 : shown
        if body.action(forKey: "act") == nil {
            body.yScale = 1 + (go ? 0 : sin(t) * 0.014)
            body.position = CGPoint(x: stunned ? sin(clock * 40) * 1.5 : 0, y: go ? abs(sin(t)) * 5 : 0)
            body.zRotation = go ? sin(t) * 0.07 : 0
        }
    }

    func flash() {
        if let a = actor { a.flash(); return }
        body.run(.sequence([.colorize(with: .white, colorBlendFactor: 0.8, duration: 0.03), .colorize(withColorBlendFactor: 0, duration: 0.14)]), withKey: "flash")
    }

    /// Chồm tới đánh.
    func lunge(_ d: CGVector, far: Bool) {
        facing = d.dx < 0 ? -1 : 1
        if let a = actor { a.bump(-1.8); return }
        let k: CGFloat = far ? -5 : 15
        let go = SKAction.group([.move(to: CGPoint(x: d.dx * k, y: d.dy * k), duration: 0.07), .rotate(toAngle: -facing * (far ? -0.12 : 0.2), duration: 0.07)])
        let back = SKAction.group([.move(to: .zero, duration: 0.15), .rotate(toAngle: 0, duration: 0.15)])
        go.timingMode = .easeOut
        body.run(.sequence([go, back]), withKey: "act")
    }

    func knock(_ d: CGVector, _ p: CGFloat) {
        if let a = actor { a.knock(dx: d.dx * 170 * p, dy: d.dy * 90 * p + 50); a.bump(-2.4); return }
        guard walker else {
            body.run(.sequence([.moveBy(x: 3, y: 0, duration: 0.03), .moveBy(x: -6, y: 0, duration: 0.05), .moveTo(x: 0, duration: 0.04)]))
            return
        }
        guard body.action(forKey: "act") == nil else { return }
        body.run(.sequence([.group([.move(to: CGPoint(x: d.dx * 9 * p, y: d.dy * 6 * p), duration: 0.05), .scaleY(to: 0.9, duration: 0.05)]), .group([.move(to: .zero, duration: 0.14), .scaleY(to: 1, duration: 0.14)])]), withKey: "act")
    }

    /// Nhảy mừng.
    func cheer() {
        let n: SKNode = actor?.root ?? body, up = SKAction.moveBy(x: 0, y: 18, duration: 0.15), down = SKAction.moveBy(x: 0, y: -18, duration: 0.15)
        up.timingMode = .easeOut
        down.timingMode = .easeIn
        n.run(.sequence([.move(to: .zero, duration: 0), .repeat(.sequence([up, down]), count: 4)]), withKey: "act")
    }

    func hideBar() { bar.isHidden = true }

    /// Minh đứng dậy.
    func wake() {
        guard let n = actor?.root else { return }
        mark?.isHidden = false
        n.removeAllActions()
        n.run(.group([.rotate(toAngle: 0, duration: 0.18), .move(to: .zero, duration: 0.18), .fadeAlpha(to: 1, duration: 0.1)]))
        actor?.bump(3)
    }

    func fall(_ d: CGVector, look: Int) {
        bar.isHidden = true
        mark?.isHidden = true
        if let r = actor?.root, r.action(forKey: "roll") != nil { r.removeAction(forKey: "roll"); r.zRotation = 0; r.position = .zero }
        if look == -3 { actor?.fall(dx: d.dx * 22, up: 26); root.run(.sequence([.wait(forDuration: 1.8), .removeFromParent()])); return }
        body.removeAllActions()
        body.colorBlendFactor = 0
        let host: SKNode = actor?.root ?? body
        if look == -1 { body.texture = Art.texture("hero_hit") }
        // Ngồi bệt rồi ngủ gục: không có ai chết trong game
        let s: CGFloat = d.dx < 0 ? 1 : -1
        host.run(.sequence([.group([.rotate(toAngle: s * 1.35, duration: 0.3), .moveBy(x: d.dx * 20, y: 8, duration: 0.3)]), .wait(forDuration: 1.1), .fadeAlpha(to: look == -1 ? 0.7 : 0, duration: 0.5)]))
    }
}

enum RaidArt {
    /// Tranh tạm cho tới khi có khối 3D: 0…11 là người trong trại, 12 là Ủng.
    static func person(_ look: Int) -> String { look == 0 ? "tu_walk2" : look == Roster.boot ? "robot" : "p_\(look)" }
    static func tool(_ look: Int) -> String { look == Roster.boot ? "fx_ko" : "a_\(look)" }
}

/// Màn trận đột kích: chỉ vẽ và báo chạm, mọi luật nằm trong RaidGame.
final class RaidScene: SKScene {
    weak var model: RaidModel?
    /// Giữ riêng trận của màn này: bấm Đánh lại thì màn cũ không đụng vào trận mới.
    var game: RaidGame?
    /// Chỗ bảng trên và hàng nút dưới che, tính bằng điểm.
    var inset = (top: CGFloat(120), bottom: CGFloat(140))

    private let world = SKNode()
    private let fire = SKSpriteNode(texture: Art.texture("logs"))
    private let glow = SKSpriteNode(texture: Art.glow)
    private let ring = SKShapeNode(circleOfRadius: 85), fill = SKShapeNode()
    private let edge = SKSpriteNode(texture: Art.edge)
    private let mark = SKShapeNode(circleOfRadius: 15)
    private var dolls: [RaidDoll] = []
    /// Vùng báo đòn đang hiện và thứ đang lao qua sân.
    private var zones: [Int: (root: SKNode, grow: SKShapeNode)] = [:]
    private var movers: [Int: [SKSpriteNode]] = [:]
    private let light = SKShapeNode(), dark = SKSpriteNode()
    private var eyes: [(Vec, SKSpriteNode)] = []
    private let pad = SKShapeNode(circleOfRadius: 46), knob = SKShapeNode(circleOfRadius: 21)
    private var finger: UITouch?, start = CGPoint.zero, steering = false
    private var breeze = 0.0, beamHalf = -1.0
    /// Vài vị trí cuối của ngón tay, để biết lúc nhấc có phải cú vuốt không.
    private var trail: [(CGPoint, Double)] = []
    private var was: [Vec] = [], drawn: [Vec] = []
    private var gone: Set<Int> = []
    private var off: [Vec] = []
    private var camY = 700.0, zoom = 1.0, kick = 0.0
    private var shakeLeft = 0.0, shakePower: CGFloat = 0
    private var lastTime = 0.0, clock = 0.0
    private var stepDust: CGFloat = 0
    private static var calm: Bool { UIAccessibility.isReduceMotionEnabled }

    static func make() -> RaidScene { let s = RaidScene(size: CGSize(width: 390, height: 844)); s.scaleMode = .resizeFill; s.anchorPoint = .zero; s.backgroundColor = UIColor(red: 0.36, green: 0.4, blue: 0.26, alpha: 1); return s }

    private func at(_ v: Vec) -> CGPoint { CGPoint(x: v.x, y: -v.y) }

    // MARK: Dựng cảnh

    /// Món cảnh hai bên của từng trại: tên, chỗ đứng, cỡ.
    private static let props: [Temper: [(String, Double, Double, CGFloat)]] = [
        .iron: [("w_barb", 30, 262, 0.95), ("w_barb", 362, 262, 0.95), ("w_tires", 14, 470, 0.85), ("w_sign", 380, 520, 0.8), ("w_tires", 378, 130, 0.85)],
        .market: [("w_tent", 26, 210, 0.9), ("w_tent", 366, 160, 0.85), ("lantern", 20, 420, 0.5), ("lantern", 372, 420, 0.5), ("w_log", 376, 600, 0.8)],
        .rail: [("w_lamp", 24, 250, 0.9), ("w_lamp", 368, 250, 0.9), ("w_bus", 4, 470, 1.05), ("w_sign", 380, 540, 0.8), ("w_tires", 14, 640, 0.8)],
        .forest: [("w_claw", 16, 250, 1), ("w_face", 376, 220, 1), ("w_stump", 16, 470, 0.8), ("w_stump", 380, 640, 0.75), ("w_claw", 378, 720, 0.9)],
        .wind: [("w_claw", 378, 240, 0.9), ("w_crows", 30, 210, 0.7), ("w_log", 20, 450, 0.75), ("w_thorn", 376, 480, 0.8), ("w_log", 374, 680, 0.7)],
        .light: [("w_lamp", 110, 120, 1), ("w_lamp", 290, 120, 1), ("w_car", 10, 420, 0.95), ("w_barb", 372, 460, 0.8), ("w_tires", 16, 640, 0.8)],
    ]

    override func didMove(to view: SKView) {
        guard dolls.isEmpty, let m = model, let g = m.game else { return }
        Art.preload()
        addChild(world)
        // Tranh đất của ải, xoay ngược: bãi tròn nằm phía trên làm chỗ đặt đài lửa
        let bg = SKSpriteNode(texture: Art.texture("ground_\(m.foe.ground)"))
        bg.size = CGSize(width: 560, height: 1213)
        bg.zRotation = .pi
        bg.position = CGPoint(x: 195, y: -170 - 1213 * (0.5 - 0.2655))
        bg.zPosition = -20
        world.addChild(bg)
        let low = SKSpriteNode(texture: Art.texture("ground_\(m.foe.ground)"))
        low.size = bg.size
        low.position = CGPoint(x: 195, y: bg.position.y - 1213)
        low.zPosition = -21
        world.addChild(low)
        for p in Self.props[m.foe] ?? [] {
            let n = SKSpriteNode(texture: Art.texture(p.0)), o = n.size
            n.size = CGSize(width: o.width * p.3, height: o.height * p.3)
            n.anchorPoint = CGPoint(x: 0.5, y: 0.06)
            n.position = at(Vec(x: p.1, y: p.2))
            n.zPosition = 10 + p.2 / 10
            if p.1 > 200 { n.xScale = -n.xScale }
            n.color = UIColor(red: 0.2, green: 0.22, blue: 0.32, alpha: 1)
            n.colorBlendFactor = 0.15
            world.addChild(n)
        }
        ring.position = at(RaidGame.beacon)
        ring.lineWidth = 4
        ring.strokeColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 0.85)
        ring.fillColor = UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 0.12)
        ring.zPosition = -5
        world.addChild(ring)
        fill.position = ring.position
        fill.lineWidth = 9
        fill.lineCap = .round
        fill.strokeColor = UIColor(red: 0.96, green: 0.51, blue: 0.16, alpha: 1)
        fill.zPosition = -4
        world.addChild(fill)
        fire.anchorPoint = CGPoint(x: 0.5, y: 0.2)
        fire.position = ring.position
        fire.zPosition = 10 + 17
        fire.size = CGSize(width: 78, height: 81)
        world.addChild(fire)
        glow.blendMode = .add
        glow.position = CGPoint(x: fire.position.x, y: fire.position.y + 16)
        glow.zPosition = 8
        glow.alpha = 0
        glow.size = CGSize(width: 300, height: 260)
        world.addChild(glow)
        mark.strokeColor = UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1)
        mark.lineWidth = 5
        mark.zPosition = 2
        mark.isHidden = true
        world.addChild(mark)
        edge.zPosition = 500
        edge.alpha = 0.55
        addChild(edge)
        for u in g.units {
            let d = RaidDoll(u, captain: m.captain, temper: g.temper)
            d.root.position = at(u.pos)
            world.addChild(d.root)
            dolls.append(d)
        }
        was = g.units.map { $0.pos }
        drawn = was
        off = was.map { _ in Vec(x: 0, y: 0) }
        dressPerils(g)
        // Mở màn giữa chừng khi kiểm tra: ai đã gục thì không dựng lại
        for (i, u) in g.units.enumerated() where !u.up { gone.insert(i); dolls[i].root.isHidden = true }
        camY = g.minh.pos.y
        place(0)
    }

    override func didChangeSize(_ oldSize: CGSize) { super.didChangeSize(oldSize); if !dolls.isEmpty { place(0) } }

    /// Đồ riêng của từng trại: đường ray, đèn quét, màn tối, bụi có mắt.
    private func dressPerils(_ g: RaidGame) {
        if g.temper == .rail {
            for s in [-15.0, 15] {
                let bar = SKSpriteNode(color: UIColor(red: 0.33, green: 0.35, blue: 0.42, alpha: 1), size: CGSize(width: 640, height: 5))
                bar.position = at(Vec(x: 195, y: RaidGame.track + s))
                bar.zPosition = -7
                world.addChild(bar)
            }
            for i in 0..<20 {
                let tie = SKSpriteNode(color: UIColor(red: 0.42, green: 0.3, blue: 0.2, alpha: 1), size: CGSize(width: 9, height: 46))
                tie.position = at(Vec(x: -110 + Double(i) * 32, y: RaidGame.track))
                tie.zPosition = -8
                world.addChild(tie)
            }
        }
        light.fillColor = UIColor(red: 1, green: 0.88, blue: 0.4, alpha: 0.34)
        light.strokeColor = UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 0.7)
        light.lineWidth = 2
        light.position = at(RaidGame.beacon)
        light.zPosition = 6
        world.addChild(light)
        for b in g.bushes {
            let n = SKSpriteNode(texture: Art.texture("w_eyes")), o = n.size
            n.size = CGSize(width: o.width * 0.72, height: o.height * 0.72)
            n.anchorPoint = CGPoint(x: 0.5, y: 0.06)
            n.position = at(b)
            n.zPosition = 10 + b.y / 10
            world.addChild(n)
            n.run(.repeatForever(.sequence([.wait(forDuration: 1.6, withRange: 1), .rotate(toAngle: 0.06, duration: 0.06), .rotate(toAngle: -0.06, duration: 0.08), .rotate(toAngle: 0, duration: 0.06)])))
            eyes.append((b, n))
        }
        if g.temper == .forest {
            dark.texture = Self.night
            dark.size = CGSize(width: 1500, height: 1500)
            dark.zPosition = 380
            world.addChild(dark)
        }
        for n in [pad, knob] {
            n.fillColor = UIColor(red: 1, green: 0.992, blue: 0.961, alpha: n === pad ? 0.2 : 0.75)
            n.strokeColor = Art.ink.withAlphaComponent(0.6)
            n.lineWidth = 3
            n.zPosition = n === pad ? 700 : 701
            n.isHidden = true
            addChild(n)
        }
    }

    /// Màn tối có một vùng sáng quanh Minh.
    private static let night: SKTexture = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 300, height: 300), format: f).image { c in
            let k = [UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 0).cgColor, UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 0.3).cgColor, UIColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 0.78).cgColor] as CFArray
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k, locations: [0.1, 0.17, 0.3]) else { return }
            c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 150, y: 150), startRadius: 0, endCenter: CGPoint(x: 150, y: 150), endRadius: 150, options: [.drawsAfterEndLocation])
        })
    }()

    /// Zombie kéo tới giữa trận thì dựng thêm hình.
    private func grow(_ g: RaidGame) {
        while dolls.count < g.units.count {
            let u = g.units[dolls.count], d = RaidDoll(u, captain: 1, temper: g.temper)
            d.root.position = at(u.pos)
            d.root.alpha = 0
            d.root.run(.fadeIn(withDuration: 0.25))
            world.addChild(d.root)
            dolls.append(d)
            drawn.append(u.pos)
            off.append(Vec(x: 0, y: 0))
            puff(at(u.pos), z: 205, 1.1)
        }
        while was.count < g.units.count { was.append(g.units[was.count].pos) }
    }

    // MARK: Đòn có báo trước

    private func capsule(_ d: Danger, _ r: Double) -> CGPath {
        let a = at(d.a), b = at(d.b)
        if d.a == d.b { return CGPath(ellipseIn: CGRect(x: a.x - r, y: a.y - r, width: r * 2, height: r * 2), transform: nil) }
        let p = CGMutablePath()
        p.move(to: a)
        p.addLine(to: b)
        return p.copy(strokingWithWidth: r * 2, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    private func show(_ d: Danger) {
        let root = SKNode(), red = UIColor(red: 0.95, green: 0.22, blue: 0.14, alpha: 1)
        root.zPosition = 3
        let base = SKShapeNode(path: capsule(d, d.r))
        base.fillColor = red.withAlphaComponent(0.2)
        base.strokeColor = red
        base.lineWidth = 3.5
        root.addChild(base)
        let round = d.a == d.b, fill = round ? SKShapeNode(circleOfRadius: d.r) : SKShapeNode(path: capsule(d, d.r - 4))
        if round { fill.position = at(d.a); fill.setScale(0.02) } else { fill.alpha = 0 }
        fill.fillColor = red.withAlphaComponent(0.38)
        fill.strokeColor = .clear
        fill.zPosition = 0.1
        root.addChild(fill)
        world.addChild(root)
        zones[d.id] = (root, fill)
        if d.kind == .fruit {
            // Trái cây rơi từ trên xuống đúng lúc nổ
            let n = SKSpriteNode(texture: Art.texture("i_food")), p = at(d.a)
            n.size = CGSize(width: 52, height: 52)
            n.position = CGPoint(x: p.x, y: p.y + 420)
            n.zPosition = 395
            world.addChild(n)
            let fall = SKAction.move(to: p, duration: max(0.05, d.warn - d.t))
            fall.timingMode = .easeIn
            n.run(.sequence([.group([fall, .rotate(byAngle: 9, duration: d.warn)]), .removeFromParent()]))
        }
    }

    private func strike(_ d: Danger) {
        zones.removeValue(forKey: d.id)?.root.run(.sequence([.fadeOut(withDuration: d.run > 0 ? d.run : 0.12), .removeFromParent()]))
        let p = at(d.b)
        switch d.kind {
        case .slam, .dash:
            fx("fx_crack", at: p, z: 4, 0.6, d.kind == .slam ? 2.1 : 1.1, 0.9)
            for i in 0..<8 { let a = CGFloat(i) * .pi / 4; puff(CGPoint(x: p.x + cos(a) * CGFloat(d.r) * 0.7, y: p.y + sin(a) * CGFloat(d.r) * 0.45), z: 205, 1.4) }
            shake(9, 0.32)
        case .fruit:
            fx("fx_ko", at: CGPoint(x: p.x, y: p.y + 12), z: 206, 0.4, 1.0, 0.3)
            for _ in 0..<4 { ember(CGPoint(x: p.x, y: p.y + 14)) }
            shake(3, 0.15)
        case .snare:
            fx("x_thorn", at: CGPoint(x: p.x, y: p.y + 16), z: 206, 0.3, 1.2, 0.7)
        case .gate, .train, .log:
            let name = d.kind == .gate ? "w_car" : d.kind == .train ? "w_bus" : "w_log"
            movers[d.id] = (0..<(d.kind == .train ? 2 : 1)).map { _ in
                let n = SKSpriteNode(texture: Art.texture(name)), o = n.size, k: CGFloat = d.kind == .train ? 130 / o.width : d.kind == .gate ? 108 / o.width : 72 / o.width
                n.size = CGSize(width: o.width * k, height: o.height * k)
                n.zPosition = 207
                if d.kind == .log { n.run(.repeatForever(.rotate(byAngle: -14, duration: 1))) }
                world.addChild(n)
                return n
            }
            shake(d.kind == .log ? 2 : 7, 0.4)
        }
    }

    /// Mỗi khung hình: vùng đỏ đầy dần, xe và tàu chạy, đèn quét, gió, bóng tối.
    private func perils(_ g: RaidGame, _ dt: Double) {
        let ahead = model?.blend ?? 0
        for d in g.dangers {
            if zones[d.id] == nil, !d.live, !d.off { show(d) }
            if let z = zones[d.id], !d.live { let k = CGFloat(min(1, (d.t + ahead * 0.05) / d.warn)); if d.a == d.b { z.grow.setScale(max(0.02, k)) } else { z.grow.alpha = k } }
            guard let m = movers[d.id] else { continue }
            let t = min(1, max(0, (d.t + ahead * 0.05 - d.warn) / max(0.01, d.run))), h = at(Vec(x: d.a.x + (d.b.x - d.a.x) * t, y: d.a.y + (d.b.y - d.a.y) * t))
            let way: CGFloat = d.b.x < d.a.x ? -1 : 1
            for (i, n) in m.enumerated() {
                n.position = d.kind == .train ? CGPoint(x: h.x - way * (50 + CGFloat(i) * 118), y: h.y + 14) : CGPoint(x: h.x, y: h.y + 10)
                if d.kind == .train { n.xScale = abs(n.xScale) * -way }
            }
            if Int(clock * 30) % 2 == 0 { puff(CGPoint(x: h.x + .random(in: -20...20), y: h.y - 6), z: 204, 1) }
        }
        let alive = Set(g.dangers.map { $0.id })
        for (k, m) in movers where !alive.contains(k) { m.forEach { $0.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()])) }; movers[k] = nil }
        for (k, z) in zones where !alive.contains(k) { z.root.removeFromParent(); zones[k] = nil }
        if let b = g.beam {
            if b.half != beamHalf {
                beamHalf = b.half
                let p = CGMutablePath(), l = 760.0
                p.move(to: .zero)
                for a in [-b.half, b.half] { p.addLine(to: CGPoint(x: sin(a) * l, y: -cos(a) * l)) }
                p.closeSubpath()
                light.path = p
            }
            light.zRotation = CGFloat(b.angle)
            light.isHidden = false
        } else { light.isHidden = true }
        if g.temper == .forest { dark.position = CGPoint(x: drawn[0].x, y: -drawn[0].y + 30) }
        if g.wind > 0, !Self.calm {
            breeze -= dt
            if breeze <= 0 {
                breeze = 0.05
                let n = SKSpriteNode(color: UIColor(white: 1, alpha: 0.55), size: CGSize(width: .random(in: 40...95), height: 3)), w = CGFloat(g.windWay)
                n.position = CGPoint(x: w > 0 ? -60 : 450, y: -CGFloat.random(in: 90...800))
                n.zPosition = 300
                world.addChild(n)
                n.run(.sequence([.moveBy(x: w * 560, y: -30, duration: 0.55), .removeFromParent()]))
            }
        }
    }

    /// Minh lăn: xoay một vòng, để lại bóng mờ.
    func tumble() {
        guard let a = dolls.first?.actor, let g = game else { return }
        let way: CGFloat = dolls[0].facing < 0 ? 1 : -1
        a.root.removeAction(forKey: "roll")
        a.root.zRotation = 0
        if !Self.calm { a.root.run(.sequence([.group([.rotate(byAngle: way * 2 * .pi, duration: 0.28), .sequence([.moveBy(x: 0, y: 14, duration: 0.14), .moveBy(x: 0, y: -14, duration: 0.14)])]), .run { a.root.zRotation = 0; a.root.position = .zero }]), withKey: "roll") }
        for i in 0..<4 { world.run(.sequence([.wait(forDuration: Double(i) * 0.06), .run { [weak self] in guard let self = self else { return }; self.puff(CGPoint(x: self.drawn[0].x, y: -self.drawn[0].y + 4), z: 9, 1.1) }])) }
        _ = g
    }

    /// Nhớ chỗ cũ ngay trước mỗi bước luật để vẽ mượt giữa hai bước.
    func remember() { if let g = game { was = g.units.map { $0.pos } } }

    // MARK: Mỗi khung hình

    override func update(_ now: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(now - lastTime, 0.1)
        lastTime = now
        guard let m = model, m.scene === self, !dolls.isEmpty else { return }
        if world.isPaused != m.paused { world.isPaused = m.paused }
        m.tick(dt)
        if m.paused { return }
        draw(m, dt)
    }

    private func draw(_ m: RaidModel, _ dt: Double) {
        guard let g = game else { return }
        clock += dt
        grow(g)
        perils(g, dt)
        spread(g, dt)
        let k = m.blend
        for (i, u) in g.units.enumerated() where !gone.contains(i) {
            let d = dolls[i], a = was[i], p = Vec(x: a.x + (u.pos.x - a.x) * k, y: a.y + (u.pos.y - a.y) * k)
            let dx = p.x - drawn[i].x, moved = CGFloat(p.distance(to: drawn[i]))
            if abs(dx) > 0.25 { d.facing = dx < 0 ? -1 : 1 }
            drawn[i] = p
            d.root.position = CGPoint(x: p.x + off[i].x, y: -p.y - off[i].y)
            d.root.zPosition = 10 + CGFloat(p.y + off[i].y) / 10 + CGFloat(i) * 0.003
            d.refresh(u)
            d.update(CGFloat(dt), moved: moved, look: u.look, stunned: u.stun > 0 || u.open > 0)
            if i == 0 {
                stepDust += moved
                if stepDust > 41 { stepDust = 0; puff(CGPoint(x: p.x, y: -p.y + 2), z: d.root.zPosition - 0.6, 0.5); Sound.play("step", volume: 0.3) }
                if !g.heading { mark.isHidden = true }
            }
        }
        // Đài: củi nguội, lửa lớn dần theo phần đã giữ
        let f = CGFloat(g.flame)
        if f > 0.02 {
            fire.texture = Art.texture("fire_burn\(Int(clock * 7.5) % 4 + 1)")
            let s = 0.55 + 0.65 * f
            fire.size = CGSize(width: 92 * s, height: 100 * s)
        }
        glow.alpha = f * (0.8 + 0.12 * CGFloat(sin(clock * 9)))
        let arc = CGMutablePath()
        if f > 0 { arc.addArc(center: .zero, radius: 85, startAngle: .pi / 2, endAngle: .pi / 2 - 2 * .pi * f, clockwise: true) }
        fill.path = arc
        ring.alpha = 0.65 + 0.3 * CGFloat(sin(clock * 3))
        place(dt)
    }

    /// Chỉ trên hình: đứng giãn ra để không đè lên nhau. Chỗ đứng trong luật không đổi.
    private func spread(_ g: RaidGame, _ dt: Double) {
        let ids = g.units.indices.filter { !gone.contains($0) }
        for i in ids { let k = max(0, 1 - dt * 2.5); off[i].x *= k; off[i].y *= k }
        for a in ids {
            for b in ids where b > a {
                let p = drawn[a], q = drawn[b], dx = q.x + off[b].x - p.x - off[a].x, dy = q.y + off[b].y - p.y - off[a].y
                let wide = g.units[a].walks && g.units[b].walks ? 44.0 : 52
                guard abs(dx) < wide, abs(dy) < 30 else { continue }
                let s = dx == 0 ? (a % 2 == 0 ? 1.0 : -1) : dx < 0 ? -1.0 : 1, t = dy < 0 ? -1.0 : 1
                let px = (wide - abs(dx)) * s * min(1, dt * 7), py = (30 - abs(dy)) * t * min(1, dt * 4)
                // Minh và công trình đứng nguyên chỗ
                if a != 0, g.units[a].walks { off[a].x -= px; off[a].y -= py }
                if g.units[b].walks { off[b].x += px; off[b].y += py }
            }
            // Không ai đứng giữa đống lửa
            if a != 0, g.units[a].walks {
                let p = drawn[a], dx = p.x + off[a].x - RaidGame.beacon.x, dy = p.y + off[a].y - RaidGame.beacon.y
                if abs(dx) < 50, abs(dy) < 24 { off[a].x += (50 - abs(dx)) * (dx < 0 ? -1 : 1) * min(1, dt * 7) }
            }
            off[a].x = min(48, max(-48, off[a].x))
            off[a].y = min(26, max(-26, off[a].y))
        }
    }

    /// Góc máy: theo Minh, nhìn trước về phía đài; nhích vào khi tung chiêu.
    private func place(_ dt: Double) {
        guard size.width > 10, let g = game else { return }
        kick = max(0, kick - dt)
        zoom += ((kick > 0 && !Self.calm ? 1.07 : 1) - zoom) * min(1, dt * 9)
        let k = Double(size.width) / 390 * 0.87 * zoom
        let clear = Double(size.height - inset.top - inset.bottom), seen = clear / k
        let top = 66.0, bottom = 832.0
        let lead = g.minh.up ? g.minh.pos.y : (g.units.filter { $0.side == 0 && $0.up }.map { $0.pos.y }.min() ?? 400)
        var goal = lead - seen * 0.16
        goal = seen >= bottom - top ? (top + bottom) / 2 : min(bottom - seen / 2, max(top + seen / 2, goal))
        camY += (goal - camY) * (dt == 0 ? 1 : min(1, dt * 4.5))
        var at = CGPoint(x: Double(size.width) / 2 - 195 * k, y: Double(inset.bottom) + clear / 2 + camY * k)
        if shakeLeft > 0 {
            shakeLeft -= dt
            let p = shakePower * CGFloat(max(0, shakeLeft / 0.28))
            at.x += .random(in: -p...p)
            at.y += .random(in: -p...p)
        }
        world.setScale(k)
        world.position = at
        edge.size = CGSize(width: size.width + 24, height: size.height + 24)
        edge.position = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    // MARK: Sự kiện từ luật

    private func chest(_ i: Int) -> CGPoint { let p = dolls[i].root.position; return CGPoint(x: p.x, y: p.y + min(42, dolls[i].tall * 0.5)) }

    func apply(_ events: [RaidEvent]) {
        guard !dolls.isEmpty, let g = game else { return }
        grow(g)
        var casting: Set<Int> = []
        for case .skill(let id, _, _) in events { casting.insert(id) }
        for e in events {
            switch e {
            case .hit(let a, let b, let damage, let strong):
                let from = g.units[a], to = g.units[b], p = dolls[a].root.position, q = chest(b)
                let len = max(1, hypot(q.x - p.x, q.y - 40 - p.y)), d = CGVector(dx: (q.x - p.x) / len, dy: (q.y - 40 - p.y) / len)
                let skill = casting.contains(a), far = from.range > 100 || from.look == -4
                var wait = 0.0
                if skill {
                    wait = throwTool(RaidArt.tool(from.look), from: chest(a), to: q, big: true)
                } else if from.look == -1 {
                    dolls[a].facing = d.dx < 0 ? -1 : 1
                    dolls[a].actor?.play([("atk1", 0.05), ("atk2", 0.05), ("atk3", 0.12), ("atk4", 0.16)])
                    dolls[a].lunge(d, far: false)
                    fx("fx_swing", at: CGPoint(x: p.x + d.dx * 30, y: p.y + 40 + d.dy * 24), z: 205, 0.75, 1.15, 0.18, angle: d.dx < 0 ? 0.35 : -0.35, mirror: d.dx < 0, wait: 0.07)
                    Sound.play("swing", volume: 0.5)
                    wait = 0.1
                } else if from.look == -4 {
                    wait = throwTool("", from: CGPoint(x: p.x, y: p.y + 62), to: q, big: false)
                    Sound.play("shot", volume: 0.35)
                } else if far {
                    dolls[a].lunge(d, far: true)
                    wait = throwTool(RaidArt.tool(from.look), from: chest(a), to: q, big: false)
                } else if let z = dolls[a].actor {
                    dolls[a].facing = d.dx < 0 ? -1 : 1
                    z.play([("atk2", 0.06), ("atk3", 0.12), ("atk4", 0.16)])
                    wait = 0.08
                } else {
                    dolls[a].lunge(d, far: false)
                    wait = 0.06
                }
                let mine = from.side == 0, hero = a == 0
                world.run(.sequence([.wait(forDuration: wait), .run { [weak self] in self?.land(b, d, damage, mine: mine, hero: hero, strong: strong, skill: skill, look: to.look) }]))
            case .down(let i): down(i)
            case .rise(let i):
                gone.remove(i)
                drawn[i] = g.units[i].pos
                dolls[i].wake()
                fx("fx_shine", at: chest(i), z: 230, 0.5, 1.6, 0.5)
            case .skill(let id, let look, _): cast(id, look)
            case .danger(let d): if zones[d.id] == nil { show(d) }
            case .strike(let d): strike(d)
            case .sting(let i, let n, _):
                dolls[i].flash()
                number("-\(n)", CGPoint(x: chest(i).x, y: chest(i).y + 34), UIColor(red: 1, green: 0.42, blue: 0.34, alpha: 1), i == 0 ? 26 : 18)
                if i == 0 { shake(8, 0.3); model?.bite(0.07); Sound.hurtHaptic() }
            case .burn(let i, let n): number("-\(n)", CGPoint(x: chest(i).x, y: chest(i).y + 30), UIColor(red: 1, green: 0.72, blue: 0.25, alpha: 1), i == 0 ? 19 : 14)
            case .dodge:
                word(T("NÉ ĐẸP!", "NICE DODGE!"), CGPoint(x: dolls[0].root.position.x, y: dolls[0].root.position.y + 112), true)
                fx("fx_shine", at: chest(0), z: 230, 0.5, 1.5, 0.45)
            case .opened(let i):
                word(T("HỞ SƯỜN!", "OPEN!"), CGPoint(x: dolls[i].root.position.x, y: dolls[i].root.position.y + dolls[i].tall + 24), true)
                for k in 0..<3 {
                    let n = SKSpriteNode(texture: Art.texture("star_on"))
                    n.size = CGSize(width: 20, height: 20)
                    n.zPosition = 185
                    dolls[i].root.addChild(n)
                    let c = CGPath(ellipseIn: CGRect(x: -26, y: dolls[i].tall - 2, width: 52, height: 18), transform: nil)
                    n.run(.sequence([.wait(forDuration: Double(k) * 0.3), .repeat(.follow(c, asOffset: false, orientToPath: false, duration: 0.9), count: 2), .removeFromParent()]))
                }
            case .burst:
                let p = dolls[0].root.position
                wave(p, UIColor(red: 1, green: 0.5, blue: 0.12, alpha: 1), 250)
                fx("x_flame", at: CGPoint(x: p.x, y: p.y + 40), z: 300, 0.6, 2.6, 0.7)
                word(T("BÙNG LỬA!", "BLAZE!"), CGPoint(x: p.x, y: p.y + 120), true)
                for _ in 0..<16 { ember(CGPoint(x: p.x, y: p.y + 30)) }
                kick = 0.6
                model?.bite(0.12)
                shake(11, 0.4)
            case .ambush(let n):
                if eyes.indices.contains(n) { let e = eyes.remove(at: n); for _ in 0..<3 { puff(e.1.position, z: 206, 1.4) }; e.1.run(.sequence([.group([.scale(to: 1.3, duration: 0.1), .fadeOut(withDuration: 0.2)]), .removeFromParent()])) }
                shake(5, 0.2)
            case .gust: shake(3, 0.4)
            case .brew(let i):
                fx("fx_smoke", at: CGPoint(x: dolls[i].root.position.x, y: dolls[i].root.position.y + 44), z: 210, 0.4, 1, 0.8, rise: 24)
                for (k, u) in g.units.enumerated() where u.side == 1 && u.up && u.walks { icon("heart", over: k) }
            case .horde: shake(5, 0.35)
            case .won:
                for i in 0..<14 { ember(CGPoint(x: fire.position.x + CGFloat(i - 7) * 5, y: fire.position.y + 40)) }
                fx("fx_shine", at: CGPoint(x: fire.position.x, y: fire.position.y + 40), z: 300, 0.6, 3, 0.9)
                shake(5, 0.28)
                for (i, u) in g.units.enumerated() where u.side == 0 && u.up {
                    dolls[i].cheer()
                }
            case .lost: shake(4, 0.25)
            }
        }
    }

    /// Đòn chạm: khựng nhẹ, tia, số sát thương, rung máy.
    private func land(_ i: Int, _ d: CGVector, _ damage: Int, mine: Bool, hero: Bool, strong: Bool, skill: Bool, look: Int) {
        let q = chest(i)
        if !gone.contains(i) { dolls[i].flash(); dolls[i].knock(d, skill ? 1.7 : hero ? 1.2 : 0.7) }
        fx(skill ? "fx_ko" : "fx_impact", at: skill ? q : CGPoint(x: q.x + d.dx * 10, y: q.y), z: 206, 0.4, skill ? 1.15 : hero ? 0.95 : 0.6, skill ? 0.26 : 0.16, angle: skill ? .random(in: -0.4...0.4) : atan2(d.dy, abs(d.dx)) * (d.dx < 0 ? -1 : 1), mirror: !skill && d.dx < 0)
        if look <= -4 { plank(q); Sound.play("wood", volume: 0.5) } else { Sound.play(hero || skill ? "hit" : "bhit", volume: hero || skill ? 0.8 : 0.35) }
        if mine { number("\(damage)", CGPoint(x: q.x, y: q.y + 34), strong || skill ? UIColor(red: 1, green: 0.72, blue: 0.2, alpha: 1) : UIColor(red: 1, green: 0.95, blue: 0.75, alpha: 1), strong || skill ? 25 : hero ? 21 : 17) }
        else if i == 0 { number("-\(damage)", CGPoint(x: q.x, y: q.y + 34), UIColor(red: 1, green: 0.5, blue: 0.42, alpha: 1), 18); shake(1.5, 0.1) }
        if hero || skill { model?.bite(skill ? 0.06 : 0.03); shake(skill ? 5 : 1.8, skill ? 0.22 : 0.12) }
    }

    private func down(_ i: Int) {
        guard let g = game, !gone.contains(i) else { return }
        gone.insert(i)
        let u = g.units[i], d = dolls[i], dir: CGFloat = u.side == 0 ? -1 : 1
        d.refresh(u)
        d.root.zPosition -= 6
        if !u.walks {
            d.body.removeAllActions()
            d.hideBar()
            d.body.texture = Art.texture("rubble")
            d.body.size = CGSize(width: 96, height: 46)
            d.body.colorBlendFactor = 0
            d.body.position = .zero
            fx("fx_planks", at: CGPoint(x: d.root.position.x, y: d.root.position.y + 34), z: 210, 0.5, 1.5, 0.45)
            fx("fx_smoke", at: CGPoint(x: d.root.position.x, y: d.root.position.y + 20), z: 209, 0.5, 1.4, 0.6)
            for _ in 0..<5 { plank(chest(i)) }
            shake(6, 0.28)
            Sound.play("collapse", volume: 0.9)
            return
        }
        d.fall(CGVector(dx: dir, dy: 0), look: u.look)
        let p = d.root.position
        fx("fx_soul", at: CGPoint(x: p.x, y: p.y + 30), z: 230, 0.5, 1.05, 0.9, rise: 46, wait: 0.5)
        for s in [-16, 18] as [CGFloat] { puff(CGPoint(x: p.x + s, y: p.y), z: 205, 0.8) }
        Sound.play("ko", volume: u.side == 0 ? 0.9 : 0.7)
        if i == 0 { Sound.hurtHaptic() }
        // Hạ trưởng trại là khoảnh khắc lớn
        if u.look == -2 { model?.bite(0.22); shake(12, 0.5); kick = 0.7; word(T("HẠ TRƯỞNG TRẠI!", "CAPTAIN DOWN!"), CGPoint(x: p.x, y: p.y + 130), true); fx("fx_ko", at: CGPoint(x: p.x, y: p.y + 50), z: 310, 0.5, 2.2, 0.5) }
    }

    /// Chiêu: mỗi kiểu một dấu hiệu riêng để nhìn là biết.
    private func cast(_ id: Int, _ look: Int) {
        guard let g = game else { return }
        let u = g.units[id], p = dolls[id].root.position, mine = u.side == 0
        fx("fx_shine", at: CGPoint(x: p.x, y: p.y + 42), z: dolls[id].root.zPosition - 0.5, 0.5, 1.9, 0.6)
        word(RaidText.skill(look), CGPoint(x: p.x, y: p.y + dolls[id].tall + 26), mine)
        let pals = g.units.indices.filter { g.units[$0].side == u.side && g.units[$0].up }
        let foes = g.units.indices.filter { g.units[$0].side != u.side && g.units[$0].up && g.units[$0].pos.distance(to: u.pos) < 240 }
        // Chiêu giúp cả đội: món của người đó hiện trên đầu từng người; chiêu khống chế: vòng sóng lan ra
        if [1, 2, 6, 9, 10].contains(look) {
            for i in pals { icon(RaidArt.tool(look), over: i) }
            wave(p, look == 9 ? UIColor(red: 0.4, green: 0.7, blue: 1, alpha: 1) : look == 10 ? UIColor(red: 0.5, green: 0.85, blue: 0.4, alpha: 1) : UIColor(red: 1, green: 0.78, blue: 0.3, alpha: 1), 150)
        } else if [4, 5, 7, 11, 12].contains(look) {
            wave(p, look == 4 ? UIColor(red: 0.45, green: 0.7, blue: 1, alpha: 1) : look == 12 ? UIColor(red: 0.75, green: 0.58, blue: 0.36, alpha: 1) : UIColor(red: 1, green: 0.88, blue: 0.3, alpha: 1), 235)
            for i in foes where look == 4 ? g.units[i].walks : g.units[i].stun > 1 { icon(RaidArt.tool(look), over: i) }
        } else {
            wave(p, UIColor(red: 1, green: 0.55, blue: 0.2, alpha: 1), 120)
        }
        if mine { kick = 0.45; model?.bite(0.08); Sound.midHaptic() }
        shake(3, 0.2)
        Sound.play("skill", volume: mine ? 1 : 0.5)
    }

    // MARK: Hiệu ứng

    private func shake(_ p: CGFloat, _ t: Double) {
        guard !Self.calm else { return }
        if p >= shakePower || shakeLeft <= 0 { shakePower = p; shakeLeft = t }
    }

    private func throwTool(_ name: String, from a: CGPoint, to b: CGPoint, big: Bool) -> Double {
        let n = SKSpriteNode(texture: name.isEmpty ? Art.pellet : Art.texture(name)), t = max(0.09, Double(hypot(b.x - a.x, b.y - a.y)) / (big ? 700 : 620))
        n.setScale(name.isEmpty ? 1 : big ? 0.72 : 0.34)
        n.zPosition = 204
        n.position = a
        world.addChild(n)
        n.run(.sequence([.group([.move(to: b, duration: t), .rotate(byAngle: b.x < a.x ? 8 : -8, duration: t)]), .removeFromParent()]))
        return t
    }

    private func icon(_ name: String, over i: Int) {
        let n = SKSpriteNode(texture: Art.texture(name))
        n.setScale(0.1)
        n.position = CGPoint(x: 0, y: dolls[i].tall + 22)
        n.zPosition = 190
        dolls[i].root.addChild(n)
        n.run(.sequence([.scale(to: 0.55, duration: 0.12), .scale(to: 0.45, duration: 0.08), .wait(forDuration: 0.7), .group([.moveBy(x: 0, y: 12, duration: 0.2), .fadeOut(withDuration: 0.2)]), .removeFromParent()]))
    }

    private func wave(_ p: CGPoint, _ c: UIColor, _ r: CGFloat) {
        for i in 0..<2 {
            let n = SKShapeNode(circleOfRadius: r)
            n.strokeColor = c
            n.fillColor = c.withAlphaComponent(i == 0 ? 0.18 : 0)
            n.lineWidth = 7
            n.position = p
            n.zPosition = 7
            n.setScale(0.15)
            world.addChild(n)
            n.run(.sequence([.wait(forDuration: Double(i) * 0.12), .group([.scale(to: 1, duration: 0.42), .sequence([.wait(forDuration: 0.25), .fadeOut(withDuration: 0.2)])]), .removeFromParent()]))
        }
    }

    private func puff(_ p: CGPoint, z: CGFloat, _ s: CGFloat) {
        let n = SKSpriteNode(texture: Art.dust)
        n.position = p
        n.zPosition = z
        n.setScale(s * 0.4)
        world.addChild(n)
        n.run(.sequence([.group([.scale(to: s, duration: 0.18), .moveBy(x: .random(in: -9...9), y: 7, duration: 0.4), .sequence([.wait(forDuration: 0.16), .fadeOut(withDuration: 0.24)])]), .removeFromParent()]))
    }

    private func toss(_ n: SKSpriteNode, _ p: CGPoint, _ wide: CGFloat, _ up: CGFloat) {
        n.position = p
        n.zPosition = 240
        world.addChild(n)
        let a = SKAction.moveBy(x: 0, y: up, duration: 0.2), b = SKAction.moveBy(x: 0, y: -up - 24, duration: 0.3), x = CGFloat.random(in: -wide...wide)
        a.timingMode = .easeOut
        b.timingMode = .easeIn
        n.run(.sequence([.group([.moveBy(x: x, y: 0, duration: 0.5), .sequence([a, b]), .rotate(byAngle: x > 0 ? -7 : 7, duration: 0.5)]), .fadeOut(withDuration: 0.2), .removeFromParent()]))
    }
    private func plank(_ p: CGPoint) { let n = SKSpriteNode(texture: Art.plank); n.setScale(.random(in: 0.4...0.7)); toss(n, p, 40, .random(in: 16...40)) }
    private func ember(_ p: CGPoint) { let n = SKSpriteNode(texture: Art.pellet); n.setScale(.random(in: 0.4...0.8)); toss(n, p, 80, .random(in: 40...90)) }

    private func fx(_ name: String, at p: CGPoint, z: CGFloat, _ a: CGFloat, _ b: CGFloat, _ life: Double, angle: CGFloat = 0, mirror: Bool = false, rise: CGFloat = 0, wait: Double = 0) {
        let n = SKSpriteNode(texture: Art.texture(name)), s: CGFloat = mirror ? -1 : 1
        n.position = p
        n.zPosition = z
        n.zRotation = angle
        n.xScale = a * s
        n.yScale = a
        n.alpha = 0
        world.addChild(n)
        let pop = SKAction.group([.scaleX(to: b * s, duration: life * 0.35), .scaleY(to: b, duration: life * 0.35)])
        pop.timingMode = .easeOut
        n.run(.sequence([.wait(forDuration: wait), .fadeAlpha(to: 1, duration: 0.001), .group([pop, .moveBy(x: 0, y: rise, duration: life), .sequence([.wait(forDuration: life * 0.5), .fadeOut(withDuration: life * 0.5)])]), .removeFromParent()]))
    }

    private func label(_ t: String, _ s: CGFloat, _ c: UIColor) -> SKLabelNode {
        let l = SKLabelNode()
        l.attributedText = NSAttributedString(string: t, attributes: [.font: UIFont(name: "Baloo2-ExtraBold", size: s) ?? .boldSystemFont(ofSize: s), .foregroundColor: c, .strokeColor: Art.ink, .strokeWidth: -9])
        return l
    }
    private func number(_ t: String, _ p: CGPoint, _ c: UIColor, _ s: CGFloat) {
        let l = label(t, s, c)
        l.position = CGPoint(x: p.x + .random(in: -14...14), y: p.y)
        l.zPosition = 390
        l.setScale(0.5)
        world.addChild(l)
        l.run(.sequence([.group([.moveBy(x: 0, y: 26, duration: 0.5), .sequence([.scale(to: 1.2, duration: 0.09), .scale(to: 1, duration: 0.1)]), .sequence([.wait(forDuration: 0.3), .fadeOut(withDuration: 0.2)])]), .removeFromParent()]))
    }
    private func word(_ t: String, _ p: CGPoint, _ mine: Bool) {
        let l = label(t, 21, mine ? UIColor(red: 1, green: 0.86, blue: 0.4, alpha: 1) : UIColor(red: 1, green: 0.6, blue: 0.52, alpha: 1))
        l.position = CGPoint(x: min(max(p.x, 70), 320), y: p.y)
        l.zPosition = 410
        l.setScale(0.4)
        world.addChild(l)
        l.run(.sequence([.scale(to: 1.15, duration: 0.1), .scale(to: 1, duration: 0.08), .wait(forDuration: 0.7), .group([.moveBy(x: 0, y: 18, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
    }

    // MARK: Chạm

    private func go(_ t: UITouch) {
        let p = t.location(in: world), v = Vec(x: Double(p.x), y: Double(-p.y))
        guard model?.lead(v) == true, let g = game else { return }
        mark.removeAllActions()
        mark.isHidden = false
        mark.position = at(Vec(x: min(370, max(20, v.x)), y: min(810, max(60, v.y))))
        mark.setScale(1.4)
        mark.run(.scale(to: 1, duration: 0.15))
        _ = g
    }
    /// Chạm rồi kéo: cần điều khiển hiện ngay dưới ngón tay. Chạm nhẹ: đi tới đó. Vuốt nhanh: lăn né.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard finger == nil, let t = touches.first else { return }
        finger = t
        start = t.location(in: self)
        trail = [(start, t.timestamp)]
        steering = false
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = finger, touches.contains(t) else { return }
        let p = t.location(in: self), dx = p.x - start.x, dy = p.y - start.y, l = hypot(dx, dy)
        trail.append((p, t.timestamp))
        if trail.count > 12 { trail.removeFirst() }
        guard l > 9 else { if steering { model?.steer(Vec(x: 0, y: 0)) }; return }
        steering = true
        let k = min(1, l / 42) / l
        model?.steer(Vec(x: Double(dx * k), y: Double(-dy * k)))
        // Ngón tay đi xa thì cần chạy theo, đổi hướng luôn nhạy
        if l > 62 { start = CGPoint(x: p.x - dx / l * 62, y: p.y - dy / l * 62) }
        pad.isHidden = false
        knob.isHidden = false
        pad.position = start
        knob.position = CGPoint(x: start.x + dx * k * 40, y: start.y + dy * k * 40)
        mark.isHidden = true
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = finger, touches.contains(t) else { return }
        // Xét 0,12 giây cuối trước khi nhấc: đang giữ cần mà vuốt mạnh cũng lăn được
        let p = t.location(in: self), q = trail.first { t.timestamp - $0.1 <= 0.12 }?.0 ?? p, dx = p.x - q.x, dy = p.y - q.y
        model?.steer(nil)
        if hypot(dx, dy) > 42 { model?.roll(Vec(x: Double(dx), y: Double(-dy))) } else if !steering { go(t) }
        lift()
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { model?.steer(nil); lift() }
    private func lift() { finger = nil; steering = false; pad.isHidden = true; knob.isHidden = true }
}
