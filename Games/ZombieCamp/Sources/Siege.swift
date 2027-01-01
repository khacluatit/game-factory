import SpriteKit
import SwiftUI

extension Arm {
    @MainActor var name: String { [T("Đội Nồi", "Pots"), T("Đội Xe Đạp", "Bikes"), T("Đội Ná", "Slings")][rawValue] }
    @MainActor var color: Color { Color(SiegeArt.tint(self)) }
}

/// Cầu nối giữa luật SiegeWar, bản đồ và giao diện. Bản thử: chưa thưởng, chưa lưu gì.
@MainActor
final class SiegeModel: ObservableObject {
    enum Stage { case pick, war, over }
    struct Card: Equatable { var arm = Arm.pot, lead = 0, phase = Convoy.Phase.home, ready = 0, hurt = 0, part = 0.0, can = false, edge = 0 }
    struct Hud: Equatable { var secs = 0, hold = 100, beat = 0, loaded = false, charge = 0.0, open = false, exit = false, fighting = false, mine = 0, theirs = 0, march = 0, canMove = false, foes: [Int] = [], now = 0; var cards: [Card] = []; var foeArm = Arm.pot }

    @Published private(set) var stage = Stage.pick
    @Published private(set) var hud = Hud()
    @Published private(set) var banner = ""
    @Published private(set) var won = false
    @Published private(set) var place: Vec?
    @Published var paused = false
    @Published var auto = false
    @Published var hard = 0
    private(set) var war: SiegeWar?
    private(set) var scene = SiegeScene.make()
    private(set) var felled = 0, flares = 0, sharp = 0, dodged = 0, burned = 0
    private var acc = 0.0, bannerLeft = 0.0, endWait = 0.0, gone = false
    private var pilot = WarPilot(seed: 1)
    private let shot: String?
    private(set) var loops = 0
    let leave: () -> Void
    static let grits = [1.15, 1.35, 1.5]
    static var names: [String] { [T("Chợ Nổi", "Floating Market"), T("Cầu Sắt", "Iron Bridge"), T("Hải Đăng", "Lighthouse")] }
    /// Thứ tự ba đội giữ trại của từng mức.
    static let guards: [[Arm]] = [[.sling, .pot, .bike], [.pot, .bike, .sling], [.bike, .sling, .pot]]
    var name: String { Self.names[hard] }

    init(shot: String? = nil, leave: @escaping () -> Void) {
        self.shot = shot
        self.leave = leave
        guard let s = shot, s != "siege_pick" else { return }
        hard = s == "siege_over" ? 0 : 1
        start(seed: 7)
        auto = s != "siege"
        let until = s == "siege_go" ? 7.0 : s == "siege_mid" ? 34 : s == "siege_over" ? 400 : 0
        while let w = war, w.result == nil, w.time < until { pilot.think(w, 0.05); w.step(0.05); for e in w.drain() { note(e) } }
        if war?.result != nil { finish() }
        sync()
    }

    func start(seed: UInt64 = .random(in: 1...UInt64.max / 2)) {
        guard !gone else { return }
        let w = SiegeWar(grit: Self.grits[hard], squads: Self.guards[hard], seed: seed)
        war = w
        pilot = WarPilot(seed: seed)
        // Trong game máy đánh giúp không tự dời trại: mức Khó vẫn cần người
        if shot == nil { pilot.near = false; pilot.miss = 0.3; auto = false }
        scene = SiegeScene.make()
        scene.war = w
        scene.model = self
        acc = 0; bannerLeft = 0; endWait = 0; banner = ""; place = nil
        felled = 0; flares = 0; sharp = 0; dodged = 0; burned = 0
        paused = false
        stage = .war
        say(T("Chạm một đội ở dưới để hành quân", "Tap a squad below to march"), 4)
        sync()
        if shot == nil { Sound.music(.battle, volume: 0.42, over: 0.8); Sound.ambient(fire: 0.1, day: 0.2, woods: 0.3) }
    }
    func hold() { if stage == .war, shot == nil { paused = true } }
    func back() { war = nil; paused = false; stage = .pick; if shot == nil { Sound.music(.night, volume: 0.3) } }
    func quit() { gone = true; war = nil; Sound.ambient(); leave() }

    func tick(_ raw: Double) {
        guard stage == .war, !paused, let w = war else { return }
        bannerLeft -= raw
        if bannerLeft <= 0, !banner.isEmpty { banner = "" }
        if w.result != nil { endWait -= raw; if endWait <= 0 { finish() }; return }
        acc += min(raw, 0.1) * (shot == "siege_loop" ? 3 : 1)
        while acc >= 0.05, w.result == nil {
            acc -= 0.05
            if auto { pilot.think(w, 0.05) }
            w.step(0.05)
            let ev = w.drain()
            if !ev.isEmpty { for e in ev { note(e) }; scene.apply(ev) }
        }
        sync()
    }

    private func say(_ t: String, _ s: Double = 1.8) { banner = t; bannerLeft = s }
    private func note(_ e: WarEvent) {
        switch e {
        case .set(let i): say(T("\(Arm.allCases[i].name) đã xuất phát", "\(Arm.allCases[i].name) are on their way"), 1.3)
        case .aid(let n): if bannerLeft <= 0 { say(T("Trại bạn giúp chữa \(n) thương binh", "Allies patched up \(n) wounded"), 1.3) }
        case .moved: say(T("Đã dời trại, đường đi còn \(Int((war?.march ?? 0).rounded(.up))) giây", "Camp moved, trips now \(Int((war?.march ?? 0).rounded(.up)))s"))
        case .beat(_, .flare): flares += 1
        case .beat(_, .shot(_, let s)): if s { sharp += 1 }
        case .beat(_, .foeFlare): burned += 1
        case .beat(_, .left): dodged += 1
        case .beat(_, .fell): felled += 1; say(T("Hạ một đội giữ trại!", "A defending squad is down!"))
        case .beat(_, .routed): say(T("Đội này kiệt sức, đang rút về", "That squad is spent and heading home"))
        case .won: endWait = 1.8; Sound.play("cheer"); Sound.winHaptic()
        case .lost: endWait = 1; Sound.play("lose")
        default: break
        }
    }

    private func finish() {
        guard let w = war, let r = w.result else { return }
        won = r
        if shot == "siege_loop" { loops += 1; hard = loops % 3; start(seed: UInt64(loops + 1)); return }
        stage = .over
        if shot == nil { Sound.music(r ? .win : nil, volume: 0.45, over: 0.4) }
    }

    // MARK: Người chơi

    func send(_ i: Int) {
        guard stage == .war, !paused, let w = war, w.result == nil else { return }
        if w.send(i) { Sound.play("ui_main"); Sound.tapHaptic(); flush() }
        else { Sound.play("ui_no"); if w.convoys[i].phase == .home { say(T("Đội này cần ít nhất 80 lính khỏe", "This squad needs 80 fit soldiers")) } }
    }
    func shoot() { guard stage == .war, let w = war, hud.loaded, !paused else { return }; w.shoot(); Sound.tapHaptic(); flush() }
    func retreat() { guard stage == .war, let w = war, w.trip != nil, w.result == nil, !paused else { return }; w.retreat(); Sound.play("whistle", volume: 0.7); flush() }
    /// Chọn chỗ dời trại. Chạm sát quá thì tự lùi về chỗ gần nhất được phép; không được thì nói lý do.
    func pick(_ v: Vec, others: [Vec]) -> Vec? {
        guard stage == .war, !paused, let w = war, w.result == nil else { return nil }
        place = nil
        guard w.canMove else {
            say(w.moveWait > 0 && w.convoys.allSatisfy { $0.phase == .home } ? T("Vừa dời xong, chờ \(Int(w.moveWait.rounded(.up))) giây nữa", "Just moved, wait \(Int(w.moveWait.rounded(.up)))s") : T("Chờ cả ba đội về rồi mới dời trại được", "All three squads must be home to move camp"))
            return nil
        }
        var p = Vec(x: min(330, max(60, v.x)), y: min(700, v.y))
        let d = p.distance(to: w.foeSpot), least = SiegeWar.closest + 1
        if d < least { p = Vec(x: p.x, y: w.foeSpot.y + (least * least - (p.x - w.foeSpot.x) * (p.x - w.foeSpot.x)).squareRoot()) }
        guard !others.contains(where: { $0.distance(to: p) < 68 }) else { say(T("Chỗ này sát trại khác quá", "Too close to another camp")); return nil }
        place = p
        return p
    }
    func move() {
        guard let w = war, let p = place else { return }
        place = nil
        scene.clearSpot()
        if w.move(to: p) { Sound.play("build"); flush() }
    }
    private func flush() { guard let w = war else { return }; let ev = w.drain(); for e in ev { note(e) }; scene.apply(ev); sync() }

    func sync() {
        guard let w = war else { return }
        var h = Hud()
        h.secs = Int(w.left.rounded(.up))
        h.hold = Int((w.hold * 100).rounded(.up))
        h.march = Int(w.march.rounded(.up))
        h.canMove = w.canMove
        let now = w.trip?.foes ?? w.foes
        h.foes = now.map { Int($0.count.rounded()) }
        h.now = w.trip?.squad ?? now.firstIndex { $0.alive } ?? 0
        h.foeArm = now[h.now].arm
        if let t = w.trip, w.result == nil {
            h.fighting = true
            h.beat = t.beat
            h.loaded = t.loaded
            h.charge = min(1, Double(t.charge) / Double(SiegeRule.charge))
            h.open = t.open
            h.exit = t.exit
            h.mine = Int(t.mine.count.rounded())
            h.theirs = Int(t.foe.count.rounded())
        }
        h.cards = w.convoys.indices.map { i in
            let c = w.convoys[i], e = c.arm.prey == h.foeArm ? 1 : h.foeArm.prey == c.arm ? -1 : 0
            return Card(arm: c.arm, lead: c.lead, phase: c.phase, ready: Int((w.front == i ? w.trip?.mine.count ?? c.aboard : c.phase == .home ? c.ready : c.aboard).rounded()), hurt: Int(c.hurt.rounded()), part: c.phase == .going || c.phase == .back ? (c.part * 20).rounded() / 20 : 0, can: w.canSend(i), edge: e)
        }
        if place != nil, !w.canMove { place = nil; scene.clearSpot() }
        if h != hud { hud = h }
    }
}

// MARK: - Giao diện

struct SiegeView: View {
    @ObservedObject var siege: SiegeModel
    var body: some View {
        ZStack { if siege.stage == .pick { SiegePick(siege: siege) } else { SiegePlay(siege: siege) } }
            .foregroundColor(Theme.ink)
            .animation(.easeInOut(duration: 0.25), value: siege.stage)
    }
}

private struct ArmIcon: View {
    let arm: Arm
    var foe = false
    var size: CGFloat = 30
    private static var cache: [Int: UIImage] = [:]
    private var image: UIImage {
        let k = arm.rawValue * 2 + (foe ? 1 : 0)
        if let i = Self.cache[k] { return i }
        let i = UIImage(cgImage: SiegeArt.unit(arm, foe: foe).cgImage())
        Self.cache[k] = i
        return i
    }
    var body: some View { Image(uiImage: image).resizable().scaledToFit().frame(width: size, height: size) }
}

private struct SiegePick: View {
    @ObservedObject var siege: SiegeModel
    private func row(_ n: String, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 9) { Text(n).font(Theme.title(17)).frame(width: 26, height: 26).panel(Theme.yellow, radius: 8, line: 2); Text(t).font(Theme.hand(19)).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }
    }
    var body: some View {
        VStack(spacing: shortScreen ? 8 : 14) {
            HStack {
                Text(T("Đánh căn cứ", "Base attack")).font(Theme.title(27)).lineLimit(1).minimumScaleFactor(0.7)
                Text(T("bản thử", "test")).font(Theme.hand(18)).padding(.horizontal, 9).padding(.vertical, 2).panel(Theme.yellow, radius: 10, line: 2)
                Spacer()
                Button { Sound.play("ui_close"); siege.quit() } label: { Text(T("Về trại", "Camp")).font(Theme.title(19)).padding(.horizontal, 14).frame(height: 44).panel(radius: 15) }.buttonStyle(.plain)
            }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: shortScreen ? 8 : 12) {
                    row("1", T("Gửi ba đội xe ra vào liên tục. Hạ hết ba đội giữ trại trong 3 phút rưỡi là thắng.", "Keep three truck squads cycling. Beat all three defending squads within 3½ minutes."))
                    row("2", T("Nồi thắng Xe Đạp, Xe Đạp thắng Ná, Ná thắng Nồi. Nhìn đội đang giữ trại mà chọn.", "Pots beat Bikes, Bikes beat Slings, Slings beat Pots. Pick against the defenders."))
                    row("3", T("Nhịp 11 mình bùng lửa. Bắn nồi áp suất ngay lúc đó, rồi rút trước nhịp 14 để né đòn của họ. Đội mới ra thì nhịp đếm lại.", "On beat 11 you flare up. Fire the pressure pot right then, and pull out before beat 14. Beats restart with each new squad."))
                    row("4", T("Chạm đất trống để dời trại tới gần địch, đường đi ngắn lại.", "Tap open ground to move camp closer and shorten the trip."))
                    HStack(spacing: 0) {
                        ForEach(Arm.allCases, id: \.self) { a in VStack(spacing: 0) { ArmIcon(arm: a, size: 46); Text(a.name).font(Theme.title(15)) }.frame(maxWidth: .infinity) }
                    }.padding(.vertical, 8).panel(radius: 16)
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(T("Giữ \(siege.name)", "Holding \(siege.name)")).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(T("Máy giữ, khỏe hơn mình \(Int((SiegeModel.grits[siege.hard] - 1) * 100 + 0.5))%", "Computer, \(Int((SiegeModel.grits[siege.hard] - 1) * 100 + 0.5))% stronger")).font(Theme.hand(17)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 4)
                        ForEach(Array(SiegeModel.guards[siege.hard].enumerated()), id: \.offset) { i, a in
                            if i > 0 { Text("›").font(Theme.title(18)) }
                            ArmIcon(arm: a, foe: true, size: shortScreen ? 32 : 38)
                        }
                    }.padding(.horizontal, 14).padding(.vertical, 8).panel(Theme.paper, radius: 16)
                }.padding(.horizontal, 3).padding(.vertical, 4)
            }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Button { Sound.play("ui_tap"); siege.hard = i } label: {
                        VStack(spacing: -3) { Text([T("Dễ", "Easy"), T("Vừa", "Normal"), T("Khó", "Hard")][i]).font(Theme.title(18)); Text(SiegeModel.names[i]).font(Theme.hand(16)) }
                            .frame(maxWidth: .infinity).frame(height: 54).panel(siege.hard == i ? Theme.yellow : Theme.white, radius: 14, line: siege.hard == i ? 4 : 2.5).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            BigButton(title: T("Vây trại \(siege.name)", "Besiege \(siege.name)"), height: shortScreen ? 54 : 64) { siege.start() }.padding(.bottom, 8)
        }
        .padding(.horizontal, 16).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
    }
}

private struct SiegePlay: View {
    @ObservedObject var siege: SiegeModel
    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top, low = geo.safeAreaInsets.bottom
            ZStack {
                SpriteView(scene: siege.scene, options: [.ignoresSiblingOrder]).id(ObjectIdentifier(siege.scene)).ignoresSafeArea()
                VStack(spacing: 7) {
                    bar
                    if siege.stage == .war, !siege.banner.isEmpty {
                        Text(siege.banner).font(Theme.title(17)).foregroundColor(Theme.white).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 16).padding(.vertical, 5).frame(maxWidth: .infinity)
                            .background(LinearGradient(colors: [.clear, Theme.ink.opacity(0.72), .clear], startPoint: .leading, endPoint: .trailing)).allowsHitTesting(false)
                    }
                    Spacer()
                    if siege.stage == .war {
                        if siege.place != nil { BigButton(title: T("Dời trại tới đây", "Move camp here"), height: 50, size: 20) { siege.move() }.padding(.horizontal, 60) }
                        if siege.hud.fighting { fight } else if siege.war?.result == nil { quiet }
                        cards
                    }
                }
                .padding(.horizontal, 10).padding(.top, top > 30 ? 2 : 10).padding(.bottom, low > 0 ? 0 : 8)
                if siege.stage == .over { SiegeResult(siege: siege).transition(.move(edge: .bottom)) }
                if siege.paused { pause }
            }
            .onAppear { fit(top, low) }
            .onChange(of: ObjectIdentifier(siege.scene)) { _ in fit(top, low) }
        }
        .animation(.easeOut(duration: 0.15), value: siege.hud.fighting)
        .animation(.easeOut(duration: 0.15), value: siege.place == nil)
    }
    private func fit(_ top: CGFloat, _ low: CGFloat) { siege.scene.inset = (top: max(top, 10) + (shortScreen ? 62 : 84), bottom: max(low, 10) + 196); siege.scene.layout() }

    private var bar: some View {
        HStack(spacing: 8) {
            Text("\(siege.hud.secs / 60):\(String(format: "%02d", siege.hud.secs % 60))").font(Theme.title(20)).monospacedDigit().foregroundColor(siege.hud.secs <= 30 ? Theme.danger : Theme.ink).frame(width: 62, height: 54).panel(Theme.yellow, radius: 15)
            VStack(spacing: 1) {
                HStack(spacing: 4) { Text(T("Trại \(siege.name) · máy", "\(siege.name) · computer")).font(Theme.title(14)).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 2); Text("\(siege.hud.hold)%").font(Theme.title(15)) }
                HStack(spacing: 6) {
                    ForEach(Array(siege.hud.foes.enumerated()), id: \.offset) { i, n in
                        HStack(spacing: 1) { ArmIcon(arm: siege.war?.foes[i].arm ?? .pot, foe: true, size: 22).grayscale(n <= 1 ? 1 : 0); Text(n <= 1 ? T("gục", "down") : "\(n)").font(Theme.title(13)).monospacedDigit() }
                            .padding(.horizontal, 5).frame(height: 24).background(SketchRect(radius: 8).fill(i == siege.hud.now ? Theme.yellow : Color.clear)).opacity(n <= 1 ? 0.5 : 1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 10).frame(height: 54).panel(radius: 15)
            Button { Sound.play("ui_open"); siege.paused = true } label: { HStack(spacing: 6) { Capsule().frame(width: 6, height: 20); Capsule().frame(width: 6, height: 20) }.frame(width: 50, height: 54).panel(radius: 15) }
                .buttonStyle(.plain).disabled(siege.stage != .war).accessibilityLabel(T("Tạm dừng", "Pause"))
        }
    }

    /// Dải nhịp: lửa của mình ở nhịp 11, đòn của họ ở nhịp 14.
    private var fight: some View {
        let b = siege.hud.beat, base = b <= 14 ? 0 : (b - 5) / 10 * 10, open = siege.hud.open, out = siege.hud.exit, now = open && siege.hud.loaded
        return HStack(spacing: 8) {
            VStack(spacing: 2) {
                HStack { Text("\(siege.hud.mine)").foregroundColor(Color(red: 0.2, green: 0.5, blue: 0.16)); Spacer(); Text(now ? T("BẮN NỒI NGAY!", "FIRE NOW!") : out ? T("RÚT NGAY LÚC NÀY!", "PULL OUT NOW!") : T("nhịp \(b)", "beat \(b)")).foregroundColor(out ? Theme.danger : Theme.ink); Spacer(); Text("\(siege.hud.theirs)").foregroundColor(Theme.danger) }.font(Theme.title(15)).monospacedDigit()
                HStack(spacing: 2) {
                    ForEach(1..<15, id: \.self) { i in
                        let n = base + i, mine = i == 11, foe = i == 14
                        ZStack {
                            RoundedRectangle(cornerRadius: 3).fill(n <= b ? (mine ? Theme.flame : foe ? Theme.danger : Theme.ink.opacity(0.75)) : (mine ? Theme.flame.opacity(0.45) : foe ? Theme.danger.opacity(0.4) : i == 12 || i == 13 ? Theme.grass : Color(white: 0.86)))
                            if mine { Image("fire").resizable().scaledToFit().padding(-3) } else if foe { Image("fx_ko").resizable().scaledToFit().padding(-3) }
                        }.frame(height: mine || foe ? 20 : 13)
                    }
                }.frame(height: 22)
            }
            .padding(.horizontal, 9).frame(height: 62).panel(radius: 14)
            act(T("Bắn\nnồi", "Fire"), siege.hud.loaded ? (open ? Theme.yellow : Theme.sand) : Color(white: 0.85), siege.hud.charge, siege.hud.loaded) { siege.shoot() }
            act(T("Rút\nquân", "Pull\nout"), out && !now ? Theme.grass : Theme.white, 1, true) { siege.retreat() }
        }
    }
    private func act(_ t: String, _ c: Color, _ p: Double, _ on: Bool, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            Text(t).font(Theme.title(15)).multilineTextAlignment(.center).lineSpacing(-4).minimumScaleFactor(0.7).padding(.horizontal, 6).frame(width: 62, height: 62).panel(c, radius: 15, line: on ? 3.5 : 2)
                .overlay(alignment: .bottom) { if p < 1 { Capsule().fill(Theme.flame).frame(width: 46 * p, height: 5).padding(.bottom, 6) } }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!on)
    }
    private var quiet: some View {
        HStack {
            Text(siege.hud.canMove ? T("Đường đi \(siege.hud.march) giây. Chạm đất trống để dời trại.", "Trip: \(siege.hud.march)s. Tap open ground to move camp.") : T("Không ai đánh thì bên kia gọi quân dậy!", "Leave them alone and they regroup!")).font(Theme.hand(18)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 12).frame(height: 36).panel(radius: 13)
        }.frame(height: 62, alignment: .bottom)
    }

    private var cards: some View {
        HStack(spacing: 7) {
            ForEach(Array(siege.hud.cards.enumerated()), id: \.offset) { i, c in card(i, c) }
            Button { Sound.play("ui_tap"); siege.auto.toggle() } label: {
                Text(siege.auto ? T("Tự\nđánh\nBật", "Auto\nOn") : T("Tự\nđánh\nTắt", "Auto\nOff")).font(Theme.title(13)).multilineTextAlignment(.center).lineSpacing(-4).frame(width: 46, height: 104).panel(siege.auto ? Theme.yellow : Theme.white, radius: 14).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }
    private func state(_ c: SiegeModel.Card) -> String {
        switch c.phase {
        case .home: return c.can ? T("Hành quân", "March") : T("Đang hồi", "Healing")
        case .going: return T("Đang đi", "On the way")
        case .waiting: return T("Chờ vào", "Waiting")
        case .fighting: return T("Đang đánh", "Fighting")
        case .back: return T("Đang về", "Returning")
        }
    }
    private func card(_ i: Int, _ c: SiegeModel.Card) -> some View {
        Button { siege.send(i) } label: {
            VStack(spacing: 0) {
                HStack(spacing: 2) { Image(RaidArt.person(c.lead)).resizable().scaledToFit().frame(width: 32, height: 34); ArmIcon(arm: c.arm, size: 32) }
                Text(c.arm.name).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 5) {
                    Text("\(c.ready)").foregroundColor(Theme.ink)
                    if c.hurt > 0 { Text("+\(c.hurt)").foregroundColor(Theme.danger) }
                }.font(Theme.title(14)).monospacedDigit()
                Text(state(c)).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.7).foregroundColor(c.can ? Theme.ink : Theme.ink.opacity(0.6))
                    .frame(maxWidth: .infinity).frame(height: 20).background(ZStack(alignment: .leading) { SketchRect(radius: 6).fill(c.can ? Theme.yellow : Color(white: 0.86)); GeometryReader { g in Rectangle().fill(c.arm.color.opacity(0.5)).frame(width: g.size.width * c.part) } }.clipShape(SketchRect(radius: 6)))
            }
            .padding(5).frame(maxWidth: .infinity).frame(height: 104).panel(c.phase == .home ? Theme.white : Theme.sand, radius: 14, line: c.can && c.edge > 0 ? 4.5 : 3)
            .overlay(alignment: .topTrailing) {
                if c.edge != 0 { Text(c.edge > 0 ? T("khắc chế", "strong") : T("bị khắc", "weak")).font(Theme.title(11)).padding(.horizontal, 5).background(SketchRect(radius: 6).fill(c.edge > 0 ? Theme.grass : Color(red: 1, green: 0.75, blue: 0.68))).offset(x: 2, y: -7) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(c.arm.name), \(c.ready), \(state(c))")
    }

    private var pause: some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text(T("Tạm dừng", "Paused")).font(Theme.title(34))
                BigButton(title: T("Tiếp tục", "Resume"), height: 64) { siege.paused = false }
                BigButton(title: T("Đánh lại", "Restart"), fill: Theme.white, height: 56, size: 22) { siege.start() }
                BigButton(title: T("Chọn trại khác", "Other camp"), fill: Theme.white, height: 56, size: 22) { siege.back() }
                BigButton(title: T("Về trại", "Back to camp"), fill: Theme.white, height: 56, size: 22) { siege.quit() }
            }.padding(.horizontal, 30).padding(.top, 18).padding(.bottom, 28).panel(Theme.paper, radius: 28, line: 4).padding(.horizontal, 44)
        }
    }
}

private struct SiegeResult: View {
    @ObservedObject var siege: SiegeModel
    private var why: String {
        if siege.won { return T("Trại \(siege.name) giương cờ trắng, còn \(siege.hud.secs) giây.", "\(siege.name) gave in with \(siege.hud.secs)s to spare.") }
        if siege.burned >= 3 { return T("Bị dính đòn lớn \(siege.burned) lần. Thử rút trước nhịp 14.", "You ate \(siege.burned) big hits. Pull out before beat 14.") }
        if siege.sharp == 0 { return T("Chưa bắn nồi trúng lúc họ hở sườn lần nào. Bắn ngay sau nhịp 11.", "You never hit their open flank. Fire right after beat 11.") }
        if siege.hud.hold > 35 { return T("Trại họ còn \(siege.hud.hold)%. Chọn đội có chữ khắc chế, dời trại lại gần và gửi xe liên tục.", "They still hold \(siege.hud.hold)%. Use squads marked strong, move camp closer and keep trucks cycling.") }
        return T("Thiếu một chút thôi. Chọn đội có chữ khắc chế và đừng để họ nghỉ.", "So close. Use squads marked strong and give them no rest.")
    }
    private func line(_ a: String, _ b: Int) -> some View { HStack { Text(a).font(Theme.hand(19)); Spacer(); Text("\(b)").font(Theme.title(18)).monospacedDigit() } }
    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 9) {
                Text(siege.won ? T("Hạ trại rồi!", "The camp has fallen!") : T("Trại họ còn đứng vững", "Their camp still stands")).font(Theme.title(29)).lineLimit(1).minimumScaleFactor(0.7)
                Text(why).font(Theme.hand(20)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 2) {
                    line(T("Chuyến xe đã gửi", "Trips sent"), siege.war?.trips ?? 0)
                    line(T("Đội giữ trại đã hạ", "Defending squads beaten"), siege.felled)
                    line(T("Lần bùng lửa", "Flare-ups"), siege.flares)
                    line(T("Bắn trúng lúc hở sườn", "Flank shots"), siege.sharp)
                    line(T("Lần dính đòn lớn của họ", "Big hits taken"), siege.burned)
                }.padding(.horizontal, 14).padding(.vertical, 8).panel(radius: 16)
                Text(T("Bản thử: chưa có thưởng, không đổi gì ở trại. Không ai chết, chỉ cần nghỉ.", "Test build: no rewards, camp unchanged. Nobody dies, they just rest.")).font(Theme.hand(16)).multilineTextAlignment(.center)
                BigButton(title: siege.won && siege.hard < 2 ? T("Đánh trại kế", "Next camp") : siege.won ? T("Đánh lại", "Again") : T("Phục thù", "Revenge"), height: 60) { if siege.won, siege.hard < 2 { siege.hard += 1 }; siege.start() }
                HStack(spacing: 12) {
                    BigButton(title: T("Chọn trại", "Pick camp"), fill: Theme.white, height: 50, size: 19) { siege.back() }
                    BigButton(title: T("Về trại", "Camp"), fill: Theme.white, height: 50, size: 19) { siege.quit() }
                }
            }
            .padding(.horizontal, 22).padding(.top, 14).padding(.bottom, shortScreen ? 22 : 38)
            .background(ZStack { SketchRect(radius: 28).fill(siege.won ? Theme.sand : Theme.paper); PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28)); SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4) }.padding(.horizontal, -4).padding(.bottom, -40))
        }.ignoresSafeArea(edges: .bottom)
    }
}
