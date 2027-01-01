import SpriteKit
import SwiftUI

/// Chữ dùng trong trận đột kích.
@MainActor
enum RaidText {
    static func name(_ look: Int) -> String { look == Roster.boot ? T("Ủng", "Boots") : Person(id: look, job: nil).name }
    static func skill(_ look: Int) -> String { look == Roster.boot ? T("Dậm chân!", "Big stomp!") : AllyBook.skillName(look) }
    /// Chiêu trong đột kích khác chiêu giữ trại, nên có lời riêng. Đúng theo tác dụng ở 0 sao.
    static func about(_ look: Int) -> String {
        [T("Rìu bay trúng 2 người", "Axe hits 2"), T("Cả đội đánh nhanh", "Team hits faster"), T("Cả đội đánh mạnh", "Team hits harder"), T("Một đòn rất mạnh", "One huge hit"),
         T("Đánh 3, làm chậm cả nhóm", "Hits 3, slows all"), T("Choáng 3 người", "Stuns 3"), T("Cả đội đánh nhanh", "Team hits faster"), T("Choáng và đánh 2 người", "Stuns and hits 2"),
         T("Quét 3 người", "Sweeps 3"), T("Khiên cho cả đội", "Shields the team"), T("Hồi máu cả đội", "Heals the team"), T("Choáng 3 người", "Stuns 3"), T("Choáng 1, tự bọc khiên", "Stuns 1, shields self")][look % Roster.count]
    }
    static func role(_ r: Role) -> String { [T("Đột kích", "Strike"), T("Phòng thủ", "Guard"), T("Hỗ trợ", "Support")][r.rawValue] }
}

extension Temper {
    var ground: Int { [3, 2, 2, 1, 1, 4][rawValue] }
    @MainActor var name: String { [T("Cầu Sắt", "Iron Bridge"), T("Chợ Nổi", "Floating Market"), T("Nhà Ga", "The Station"), T("Rừng Sâu", "Deep Forest"), T("Đồi Gió", "Windy Hill"), T("Hải Đăng", "Lighthouse")][rawValue] }
    /// Mối nguy riêng của trại, một câu ngắn.
    @MainActor var about: String { [T("Xe tông dọc sân", "Ramming carts"), T("Mưa trái cây, nồi súp", "Fruit rain, soup pots"), T("Tàu chạy ngang", "Crossing train"), T("Tối om, bụi có zombie", "Dark, ambush bushes"), T("Gió giật, gỗ lăn", "Gusts, rolling logs"), T("Đèn quét nóng rát", "Burning searchlight")][rawValue] }
    /// Mẹo nói ngay đầu trận.
    @MainActor var hint: String { [T("Xe tông sắp lao! Đứng vào lối không đỏ", "Carts incoming! Stand in the clear lane"), T("Đập hai nồi súp trước, chúng hồi máu cho địch", "Smash the soup pots, they heal the enemy"), T("Dụ địch ra đường ray cho tàu cán", "Lure them onto the train track"), T("Bụi có mắt vàng: lại gần là zombie nhảy ra", "Yellow eyes in a bush mean an ambush"), T("Gỗ lăn nhắm vào bạn, gió đẩy lệch chân", "Logs aim at you, wind pushes you"), T("Né luồng đèn, hoặc đập hai tháp cho đèn tắt", "Avoid the light, or break both towers")][rawValue] }
}

/// Cầu nối giữa luật RaidGame, màn vẽ và giao diện. Bản thử: chưa thưởng, chưa lưu gì.
@MainActor
final class RaidModel: ObservableObject {
    enum Stage { case pick, fight, over }
    struct Face: Equatable { var look = 0, hp = 1.0, ready = 0.0, up = true }
    struct Hud: Equatable { var secs = 100, flame = 0, hp = 100, foes = 0, boss = 100, heat = 0; var open = false, hot = false; var roll = 1.0; var faces: [Face] = []; var tip = "" }

    @Published private(set) var stage = Stage.pick
    @Published private(set) var hud = Hud()
    @Published private(set) var won = false
    @Published var paused = false
    @Published var auto = false
    @Published var team = [0, 1, 2]
    @Published var foe = Temper.iron
    /// 0 dễ, 1 vừa, 2 khó.
    @Published var hard = 0
    private(set) var game: RaidGame?
    private(set) var scene = RaidScene.make()
    private(set) var captain = 3
    private(set) var best: (look: Int, damage: Int)?
    /// Sao cao nhất từng trại, từng mức khó.
    @Published private(set) var stars = UserDefaults.standard.dictionary(forKey: "raid.stars") as? [String: Int] ?? [:]
    @Published private(set) var fresh = false
    private var slow = 0.0, met: Set<Int> = []
    private var acc = 0.0, freeze = 0.0, endWait = 0.0, hint = 0.0, hintText = ""
    private var dealt: [Int: Int] = [:]
    private var used = false
    private var pilot = RaidPilot(seed: 1)
    private let shot: String?
    let leave: () -> Void

    init(shot: String? = nil, leave: @escaping () -> Void) {
        self.shot = shot
        self.leave = leave
        guard let s = shot else { return }
        if s == "raid_pick" { return }
        if s.hasPrefix("raid_c"), let n = Int(s.dropFirst(6)), let t = Temper(rawValue: n) { foe = t; team = [[0, 3, 10], [1, 12, 10], [5, 8, 11], [9, 7, 4], [6, 2, 12], [0, 1, 2]][n]; hard = 1 }
        start(seed: s == "raid_loop" ? 1 : 7)
        auto = s != "raid"
        // Tua tới đoạn cần soi
        let until = s == "raid" || s == "raid_auto" ? 0.0 : s == "raid_fire" ? 90 : s == "raid_over" ? 90 : s == "raid_lose" ? 0 : s == "raid_loop" ? 0 : s.hasPrefix("raid_c") ? 13 : 9
        while let g = game, g.result == nil, g.time < until || (s.hasPrefix("raid_c") && g.time < 40 && !g.dangers.contains { $0.kind.rawValue > 1 && !$0.live && $0.t > 0.3 } && g.beam == nil), !(s == "raid_fire" && g.flame > 0.5) { pilot.think(g, 0.05); g.step(0.05) }
        if let g = game { for e in g.drainEvents() { count(e) }; if g.result != nil { finish() } }
        if s == "raid_lose" { won = false; stage = .over }
        sync()
    }

    /// Cấp hai bên theo mức khó: đội mình luôn cấp 10.
    func start(seed: UInt64 = .random(in: 1...UInt64.max / 2)) {
        guard team.count == 3, !left else { return }
        let n = hard == 0 ? 2 : 3, level = [10, 7, 13][hard]
        let camp = WorldCamp(temper: foe, team: foe.squad.prefix(n).map { Fighter(look: $0, level: level) })
        captain = (1..<12).filter { !foe.squad.contains($0) && !team.contains($0) }[foe.rawValue % 5]
        game = RaidGame(mine: team.map { Fighter(look: $0, level: 10) }, camp: camp, seed: seed)
        pilot = RaidPilot(seed: seed)
        scene = RaidScene.make()
        scene.model = self
        scene.game = game
        acc = 0; freeze = 0; endWait = 0; hint = 0; hintText = ""; dealt = [:]; used = false; slow = 0; met = []; fresh = false; best = nil
        paused = false
        stage = .fight
        say(foe.hint, 4.5)
        sync()
        if shot == nil { Sound.music(.battle, volume: 0.42, over: 0.8); Sound.ambient(fire: 0.1, night: 0.2, woods: 0.5) }
    }

    /// App ra nền thì dừng trận.
    func hold() { if stage == .fight, shot == nil { paused = true } }
    func back() { game = nil; paused = false; stage = .pick; if shot == nil { Sound.music(.night, volume: 0.3) } }
    private var left = false
    func quit() { left = true; game = nil; Sound.ambient(); leave() }

    /// Phần đã trôi giữa hai bước luật, để vẽ mượt.
    var blend: Double { min(1, acc / 0.05) }
    /// Khựng lại một nhịp khi đòn chạm.
    func bite(_ t: Double) { freeze = max(freeze, t) }

    func tick(_ raw: Double) {
        guard stage == .fight, !paused, let g = game else { return }
        if freeze > 0 { freeze -= raw; return }
        slow -= raw
        if g.result != nil {
            endWait -= raw
            if endWait <= 0 { finish() }
            return
        }
        // Bước luật luôn là 0,05 giây như người chơi giả lập nên kết quả khớp nhau trên mọi máy
        acc += min(raw, 0.1) * (shot == "raid_loop" ? 3 : slow > 0 ? 0.35 : 1)
        while acc >= 0.05, g.result == nil {
            acc -= 0.05
            if auto { pilot.think(g, 0.05) }
            scene.remember()
            g.step(0.05)
            flush(g)
        }
        hint -= raw
        sync()
    }

    private func flush(_ g: RaidGame) {
        let ev = g.drainEvents()
        guard !ev.isEmpty else { return }
        for e in ev { count(e) }
        scene.apply(ev)
    }

    private func count(_ e: RaidEvent) {
        switch e {
        case .hit(let a, _, let d, _): if game?.units[a].side == 0 { dealt[a, default: 0] += d }
        case .danger(let d):
            // Lần đầu gặp đòn nào thì chỉ cách né đòn đó
            if met.insert(d.kind.rawValue).inserted { say(d.kind == .train ? T("Tàu tới! Ra khỏi đường ray", "Train! Off the track") : d.kind == .gate ? T("Vào lối không đỏ!", "Find the clear lane!") : d.by != nil ? T("Vùng đỏ sắp nổ: chạy hoặc lăn ra!", "Red zone: run or roll out!") : T("Né vùng đỏ!", "Dodge the red zone!")) }
            switch d.kind { case .train: Sound.play("whistle"); case .slam, .dash: Sound.play("bosswarn", volume: 0.8); case .gate: Sound.play("bosswarn", volume: 0.6); case .snare: Sound.play("rustle"); default: Sound.play("log_throw", volume: 0.6) }
        case .strike(let d):
            Sound.play([.slam: "bossslam", .dash: "collapse", .gate: "bossslam", .fruit: "wood", .train: "bossslam", .log: "wood", .snare: "crack"][d.kind] ?? "wood", volume: d.by == nil && d.kind != .train ? 0.6 : 0.9)
        case .dodge: slow = 0.28; Sound.play("star2", volume: 0.7); Sound.midHaptic()
        case .opened: say(T("Nó hở sườn! Dồn chiêu vào!", "It is wide open! Hit hard!")); Sound.play("star1")
        case .burst: Sound.play("fire_burst"); Sound.winHaptic()
        case .ambush: say(T("Phục kích!", "Ambush!")); Sound.play("zgroan")
        case .gust: say(T("Gió giật!", "Strong gust!")); Sound.play("dawn", volume: 0.3)
        case .brew: break
        case .horde: say(T("Lửa gọi zombie tới! Đừng để chúng dập", "The fire draws zombies! Protect it")); Sound.play("wave")
        case .skill(let id, _, _): if game?.units[id].side == 0 { used = true }
        case .rise: say(T("Minh dậy rồi!", "Minh is back up!")); Sound.play("rise")
        case .down(0): say(T("Minh ngồi thở! Tung chiêu giúp đội", "Minh needs a breath! Use skills"))
        case .won: endWait = 1.5; Sound.play("fire_burst"); Sound.winHaptic()
        case .lost: endWait = 1.1; Sound.play("lose")
        default: break
        }
    }

    private func say(_ t: String, _ s: Double = 1.9) { hintText = t; hint = s }

    private func finish() {
        guard let g = game, let r = g.result else { return }
        won = r
        best = dealt.max { $0.value < $1.value }.map { (g.units[$0.key].look, $0.value) }
        if shot == "raid_loop" {
            loops += 1
            let n = loops
            foe = Temper(rawValue: n % 6) ?? .iron
            hard = n % 3
            let a = n * 5 % 13
            team = [a, (a + 4) % 13, (a + 9) % 13]
            start(seed: UInt64(n + 1))
            return
        }
        if r, shot == nil {
            let k = key(foe, hard)
            if g.stars > stars[k] ?? 0 { stars[k] = g.stars; fresh = true; UserDefaults.standard.set(stars, forKey: "raid.stars") }
        }
        stage = .over
        if shot == nil { Sound.music(r ? .win : nil, volume: 0.45, over: 0.4) }
    }
    private(set) var loops = 0
    private func key(_ t: Temper, _ h: Int) -> String { "\(t.rawValue).\(h)" }
    func star(_ t: Temper, _ h: Int) -> Int { stars[key(t, h)] ?? 0 }
    var total: Int { stars.values.reduce(0, +) }
    /// Trận kế: trại sau ở cùng mức, hết sáu trại thì lên mức khó hơn.
    func onward() {
        if let n = Temper(rawValue: foe.rawValue + 1) { foe = n } else { foe = .iron; hard = min(2, hard + 1) }
        start()
    }
    var last: Bool { foe == .light && hard == 2 }

    func steer(_ v: Vec?) { game?.steer(v) }
    func roll(_ way: Vec? = nil) {
        guard stage == .fight, !paused, let g = game, g.result == nil else { return }
        if g.roll(way) { Sound.play("swing", volume: 0.8); scene.tumble(); sync() }
    }
    func burst() {
        guard stage == .fight, !paused, let g = game, g.result == nil else { return }
        if g.burst() { flush(g); sync() } else { Sound.play("ui_no"); say(T("Né sát nút và đánh trúng để đầy Bùng Lửa", "Dodge late and land hits to fill it")) }
    }

    // MARK: Người chơi

    func lead(_ v: Vec) -> Bool {
        guard stage == .fight, !paused, let g = game, g.result == nil, g.minh.up else { return false }
        g.move(to: v)
        return true
    }

    func cast(_ i: Int) {
        guard stage == .fight, !paused, let g = game, g.result == nil else { return }
        if g.useSkill(i + 1) { flush(g); sync(); return }
        Sound.play("ui_no")
        if g.ready(i + 1) { say(T("Lại gần địch hơn rồi tung chiêu", "Get closer, then use it")) }
    }

    func toggle(_ look: Int) {
        if let i = team.firstIndex(of: look) { team.remove(at: i) } else if team.count < 3 { team.append(look) } else { Sound.play("ui_no"); return }
        Sound.play("ui_tap")
    }

    func sync() {
        guard let g = game else { return }
        var h = Hud()
        h.secs = Int(g.timeLeft.rounded(.up))
        h.flame = Int(g.flame * 100)
        h.hp = Int(max(0, g.minh.hp / g.minh.maxHP) * 100)
        h.foes = g.units.filter { $0.side == 1 && $0.up && $0.walks }.count
        h.boss = Int(max(0, g.captain.hp / g.captain.maxHP) * 100)
        h.open = g.captain.up && g.captain.open > 0
        h.heat = Int(g.heat)
        h.hot = g.minh.up && g.dangers.contains { !$0.done && $0.covers(g.minh.pos, pad: 4) }
        h.roll = (min(1, max(0, 1 - g.rollLeft / RaidGame.rollEvery)) * 20).rounded(.down) / 20
        h.faces = g.units.dropFirst().prefix(3).map { u in
            let all = Roster.cool[u.look % Roster.count]
            return Face(look: u.look, hp: (u.hp / u.maxHP * 25).rounded(.up) / 25, ready: min(u.stun > 0 ? 0.95 : 1, (min(1, max(0, 1 - u.skillLeft / all)) * 60).rounded(.down) / 60), up: u.up)
        }
        h.tip = tip(g)
        if h != hud { hud = h }
    }

    private func tip(_ g: RaidGame) -> String {
        if shot == "raid_loop" { return "\(loops)" }
        if g.result != nil { return "" }
        if hint > 0 { return hintText }
        let near = g.minh.up && g.minh.pos.distance(to: RaidGame.beacon) < 85
        let guards = g.units.contains { $0.side == 1 && $0.up && $0.walks && $0.pos.distance(to: RaidGame.beacon) < 120 }
        if near { return guards ? T("Đẩy hết người giữ đài ra để nhóm lửa", "Clear the guards to light the beacon") : T("Giữ vòng lửa!", "Hold the ring!") }
        if auto { return "" }
        if g.time < 9 { return T("Giữ và kéo để chạy, vuốt nhanh để lăn né", "Hold and drag to run, flick to roll") }
        if !used, (1...3).contains(where: { g.ready($0) }), g.units.contains(where: { $0.side != 0 && $0.up && $0.pos.distance(to: g.minh.pos) < 200 }) { return T("Chạm mặt đồng đội để tung chiêu", "Tap a teammate to use their skill") }
        if !guards, g.time > 12 { return T("Vào vòng lửa và giữ tới khi cháy", "Step into the ring and hold it") }
        return ""
    }
}

// MARK: - Giao diện

struct RaidView: View {
    @ObservedObject var raid: RaidModel
    var body: some View {
        ZStack {
            if raid.stage == .pick { RaidPick(raid: raid).transition(.opacity) } else { RaidPlay(raid: raid).transition(.opacity) }
        }
        .animation(.easeInOut(duration: 0.25), value: raid.stage)
    }
}

private struct RaidPick: View {
    @ObservedObject var raid: RaidModel
    private let four = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)
    var body: some View {
        VStack(spacing: shortScreen ? 7 : 12) {
            HStack {
                Text(T("Đột kích", "Raid")).font(Theme.title(28))
                Text("\(raid.total)/54 ★").font(Theme.title(16)).padding(.horizontal, 9).padding(.vertical, 2).panel(Theme.yellow, radius: 10, line: 2)
                Spacer()
                Button { Sound.play("ui_close"); raid.quit() } label: { Text(T("Về trại", "Camp")).font(Theme.title(19)).padding(.horizontal, 14).frame(height: 44).panel(radius: 15) }.buttonStyle(.plain)
            }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: shortScreen ? 8 : 12) {
                    Text(T("Đánh trại nào? Mọi trại đều do máy giữ.", "Which camp? All are run by the computer.")).font(Theme.hand(19))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                        ForEach(Temper.allCases, id: \.self) { t in
                            Button { Sound.play("ui_tap"); raid.foe = t } label: {
                                VStack(spacing: -2) {
                                    Text(t.name).font(Theme.title(18))
                                    Text(t.about).font(Theme.hand(15)).lineLimit(1).minimumScaleFactor(0.75)
                                    StarRow(count: raid.star(t, raid.hard), size: 13)
                                }
                                .frame(maxWidth: .infinity).frame(height: 66).panel(raid.foe == t ? Theme.yellow : Theme.white, radius: 14, line: raid.foe == t ? 4 : 2.5).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                    Text(T("Chọn 3 người đi cùng Minh (\(raid.team.count)/3)", "Pick 3 to join Minh (\(raid.team.count)/3)")).font(Theme.hand(19))
                    LazyVGrid(columns: four, spacing: 8) { ForEach(0..<Roster.count, id: \.self) { face($0) } }
                    Text(T("Đột kích thắng Hỗ trợ, Hỗ trợ thắng Phòng thủ, Phòng thủ thắng Đột kích.", "Strike beats Support, Support beats Guard, Guard beats Strike.")).font(Theme.hand(17)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 3).padding(.vertical, 4)
            }
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Button { Sound.play("ui_tap"); raid.hard = i } label: {
                        Text([T("Dễ", "Easy"), T("Vừa", "Normal"), T("Khó", "Hard")][i]).font(Theme.title(18)).frame(maxWidth: .infinity).frame(height: 44).panel(raid.hard == i ? Theme.yellow : Theme.white, radius: 14, line: raid.hard == i ? 4 : 2.5).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            BigButton(title: raid.team.count == 3 ? T("Xuất phát", "Go") : T("Chọn đủ 3 người", "Pick 3 people"), fill: raid.team.count == 3 ? Theme.yellow : Theme.white, height: shortScreen ? 54 : 64) { raid.start() }
                .disabled(raid.team.count != 3)
                .padding(.bottom, 8)
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 16).padding(.top, 8)
        .background(Theme.sand.ignoresSafeArea())
    }

    private func face(_ look: Int) -> some View {
        let on = raid.team.contains(look)
        return Button { raid.toggle(look) } label: {
            VStack(spacing: -1) {
                Image(RaidArt.person(look)).resizable().scaledToFit().frame(height: 50)
                Text(RaidText.name(look)).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.7)
                Text(RaidText.role(Roster.roles[look])).font(Theme.hand(13)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.vertical, 4).padding(.horizontal, 2).frame(maxWidth: .infinity)
            .panel(on ? Theme.grass : Theme.white, radius: 13, line: on ? 4 : 2).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RaidText.name(look) + ", " + RaidText.role(Roster.roles[look]) + ", " + RaidText.about(look))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct RaidPlay: View {
    @ObservedObject var raid: RaidModel
    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top, low = geo.safeAreaInsets.bottom
            ZStack {
                SpriteView(scene: raid.scene, options: [.ignoresSiblingOrder]).id(ObjectIdentifier(raid.scene)).ignoresSafeArea()
                VStack(spacing: 7) {
                    bar
                    if raid.stage == .fight, !raid.hud.tip.isEmpty { Tip(text: raid.hud.tip) }
                    Spacer()
                    if raid.stage == .fight { buttons }
                }
                .padding(.horizontal, 12).padding(.top, top > 30 ? 2 : 10).padding(.bottom, low > 0 ? 2 : 10)
                if raid.stage == .over { RaidResult(raid: raid).transition(.move(edge: .bottom)) }
                if raid.paused { pause }
            }
            .onAppear { fit(top, low) }
            .onChange(of: ObjectIdentifier(raid.scene)) { _ in fit(top, low) }
        }
        .foregroundColor(Theme.ink)
        .animation(.easeOut(duration: 0.2), value: raid.hud.tip)
    }

    private func fit(_ top: CGFloat, _ low: CGFloat) { raid.scene.inset = (top: max(top, 10) + 72, bottom: max(low, 10) + 108) }

    private var bar: some View {
        HStack(spacing: 8) {
            Text("\(raid.hud.secs)").font(Theme.title(24)).monospacedDigit().foregroundColor(raid.hud.secs <= 15 ? Theme.danger : Theme.ink)
                .frame(width: 54, height: 50).panel(Theme.yellow, radius: 15)
                .accessibilityLabel(T("Còn \(raid.hud.secs) giây", "\(raid.hud.secs) seconds left"))
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Text(T("Trại \(raid.foe.name) · máy", "\(raid.foe.name) · computer")).font(Theme.title(15)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 2)
                    Text(raid.hud.open ? T("HỞ SƯỜN!", "OPEN!") : T("còn \(raid.hud.foes)", "\(raid.hud.foes) left")).font(Theme.title(15)).foregroundColor(raid.hud.open ? Theme.danger : Theme.ink)
                }
                // Máu trưởng trại
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color(red: 0.9, green: 0.89, blue: 0.84))
                        Capsule().fill(raid.hud.open ? Theme.yellow : Theme.danger).frame(width: g.size.width * CGFloat(raid.hud.boss) / 100)
                        Capsule().strokeBorder(Theme.ink, lineWidth: 2)
                    }.clipShape(Capsule())
                }.frame(height: 9).accessibilityLabel(T("Máu trưởng trại \(raid.hud.boss) phần trăm", "Captain health \(raid.hud.boss) percent"))
                HStack(spacing: 5) {
                    Image("fire").resizable().scaledToFit().frame(width: 20, height: 20)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(red: 0.9, green: 0.89, blue: 0.84))
                            Capsule().fill(Theme.flame).frame(width: g.size.width * CGFloat(raid.hud.flame) / 100)
                            Capsule().strokeBorder(Theme.ink, lineWidth: 2.5)
                        }.clipShape(Capsule())
                    }.frame(height: 12)
                }
                .accessibilityElement(children: .ignore).accessibilityLabel(T("Lửa ở đài \(raid.hud.flame) phần trăm", "Beacon \(raid.hud.flame) percent"))
            }
            .padding(.horizontal, 10).frame(height: 60).panel(radius: 15)
            Button { Sound.play("ui_open"); raid.paused = true } label: {
                HStack(spacing: 6) { Capsule().frame(width: 6, height: 20); Capsule().frame(width: 6, height: 20) }.frame(width: 50, height: 50).panel(radius: 15)
            }.buttonStyle(.plain).disabled(raid.stage != .fight).accessibilityLabel(T("Tạm dừng", "Pause"))
        }
    }

    private var buttons: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(raid.hud.faces.enumerated()), id: \.offset) { i, f in skill(i, f) }
            Spacer(minLength: 0)
            round(T("Bùng Lửa", "Blaze"), "fire", raid.hud.heat >= 100, CGFloat(raid.hud.heat) / 100, pulse: raid.hud.heat >= 100) { raid.burst() }
            round(T("Lăn né", "Roll"), "k_swift", raid.hud.roll >= 1, CGFloat(raid.hud.roll), pulse: raid.hud.hot && raid.hud.roll >= 1, alarm: raid.hud.hot) { raid.roll() }
        }
    }

    private func round(_ name: String, _ icon: String, _ on: Bool, _ part: CGFloat, pulse: Bool, alarm: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            VStack(spacing: 1) {
                ZStack {
                    Circle().fill(on ? (alarm ? Color(red: 1, green: 0.62, blue: 0.5) : Theme.yellow) : Theme.white)
                    Image(icon).resizable().scaledToFit().padding(15).opacity(on ? 1 : 0.5)
                    Circle().stroke(Theme.ink, lineWidth: 4)
                    Circle().trim(from: 0, to: part).stroke(Theme.flame, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(4)
                }
                .frame(width: 70, height: 70)
                Text(name).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.8).frame(width: 70, height: 22).background(SketchRect(radius: 8).fill(Theme.white.opacity(0.88)))
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).modifier(Bob(amount: pulse ? 4 : 0)).accessibilityLabel(name)
    }

    private func skill(_ i: Int, _ f: RaidModel.Face) -> some View {
        let on = f.up && f.ready >= 1
        return Button { raid.cast(i) } label: {
            VStack(spacing: 1) {
                ZStack {
                    Circle().fill(!f.up ? Color(white: 0.72) : on ? Theme.yellow : Theme.white)
                    Image(RaidArt.person(f.look)).resizable().scaledToFit().padding(8).opacity(on ? 1 : 0.5).grayscale(f.up ? 0 : 1)
                    Circle().stroke(Theme.ink, lineWidth: 4)
                    if f.up { Circle().trim(from: 0, to: f.ready).stroke(Theme.flame, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(4) }
                }
                .frame(width: 60, height: 60)
                Text(f.up ? RaidText.about(f.look) : T("Đã gục", "Down")).font(Theme.hand(13)).lineLimit(2).lineSpacing(-3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .frame(width: 68, height: 34).background(SketchRect(radius: 8).fill(Theme.white.opacity(0.88)))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!f.up)
        .modifier(Bob(amount: on ? 2.5 : 0))
        .accessibilityLabel(RaidText.name(f.look) + ": " + RaidText.about(f.look))
    }

    private var pause: some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text(T("Tạm dừng", "Paused")).font(Theme.title(34))
                BigButton(title: T("Tiếp tục", "Resume"), height: 64) { raid.paused = false }
                BigButton(title: raid.auto ? T("Tự đánh: Bật", "Auto: On") : T("Tự đánh: Tắt", "Auto: Off"), fill: raid.auto ? Theme.yellow : Theme.white, height: 56, size: 22) { raid.auto.toggle() }
                BigButton(title: T("Đánh lại", "Restart"), fill: Theme.white, height: 56, size: 22) { raid.start() }
                BigButton(title: T("Đổi đội", "Change team"), fill: Theme.white, height: 56, size: 22) { raid.back() }
                BigButton(title: T("Về trại", "Back to camp"), fill: Theme.white, height: 56, size: 22) { raid.quit() }
            }
            .padding(.horizontal, 30).padding(.top, 18).padding(.bottom, 28).panel(Theme.paper, radius: 28, line: 4).padding(.horizontal, 44)
        }
    }
}

private struct RaidResult: View {
    @ObservedObject var raid: RaidModel
    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 11) {
                Text(raid.won ? T("Đài sáng lửa rồi!", "The beacon is lit!") : T("Chưa giữ được đài", "The beacon stays dark")).font(Theme.title(30)).lineLimit(1).minimumScaleFactor(0.7)
                Text(raid.won ? T("Trại \(raid.foe.name) nhường đài cho mình. Còn \(raid.hud.secs) giây.", "\(raid.foe.name) yields the beacon. \(raid.hud.secs)s to spare.")
                     : raid.hud.secs <= 0 ? T("Hết giờ khi lửa mới được \(raid.hud.flame)%. Vào vòng sớm hơn nhé.", "Time ran out at \(raid.hud.flame)%. Step in sooner.")
                     : T("Cả đội kiệt sức. Thử tung chiêu sớm hơn, hoặc đổi người khắc chế.", "The team is worn out. Use skills sooner or swap in a counter.")).font(Theme.hand(20)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if raid.won, let g = raid.game {
                    StarRow(count: g.stars, size: 40)
                    Text(raid.fresh ? T("Kỷ lục mới!", "New best!") : g.stars == 3 ? T("Trọn ba sao!", "Full three stars!") : g.falls > 0 ? T("Thêm sao: thắng mà Minh không gục", "More stars: win without falling") : T("Thêm sao: thắng khi còn từ 30 giây", "More stars: win with 30s left")).font(Theme.title(17))
                }
                if let g = raid.game { Text(T("Né sát nút \(g.dodges) lần, trúng đòn \(g.hurts) lần", "\(g.dodges) close dodges, hit \(g.hurts) times")).font(Theme.hand(18)) }
                if let b = raid.best { Text(T("Đánh nhiều nhất: \(b.look < 0 ? "Minh" : RaidText.name(b.look)), \(b.damage)", "Top damage: \(b.look < 0 ? "Minh" : RaidText.name(b.look)), \(b.damage)")).font(Theme.title(17)) }
                if raid.won, !raid.last {
                    BigButton(title: T("Đánh trại kế", "Next camp"), height: 62) { raid.onward() }
                    BigButton(title: T("Đánh lại", "Again"), fill: Theme.white, height: 50, size: 20) { raid.start() }
                } else { BigButton(title: raid.won ? T("Đánh lại", "Again") : T("Phục thù!", "Rematch!"), height: 62) { raid.start() } }
                HStack(spacing: 12) {
                    BigButton(title: T("Đổi đội", "Change team"), fill: Theme.white, height: 52, size: 20) { raid.back() }
                    BigButton(title: T("Về trại", "Camp"), fill: Theme.white, height: 52, size: 20) { raid.quit() }
                }
            }
            .padding(.horizontal, 22).padding(.top, 14).padding(.bottom, shortScreen ? 24 : 40)
            .background(ZStack {
                SketchRect(radius: 28).fill(raid.won ? Theme.sand : Theme.paper)
                PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
                SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
            }.padding(.horizontal, -4).padding(.bottom, -40))
        }
        .ignoresSafeArea(edges: .bottom)
    }
}
