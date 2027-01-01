import SpriteKit
import UIKit

/// Kho texture dùng chung, nạp một lần để không khựng khi khung hình đầu tiên hiện ra.
enum Art {
    private static var cache: [String: SKTexture] = [:]
    static func texture(_ name: String) -> SKTexture {
        if let t = cache[name] { return t }
        let t = SKTexture(imageNamed: name)
        cache[name] = t
        return t
    }
    static func frames(_ base: String, _ n: Int) -> [SKTexture] { (1...n).map { texture("\(base)\($0)") } }

    static func preload() {
        var all: [SKTexture] = []
        for a in ["sham", "run"] {
            all += frames(a + "_walk", 6) + frames(a + "_atk", 4) + frames(a + "_hurt", 1) + frames(a + "_down", 4)
        }
        all += ["fx_swing", "fx_impact", "fx_ko", "fx_muzzle", "fx_pebble", "fx_rise", "fx_soul", "fx_smoke", "fx_planks"].map { texture($0) }
        all += frames("hero_walk", 6) + frames("hero_idle", 2) + frames("hero_atk", 4) + frames("fire_burn", 4)
        SKTexture.preload(all) {}
    }

    private static func draw(_ name: String, _ size: CGSize, _ body: (CGContext) -> Void) -> SKTexture {
        if let t = cache[name] { return t }
        let t = SKTexture(image: UIGraphicsImageRenderer(size: size).image { body($0.cgContext) })
        cache[name] = t
        return t
    }

    /// Màn đêm: sáng ấm quanh lửa, xa thì xanh thẫm.
    static var night: SKTexture { dusk("fx_night", 0) }
    /// Gác đêm: vẫn là đêm nhưng sáng hơn nhiều, nhìn rõ zombie ở xa.
    static var nightSoft: SKTexture { dusk("fx_night_soft", 0.5) }
    private static func dusk(_ name: String, _ lift: CGFloat) -> SKTexture {
        draw(name, CGSize(width: 512, height: 512)) { c in
            let k = [UIColor(red: 1, green: 0.93, blue: 0.76, alpha: 1), UIColor(red: 0.98, green: 0.72, blue: 0.47, alpha: 1), UIColor(red: 0.44, green: 0.4, blue: 0.56, alpha: 1), UIColor(red: 0.2, green: 0.26, blue: 0.48, alpha: 1)].map { c -> CGColor in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                c.getRed(&r, green: &g, blue: &b, alpha: &a)
                return UIColor(red: r + (1 - r) * lift, green: g + (1 - g) * lift, blue: b + (1 - b) * lift, alpha: 1).cgColor
            }
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k as CFArray, locations: [0, 0.08, 0.24, 0.46]) {
                c.drawRadialGradient(g, startCenter: CGPoint(x: 256, y: 256), startRadius: 0, endCenter: CGPoint(x: 256, y: 256), endRadius: 256, options: [.drawsAfterEndLocation])
            }
        }
    }

    /// Dải sương mỏng.
    static var mist: SKTexture {
        draw("fx_mist", CGSize(width: 256, height: 96)) { c in
            for (x, y, r, a) in [(60.0, 52.0, 58.0, 0.5), (128, 44, 70, 0.6), (200, 54, 54, 0.5), (96, 60, 46, 0.4), (164, 58, 50, 0.4)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                let k = [UIColor(red: 0.86, green: 0.89, blue: 0.88, alpha: a).cgColor, UIColor(red: 0.86, green: 0.89, blue: 0.88, alpha: 0).cgColor] as CFArray
                guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k, locations: [0, 1]) else { continue }
                c.saveGState()
                c.translateBy(x: x, y: y)
                c.scaleBy(x: 1, y: 0.62)
                c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [])
                c.restoreGState()
            }
        }
    }

    /// Viền tối quanh màn, giữa trong suốt.
    static var edge: SKTexture {
        draw("fx_edge", CGSize(width: 195, height: 422)) { c in
            let k = [UIColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 0).cgColor, UIColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 0.12).cgColor, UIColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 0.62).cgColor] as CFArray
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k, locations: [0.45, 0.72, 1]) else { return }
            c.translateBy(x: 97.5, y: 240)
            c.scaleBy(x: 1, y: 1.9)
            c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 150, options: [.drawsAfterEndLocation])
        }
    }

    static let ink = UIColor(red: 0.169, green: 0.204, blue: 0.259, alpha: 1)

    /// Cụm bụi vẽ tay.
    static var dust: SKTexture {
        draw("fx_dust", CGSize(width: 34, height: 28)) { c in
            let p = UIBezierPath()
            for (x, y, r) in [(11.0, 17.0, 7.5), (19.0, 11.5, 7.5), (24.0, 18.0, 6.5)] as [(CGFloat, CGFloat, CGFloat)] {
                p.append(UIBezierPath(ovalIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)))
            }
            UIColor(red: 0.45, green: 0.38, blue: 0.27, alpha: 1).setStroke()
            p.lineWidth = 3
            p.stroke()
            UIColor(red: 0.95, green: 0.89, blue: 0.75, alpha: 1).setFill()
            p.fill()
            UIColor(red: 0.8, green: 0.7, blue: 0.5, alpha: 1).setStroke()
            for i in 0..<3 {
                let l = UIBezierPath()
                l.move(to: CGPoint(x: 10 + CGFloat(i) * 5, y: 21))
                l.addLine(to: CGPoint(x: 15 + CGFloat(i) * 5, y: 13))
                l.lineWidth = 1.2
                l.stroke()
            }
            _ = c
        }
    }

    /// Mảnh gỗ văng.
    static var plank: SKTexture {
        draw("fx_plank", CGSize(width: 30, height: 14)) { _ in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 3, y: 4)); p.addLine(to: CGPoint(x: 24, y: 2)); p.addLine(to: CGPoint(x: 28, y: 6))
            p.addLine(to: CGPoint(x: 25, y: 8)); p.addLine(to: CGPoint(x: 27, y: 11)); p.addLine(to: CGPoint(x: 4, y: 12)); p.close()
            UIColor(red: 0.72, green: 0.5, blue: 0.29, alpha: 1).setFill()
            p.fill()
            UIColor(red: 0.9, green: 0.74, blue: 0.52, alpha: 0.9).setStroke()
            for x in stride(from: 6, through: 20, by: 5) {
                let l = UIBezierPath()
                l.move(to: CGPoint(x: x, y: 10)); l.addLine(to: CGPoint(x: x + 5, y: 5))
                l.lineWidth = 1.2
                l.stroke()
            }
            ink.setStroke()
            p.lineWidth = 2
            p.lineJoinStyle = .round
            p.stroke()
        }
    }

    /// Đạn đá nhỏ có viền.
    static var pellet: SKTexture {
        draw("fx_pellet", CGSize(width: 16, height: 16)) { _ in
            let p = UIBezierPath(ovalIn: CGRect(x: 2.5, y: 2.5, width: 11, height: 11))
            UIColor(red: 1, green: 0.78, blue: 0.3, alpha: 1).setFill()
            p.fill()
            UIColor(red: 0.72, green: 0.29, blue: 0.06, alpha: 1).setStroke()
            p.lineWidth = 2.5
            p.stroke()
        }
    }

    /// Mũi tên chỉ xuống chỗ còn đồ chưa gom.
    static var arrow: SKTexture {
        draw("fx_arrow", CGSize(width: 40, height: 44)) { _ in
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 14, y: 4)); p.addLine(to: CGPoint(x: 26, y: 3)); p.addLine(to: CGPoint(x: 27, y: 21))
            p.addLine(to: CGPoint(x: 36, y: 21)); p.addLine(to: CGPoint(x: 20, y: 40)); p.addLine(to: CGPoint(x: 4, y: 22))
            p.addLine(to: CGPoint(x: 13, y: 21)); p.close()
            UIColor(red: 1, green: 0.82, blue: 0.36, alpha: 1).setFill()
            p.fill()
            UIColor(red: 0.95, green: 0.62, blue: 0.16, alpha: 0.8).setStroke()
            for (x, y) in [(15.0, 14.0), (15, 23), (15, 32), (20, 32)] as [(CGFloat, CGFloat)] {
                let l = UIBezierPath()
                l.move(to: CGPoint(x: x, y: y)); l.addLine(to: CGPoint(x: x + 7, y: y - 8))
                l.lineWidth = 1.4
                l.stroke()
            }
            ink.setStroke()
            p.lineWidth = 3
            p.lineJoinStyle = .round
            p.stroke()
        }
    }

    static var glow: SKTexture {
        draw("fx_glow", CGSize(width: 128, height: 128)) { c in
            let colors = [UIColor(red: 1, green: 0.72, blue: 0.25, alpha: 0.55).cgColor, UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                let m = CGPoint(x: 64, y: 64)
                c.drawRadialGradient(g, startCenter: m, startRadius: 0, endCenter: m, endRadius: 64, options: [])
            }
        }
    }

    static var shadow: SKTexture {
        draw("fx_shadow", CGSize(width: 64, height: 20)) { _ in
            UIColor(red: 0.2, green: 0.22, blue: 0.1, alpha: 0.28).setFill()
            UIBezierPath(ovalIn: CGRect(x: 1, y: 1, width: 62, height: 18)).fill()
        }
    }
}

/// Một nhân vật hoạt hình: đổi khung theo quãng đường đi, có nhún, co giãn và nảy lùi.
final class Actor {
    let root = SKNode()
    private let holder = SKNode()
    let body: SKSpriteNode
    private let shade = SKSpriteNode(texture: Art.shadow)
    private let base: String
    private var k: CGFloat = 1
    private var facing: CGFloat = 1

    /// Pha của bước đi, 0..<6.
    private var stride = CGFloat.random(in: 0..<6)
    private var shown = ""
    // Lò xo co giãn: 0 là bình thường, dương là vươn cao
    private var squash: CGFloat = 0
    private var squashV: CGFloat = 0
    // Lò xo nảy lùi
    private var push = CGVector.zero
    private var pushV = CGVector.zero
    private var clock: CGFloat = CGFloat.random(in: 0..<3)
    /// Clip chạy một lần (vung gậy, trúng đòn): khung và mốc thời gian kết thúc từng khung.
    private var once: [(name: String, until: CGFloat)] = []
    private var onceTime: CGFloat = 0

    /// Thân 3D đi kèm; có nó thì tranh ẩn đi, chỉ còn giữ nhịp và thanh máu.
    let twin: Body3D?
    var clip: String { shown.isEmpty ? "walk1" : shown }
    var pace: CGFloat { stride }
    var shove: CGVector { push }
    var spring: CGFloat { max(-0.28, min(0.28, squash)) }
    var tone: Mood { feel }
    var side: CGFloat { facing }
    var image: String { twin?.down.map { "\(base)_down\(min(4, Int($0 / 0.1) + 1))" } ?? "\(base)_\(clip)" }

    init(_ base: String, twin: Body3D? = nil) {
        self.base = base
        self.twin = twin
        body = SKSpriteNode(texture: Art.texture(base + "_walk1"))
        shade.zPosition = -0.5
        root.addChild(shade)
        root.addChild(holder)
        holder.addChild(body)
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        if twin != nil { body.isHidden = true; shade.isHidden = true }
    }

    /// Thanh máu chỉ hiện khi vừa trúng đòn, tự ẩn sau 1,5 giây.
    private var bar: (root: SKNode, fill: SKSpriteNode)?
    func showHP(_ ratio: CGFloat) {
        let w = 40 * k, h = 5 * k
        if bar == nil {
            let r = SKNode()
            let back = SKSpriteNode(color: Art.ink, size: CGSize(width: w + 4, height: h + 4))
            let empty = SKSpriteNode(color: UIColor(red: 1, green: 0.992, blue: 0.961, alpha: 1), size: CGSize(width: w, height: h))
            let fill = SKSpriteNode(color: UIColor(red: 0.839, green: 0.231, blue: 0.204, alpha: 1), size: CGSize(width: w, height: h))
            fill.anchorPoint = CGPoint(x: 0, y: 0.5)
            fill.position = CGPoint(x: -w / 2, y: 0)
            empty.zPosition = 0.1
            fill.zPosition = 0.2
            [back, empty, fill].forEach { r.addChild($0) }
            r.position = CGPoint(x: 0, y: body.size.height + 5 * k)
            r.zPosition = 180
            root.addChild(r)
            bar = (r, fill)
        }
        guard let b = bar else { return }
        b.fill.xScale = max(0, min(1, ratio))
        b.root.removeAllActions()
        b.root.alpha = 1
        b.root.run(.sequence([.wait(forDuration: 1.5), .fadeOut(withDuration: 0.25)]))
    }

    var busy: Bool { !once.isEmpty }

    enum Mood { case none, stun, burn, slow }
    private var feel = Mood.none
    /// Ám màu theo trạng thái: choáng, cháy, chậm.
    func mood(_ m: Mood) {
        guard m != feel else { return }
        feel = m
        body.removeAction(forKey: "flash")
        switch m {
        case .none: body.colorBlendFactor = 0
        case .stun: body.color = UIColor(red: 1, green: 0.9, blue: 0.4, alpha: 1); body.colorBlendFactor = 0.45
        case .burn: body.color = UIColor(red: 1, green: 0.45, blue: 0.15, alpha: 1); body.colorBlendFactor = 0.4
        case .slow: body.color = UIColor(red: 0.45, green: 0.7, blue: 1, alpha: 1); body.colorBlendFactor = 0.4
        }
    }

    func layout(scale: CGFloat) {
        k = scale
        let t = Art.texture(base + "_walk1").size()
        body.size = CGSize(width: t.width * k, height: t.height * k)
        body.position = CGPoint(x: 0, y: -4 * k)
        shade.size = CGSize(width: 58 * k, height: 17 * k)
    }

    func face(_ dir: CGFloat) { if dir != 0 { facing = dir < 0 ? -1 : 1 } }

    private func show(_ name: String) {
        guard shown != name else { return }
        shown = name
        body.texture = Art.texture("\(base)_\(name)")
    }

    func play(_ frames: [(String, CGFloat)]) {
        var t: CGFloat = 0
        once = frames.map { f in t += f.1; return (f.0, t) }
        onceTime = 0
    }

    /// Đẩy lò xo co giãn: dương là vươn lên, âm là lún xuống.
    func bump(_ v: CGFloat) { squashV += v }
    func knock(dx: CGFloat, dy: CGFloat) { pushV.dx += dx; pushV.dy += dy }

    /// `moved`: quãng đường vừa đi (đơn vị màn 390); `cycle`: quãng đường của một vòng 6 khung.
    func update(_ dt: CGFloat, moved: CGFloat, cycle: CGFloat, idle: [String], pose: String? = nil) {
        clock += dt
        var hop: CGFloat = 0
        var lean: CGFloat = 0
        if !once.isEmpty {
            onceTime += dt
            if let f = once.first(where: { onceTime < $0.until }) { show(f.name) } else { once = [] }
        }
        if once.isEmpty {
            if let p = pose {
                show(p)
            } else if moved > 0.01 {
                stride = (stride + moved / cycle * 6).truncatingRemainder(dividingBy: 6)
                show("walk\(Int(stride) % 6 + 1)")
                // Nhún mượt giữa các khung: cao nhất lúc chân lướt qua
                let phase = stride / 3 * 2 * .pi
                hop = max(0, -sin(phase + 0.5)) * 2.6 * k
                lean = -0.035 * facing + sin(stride / 6 * 2 * .pi) * 0.03
            } else {
                show(idle[Int(clock / 0.55) % idle.count])
                body.yScale = 1
                hop = 0
            }
        }
        let steps = 2
        let h = dt / CGFloat(steps)
        for _ in 0..<steps {
            squashV += (-squash * 420 - squashV * 20) * h
            squash += squashV * h
            pushV.dx += (-push.dx * 260 - pushV.dx * 24) * h
            pushV.dy += (-push.dy * 260 - pushV.dy * 24) * h
            push.dx += pushV.dx * h
            push.dy += pushV.dy * h
        }
        let breath = moved > 0.01 || busy ? 0 : sin(clock * 3.4) * 0.012
        let s = max(-0.28, min(0.28, squash)) + breath
        holder.xScale = facing * (1 - s * 0.7)
        holder.yScale = 1 + s
        holder.zRotation = lean
        holder.position = CGPoint(x: push.dx, y: push.dy + hop)
        shade.setScale(1 - hop / (26 * k))
    }

    /// Loé trắng khi trúng đòn.
    func flash() {
        guard feel == .none else { return }
        // Trùm ăn đòn liên tục: chỉ loé nhẹ để không trắng xoá
        if let t = twin { t.flash = t.kind == .boss || t.kind == .market ? 0.28 : 0.6 }
        body.removeAction(forKey: "flash")
        body.colorBlendFactor = 0
        body.run(.sequence([.colorize(with: .white, colorBlendFactor: 0.75, duration: 0.03),
                            .colorize(withColorBlendFactor: 0, duration: 0.16)]), withKey: "flash")
    }

    /// Gục xuống bốn khung, nằm một nhịp rồi mờ dần. Tự gỡ khỏi cảnh.
    func fall(dx: CGFloat = 0, up: CGFloat = 0) {
        twin?.down = 0
        bar?.root.removeFromParent()
        body.removeAllActions()
        body.colorBlendFactor = 0
        holder.zRotation = 0
        holder.setScale(1)
        holder.xScale = facing
        holder.run(.move(to: .zero, duration: 0.12))
        // Văng ra một đoạn theo hướng đòn
        root.removeAllActions()
        root.alpha = 1
        root.yScale = 1
        root.run(.moveBy(x: dx, y: 0, duration: 0.3))
        let a = SKAction.moveBy(x: 0, y: up, duration: 0.13), b = SKAction.moveBy(x: 0, y: -up, duration: 0.17)
        a.timingMode = .easeOut
        b.timingMode = .easeIn
        body.run(.sequence([a, b]))
        var seq: [SKAction] = []
        for i in 1...4 {
            seq.append(.setTexture(Art.texture("\(base)_down\(i)")))
            seq.append(.wait(forDuration: i == 4 ? 0.05 : 0.1))
        }
        seq += [.scaleY(to: 0.86, duration: 0.06), .scaleY(to: 1, duration: 0.1)]
        body.run(.sequence(seq))
        root.run(.sequence([.wait(forDuration: twin == nil ? 1.15 : 1.6), .fadeOut(withDuration: 0.35), .removeFromParent()]))
    }
}
