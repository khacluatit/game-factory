import SwiftUI

/// Một khoảnh khắc đáng ăn mừng ở doanh trại. Lớp hiệu ứng vẽ trong vài giây rồi thôi.
struct Burst: Equatable, Identifiable {
    enum Kind: Equatable { case built(House, Int), started(House), trained(Arm, Int), healed(Int), gather, rush(House) }
    let id: Int, kind: Kind, at: Double
}

/// Hình dựng 3D trong Blender, xem tools/blend.
@MainActor
enum Cut {
    private static var cache: [String: Image] = [:]
    private static func cell(_ sheet: String, _ x: Int, _ y: Int, _ k: Int) -> Image {
        let key = "\(sheet)\(x).\(y)"
        if let i = cache[key] { return i }
        var out = Image(systemName: "circle")
        if let c = UIImage(named: sheet)?.cgImage?.cropping(to: CGRect(x: x * k, y: y * k, width: k, height: k)) { out = Image(decorative: c, scale: 3) }
        cache[key] = out
        return out
    }
    /// Lính nhìn thẳng: 0 đứng, 1 tới 4 bước, 5 reo.
    static func front(_ a: Arm, _ f: Int) -> Image { cell("sh_front", f, a.rawValue, 112) }
    static func truck(_ a: Arm, _ k: Int) -> Image { cell("sh_trucks", k, a.rawValue, 144) }
}

/// Khung của bản đồ, kho và các ô tài nguyên, để đồ bay đúng chỗ.
struct Spots: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}
extension View { func spot(_ n: String) -> some View { transformAnchorPreference(key: Spots.self, value: .bounds) { $0[n] = $1 } } }

/// Nhà bị ấn thì lún xuống rồi nảy lên.
struct Squash: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(x: c.isPressed ? 1.07 : 1, y: c.isPressed ? 0.88 : 1, anchor: .bottom)
            .animation(c.isPressed ? .easeOut(duration: 0.07) : .spring(response: 0.32, dampingFraction: 0.42), value: c.isPressed)
    }
}

/// Giá trị đổi thì cả khối nảy lên một cái.
struct Hop: ViewModifier {
    let value: Int
    var power: CGFloat = 1.16
    var wait = 0.0
    @State private var on = false
    func body(content: Content) -> some View {
        content.scaleEffect(on ? power : 1, anchor: .bottom)
            .onChange(of: value) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                    withAnimation(.easeOut(duration: 0.09)) { on = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { withAnimation(.spring(response: 0.34, dampingFraction: 0.4)) { on = false } }
                }
            }
    }
}

/// Hiện ra lần lượt: thu nhỏ rồi bật lên đúng giờ.
struct Enter: ViewModifier {
    let wait: Double
    var sound: String?
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    func body(content: Content) -> some View {
        content.scaleEffect(on || still ? 1 : 0.3).opacity(on ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.55).delay(wait)) { on = true }
                if let s = sound { DispatchQueue.main.asyncAfter(deadline: .now() + wait + 0.06) { Sound.play(s) } }
            }
    }
}

/// Số chạy tới giá trị mới; khi tăng thì đợi đồ bay tới nơi rồi mới chạy.
struct Tally: View {
    let value: Int
    var from: Int?
    var wait = 0.4
    var mark = ""
    @State private var shown: Double?
    private struct Roll: View, Animatable {
        var value: Double, mark: String
        var animatableData: Double { get { value } set { value = newValue } }
        var body: some View { Text(mark + lean(Int(value.rounded()))) }
    }
    var body: some View {
        Roll(value: shown ?? Double(from ?? value), mark: mark)
            .onAppear {
                shown = Double(from ?? value)
                if from != nil { withAnimation(.easeOut(duration: 0.55).delay(wait)) { shown = Double(value) } }
            }
            .onChange(of: value) { v in
                let up = Double(v) > (shown ?? 0)
                withAnimation(.easeOut(duration: up ? 0.5 : 0.25).delay(up ? wait : 0)) { shown = Double(v) }
            }
    }
}

/// Pháo giấy một lượt, tính từ lúc hiện ra.
struct Confetti: View {
    var gold = false
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        if !still {
            TimelineView(.animation(minimumInterval: 1 / 60)) { c in
                Canvas { g, size in
                    let t = c.date.timeIntervalSince(start)
                    guard t < 2.4 else { return }
                    Fx.paper(&g, CGPoint(x: size.width / 2, y: size.height * 0.45), t, count: 46, power: min(size.width, 420) * 1.15, gold: gold)
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

@MainActor
enum Fx {
    static let dust = Image(decorative: "fx_dust"), shine = Image(decorative: "fx_shine"), planks = Image(decorative: "fx_planks"), heart = Image(decorative: "heart"), star = Image(decorative: "star_on")
    static let bag = Image(decorative: "k_bag"), gear = Image(decorative: "gear"), hammer = Image(decorative: "k_mend"), ember = Image(decorative: "ember"), rush = Image(decorative: "rush")
    private static let papers = [Theme.yellow, Theme.flame, Theme.sky, Color(red: 0.55, green: 0.78, blue: 0.35), Theme.danger], golds = [Theme.yellow, Color(red: 1, green: 0.93, blue: 0.65), Theme.flame]

    /// Số ngẫu nhiên cố định theo thứ tự, nên khung nào cũng vẽ ra cùng một mảnh.
    static func rnd(_ i: Int, _ k: Int = 0) -> Double { let v = sin(Double(i) * 127.1 + Double(k) * 311.7) * 43758.5453; return v - v.rounded(.down) }
    static func put(_ g: GraphicsContext, _ i: Image, _ p: CGPoint, _ size: CGFloat, turn: Double = 0, alpha: Double = 1, flip: Bool = false, sx: CGFloat = 1, sy: CGFloat = 1) {
        guard alpha > 0.01, size > 0.5 else { return }
        var c = g
        c.opacity = min(1, alpha)
        c.translateBy(x: p.x, y: p.y)
        if turn != 0 { c.rotate(by: .radians(turn)) }
        c.scaleBy(x: (flip ? -1 : 1) * sx, y: sy)
        let r = c.resolve(i), k = size / max(r.size.width, r.size.height, 1)
        c.draw(r, in: CGRect(x: -r.size.width * k / 2, y: -r.size.height * k / 2, width: r.size.width * k, height: r.size.height * k))
    }
    /// Chữ viền mực.
    static func word(_ g: GraphicsContext, _ s: String, _ p: CGPoint, _ size: CGFloat, _ c: Color, alpha: Double = 1) {
        guard alpha > 0.01 else { return }
        var l = g
        l.opacity = min(1, alpha)
        for (x, y) in [(-2, -2), (2, -2), (-2, 2), (2, 2), (0, 3)] as [(CGFloat, CGFloat)] { l.draw(Text(s).font(Theme.title(size)).foregroundColor(Theme.ink), at: CGPoint(x: p.x + x, y: p.y + y)) }
        l.draw(Text(s).font(Theme.title(size)).foregroundColor(c), at: p)
    }
    /// Bật lên quá đà rồi về đúng cỡ.
    static func pop(_ t: Double, _ span: Double = 0.3) -> CGFloat { let p = min(1, max(0, t / span)) - 1; return CGFloat(1 + 2.9 * p * p * p + 1.9 * p * p) }
    static func paper(_ g: inout GraphicsContext, _ c: CGPoint, _ t: Double, count: Int, power: CGFloat, gold: Bool = false) {
        let list = gold ? golds : papers
        for i in 0..<count {
            let a = -Double.pi / 2 + (rnd(i) - 0.5) * 2.6, v = Double(power) * (0.45 + 0.75 * rnd(i, 1)), life = 1.2 + 0.9 * rnd(i, 2)
            guard t < life else { continue }
            let slow = (1 - exp(-3.2 * t)) / 3.2
            let p = CGPoint(x: c.x + CGFloat(cos(a) * v * slow * 1.7 + sin(t * 6 + Double(i)) * 5), y: c.y + CGFloat(sin(a) * v * slow * 1.9 + 190 * t * t * 0.55))
            var d = g
            d.opacity = min(1, (life - t) * 3)
            d.translateBy(x: p.x, y: p.y)
            d.rotate(by: .radians(t * (4 + 6 * rnd(i, 3))))
            d.scaleBy(x: 1, y: CGFloat(0.25 + 0.75 * abs(sin(t * 9 + Double(i)))))
            d.fill(Path(CGRect(x: -5.5, y: -4, width: 11, height: 8)), with: .color(list[i % list.count]))
        }
    }
    static func puff(_ g: GraphicsContext, _ c: CGPoint, _ t: Double, _ size: CGFloat, count: Int = 7) {
        guard t >= 0, t < 0.6 else { return }
        let p = t / 0.6, out = CGFloat(1 - (1 - p) * (1 - p))
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi
            put(g, dust, CGPoint(x: c.x + CGFloat(cos(a)) * size * 0.75 * out, y: c.y + CGFloat(sin(a)) * size * 0.28 * out - 8 * CGFloat(p)), size * (0.24 + 0.26 * out), turn: a, alpha: 0.95 * (1 - p))
        }
    }
}

/// Lớp sống của doanh trại: khói, thợ xây, lính đi tuần, và các lần ăn mừng. Mọi thứ là hàm của thời gian nên không giữ trạng thái.
struct BaseFx: View {
    @ObservedObject var siege: SiegeModel
    let frames: [String: CGRect]
    let spots: [(House, CGFloat, CGFloat)]
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { c in
            Canvas { g, _ in
                guard let m = frames["map"] else { return }
                let t = c.date.timeIntervalSince1970, u = min(m.width / 3.5, m.height / 4.9)
                if !still { life(g, t.truncatingRemainder(dividingBy: 7200), t, m, u) }
                for b in siege.bursts where t - b.at >= 0 && t - b.at < 3 { burst(&g, b, t - b.at, m, u) }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Tâm hình của nhà, cỡ hình, và mép dưới biển tên.
    private func place(_ h: House, _ m: CGRect, _ u: CGFloat) -> (c: CGPoint, s: CGFloat, foot: CGFloat) {
        let p = spots.first { $0.0 == h } ?? (h, 0.5, 0.5), s = h == .hq ? u * 1.25 : u, y = m.minY + m.height * p.2
        return (CGPoint(x: m.minX + m.width * p.1, y: y - 10), s, y + s / 2 + 10)
    }

    private func life(_ g: GraphicsContext, _ t: Double, _ now: Double, _ m: CGRect, _ u: CGFloat) {
        let s = siege.save
        // Lửa Trại: khói bay lệch theo gió, tàn lửa lập lòe
        let q = place(.hq, m, u)
        for i in 0..<4 {
            let p = (t * 0.28 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
            Fx.put(g, Fx.dust, CGPoint(x: q.c.x + CGFloat(p * 20 + sin(t + Double(i)) * 4), y: q.c.y - q.s * 0.42 - CGFloat(p) * 40), 13 + 20 * CGFloat(p), turn: p, alpha: 0.42 * (1 - p) * min(1, p * 5))
        }
        for i in 0..<7 {
            let p = (t * (0.45 + 0.1 * Fx.rnd(i)) + Fx.rnd(i, 1)).truncatingRemainder(dividingBy: 1), r = CGFloat(2.6 * (1 - p) + 0.8)
            let at = CGPoint(x: q.c.x + CGFloat((Fx.rnd(i, 2) - 0.5) * 44 + sin(t * 3 + Double(i) * 2) * 6), y: q.c.y - q.s * 0.1 - CGFloat(p) * 62)
            g.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .color((i % 2 == 0 ? Theme.yellow : Theme.flame).opacity(1 - p)))
        }
        for j in s.jobs where j.left(now) > 0 {
            switch j.work {
            case .build(let h):
                // Búa bổ nhanh, nhấc chậm; chạm thì có bụi
                let k = place(h, m, u), p = (t / 0.72).truncatingRemainder(dividingBy: 1), a = p < 0.62 ? -1.15 * sin(p / 0.62 * .pi / 2) : -1.15 * (1 - pow((p - 0.62) / 0.16, 2).clamped())
                let at = CGPoint(x: k.c.x + k.s * 0.42, y: k.c.y + k.s * 0.22)
                if p > 0.78 || p < 0.1 { let d = p > 0.78 ? p - 0.78 : p + 0.22; Fx.put(g, Fx.dust, CGPoint(x: at.x - 13, y: at.y + 11), 14 + CGFloat(d) * 40, alpha: 0.9 - d * 2.8) }
                Fx.put(g, Fx.hammer, at, k.s * 0.42, turn: a + 0.2)
            case .train(let a, _, _), .promote(let a, _, _): march(g, t, a, place(.camp(a), m, u), u)
            case .heal:
                let k = place(.clinic, m, u)
                for i in 0..<3 { let p = (t * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1); Fx.put(g, Fx.heart, CGPoint(x: k.c.x + CGFloat(sin(t * 2 + Double(i) * 2)) * 9 + CGFloat(i - 1) * 15, y: k.c.y - CGFloat(p) * 44 - 8), 17, alpha: min(1, p * 6) * (1 - p)) }
            }
        }
        // Đội tuần: đi qua đi lại trước Lửa Trại, đông dần theo quân số
        let men = Arm.allCases.reduce(0) { $0 + s.men($1) }, team = men > 0 ? min(6, 2 + men / 200) : 0, span = 17.0
        for i in 0..<team {
            let p = ((t - Double(i) * 0.95 + span) / span).truncatingRemainder(dividingBy: 1), go = p < 0.5, k = go ? p * 2 : 2 - p * 2, arm = Arm.allCases[i % 3]
            let wheel = arm == .bike, hop = wheel ? 0.6 * sin(t * 16) : abs(sin(t * 7 + Double(i))) * 2.6
            let at = CGPoint(x: m.minX + m.width * (0.66 - 0.44 * k), y: m.minY + m.height * (0.705 + 0.012 * sin(k * 5)) - CGFloat(hop) + CGFloat(i % 2) * 5)
            soldier(g, arm, Int(t * 8 + Double(i)) % 4 + 1, at, u * 0.34, flip: !go)
        }
    }
    private func soldier(_ g: GraphicsContext, _ a: Arm, _ f: Int, _ p: CGPoint, _ k: CGFloat, flip: Bool = false, alpha: Double = 1, sx: CGFloat = 1, sy: CGFloat = 1) {
        var s = g
        s.opacity = 0.22 * alpha
        s.fill(Path(ellipseIn: CGRect(x: p.x - k * 0.27, y: p.y + k * 0.3, width: k * 0.54, height: k * 0.17)), with: .color(Theme.ink))
        Fx.put(g, Cut.front(a, f), p, k * 1.15, alpha: alpha, flip: flip, sx: sx, sy: sy)
    }
    /// Trại đang luyện: một hàng lính tập đều bước dưới biển tên.
    private func march(_ g: GraphicsContext, _ t: Double, _ a: Arm, _ k: (c: CGPoint, s: CGFloat, foot: CGFloat), _ u: CGFloat) {
        for i in 0..<4 {
            let p = (t * 0.13 + Double(i) * 0.17).truncatingRemainder(dividingBy: 1), edge = min(1, min(p, 1 - p) * 9)
            soldier(g, a, Int(t * 8 + Double(i) * 2) % 4 + 1, CGPoint(x: k.c.x + u * 0.58 - u * 1.16 * CGFloat(p), y: k.foot + u * 0.15 - (a == .bike ? 0 : CGFloat(abs(sin(t * 8 + Double(i)))) * 2)), u * 0.33, alpha: edge)
        }
    }

    private func burst(_ g: inout GraphicsContext, _ b: Burst, _ t: Double, _ m: CGRect, _ u: CGFloat) {
        switch b.kind {
        case .started(let h):
            let k = place(h, m, u)
            Fx.puff(g, CGPoint(x: k.c.x, y: k.c.y + k.s * 0.3), t, k.s)
            if t < 0.5 { Fx.put(g, Fx.planks, k.c, k.s * (0.5 + 0.9 * CGFloat(t)), alpha: 1 - t * 2) }
        case .built(let h, let n):
            let k = place(h, m, u)
            if t < 0.55 { let p = t / 0.55; Fx.put(g, Fx.shine, k.c, k.s * (0.7 + 1.5 * CGFloat(1 - (1 - p) * (1 - p))), turn: p * 0.4, alpha: 1 - p * p) }
            Fx.puff(g, CGPoint(x: k.c.x, y: k.c.y + k.s * 0.35), t, k.s * 1.15, count: 9)
            if !still { Fx.paper(&g, CGPoint(x: k.c.x, y: k.c.y - k.s * 0.1), t - 0.05, count: 30, power: k.s * 2.1) }
            Fx.word(g, T("Cấp \(n)!", "Level \(n)!"), CGPoint(x: k.c.x, y: k.c.y - k.s * 0.34 - CGFloat(min(1, t / 1.8)) * 22), 27 * max(0.2, Fx.pop(t)), Theme.yellow, alpha: (2 - t) * 3)
        case .trained(let a, let n):
            let k = place(.camp(a), m, u)
            if t < 0.4 { Fx.put(g, Fx.shine, k.c, k.s * (0.7 + 1.6 * CGFloat(t)), alpha: 1 - t * 2.5) }
            for i in 0..<6 {
                let d = t - Double(i) * 0.07
                guard d > 0 else { continue }
                let p = min(1, d / 0.42), to = CGPoint(x: k.c.x + CGFloat(i % 3 - 1) * u * 0.36 + (i > 2 ? u * 0.15 : 0), y: k.foot + u * (i > 2 ? 0.37 : 0.14))
                let land = d > 0.42 ? max(0, 1 - (d - 0.42) / 0.16) : 0, cheer = d > 0.6 ? abs(sin((d - 0.6) * 9)) * 7 * max(0, 1 - (d - 0.6) / 1.2) : 0
                soldier(g, a, d < 0.42 || d > 0.6 ? 5 : 0, CGPoint(x: k.c.x + (to.x - k.c.x) * CGFloat(p), y: k.c.y + (to.y - k.c.y) * CGFloat(p) - CGFloat(sin(p * .pi)) * u * 0.45 - CGFloat(cheer)), u * 0.38, alpha: (2.1 - t) * 3, sx: 1 + 0.2 * CGFloat(land), sy: 1 - 0.24 * CGFloat(land))
            }
            Fx.word(g, "+\(n)", CGPoint(x: k.c.x, y: k.c.y - k.s * 0.3 - CGFloat(min(1, t / 1.8)) * 22), 29 * max(0.2, Fx.pop(t)), Theme.grass, alpha: (2 - t) * 3)
        case .healed(let n):
            let k = place(.clinic, m, u)
            for i in 0..<9 { let p = min(1, t / 1.3), a = -Double.pi / 2 + (Fx.rnd(i) - 0.5) * 2.4; Fx.put(g, Fx.heart, CGPoint(x: k.c.x + CGFloat(cos(a)) * k.s * 0.9 * CGFloat(p), y: k.c.y + CGFloat(sin(a)) * k.s * 0.9 * CGFloat(p)), 20 * Fx.pop(t), alpha: (1 - p) * 2) }
            Fx.word(g, "+\(n)", CGPoint(x: k.c.x, y: k.c.y - k.s * 0.4 - CGFloat(min(1, t / 1.8)) * 18), 27 * max(0.2, Fx.pop(t)), Theme.grass, alpha: (2 - t) * 3)
        case .rush(let h):
            let k = place(h, m, u)
            guard t < 0.7 else { return }
            for i in 0..<9 {
                let p = t / 0.7, x = k.c.x + CGFloat(Fx.rnd(i) - 0.5) * k.s * 1.1, y = k.c.y + k.s * 0.45 - CGFloat(p) * k.s * CGFloat(0.9 + 0.7 * Fx.rnd(i, 1))
                g.fill(Path(roundedRect: CGRect(x: x, y: y, width: 4, height: 20 * CGFloat(1 - p) + 4), cornerRadius: 2), with: .color(Theme.yellow.opacity(1 - p)))
            }
            Fx.put(g, Fx.rush, CGPoint(x: k.c.x, y: k.c.y - 8), k.s * 0.5 * Fx.pop(t, 0.25), alpha: (0.7 - t) * 5)
        case .gather:
            guard let from = frames["store"] else { return }
            for i in 0..<12 {
                let bag = i % 2 == 0
                guard let to = frames[bag ? "k_bag" : "gear"] else { continue }
                let d = t - Double(i) * 0.045, p = d / 0.52, end = CGPoint(x: to.minX + 21, y: to.midY)
                if p > 1, p < 1.35 { let q = (p - 1) / 0.35; Fx.put(g, Fx.shine, end, 22 + 26 * CGFloat(q), alpha: 1 - q) }
                guard p > 0, p < 1 else { continue }
                let a = CGPoint(x: from.midX + CGFloat(Fx.rnd(i) - 0.5) * 60, y: from.midY), e = CGFloat(p * p * (2.2 - 1.2 * p)), side = CGPoint(x: (a.x + end.x) / 2 + CGFloat(Fx.rnd(i, 1) - 0.3) * 190, y: (a.y + end.y) / 2 + 60)
                let at = CGPoint(x: (1 - e) * (1 - e) * a.x + 2 * e * (1 - e) * side.x + e * e * end.x, y: (1 - e) * (1 - e) * a.y + 2 * e * (1 - e) * side.y + e * e * end.y)
                Fx.put(g, bag ? Fx.bag : Fx.gear, at, 32 - 8 * e, turn: Double(e) * 5 * (bag ? 1 : -1) * (1 - p))
            }
        }
    }
}
private extension Double { func clamped() -> Double { min(1, max(0, self)) } }
