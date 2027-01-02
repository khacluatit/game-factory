import SpriteKit
import UIKit

/// Xe và lính vẽ bằng mã theo nét sổ tay, dùng tạm tới khi có tranh.
enum SiegeArt {
    private static var cache: [String: SKTexture] = [:]
    private static func draw(_ name: String, _ w: CGFloat, _ h: CGFloat, _ body: (CGContext) -> Void) -> SKTexture {
        if let t = cache[name] { return t }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 3
        let t = SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { body($0.cgContext) })
        cache[name] = t
        return t
    }
    private static func box(_ r: CGRect, _ c: CGFloat, _ fill: UIColor, line: CGFloat = 2.6) {
        let p = UIBezierPath(roundedRect: r, cornerRadius: c)
        fill.setFill(); p.fill()
        Art.ink.setStroke(); p.lineWidth = line; p.stroke()
    }
    private static func hatch(_ r: CGRect, _ c: CGContext) {
        c.saveGState()
        c.clip(to: r)
        UIColor.white.withAlphaComponent(0.3).setStroke()
        for x in stride(from: r.minX - r.height, to: r.maxX, by: 5) {
            let l = UIBezierPath()
            l.move(to: CGPoint(x: x, y: r.maxY)); l.addLine(to: CGPoint(x: x + r.height, y: r.minY)); l.lineWidth = 1.2; l.stroke()
        }
        c.restoreGState()
    }
    static func tint(_ a: Arm) -> UIColor {
        [UIColor(red: 0.88, green: 0.36, blue: 0.24, alpha: 1), UIColor(red: 0.26, green: 0.55, blue: 0.84, alpha: 1), UIColor(red: 0.42, green: 0.68, blue: 0.28, alpha: 1)][a.rawValue]
    }
    /// Xe nhìn từ trên, đầu xe hướng lên. Thùng sau chở bếp lửa.
    static func truck(_ a: Arm) -> SKTexture {
        draw("truck\(a.rawValue)", 44, 66) { c in
            let paint = tint(a)
            for (x, y) in [(2.0, 10.0), (34, 10), (2, 42), (34, 42)] as [(CGFloat, CGFloat)] { box(CGRect(x: x, y: y, width: 8, height: 14), 3, UIColor(white: 0.25, alpha: 1), line: 1.6) }
            box(CGRect(x: 7, y: 3, width: 30, height: 60), 7, paint)
            hatch(CGRect(x: 9, y: 5, width: 26, height: 56), c)
            box(CGRect(x: 10, y: 15, width: 24, height: 9), 3, UIColor(red: 0.72, green: 0.9, blue: 0.97, alpha: 1), line: 2)
            box(CGRect(x: 10, y: 30, width: 24, height: 29), 3, UIColor(red: 0.56, green: 0.4, blue: 0.27, alpha: 1), line: 2)
            // Bếp lửa trên thùng
            let pot = UIBezierPath(ovalIn: CGRect(x: 13, y: 35, width: 18, height: 18))
            UIColor(white: 0.35, alpha: 1).setFill(); pot.fill(); Art.ink.setStroke(); pot.lineWidth = 2; pot.stroke()
            UIColor(red: 1, green: 0.62, blue: 0.16, alpha: 1).setFill(); UIBezierPath(ovalIn: CGRect(x: 16, y: 38, width: 12, height: 12)).fill()
            UIColor(red: 1, green: 0.88, blue: 0.4, alpha: 1).setFill(); UIBezierPath(ovalIn: CGRect(x: 19, y: 41, width: 6, height: 6)).fill()
            UIColor(red: 1, green: 0.93, blue: 0.6, alpha: 1).setFill()
            for x in [10, 28] as [CGFloat] { UIBezierPath(ovalIn: CGRect(x: x, y: 4, width: 6, height: 5)).fill() }
        }
    }
    /// Lính nhỏ: nhìn đồ cầm tay là biết binh chủng.
    static func unit(_ a: Arm, foe: Bool) -> SKTexture {
        draw("unit\(a.rawValue)\(foe)", 34, 38) { _ in
            let skin = UIColor(red: 0.98, green: 0.82, blue: 0.64, alpha: 1), cloth = foe ? UIColor(red: 0.55, green: 0.36, blue: 0.62, alpha: 1) : tint(a)
            if a == .bike {
                for x in [3, 20] as [CGFloat] { let w = UIBezierPath(ovalIn: CGRect(x: x, y: 24, width: 11, height: 11)); UIColor(white: 0.9, alpha: 1).setFill(); w.fill(); Art.ink.setStroke(); w.lineWidth = 2.4; w.stroke() }
                let f = UIBezierPath(); f.move(to: CGPoint(x: 9, y: 29)); f.addLine(to: CGPoint(x: 15, y: 23)); f.addLine(to: CGPoint(x: 25, y: 29)); f.lineWidth = 2.6; f.stroke()
            } else {
                box(CGRect(x: 11, y: 28, width: 5, height: 8), 2, UIColor(red: 0.36, green: 0.3, blue: 0.27, alpha: 1), line: 1.6)
                box(CGRect(x: 18, y: 28, width: 5, height: 8), 2, UIColor(red: 0.36, green: 0.3, blue: 0.27, alpha: 1), line: 1.6)
            }
            box(CGRect(x: 10, y: 17, width: 14, height: 13), 4, cloth, line: 2)
            box(CGRect(x: 9, y: 4, width: 16, height: 15), 7, skin, line: 2)
            Art.ink.setFill()
            for x in [14, 20] as [CGFloat] { UIBezierPath(ovalIn: CGRect(x: x - 1, y: 11, width: 2.6, height: 3.2)).fill() }
            switch a {
            case .pot:
                box(CGRect(x: 7, y: 1, width: 20, height: 8), 3, UIColor(white: 0.72, alpha: 1), line: 2)
                let s = UIBezierPath(ovalIn: CGRect(x: 20, y: 16, width: 13, height: 15)); UIColor(white: 0.8, alpha: 1).setFill(); s.fill(); Art.ink.setStroke(); s.lineWidth = 2; s.stroke()
            case .bike:
                box(CGRect(x: 8, y: 1, width: 18, height: 7), 4, cloth, line: 2)
            case .sling:
                box(CGRect(x: 8, y: 2, width: 18, height: 5), 2, cloth, line: 1.8)
                let y = UIBezierPath(); y.move(to: CGPoint(x: 29, y: 30)); y.addLine(to: CGPoint(x: 29, y: 21)); y.addLine(to: CGPoint(x: 25, y: 14)); y.move(to: CGPoint(x: 29, y: 21)); y.addLine(to: CGPoint(x: 33, y: 14)); y.lineWidth = 2.8; y.lineCapStyle = .round
                UIColor(red: 0.5, green: 0.32, blue: 0.18, alpha: 1).setStroke(); y.stroke()
            }
        }
    }
    /// Vòm khiên vàng trên trại đang nghỉ.
    static var dome: SKTexture {
        draw("dome", 120, 100) { c in
            let p = UIBezierPath(ovalIn: CGRect(x: 4, y: 4, width: 112, height: 92))
            UIColor(red: 1, green: 0.86, blue: 0.4, alpha: 0.2).setFill(); p.fill()
            UIColor(red: 1, green: 0.84, blue: 0.35, alpha: 0.9).setStroke(); p.lineWidth = 3; p.stroke()
            let s = UIBezierPath(arcCenter: CGPoint(x: 60, y: 50), radius: 44, startAngle: .pi * 1.1, endAngle: .pi * 1.45, clockwise: true)
            UIColor.white.withAlphaComponent(0.7).setStroke(); s.lineWidth = 4; s.lineCapStyle = .round; s.stroke()
        }
    }
}

/// Bản đồ đánh căn cứ: xe ra vào, hai bên giáp mặt trước trại, trại cháy dần. Chỉ vẽ và báo chạm.
final class SiegeScene: SKScene {
    weak var model: SiegeModel?
    var war: SiegeWar?
    var inset = (top: CGFloat(150), bottom: CGFloat(190))

    private let world = SKNode()
    private let home = SKNode(), foe = SKNode(), blaze = SKNode()
    private let holdBar = SKSpriteNode(color: UIColor(red: 0.42, green: 0.78, blue: 0.28, alpha: 1), size: CGSize(width: 92, height: 9))
    private var flames: [SKSpriteNode] = []
    private var trucks: [SKNode] = [], counts: [SKLabelNode] = [], roads: [SKShapeNode] = []
    private var mine: [SKSpriteNode] = [], theirs: [SKSpriteNode] = []
    private var spot = SKShapeNode(circleOfRadius: 30)
    /// Vùng đỏ báo đòn lớn: mở từ trại địch xuống chỗ quân mình đang đứng.
    private let omen = SKShapeNode()
    private var shown = [-1, -1, -1]
    private var clock = 0.0, lastTime = 0.0, smokeWait = 0.0, lastHold = 1.0
    private var shakeLeft = 0.0, shakePower: CGFloat = 0
    private var others: [Vec] = []
    private static let calm = UIAccessibility.isReduceMotionEnabled

    static func make() -> SiegeScene { let s = SiegeScene(size: CGSize(width: 390, height: 844)); s.scaleMode = .resizeFill; s.anchorPoint = .zero; s.backgroundColor = UIColor(red: 0.86, green: 0.68, blue: 0.43, alpha: 1); return s }

    private var unit: CGFloat { min(size.width / 390, size.height / 800) }
    /// Luật dùng y từ 100 tới 720; ép vào khoảng trống giữa bảng trên và hàng nút dưới.
    private func at(_ v: Vec) -> CGPoint {
        let room = max(100, size.height - inset.top - inset.bottom)
        return CGPoint(x: CGFloat(v.x) * size.width / 390, y: size.height - inset.top - CGFloat((v.y - 100) / 620) * room)
    }
    private func vec(_ p: CGPoint) -> Vec {
        let room = max(100, size.height - inset.top - inset.bottom)
        return Vec(x: Double(p.x / size.width * 390), y: 100 + Double((size.height - inset.top - p.y) / room) * 620)
    }

    /// Chỉ lấy ngọn lửa, bỏ vòng đá của bếp.
    private static var tongues: [Int: SKTexture] = [:]
    private static func flame(_ i: Int) -> SKTexture {
        if let t = tongues[i] { return t }
        let t = SKTexture(rect: CGRect(x: 0.12, y: 0.46, width: 0.72, height: 0.54), in: Art.texture("fire_burn\(i)"))
        tongues[i] = t
        return t
    }

    private func label(_ t: String, _ s: CGFloat, _ c: UIColor = .white) -> SKLabelNode {
        let l = SKLabelNode()
        write(l, t, s, c)
        l.verticalAlignmentMode = .center
        return l
    }
    private func write(_ l: SKLabelNode, _ t: String, _ s: CGFloat, _ c: UIColor = .white) {
        l.attributedText = NSAttributedString(string: t, attributes: [.font: UIFont(name: "Baloo2-ExtraBold", size: s) ?? .boldSystemFont(ofSize: s), .foregroundColor: c])
        let under: SKLabelNode
        if let u = l.childNode(withName: "under") as? SKLabelNode { under = u } else {
            under = SKLabelNode(); under.name = "under"; under.verticalAlignmentMode = .center; under.zPosition = -0.05; l.addChild(under)
        }
        under.attributedText = NSAttributedString(string: t, attributes: [.font: UIFont(name: "Baloo2-ExtraBold", size: s) ?? .boldSystemFont(ofSize: s), .foregroundColor: Art.ink, .strokeColor: Art.ink, .strokeWidth: -26])
    }
    private func art(_ n: String, _ wide: CGFloat, foot: CGFloat = 0.1) -> SKSpriteNode {
        let s = SKSpriteNode(texture: Art.texture(n)), o = s.size
        s.size = CGSize(width: wide, height: wide * o.height / max(1, o.width))
        s.anchorPoint = CGPoint(x: 0.5, y: foot)
        return s
    }

    override func didMove(to view: SKView) {
        guard trucks.isEmpty, let w = war, let m = model else { return }
        Art.preload()
        addChild(world)
        for x in 0..<3 { for y in 0..<6 {
            let g = SKSpriteNode(texture: Art.texture("g_sand"), size: CGSize(width: 260, height: 260))
            g.position = CGPoint(x: CGFloat(x) * 259, y: CGFloat(y) * 259)
            g.zPosition = -20
            g.color = UIColor(red: 0.88, green: 0.6, blue: 0.34, alpha: 1)
            g.colorBlendFactor = 0.42
            world.addChild(g)
        } }
        // Trại máy khác quanh đó: cho bản đồ có người, không đánh được trong bản thử
        let near: [(Double, Double, String, Int, Bool)] = [(62, 165, "c_wood", 6, true), (330, 160, "c_kitchen", 8, false), (58, 395, "c_shop", 5, false), (334, 400, "c_tent", 4, true), (58, 590, "c_iron", 3, false), (334, 610, "c_wood", 7, false)]
        for n in near {
            let r = SKNode(), b = art(n.2, 58)
            r.addChild(b)
            b.color = UIColor(red: 0.45, green: 0.35, blue: 0.3, alpha: 1)
            b.colorBlendFactor = 0.2
            if n.4 { let d = SKSpriteNode(texture: SiegeArt.dome, size: CGSize(width: 84, height: 70)); d.position = CGPoint(x: 0, y: 22); d.zPosition = 0.5; r.addChild(d) }
            let l = label("\(n.3)", 12)
            l.position = CGPoint(x: 0, y: -10)
            r.addChild(l)
            r.name = "other"
            world.addChild(r)
            others.append(Vec(x: n.0, y: n.1))
            extra.append((r, Vec(x: n.0, y: n.1)))
        }
        for (n, x, y, s) in [("w_bus", 196.0, 470.0, 40.0), ("w_sign", 128, 300, 24), ("w_stump", 268, 520, 24), ("w_tires", 120, 690, 26), ("w_thorn", 262, 290, 24)] as [(String, Double, Double, CGFloat)] {
            let r = SKNode(), b = art(n, s)
            r.addChild(b); b.alpha = 0.9
            world.addChild(r)
            extra.append((r, Vec(x: x, y: y)))
        }
        // Lối mòn nối hai trại và vài vạt đất sậm, cho bản đồ đỡ trống
        for (x, y, w, h, a) in [(195.0, 420.0, 54.0, 470.0, 0.16), (80, 250, 120, 70, 0.1), (320, 300, 130, 80, 0.1), (90, 500, 130, 80, 0.1), (310, 520, 120, 70, 0.1)] as [(Double, Double, CGFloat, CGFloat, CGFloat)] {
            let r = SKNode(), e = SKShapeNode(ellipseOf: CGSize(width: w, height: h))
            e.fillColor = UIColor(red: 0.5, green: 0.3, blue: 0.14, alpha: 1); e.strokeColor = .clear; e.alpha = a
            r.addChild(e); ground.append((r, Vec(x: x, y: y))); world.addChild(r)
        }
        for (x, y, s) in [(20.0, 300.0, 40.0), (370, 270, 44), (18, 480, 46), (376, 500, 40), (100, 455, 30), (20, 700, 44), (372, 705, 42), (300, 690, 32), (112, 130, 30)] as [(Double, Double, CGFloat)] {
            let r = SKNode(); r.addChild(art("tree", s)); world.addChild(r); extra.append((r, Vec(x: x, y: y)))
        }
        // Trại mình
        home.addChild(art("c_fire", 72))
        let hl = label(T("Trại của bạn", "Your camp"), 13, UIColor(red: 0.8, green: 1, blue: 0.6, alpha: 1))
        hl.position = CGPoint(x: 0, y: -14)
        home.addChild(hl)
        world.addChild(home)
        // Trại địch: Xưởng ở giữa, hai Tháp hai bên
        for (n, x, y, s) in [("tower", -42.0, 4.0, 46.0), ("tower", 42, 4, 46), ("c_iron", 0, -4, 92), ("fence", -38, -16, 44), ("fence", 38, -16, 44)] as [(String, CGFloat, CGFloat, CGFloat)] {
            let b = art(n, s)
            b.position = CGPoint(x: x, y: y)
            b.zPosition = -y / 20
            foe.addChild(b)
        }
        foe.addChild(blaze)
        blaze.zPosition = 3
        for (x, y) in [(-26.0, 20.0), (20, 30), (0, 8), (-44, 30), (42, 26)] as [(CGFloat, CGFloat)] {
            let f = SKSpriteNode(texture: Self.flame(1), size: CGSize(width: 26, height: 30))
            f.anchorPoint = CGPoint(x: 0.5, y: 0.1)
            f.position = CGPoint(x: x, y: y)
            f.alpha = 0
            flames.append(f)
            blaze.addChild(f)
        }
        let back = SKSpriteNode(color: Art.ink, size: CGSize(width: 97, height: 14)), pale = SKSpriteNode(color: UIColor(white: 0.95, alpha: 1), size: CGSize(width: 92, height: 9))
        for (i, n) in [back, pale, holdBar].enumerated() { n.position = CGPoint(x: n === holdBar ? -46 : 0, y: -28); n.zPosition = 5 + CGFloat(i) * 0.1; foe.addChild(n) }
        holdBar.anchorPoint = CGPoint(x: 0, y: 0.5)
        let fl = label(T("Trại \(m.name) · máy", "\(m.name) · computer"), 13, UIColor(red: 1, green: 0.78, blue: 0.7, alpha: 1))
        fl.position = CGPoint(x: 0, y: -44)
        fl.zPosition = 5
        foe.addChild(fl)
        world.addChild(foe)
        spot.strokeColor = UIColor(red: 1, green: 0.95, blue: 0.6, alpha: 1)
        spot.fillColor = UIColor(red: 1, green: 0.9, blue: 0.4, alpha: 0.25)
        spot.lineWidth = 3
        spot.isHidden = true
        spot.zPosition = 4
        world.addChild(spot)
        let cone = CGMutablePath()
        cone.move(to: CGPoint(x: -26, y: -52)); cone.addLine(to: CGPoint(x: 26, y: -52)); cone.addLine(to: CGPoint(x: 96, y: -158))
        cone.addQuadCurve(to: CGPoint(x: -96, y: -158), control: CGPoint(x: 0, y: -196)); cone.closeSubpath()
        omen.path = cone
        omen.fillColor = UIColor(red: 0.92, green: 0.2, blue: 0.16, alpha: 1)
        omen.strokeColor = UIColor(red: 0.7, green: 0.08, blue: 0.08, alpha: 1)
        omen.lineWidth = 3
        omen.zPosition = 24
        omen.isHidden = true
        world.addChild(omen)
        for (i, c) in w.convoys.enumerated() {
            let road = SKShapeNode()
            road.strokeColor = SiegeArt.tint(c.arm)
            road.lineWidth = 3
            road.zPosition = 1
            road.isHidden = true
            roads.append(road)
            world.addChild(road)
            let r = SKNode(), t = SKSpriteNode(texture: SiegeArt.truck(c.arm), size: CGSize(width: 32, height: 48))
            t.name = "car"
            r.addChild(t)
            let face = SKShapeNode(circleOfRadius: 13)
            face.fillColor = UIColor(red: 1, green: 0.96, blue: 0.84, alpha: 1)
            face.strokeColor = SiegeArt.tint(c.arm)
            face.lineWidth = 3
            face.position = CGPoint(x: 0, y: 38)
            let p = SKSpriteNode(texture: Art.texture(RaidArt.person(c.lead)))
            let k = 22 / max(p.size.width, p.size.height)
            p.setScale(k)
            face.addChild(p)
            r.addChild(face)
            let n = label("", 13)
            n.position = CGPoint(x: 0, y: -32)
            r.addChild(n)
            counts.append(n)
            r.zPosition = 60 + CGFloat(i)
            r.isHidden = true
            trucks.append(r)
            world.addChild(r)
        }
        for i in 0..<15 {
            let a = SKSpriteNode(), b = SKSpriteNode()
            for (n, arr) in [(a, 0), (b, 1)] { n.size = CGSize(width: 21, height: 23.5); n.isHidden = true; n.zPosition = 40 + CGFloat(i % 3); world.addChild(n); if arr == 0 { mine.append(n) } else { theirs.append(n) } }
        }
        layout()
    }
    private var extra: [(SKNode, Vec)] = [], ground: [(SKNode, Vec)] = []

    override func didChangeSize(_ old: CGSize) { super.didChangeSize(old); if !trucks.isEmpty { layout() } }
    func layout() {
        guard let w = war else { return }
        for (n, v) in extra { n.position = at(v); n.setScale(unit); n.zPosition = 10 + CGFloat(v.y) / 40 }
        for (n, v) in ground { n.position = at(v); n.setScale(unit); n.zPosition = -10 }
        foe.position = at(w.foeSpot); foe.setScale(unit); foe.zPosition = 30
        home.position = at(w.home); home.setScale(unit); home.zPosition = 32
    }

    override func update(_ now: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(now - lastTime, 0.1)
        lastTime = now
        guard let m = model, m.scene === self, !trucks.isEmpty else { return }
        if world.isPaused != m.paused { world.isPaused = m.paused }
        m.tick(dt)
        if !m.paused { draw(dt) }
    }

    /// Chỗ đội đang đánh đứng: ngay dưới trại địch.
    private func ring(_ i: Int) -> CGPoint {
        let c = foe.position, u = unit
        return CGPoint(x: c.x + [-84, 0, 84][i % 3] * u, y: c.y - 168 * u)
    }

    private func draw(_ dt: Double) {
        guard let w = war else { return }
        clock += dt
        let u = unit
        for (i, c) in w.convoys.enumerated() {
            let t = trucks[i], a = home.position, b = ring(i)
            let p = CGFloat(c.part)
            var heading: CGFloat?
            t.isHidden = c.phase == .home
            roads[i].isHidden = !(c.phase == .going || c.phase == .back)
            switch c.phase {
            case .home: continue
            case .going: t.position = CGPoint(x: a.x + (b.x - a.x) * p, y: a.y + (b.y - a.y) * p); heading = atan2(b.y - a.y, b.x - a.x) - .pi / 2
            case .waiting: t.position = b; heading = 0
            case .fighting: t.position = b; heading = 0
            case .back: t.position = CGPoint(x: b.x + (a.x - b.x) * p, y: b.y + (a.y - b.y) * p); heading = atan2(a.y - b.y, a.x - b.x) - .pi / 2
            }
            t.setScale(u)
            if let car = t.childNode(withName: "car") {
                if let h = heading { car.zRotation = h + (c.phase == .going || c.phase == .back ? CGFloat(sin(clock * 22)) * 0.03 : 0) }
            }
            if c.phase == .going || c.phase == .back {
                let path = CGMutablePath(); path.move(to: a); path.addLine(to: b)
                roads[i].path = path.copy(dashingWithPhase: CGFloat(clock * (c.phase == .going ? -26 : 26)), lengths: [9, 8])
                roads[i].alpha = 0.75
                if Int(clock * 9) != Int((clock - dt) * 9) { dust(CGPoint(x: t.position.x, y: t.position.y - 14 * u)) }
            }
            let n = Int((w.front == i ? w.trip?.mine.count ?? c.aboard : c.aboard).rounded())
            if shown[i] != n { shown[i] = n; write(counts[i], "\(n)", 13) }
        }
        crowd(w, u)
        if let t = w.trip, t.exit, w.result == nil {
            omen.isHidden = false
            omen.position = foe.position
            omen.setScale(u)
            let near = CGFloat(SiegeRule.foeFlare - t.beat % 10)
            omen.alpha = (0.62 - near * 0.11) * (Self.calm ? 1 : 0.85 + 0.15 * CGFloat(sin(clock * 14)))
        } else if !omen.isHidden { omen.isHidden = true }
        // Trại địch cháy theo phần quân đã mất
        let hold = w.hold
        holdBar.xScale = CGFloat(hold)
        holdBar.color = hold > 0.5 ? UIColor(red: 0.42, green: 0.78, blue: 0.28, alpha: 1) : hold > 0.25 ? UIColor(red: 1, green: 0.7, blue: 0.2, alpha: 1) : UIColor(red: 0.88, green: 0.28, blue: 0.2, alpha: 1)
        for (i, f) in flames.enumerated() {
            let on = CGFloat(min(1, max(0, (1 - hold) * 6 - Double(i))))
            f.alpha = on
            f.texture = Self.flame((Int(clock * 8) + i) % 4 + 1)
            f.setScale((0.6 + 0.6 * on) * (1 + 0.05 * CGFloat(sin(clock * 11 + Double(i)))))
        }
        smokeWait -= dt
        if hold < 0.85, smokeWait <= 0 { smokeWait = 0.5; smoke(CGPoint(x: foe.position.x + .random(in: -24...24) * u, y: foe.position.y + 50 * u)) }
        if shakeLeft > 0 {
            shakeLeft -= dt
            let p = shakePower * CGFloat(max(0, shakeLeft / 0.3))
            world.position = shakeLeft > 0 ? CGPoint(x: .random(in: -p...p), y: .random(in: -p...p)) : .zero
        }
    }

    /// Mỗi hình nhỏ đại diện khoảng 20 lính: số hình còn lại theo đúng số lính còn lại.
    private func crowd(_ w: SiegeWar, _ u: CGFloat) {
        guard let t = w.trip else { for n in mine + theirs where !n.isHidden { n.isHidden = true }; return }
        let c = foe.position
        for (k, set) in [mine, theirs].enumerated() {
            let troop = k == 0 ? t.mine : t.foe, tex = SiegeArt.unit(troop.arm, foe: k == 1)
            let show = troop.count > 1 ? max(1, Int((troop.count / 20).rounded(.up))) : 0
            for (i, n) in set.enumerated() {
                let on = i < min(set.count, show)
                if n.isHidden == on { n.isHidden = !on; if !on { puff(n.position) } }
                guard on else { continue }
                if n.texture !== tex { n.texture = tex }
                let col = CGFloat(i % 5 - 2), row = CGFloat(i / 5), beat = CGFloat(sin(clock * 8 + Double(i) * 1.7))
                let y: CGFloat = k == 0 ? -104 - row * 17 - max(0, beat) * -7 : -74 + row * 15 - max(0, beat) * 7
                n.position = CGPoint(x: c.x + (col * 23 + (Int(row) % 2 == 0 ? 0 : 9)) * u, y: c.y + y * u)
                n.zPosition = 45 - y / 50
                n.setScale(u)
                n.xScale = k == 0 ? u : -u
                n.zRotation = beat * 0.1
            }
        }
    }

    // MARK: Sự kiện

    func apply(_ events: [WarEvent]) {
        guard !trucks.isEmpty else { return }
        let u = unit, c = foe.position, line = CGPoint(x: c.x, y: c.y - 88 * u)
        for e in events {
            switch e {
            case .set: Sound.play("run_steps", volume: 0.6)
            case .arrived(let i): pop(ring(i))
            case .home: pop(home.position)
            case .moved: home.run(.sequence([.scale(to: 0.1, duration: 0.18), .run { [weak self] in self?.layout(); self?.home.setScale(0.1) }, .scale(to: unit, duration: 0.25)]))
            case .aid(let n): number("+\(n)", CGPoint(x: home.position.x, y: home.position.y + 60 * u), 17, UIColor(red: 0.6, green: 1, blue: 0.5, alpha: 1))
            case .beat(_, let b):
                switch b {
                case .clash(let a, let b):
                    for _ in 0..<2 { fx("fx_impact", CGPoint(x: line.x + .random(in: -48...48) * u, y: line.y + .random(in: -8...8) * u), 0.3, 0.55, 0.16) }
                    number("-\(b)", CGPoint(x: line.x + .random(in: -40...40) * u, y: line.y + 30 * u), 15, UIColor(red: 1, green: 0.94, blue: 0.7, alpha: 1))
                    if a > 0 { number("-\(a)", CGPoint(x: line.x + .random(in: -40...40) * u, y: line.y - 50 * u), 13, UIColor(red: 1, green: 0.55, blue: 0.45, alpha: 1)) }
                    Sound.play("bhit", volume: 0.35)
                case .flare(let n):
                    wave(CGPoint(x: line.x, y: line.y - 20 * u), UIColor(red: 1, green: 0.68, blue: 0.2, alpha: 1))
                    fx("fx_shine", line, 0.6, 2.2, 0.6)
                    for k in 0..<3 { fx("fx_ko", CGPoint(x: line.x + CGFloat(k - 1) * 44 * u, y: line.y + 24 * u), 0.4, 1, 0.35, wait: Double(k) * 0.08) }
                    number("-\(n)", CGPoint(x: line.x, y: line.y + 52 * u), 30, UIColor(red: 1, green: 0.75, blue: 0.2, alpha: 1))
                    shake(6, 0.3); Sound.play("skill"); Sound.midHaptic()
                case .foeFlare(let n):
                    wave(line, UIColor(red: 0.9, green: 0.25, blue: 0.3, alpha: 1))
                    for k in 0..<3 { fx("fx_ko", CGPoint(x: line.x + CGFloat(k - 1) * 44 * u, y: line.y - 34 * u), 0.4, 0.9, 0.35, wait: Double(k) * 0.08) }
                    number("-\(n)", CGPoint(x: line.x, y: line.y - 70 * u), 26, UIColor(red: 1, green: 0.42, blue: 0.36, alpha: 1))
                    shake(7, 0.35); Sound.play("bossslam"); Sound.hurtHaptic()
                case .shot(let n, let sharp):
                    fx("fx_smoke", CGPoint(x: line.x, y: line.y - 60 * u), 0.3, 1, 0.5)
                    fx("fx_ko", CGPoint(x: line.x, y: line.y + 26 * u), 0.5, sharp ? 2.1 : 1.4, 0.4)
                    number(sharp ? T("Trúng hở sườn! -\(n)", "Flank hit! -\(n)") : "-\(n)", CGPoint(x: line.x, y: line.y + 62 * u), sharp ? 25 : 22, UIColor(red: 1, green: 0.86, blue: 0.35, alpha: 1))
                    shake(sharp ? 8 : 5, 0.3); Sound.play("shot"); Sound.play("fire_burst", volume: 0.7); Sound.midHaptic()
                case .fell: fx("fx_planks", CGPoint(x: c.x, y: c.y + 10 * u), 0.5, 1.6, 0.5); shake(6, 0.3); Sound.play("collapse")
                case .fallen: for _ in 0..<12 { spark(CGPoint(x: c.x, y: c.y + 20 * u)) }; fx("fx_shine", CGPoint(x: c.x, y: c.y + 20 * u), 0.6, 2.8, 0.9)
                case .routed: Sound.play("ko")
                case .left: break
                }
            case .won, .lost: break
            }
        }
    }

    private func shake(_ p: CGFloat, _ t: Double) { guard !Self.calm else { return }; if p >= shakePower || shakeLeft <= 0 { shakePower = p; shakeLeft = t } }
    private func fx(_ name: String, _ p: CGPoint, _ a: CGFloat, _ b: CGFloat, _ life: Double, wait: Double = 0) {
        let n = SKSpriteNode(texture: Art.texture(name))
        n.position = p
        n.zPosition = 100
        n.setScale(a * unit)
        n.alpha = 0
        n.zRotation = name == "fx_impact" ? .random(in: 0...6) : 0
        world.addChild(n)
        n.run(.sequence([.wait(forDuration: wait), .fadeAlpha(to: 1, duration: 0.001), .group([.scale(to: b * unit, duration: life * 0.4), .sequence([.wait(forDuration: life * 0.5), .fadeOut(withDuration: life * 0.5)])]), .removeFromParent()]))
    }
    private func pop(_ p: CGPoint) { for _ in 0..<3 { dust(CGPoint(x: p.x + .random(in: -16...16), y: p.y + .random(in: -6...6))) } }
    private func puff(_ p: CGPoint) { dust(p) }
    private func dust(_ p: CGPoint) {
        let n = SKSpriteNode(texture: Art.dust)
        n.position = p
        n.zPosition = 20
        n.setScale(0.3 * unit)
        world.addChild(n)
        n.run(.sequence([.group([.scale(to: 0.75 * unit, duration: 0.25), .moveBy(x: .random(in: -6...6), y: 6, duration: 0.45), .fadeOut(withDuration: 0.45)]), .removeFromParent()]))
    }
    private func smoke(_ p: CGPoint) {
        let n = SKSpriteNode(texture: Art.dust)
        n.color = UIColor(white: 0.25, alpha: 1)
        n.colorBlendFactor = 0.75
        n.position = p
        n.zPosition = 36
        n.alpha = 0.8
        n.setScale(0.5 * unit)
        world.addChild(n)
        n.run(.sequence([.group([.scale(to: 1.7 * unit, duration: 1.5), .moveBy(x: 22 * unit, y: 62 * unit, duration: 1.5), .fadeOut(withDuration: 1.5)]), .removeFromParent()]))
    }
    private func spark(_ p: CGPoint) {
        let n = SKSpriteNode(texture: Art.pellet)
        n.position = p
        n.zPosition = 101
        n.setScale(.random(in: 0.5...0.9) * unit)
        world.addChild(n)
        n.run(.sequence([.group([.moveBy(x: .random(in: -90...90) * unit, y: .random(in: 30...100) * unit, duration: 0.6), .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
    }
    private func wave(_ p: CGPoint, _ c: UIColor) {
        for i in 0..<2 {
            let n = SKShapeNode(circleOfRadius: 96)
            n.strokeColor = c; n.lineWidth = 7; n.fillColor = c.withAlphaComponent(i == 0 ? 0.2 : 0)
            n.position = p; n.zPosition = 38; n.setScale(0.15)
            world.addChild(n)
            n.run(.sequence([.wait(forDuration: Double(i) * 0.12), .group([.scale(to: unit, duration: 0.42), .sequence([.wait(forDuration: 0.25), .fadeOut(withDuration: 0.22)])]), .removeFromParent()]))
        }
    }
    private func number(_ t: String, _ p: CGPoint, _ s: CGFloat, _ c: UIColor) {
        let l = label(t, s, c)
        l.position = p
        l.zPosition = 120
        l.setScale(0.5)
        world.addChild(l)
        l.run(.sequence([.group([.moveBy(x: 0, y: 26, duration: 0.7), .sequence([.scale(to: 1.15, duration: 0.1), .scale(to: 1, duration: 0.1)]), .sequence([.wait(forDuration: 0.45), .fadeOut(withDuration: 0.25)])]), .removeFromParent()]))
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let m = model else { return }
        let p = t.location(in: self), v = vec(p)
        // Chạm đất trống để chọn chỗ dời trại
        guard v.y > 100, v.y < 730 else { return }
        let to = m.pick(v, others: others)
        spot.isHidden = to == nil
        if let to = to { spot.position = at(to); spot.setScale(unit) }
    }
    func clearSpot() { spot.isHidden = true }
}
