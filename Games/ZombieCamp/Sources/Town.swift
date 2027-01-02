import SwiftUI
import simd

/// Cầu nối giữa luật dạo phố, lớp vẽ và giao diện. Bản thử của ZC-29 đợt 0: chưa lưu gì, chưa gắn vào bản đồ ải.
@MainActor
final class TownModel: ObservableObject {
    @Published private(set) var got = 0
    @Published private(set) var word = ""
    @Published private(set) var dark = false
    @Published private(set) var high = false
    @Published private(set) var auto = false
    @Published private(set) var meter = ""
    @Published private(set) var broken = ""
    @Published private(set) var ready = false
    /// Giữ màn hình sáng; 10 phút không ai chạm thì thôi.
    @Published private(set) var awake = true
    private var touched = 0.0
    private func stir() { touched = last; if !awake { awake = true } }
    let leave: () -> Void
    private let shot: String?
    private(set) var walk: TownWalk?
    private var stage: Town3D?
    private var link: CADisplayLink?, gone = false, resting = false
    private var drift = SIMD2<Float>.zero, was: SIMD2<Double>?
    private var last = 0.0, wordLeft = 0.0, frames = 0, since = 0.0, slowest = 0.0
    private var want = Town3D.Eye(), rest = Town3D.Eye()
    private static let over = Town3D.Eye(focus: SIMD3(0, 2, -2), yaw: 0.6, pitch: 0.66, dist: 92)
    static var names: [String] { [T("Nhúm lá thông", "Pine needles"), T("Bó gỗ khô", "Dry kindling"), T("Gói hạt giống", "Packet of seeds"), T("Tấm ảnh cũ", "Old photo"), T("Bưu thiếp", "Postcard"), T("Lon thiếc sạch", "Clean tin can")] }

    init(shot: String? = nil, leave: @escaping () -> Void) {
        self.shot = shot
        self.leave = leave
        // Cho màn chờ hiện ra trước, rồi mới dựng
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in MainActor.assumeIsolated { self?.build() } }
    }
    private func build() {
        guard !gone else { return }
        guard let ink = Ink3D.shared else { broken = Ink3D.fault.isEmpty ? "metal" : Ink3D.fault; return }
        Town3D.prepare(ink) { [weak self] g in
            guard let self = self, !self.gone else { return }
            if let g = g { self.begin(ink, g) } else { self.broken = Ink3D.fault }
        }
    }
    private func begin(_ ink: Ink3D, _ g: Town3D.Gear) {
        guard let u = Bundle.main.url(forResource: "phonui", withExtension: "bin"), let raw = try? Data(contentsOf: u), let d = TownData(raw) else { broken = "phonui"; return }
        guard let s = Town3D(d, ink, g) else { broken = "scene"; return }
        let w = TownWalk(d)
        walk = w; stage = s
        if shot == "town_up" { w.place(SIMD2(-2, -20)) } else if shot == "town_low" { w.place(SIMD2(4, 22)) }
        if shot == "town_night" { dark = true; s.night = 1 }
        if shot == "town_air" { high = true; s.high = 1 }
        if shot == "town_auto" { auto = true; w.auto = true }
        ink.town = s
        follow()
        if high { want = Self.over }
        s.eye = want
        let l = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
        l.isPaused = resting
        ready = true
        if shot == nil { Sound.music(.camp, volume: 0.28); Sound.ambient(fire: 0.16, day: 0.3, woods: 0.35) }
    }
    /// Giữ yếu, để đóng màn là hết chạy.
    private final class Beat: NSObject {
        weak var model: TownModel?
        init(_ m: TownModel) { model = m }
        @objc func tick(_ l: CADisplayLink) { guard let m = model else { l.invalidate(); return }; MainActor.assumeIsolated { m.tick(l.timestamp) } }
    }

    private func follow() {
        guard let w = walk else { return }
        rest.focus = SIMD3(Float(w.at.x), Float(TownLand.height(w.at.x, w.at.y)) + 1.6, Float(w.at.y))
        if !high { want = rest }
    }

    private func tick(_ now: Double) {
        guard let w = walk, let s = stage, let ink = Ink3D.shared else { return }
        let gap = last > 0 ? now - last : 1 / 60
        last = now
        let dt = min(0.05, gap)
        count(gap, now)
        w.step(dt)
        if let k = w.picked {
            got = w.count
            word = Self.names.indices.contains(k) ? Self.names[k] : ""
            wordLeft = 2.6
            if shot == nil { Sound.play("gem"); Sound.midHaptic() }
        }
        if wordLeft > 0 { wordLeft -= dt; if wordLeft <= 0 { word = "" } }
        follow()
        if high { want.yaw += Float(dt) * 0.05 } else {
            let c = TownEye.clear(w.data.tall, SIMD3(Double(want.focus.x), Double(want.focus.y), Double(want.focus.z)), yaw: Double(want.yaw), pitch: Double(want.pitch), dist: Double(s.reach(want.dist, ink.view.bounds.size)))
            want.yaw = Float(c.yaw); want.pitch = Float(c.pitch); want.dist = Float(c.dist) / s.reach(1, ink.view.bounds.size)
        }
        let f = Float(dt), k = 1 - exp(-f * 5)
        s.clock += f
        s.eye.focus += (want.focus - s.eye.focus) * k
        let away = want.yaw - s.eye.yaw
        s.eye.yaw += atan2(sin(away), cos(away)) * k; s.eye.pitch += (want.pitch - s.eye.pitch) * k; s.eye.dist += (want.dist - s.eye.dist) * k
        s.high += ((high ? 1 : 0) - s.high) * k
        s.night += max(-f * 0.8, min(f * 0.8, (dark ? 1 : 0) - s.night))
        ink.night = s.night
        // Thân người sống trong hệ trục máy quay
        let c = cos(s.eye.yaw), n = sin(s.eye.yaw), x = Float(w.at.x), z = Float(w.at.y)
        // Chỉ xoay quãng vừa đi, nếu không thì xoay máy quay cũng bị tính là đang chạy
        let m = was.map { w.at - $0 } ?? .zero, mx = Float(m.x), mz = Float(m.y)
        was = w.at
        drift += SIMD2(mx * c - mz * n, mx * n + mz * c)
        s.body.step(f, at: drift, clip: w.moving ? "walk" : "idle", phase: Float(w.phase))
        s.body.spot = SIMD2(x * c - z * n, x * n + z * c)
        let y = Float(TownLand.height(w.at.x, w.at.y))
        s.bodyAt = SIMD3(x, s.bodyAt.y == 0 ? y : s.bodyAt.y + (y - s.bodyAt.y) * min(1, f * 14), z)
        s.hop = w.joy > 0 ? abs(sin(Float(w.joy) * 7)) * 0.45 : 0
        s.items = w.found.indices.filter { !w.found[$0] }
        s.mark = w.goal.map { SIMD3(Float($0.x), Float(TownLand.height($0.x, $0.y)), Float($0.y)) }
        ink.pacing()
        ink.view.draw()
    }
    private func count(_ gap: Double, _ now: Double) {
        frames += 1; slowest = max(slowest, gap)
        if since == 0 { since = now; frames = 0; slowest = 0 }
        guard now - since > 1 else { return }
        meter = T("\(Int((Double(frames) / (now - since)).rounded())) hình/giây · chậm nhất \(Int(slowest * 1000)) ms", "\(Int((Double(frames) / (now - since)).rounded())) fps · slowest \(Int(slowest * 1000)) ms")
        since = now; frames = 0; slowest = 0
        if touched == 0 { touched = now }
        if awake, now - touched > 600 { awake = false }
    }

    // MARK: - Điều khiển

    func tap(_ p: CGPoint, in size: CGSize) {
        stir()
        guard let w = walk, let s = stage, let g = s.ground(p, in: size) else { return }
        setAuto(false)
        if high { lift() }
        if w.go(to: g), shot == nil { Sound.play("ui_tap") }
    }
    /// Cần gạt tính theo hướng nhìn: kéo lên là đi vào trong.
    func push(_ v: CGVector) {
        stir()
        guard let w = walk, let s = stage else { return }
        if v == .zero { w.stick = .zero; return }
        setAuto(false)
        let c = Double(cos(s.eye.yaw)), n = Double(sin(s.eye.yaw)), x = Double(v.dx), z = Double(v.dy)
        w.stick = SIMD2(x * c + z * n, -x * n + z * c)
    }
    func look(turn: CGFloat, tilt: CGFloat, zoom: CGFloat) {
        stir()
        if high { want.yaw -= Float(turn); want.dist = max(45, min(130, want.dist / Float(zoom))); return }
        rest.yaw -= Float(turn)
        rest.pitch = max(0.24, min(1.15, rest.pitch + Float(tilt)))
        rest.dist = max(10, min(38, rest.dist / Float(zoom)))
    }
    func lift() { stir(); high.toggle(); walk?.stick = .zero; if high { want = Self.over } }
    func dim() { stir(); dark.toggle(); if shot == nil { Sound.ambient(fire: 0.2, night: dark ? 0.35 : 0, day: dark ? 0 : 0.3, woods: 0.3) } }
    func setAuto(_ on: Bool) { stir(); guard on != auto else { return }; auto = on; walk?.auto = on; if on { if high { lift() } } else { walk?.stop() } }
    func hold() { resting = true; link?.isPaused = true; walk?.stick = .zero }
    func resume() { resting = false; last = 0; since = 0; touched = 0; awake = true; link?.isPaused = false }
    func quit() {
        gone = true
        link?.invalidate(); link = nil
        Ink3D.shared?.town = nil
        Ink3D.shared?.reset()
        Sound.ambient()
        leave()
    }
}

// MARK: - Giao diện

struct TownView: View {
    @ObservedObject var town: TownModel
    var body: some View {
        ZStack {
            if town.broken.isEmpty {
                if town.ready { Ink3DView().ignoresSafeArea() } else { Text(T("Đang ra phố…", "Walking into town…")).font(Theme.title(24)) }
                TownPad(town: town).ignoresSafeArea().accessibilityLabel(T("Phố núi. Chạm để đi, kéo để chạy, hai ngón để xoay", "Hill town. Tap to walk, drag to run, two fingers to turn"))
            } else {
                Text(T("Máy này chưa dựng được cảnh 3D.", "This phone can't show the 3D scene yet.") + "\n" + town.broken).font(Theme.hand(18)).multilineTextAlignment(.center).padding(30)
            }
            VStack(spacing: 8) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(T("Phố núi", "Hill town")).font(Theme.title(22)).padding(.horizontal, 12).padding(.vertical, 2).panel(radius: 12)
                        Text(town.got >= 6 ? T("Đủ sáu món. Phố yên rồi, cứ dạo thôi", "All six found. Enjoy the quiet") : T("Kỷ niệm \(town.got)/6", "Keepsakes \(town.got)/6")).font(Theme.hand(18)).padding(.horizontal, 11).padding(.vertical, 2).panel(radius: 12)
                        Text(town.meter.isEmpty ? T("Đang đo tốc độ", "Measuring") : town.meter).font(Theme.hand(14)).monospacedDigit().padding(.horizontal, 9).padding(.vertical, 1).panel(radius: 10)
                    }.allowsHitTesting(false)
                    Spacer()
                    BigButton(title: T("Về trại", "Camp"), fill: Theme.white, height: 46, size: 18) { town.quit() }.frame(width: 96)
                }
                if !town.word.isEmpty { Text(town.word).font(Theme.title(22)).padding(.horizontal, 16).padding(.vertical, 5).panel(Theme.yellow, radius: 14).transition(.opacity).allowsHitTesting(false) }
                Spacer()
                HStack(spacing: 9) {
                    BigButton(title: town.dark ? T("Ban ngày", "Day") : T("Ban đêm", "Night"), fill: Theme.white, height: 50, size: 18) { town.dim() }
                    BigButton(title: town.high ? T("Xuống phố", "Land") : T("Bay lên", "Fly up"), fill: town.high ? Theme.yellow : Theme.white, height: 50, size: 18) { town.lift() }
                    BigButton(title: town.auto ? T("Thôi tự đi", "Stop") : T("Tự đi", "Auto"), fill: town.auto ? Theme.yellow : Theme.white, height: 50, size: 18) { town.setAuto(!town.auto) }
                }
            }
            .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 10)
        }
        .foregroundColor(Theme.ink)
        .animation(.easeInOut(duration: 0.2), value: town.word)
        .stayAwake(town.awake && town.broken.isEmpty)
    }
}

/// Một ngón: chạm để tới, kéo để chạy. Hai ngón: xoay, nghiêng, phóng.
private struct TownPad: UIViewRepresentable {
    let town: TownModel
    final class Pad: UIView {
        weak var town: TownModel?
        private var first: UITouch?, from = CGPoint.zero, dragged = false, pair: (CGPoint, CGPoint)?
        private var all: Set<UITouch> = []
        override init(frame: CGRect) { super.init(frame: frame); isMultipleTouchEnabled = true; isAccessibilityElement = true; accessibilityTraits = .allowsDirectInteraction }
        required init?(coder: NSCoder) { nil }
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {
            all = all.filter { $0.phase != .ended && $0.phase != .cancelled }
            all.formUnion(t)
            if all.count == 1, let a = t.first { first = a; from = a.location(in: self); dragged = false } else { first = nil; town?.push(.zero); pair = spots() }
        }
        override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
            if all.count >= 2 {
                guard let n = spots(), let o = pair else { pair = spots(); return }
                let a = CGVector(dx: o.1.x - o.0.x, dy: o.1.y - o.0.y), b = CGVector(dx: n.1.x - n.0.x, dy: n.1.y - n.0.y), la = max(20, hypot(a.dx, a.dy)), lb = max(20, hypot(b.dx, b.dy))
                var twist = atan2(b.dy, b.dx) - atan2(a.dy, a.dx)
                twist = atan2(sin(twist), cos(twist))
                let dx = (n.0.x + n.1.x - o.0.x - o.1.x) / 2, dy = (n.0.y + n.1.y - o.0.y - o.1.y) / 2
                town?.look(turn: dx * 0.008 + twist, tilt: dy * 0.005, zoom: lb / la)
                pair = n
                return
            }
            guard let f = first, t.contains(f), let town = town else { return }
            let p = f.location(in: self), d = CGVector(dx: p.x - from.x, dy: p.y - from.y), l = hypot(d.dx, d.dy)
            if l > 12 { dragged = true }
            guard dragged else { return }
            if town.high { let q = f.previousLocation(in: self); town.look(turn: (p.x - q.x) * 0.008, tilt: 0, zoom: 1); return }
            let k = min(1, l / 56) / max(1, l)
            town.push(CGVector(dx: d.dx * k, dy: d.dy * k))
            // Tay trôi xa thì gốc cần gạt đi theo, đổi hướng không phải kéo ngược cả quãng
            if l > 74 { from.x += d.dx * (1 - 74 / l); from.y += d.dy * (1 - 74 / l) }
        }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {
            if let f = first, t.contains(f) { if !dragged { town?.tap(f.location(in: self), in: bounds.size) }; town?.push(.zero); first = nil }
            all.subtract(t); pair = nil
            // Còn một ngón thì ngón đó thành cần gạt, không thành cú chạm
            if all.count == 1, let a = all.first { first = a; from = a.location(in: self); dragged = true }
        }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { town?.push(.zero); first = nil; all.subtract(t); pair = nil }
        private func spots() -> (CGPoint, CGPoint)? { let l = all.sorted { $0.hash < $1.hash }; return l.count >= 2 ? (l[0].location(in: self), l[1].location(in: self)) : nil }
    }
    func makeUIView(context: Context) -> Pad { let p = Pad(frame: .zero); p.town = town; return p }
    func updateUIView(_ p: Pad, context: Context) { p.town = town }
}
