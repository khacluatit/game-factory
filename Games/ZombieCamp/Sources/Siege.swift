import SpriteKit
import SwiftUI

extension Arm {
    @MainActor var name: String { [T("Đội Nồi", "Pots"), T("Đội Cơ Động", "Riders"), T("Đội Ná", "Slings")][rawValue] }
    @MainActor var color: Color { Color(SiegeArt.tint(self)) }
}

/// Cầu nối giữa luật SiegeWar, bản lưu vòng lõi, bản đồ và giao diện.
@MainActor
final class SiegeModel: ObservableObject {
    /// Doanh trại, Sảnh Chiến Binh, chọn trại để đánh, trong trận, kết quả.
    enum Stage { case home, hall, pick, war, over }
    enum Panel: Equatable { case house(House), rush(Job.Work), recruit }
    struct Card: Equatable { var arm = Arm.pot, lead = 0, phase = Convoy.Phase.home, ready = 0, hurt = 0, grave = 0, part = 0.0, can = false, edge = 0 }
    struct Hud: Equatable { var secs = 0, hold = 100, beat = 0, loaded = false, charge = 0.0, open = false, exit = false, danger = 0, fighting = false, mine = 0, theirs = 0, march = 0, canMove = false, foes: [Int] = [], now = 0; var cards: [Card] = []; var foeArm = Arm.pot }

    @Published private(set) var stage = Stage.home
    @Published private(set) var hud = Hud()
    @Published private(set) var banner = ""
    @Published private(set) var won = false
    @Published private(set) var place: Vec?
    @Published var paused = false
    @Published var auto = false
    /// Bản lưu của vòng lõi, tách khỏi bản lưu của trại.
    @Published private(set) var save: WarSave
    /// Trại đang chọn, từ 0 tới số trại đã hạ.
    @Published private(set) var camp = 0
    /// Thưởng của trận vừa xong. Có giá trị nghĩa là trận này đã trao thưởng rồi.
    @Published private(set) var prize: WarPrize?
    /// Bảng đang mở trên doanh trại, và giờ hiện tại để đồng hồ chạy.
    @Published var panel: Panel?
    @Published private(set) var now = Date().timeIntervalSince1970
    /// Tin vừa xong việc, hiện vài giây rồi tắt.
    @Published private(set) var news = ""
    /// Tướng vừa nhận mảnh khi chiêu mộ.
    @Published private(set) var drawn: Int?
    /// Các lần ăn mừng đang diễn ra trên doanh trại.
    @Published private(set) var bursts: [Burst] = []
    private var burstID = 0
    private var newsEnd = 0.0
    private(set) var war: SiegeWar?
    private(set) var scene = SiegeScene.make()
    /// Gợi ý của trận trước, nhắc lại khi bấm "Thử lại với chiến thuật này".
    private var tip = "", kept = ""
    private var acc = 0.0, bannerLeft = 0.0, endWait = 0.0, gone = false
    private var pilot = WarPilot(seed: 1)
    private let shot: String?
    /// Quay thử màn chiêu mộ: tự bấm.
    var pulls: Bool { shot == "war_pull" }
    private(set) var loops = 0
    let leave: () -> Void
    var name: String { WarSave.temper(camp).name }
    private var robot: Timer?, rest = 0

    init(shot: String? = nil, leave: @escaping () -> Void) {
        self.shot = shot
        self.leave = leave
        save = shot == nil ? WarStore.load() : shot == "war_loop" || shot == "war_first" || shot?.hasPrefix("siege") == true ? WarSave() : .sample(Date().timeIntervalSince1970)
        breathe()
        camp = save.front
        if shot == nil { Notify.calmWar() }
        if shot == nil, WarStore.moved { tell(T("Đã chuyển quân của bạn sang doanh trại mới", "Your army moved to the new base")) }
        guard let s = shot else { return }
        switch s {
        case "war_first", "war_home": return
        case "war_party": demo(); return
        case "war_map", "siege_pick": stage = .pick; return
        case "war_hall": stage = .hall; return
        case "war_recruit", "war_pull": stage = .hall; panel = .recruit; return
        case "war_hq": panel = .house(.hq); return
        case "war_camp": panel = .house(.bike); return
        case "war_busy": panel = .house(.pot); return
        case "war_clinic": panel = .house(.clinic); return
        case "war_garage": panel = .house(.garage); return
        case "war_rush": if let j = save.jobs.first { panel = .rush(j.work) }; return
        case "war_loop":
            auto = true
            robot = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in Task { @MainActor in self?.robotStep() } }
            return
        default: break
        }
        if s.hasPrefix("siege") { camp = s == "siege_lost" ? 9 : 2; save.beaten = camp }
        if s == "war_feel" { camp = 1 }
        start(seed: 7)
        // siege_lost: người gửi bừa không bấm gì. siege_red: đứng hình đúng lúc đất đỏ
        if s == "siege_lost" { pilot.smart = false; pilot.out = false; pilot.shot = false; pilot.near = false }
        if s == "siege_red" { pilot.out = false }
        auto = s != "siege"
        let until = s == "siege_go" ? 7.0 : s == "war_feel" ? 9 : s == "siege_mid" ? 34 : ["siege_over", "siege_lost", "siege_red", "war_result"].contains(s) ? 400 : 0
        while let w = war, w.result == nil, w.time < until, !(s == "siege_red" && w.trip?.exit == true) { pilot.think(w, 0.05); w.step(0.05); for e in w.drain() { note(e) } }
        sync()
        if war?.result != nil { finish() }
    }

    // MARK: Vòng lõi: bản lưu, chọn trại, nâng cấp

    private var clock: Double { Date().timeIntervalSince1970 }
    /// Các chế độ chụp màn hình không ghi đè bản lưu của người chơi.
    private func keep() { if shot == nil { WarStore.save(save) } }
    /// Đồng hồ doanh trại: việc nào tới giờ thì xong và báo tin. Trong trận thì để yên, xong trận mới tính.
    func breathe() {
        now = clock
        if !news.isEmpty, now > newsEnd { news = "" }
        guard stage != .war else { return }
        let g = save.gathered
        finished(save.settle(now, day: today))
        if g != save.gathered { keep() }
    }
    private func finished(_ done: [Job]) {
        guard !done.isEmpty else { return }
        keep()
        if case .rush(let w) = panel, !save.jobs.contains(where: { $0.work == w }) { panel = nil }
        tell(done.map { $0.work.done(save) }.joined(separator: " · "))
        for j in done {
            switch j.work {
            case .build(let h): if panel == .house(h) { panel = nil }; party(.built(h, save.level(h))); Sound.play("build_done")
            case .train(let a, _, let n), .promote(let a, _, let n): party(.trained(a, n)); Sound.play("war_cheer", volume: 0.6)
            case .heal(let g): party(.healed(WarSave.sum(g))); Sound.play("cheer")
            }
        }
        if shot == nil { Sound.midHaptic() }
    }
    private func party(_ k: Burst.Kind) { burstID += 1; let t = clock; bursts = bursts.filter { t - $0.at < 3 } + [Burst(id: burstID, kind: k, at: t)] }
    /// Cho ảnh chụp kiểm tra: dừng ở đúng giữa lúc ăn mừng.
    func demo() { Timer.scheduledTimer(withTimeInterval: 1.4, repeats: true) { [weak self] _ in Task { @MainActor in
        guard let me = self else { return }
        me.party(.built(.hq, 7)); me.party(.trained(.sling, 90)); me.party(.gather); me.party(.healed(24))
    } } }
    func tell(_ t: String) { news = t; newsEnd = now + 3 }
    /// Trao thưởng đúng một lần, ngay lúc trận ngã ngũ, nên thoát ngay sau đó cũng không mất.
    private func award() {
        guard prize == nil, let w = war, w.result != nil else { return }
        prize = save.finish(w, camp: camp, now: clock)
        keep()
    }
    var need: Int { save.need(camp) }
    /// Số việc nên làm ngay ở doanh trại: nhà xây được, trại lính đang rảnh, thương binh chờ chữa, tướng và xe nâng được.
    var ready: Int {
        let up = save.items.filter { save.block($0) == nil }
        let build = up.contains { if case .house = $0 { return true }; return false } ? 1 : 0
        let hero = up.contains { switch $0 { case .level, .star, .unlock: return true; default: return false } } ? 1 : 0
        let car = up.contains { switch $0 { case .car, .part: return true; default: return false } } ? 1 : 0
        return build + hero + car + Arm.allCases.filter { save.job($0) == nil && save.supply >= save.trainPrice(save.tier($0), 10) }.count + (save.laid > 0 && save.healing == nil ? 1 : 0)
    }
    func choose(_ by: Int) { let c = camp + by; guard stage == .pick, c >= 0, c <= save.front else { return }; Sound.play("ui_tap"); camp = c }
    /// Làm một việc trên bản lưu: được thì lưu và kêu, không được thì báo không.
    @discardableResult private func act(_ sound: String, _ go: (inout WarSave) -> Bool) -> Bool {
        breathe()
        guard go(&save) else { Sound.play("ui_no"); return false }
        keep()
        Sound.play(sound); Sound.tapHaptic()
        finished(save.settle(now, day: today))
        // Việc đầu tiên phải chờ lâu thì mới hỏi có muốn được báo không
        if shot == nil, save.jobs.contains(where: { $0.left(now) > 600 }), !UserDefaults.standard.bool(forKey: "war.asked") { UserDefaults.standard.set(true, forKey: "war.asked"); Notify.ask {} }
        return true
    }
    func buy(_ i: WarItem) {
        let t = now
        if case .house(let h) = i { if act("build", { $0.upgrade(i, now: t) }) { panel = nil; party(.started(h)) } } else { act("upgrade") { $0.upgrade(i, now: t) } }
    }
    func train(_ a: Arm, _ n: Int) { let t = now; act("drill") { $0.train(a, n, now: t) } }
    func promote(_ a: Arm, _ tier: Int, _ n: Int) { let t = now; act("drill") { $0.promote(a, tier: tier, n, now: t) } }
    func heal(_ n: Int) { let t = now; act("mend") { $0.heal(n, now: t) } }
    func gather() { let t = now, s = save.stored(now); if act("chest", { $0.gather(t) }) { party(.gather); for k in 0..<7 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + Double(k) * 0.08) { Sound.play("loot_tick", shift: Float(k) * 0.07) } }; tell(T("Lấy từ kho: \(s.supply) Tiếp Tế, \(s.scrap) Phế Liệu", "Collected \(s.supply) supplies, \(s.scrap) scrap")) } }
    func help(_ w: Job.Work) { if act("cheer", { $0.help(w) }) { tell(T("Trại bạn (máy) đã giúp một tay", "Allied camps (computer) lent a hand")) } }
    func hurry(_ w: Job.Work, _ k: Rush, _ size: Int) { if act("rush", { $0.hurry(w, k, size) }) { party(.rush(w.house)) } }
    func buyHour() { if act("gem", { $0.buyHour() }) { tell(T("Đổi được một phiếu 1 giờ", "Traded for a 1-hour speed-up")) } }
    /// Dùng vừa đủ phiếu để việc này xong.
    func fill(_ w: Job.Work) {
        guard let j = save.jobs.first(where: { $0.work == w }) else { return }
        let plan = save.plan(j, now: now)
        guard !plan.isEmpty else { Sound.play("ui_no"); return }
        if act("rush", { s in for p in plan { s.hurry(w, p.0, p.1, p.2) }; return true }) { party(.rush(w.house)) }
        if let k = save.jobs.first(where: { $0.work == w }), save.gemCost(k, now: now) == 0 { end(w) }
    }
    func end(_ w: Job.Work) { let t = now; act("ui_main") { $0.finish(w, now: t) } }
    var today: Int { Int((clock + Double(TimeZone.current.secondsFromGMT())) / 86400) }
    func daily() { let d = today; if act("reward", { $0.daily(d) }) { tell(T("Quà hôm nay: 20 Tinh Thạch, 1 lượt chiêu mộ, 80 phút tăng tốc", "Daily gift: 20 gems, 1 recruit, 80 min of speed-ups")) } }
    @discardableResult func recruit() -> Bool {
        var who: Int?
        guard act("summon", { who = $0.recruit(seed: .random(in: 1...UInt64.max / 2)); return who != nil }) else { return false }
        drawn = who
        return true
    }
    /// Rời trận hoặc màn kết quả: vừa thắng thì trỏ sẵn sang trại kế.
    /// Bỏ trận sau khi đã gửi quân: thương binh vẫn phải vào Trạm Xá.
    private func concede() { guard stage == .war, shot == nil, prize == nil, let w = war, w.result == nil, w.trips > 0 else { return }
        w.abandon()
        let p = save.finish(w, camp: camp, now: clock, quit: true)
        war = nil
        keep()
        if p.laid + p.lost > 0 { now = clock; tell(p.lost > 0 ? T("\(p.laid) người vào Trạm Xá, mất \(p.lost) lính", "\(p.laid) to the clinic, \(p.lost) lost") : T("\(p.laid) người vào Trạm Xá", "\(p.laid) sent to the clinic")) }
    }
    private func settle(_ to: Stage) { concede(); if stage == .over, won { camp = save.front }; paused = false; panel = nil; stage = to; breathe() }
    private func calm(_ was: Stage) { if shot == nil, was == .over || was == .war { Sound.music(.night, volume: 0.3); Self.hum() } }
    /// Tiếng nền của doanh trại: búa, lửa, người đi lại.
    static func hum() { Sound.ambient(fire: 0.25, base: 0.5) }
    func base() { let was = stage; settle(.home); calm(was) }
    func hall() { Sound.play("ui_open"); drawn = nil; settle(.hall) }
    func map() { Sound.play("ui_open"); settle(.pick) }
    func next() { if !save.finished { camp = save.front }; again() }
    func restart() { concede(); again() }
    /// Hết lính thì về doanh trại; Trạm Xá sắp đầy thì về màn chọn trại để thấy lời cảnh báo.
    private func again() { if !save.canFight { base() } else if save.risky(clock) { back() } else { start() } }

    /// war_loop: máy tự xây, luyện, chữa, đánh để bắt lỗi văng. Giờ chờ được rút về ngay cho kịp thử.
    private func robotStep() {
        guard !gone, stage != .war else { return }
        rest += 1
        switch stage {
        case .over: if rest > 4 { rest = 0; base() }
        case .home:
            let a = Arm.allCases.randomElement()!
            switch rest % 9 {
            case 1: if let i = save.items.filter({ if case .house = $0 { return save.block($0) == nil }; return false }).randomElement(), case .house(let h) = i { panel = .house(h); buy(i) }
            case 2: panel = .house(.camp(a)); if let t = save.oldest(a), Bool.random() { promote(a, t, min(save.batch(a), save.troops[a.rawValue][t - 1])) } else { train(a, save.batch(a)) }
            case 3: if save.laid > 0 { panel = .house(.clinic); heal(save.healable) }
            case 4: if let j = save.jobs.randomElement() { panel = .rush(j.work); help(j.work); fill(j.work) }
            case 5: panel = nil; save.supply += 400; save.scrap += 300; for j in save.jobs { save.hurry(j.work, .any, 1); save.gems += 999; end(j.work) }
            case 6: panel = .house(.garage); buy(.car); buy(.part(.pot))
            case 7: daily(); gather(); hall()
            default: if rest > 16 { rest = 0; map() }
            }
        case .hall:
            if let i = save.items.filter({ switch $0 { case .level, .star, .unlock: return save.block($0) == nil; default: return false } }).randomElement(), rest % 4 != 0 { buy(i) } else if save.tickets > 0 { panel = .recruit; recruit() } else { base(); rest = 8 }
        case .pick:
            if rest == 2, !won, camp > 0, Bool.random() { choose(-1) }
            if rest > 4 {
                // Tự kiểm tra: mỗi trận chỉ trao thưởng một lần, và bản lưu ghi ra đọc lại y hệt
                precondition(save.fights == loops, "thuong khong dung mot lan")
                precondition((try? JSONDecoder().decode(WarSave.self, from: JSONEncoder().encode(save))) == save, "ban luu doc lai bi lech")
                rest = 0
                guard save.canFight else { base(); return }
                loops += 1; start(seed: UInt64(loops))
                // Cứ ba trận có một trận đánh bừa, để đi qua cả đường thua
                if loops % 3 == 0 { pilot.smart = false; pilot.out = false; pilot.shot = false; pilot.near = false }
            }
        case .war: break
        }
    }

    func start(seed: UInt64 = .random(in: 1...UInt64.max / 2)) {
        concede()
        guard !gone, save.canFight else { Sound.play("ui_no"); if stage == .war { base() }; return }
        if stage != .war { breathe() } else { finished(save.settle(clock, day: today)) }
        panel = nil
        let w = save.war(camp, seed: seed)
        war = w
        prize = nil
        pilot = WarPilot(seed: seed)
        // Trong game máy đánh giúp không tự dời trại: trại khó vẫn cần người
        if shot == nil { pilot.near = false; pilot.miss = 0.3; auto = false }
        scene = SiegeScene.make()
        scene.war = w
        scene.model = self
        acc = 0; bannerLeft = 0; endWait = 0; banner = ""; place = nil
        paused = false
        stage = .war
        if tip.isEmpty { say(T("Chạm một đội ở dưới để hành quân", "Tap a squad below to march"), 4) } else { say(tip, 6) }
        kept = tip
        tip = ""
        sync()
        if shot == nil { Sound.music(.battle, volume: 0.42, over: 0.8); Sound.ambient(fire: 0.1, day: 0.2, woods: 0.3) }
    }
    /// Lời khuyên nâng quân không giúp gì giữa trận, nên chỉ nhắc lại mẹo đánh.
    func retry() { tip = why == .crowded ? T("Gửi xe liên tục, đừng để họ nghỉ.", "Keep trucks cycling and give them no rest.") : advice; again() }
    var why: SiegeWhy { war?.why ?? .crowded }
    var reason: String {
        switch why {
        case .countered: return T("Đội hình bị khắc chế.", "Your squads were countered.")
        case .burned: return T("Đội hình ở lại khi đòn lớn tới.", "Your squads stayed in for the big hit.")
        case .dull: return (war?.report.marks.contains { $0.kind == .sharp } ?? false) ? T("Còn bỏ lỡ lúc địch hở sườn.", "You let some open flanks go by.") : T("Nồi áp suất chưa trúng lúc địch hở sườn.", "The pressure pot missed their open flank.")
        case .crowded: return T("Lực lượng giữ trại còn quá đông.", "Too many defenders were left.")
        case .edge: return T("Bạn thắng nhờ khắc chế đúng.", "You won by picking the right counters.")
        case .dodge: return T("Bạn rút quân đúng thời điểm.", "You pulled out at the right time.")
        case .pot: return T("Nồi áp suất đánh trúng điểm yếu.", "Your pressure pot hit their weak spot.")
        case .together: return T("Ba đội phối hợp rất tốt.", "Your three squads worked well together.")
        case .light: return (war?.report.grave ?? 0) > 100 ? T("Thắng rồi, nhưng nhiều người thương nặng.", "You won, but with many heavy wounds.") : T("Trại này còn nhẹ so với quân mình.", "This camp was light work.")
        }
    }
    /// Việc làm được ngay ở trận sau.
    var advice: String {
        // Thắng mà toàn ăn đòn lớn thì nhắc rút, không khen suông
        if won, let t = war?.report.tally, t.burned > t.dodged { return T("Đất đỏ lên thì rút, đỡ nhiều thương nặng.", "Pull out on red ground to save your squads.") }
        let near = (war?.march ?? 9) <= 6.5
        switch why {
        case .countered: return T("Gửi đội có chữ khắc chế.", "Send squads marked strong.")
        case .burned: return T("Đất đỏ lên thì rút ngay.", "Pull out when the ground turns red.")
        case .dull: return T("Bắn nồi ngay khi mình bùng lửa.", "Fire the pot right as you flare up.")
        case .crowded:
            if save.strength < need { return T("Luyện thêm lính, nâng trại lính rồi quay lại.", "Train more soldiers, upgrade camps, then return.") }
            if !near { return T("Dời trại lại gần, gửi xe liên tục.", "Move camp closer and keep trucks cycling.") }
            return camp > 0 ? T("Đánh lại trại cũ, gom đồ nâng quân.", "Replay an older camp to gather upgrades.") : T("Gửi xe liên tục, đừng để họ nghỉ.", "Keep trucks cycling and give them no rest.")
        case .edge: return T("Giữ cách chọn đội này.", "Keep picking squads this way.")
        case .dodge: return T("Cứ nhìn đất đỏ mà rút.", "Keep watching for red ground.")
        case .pot: return T("Lần sau vẫn bắn vào lúc đó.", "Fire at that moment again.")
        case .light, .together: return save.finished ? T("Giữ đội hình này.", "Keep this lineup.") : T("Giữ đội hình này, đánh trại kế.", "Keep this lineup for the next camp.")
        }
    }
    /// Rời app giữa trận thì tạm dừng; trận đã ngã ngũ thì hiện luôn kết quả.
    func hold() {
        guard shot == nil else { return }
        Notify.calmWar(); Notify.war(save.jobs)
        guard stage == .war else { return }
        if war?.result != nil { finish() } else { paused = true } }
    func back() { let was = stage; settle(.pick); calm(was) }
    func wake() { guard shot == nil else { return }; Notify.calmWar(); breathe() }
    func quit() { concede(); gone = true; if shot == nil { Notify.calmWar(); Notify.war(save.jobs) }; war = nil; robot?.invalidate(); Sound.ambient(); leave() }

    func tick(_ raw: Double) {
        guard stage == .war, !paused, shot != "siege_red", let w = war else { return }
        bannerLeft -= raw
        if bannerLeft <= 0, !banner.isEmpty { banner = "" }
        if w.result != nil { endWait -= raw; if endWait <= 0 { finish() }; return }
        acc += min(raw, 0.1) * (shot == "siege_loop" ? 3 : shot == "war_loop" ? 6 : 1)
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
        case .set(let i): if war?.trips == 1, !kept.isEmpty { say(kept, 4); kept = "" } else { say(T("\(Arm.allCases[i].name) đã xuất phát", "\(Arm.allCases[i].name) are on their way"), 1.3) }
        case .aid(let n): if bannerLeft <= 0 { say(T("Trại bạn giúp chữa \(n) thương binh", "Allies patched up \(n) wounded"), 1.3) }
        case .moved: say(T("Đã dời trại, đường đi còn \(Int((war?.march ?? 0).rounded(.up))) giây", "Camp moved, trips now \(Int((war?.march ?? 0).rounded(.up)))s"))
        case .beat(let i, .flare): if let c = save.squad(Arm.allCases[i]).max(by: { $0.grade.rawValue < $1.grade.rawValue }) { say("\(c.name): \(c.skill)!", 1.6) }
        case .beat(_, .fell): say(T("Hạ một đội giữ trại!", "A defending squad is down!"))
        case .beat(_, .routed): say(T("Đội này kiệt sức, đang rút về", "That squad is spent and heading home"))
        case .won: endWait = 2.6; Sound.play("war_cheer"); Sound.winHaptic()
        case .lost: endWait = 1; Sound.play("lose")
        default: break
        }
    }

    private func finish() {
        guard let w = war, let r = w.result else { return }
        won = r
        if shot == "siege_loop" { loops += 1; save = WarSave(); camp = loops % 4; save.beaten = camp; start(seed: UInt64(loops + 1)); return }
        stage = .over
        if shot == nil { Sound.music(r ? .win : nil, volume: 0.45, over: 0.4) }
    }

    // MARK: Người chơi

    func send(_ i: Int) {
        guard stage == .war, !paused, let w = war, w.result == nil else { return }
        if w.send(i) { Sound.play("ui_main"); Sound.tapHaptic(); flush() }
        else { Sound.play("ui_no"); if w.convoys[i].phase == .home { say(T("Đội này cần ít nhất \(Int(w.least.rounded(.up))) lính khỏe", "This squad needs \(Int(w.least.rounded(.up))) fit soldiers")) } }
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
        award()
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
            h.danger = t.exit ? Int((Double(t.wait(SiegeRule.foeFlare)) * SiegeWar.slowPace).rounded()) : 0
            h.mine = Int(t.mine.count.rounded())
            h.theirs = Int(t.foe.count.rounded())
        }
        h.cards = w.convoys.indices.map { i in
            let c = w.convoys[i], e = c.arm.prey == h.foeArm ? 1 : h.foeArm.prey == c.arm ? -1 : 0
            let fit: Double = w.front == i ? w.trip?.mine.count ?? c.aboard : c.phase == .home ? c.ready : c.aboard
            let bad: Double = c.grave + (w.front == i ? w.trip?.grave ?? 0 : 0)
            return Card(arm: c.arm, lead: c.lead, phase: c.phase, ready: Int(fit.rounded()), hurt: Int(c.hurt.rounded()), grave: Int(bad.rounded()), part: c.phase == .going || c.phase == .back ? (c.part * 20).rounded() / 20 : 0, can: w.canSend(i), edge: e)
        }
        if place != nil, !w.canMove { place = nil; scene.clearSpot() }
        if h != hud { hud = h }
    }
}

// MARK: - Giao diện

struct SiegeView: View {
    @ObservedObject var siege: SiegeModel
    var body: some View {
        ZStack {
            switch siege.stage {
            case .home: WarBase(siege: siege)
            case .hall: WarHall(siege: siege)
            case .pick: WarMap(siege: siege)
            case .war, .over: SiegePlay(siege: siege)
            }
        }
            .foregroundColor(Theme.ink)
            .animation(.easeInOut(duration: 0.25), value: siege.stage)
            .stayAwake(siege.stage == .war && !siege.paused)
    }
}

struct ArmIcon: View {
    let arm: Arm
    var foe = false
    var size: CGFloat = 30
    private static var cache: [Int: UIImage] = [:]
    private var image: UIImage {
        let k = arm.rawValue * 2 + (foe ? 1 : 0)
        if let i = Self.cache[k] { return i }
        let i = UIImage(named: "arm_\(arm.rawValue)\(foe ? 1 : 0)") ?? UIImage()
        Self.cache[k] = i
        return i
    }
    var body: some View { Image(uiImage: image).resizable().scaledToFit().frame(width: size, height: size) }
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
                        HStack(spacing: 1) { ArmIcon(arm: siege.war?.foes[i].arm ?? .pot, foe: true, size: 22).grayscale(n <= 1 ? 1 : 0); Text(n <= 1 ? T("gục", "KO") : "\(n)").font(Theme.title(13)).monospacedDigit() }
                            .padding(.horizontal, 5).frame(height: 24).background(SketchRect(radius: 8).fill(i == siege.hud.now ? Theme.yellow : Color.clear)).opacity(n <= 1 ? 0.5 : 1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 10).frame(height: 54).panel(radius: 15)
            Button { Sound.play("ui_open"); siege.paused = true } label: { HStack(spacing: 6) { Capsule().frame(width: 6, height: 20); Capsule().frame(width: 6, height: 20) }.frame(width: 50, height: 54).panel(radius: 15) }
                .buttonStyle(.plain).disabled(siege.stage != .war || siege.war?.result != nil).accessibilityLabel(T("Tạm dừng", "Pause"))
        }
    }

    /// Dải nhịp: lửa của mình ở nhịp 11, đòn của họ ở nhịp 14.
    private var fight: some View {
        let b = siege.hud.beat, base = b <= 14 ? 0 : (b - 5) / 10 * 10, open = siege.hud.open, out = siege.hud.exit, now = open && siege.hud.loaded, alarm = siege.hud.danger
        return HStack(spacing: 8) {
            VStack(spacing: 2) {
                HStack { Text("\(siege.hud.mine)").foregroundColor(Color(red: 0.2, green: 0.5, blue: 0.16)); Spacer(); Text(now ? T("BẮN NỒI! Đòn lớn: \(alarm)s", "FIRE! Big hit: \(alarm)s") : out ? T("RÚT! Đòn lớn: \(alarm)s", "OUT! Big hit: \(alarm)s") : T("nhịp \(b)", "beat \(b)")).lineLimit(1).minimumScaleFactor(0.6).foregroundColor(out ? Theme.danger : Theme.ink); Spacer(); Text("\(siege.hud.theirs)").foregroundColor(Theme.danger) }.font(Theme.title(15)).monospacedDigit()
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
            act(T("Rút\nquân", "Pull\nout"), out ? Theme.grass : Theme.white, 1, true) { siege.retreat() }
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
        case .home: return c.can ? T("Hành quân", "March") : c.ready + c.hurt < Int(siege.war?.least ?? 80) ? T("Hết sức", "Spent") : T("Đang hồi", "Healing")
        case .going: return T("Đang đi", "On the way")
        case .waiting: return T("Chờ vào", "Waiting")
        case .fighting: return T("Đang đánh", "Fighting")
        case .back: return T("Đang về", "Returning")
        }
    }
    private func card(_ i: Int, _ c: SiegeModel.Card) -> some View {
        Button { siege.send(i) } label: {
            VStack(spacing: 0) {
                HStack(spacing: 2) { Image(Champ.all[c.lead].art).resizable().scaledToFit().frame(width: 32, height: 34); ArmIcon(arm: c.arm, size: 32) }
                Text(c.arm.name).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 5) {
                    Text("\(c.ready)").foregroundColor(Theme.ink)
                    if c.hurt > 0 { Text("+\(c.hurt)").foregroundColor(Color(red: 0.72, green: 0.34, blue: 0.02)) }
                    if c.grave > 0 { Text("−\(c.grave)").foregroundColor(Theme.danger) }
                }.font(Theme.title(14)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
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
        .accessibilityLabel(T("\(c.arm.name), khỏe \(c.ready), bị thương \(c.hurt), thương nặng \(c.grave), \(state(c))", "\(c.arm.name), fit \(c.ready), wounded \(c.hurt), heavily wounded \(c.grave), \(state(c))"))
    }

    private var pause: some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                VStack(spacing: 0) {
                    Text(T("Tạm dừng", "Paused")).font(Theme.title(34))
                    Text((siege.war?.trips ?? 0) > 0 ? T("Bỏ trận thì không có thưởng, thương binh vẫn vào Trạm Xá.", "Leaving earns nothing, and the wounded still go to the clinic.") : T("Chưa gửi quân nên bỏ trận không mất gì.", "No squad sent yet, so leaving costs nothing.")).font(Theme.hand(18)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                BigButton(title: T("Tiếp tục", "Resume"), height: 64) { siege.paused = false }
                BigButton(title: T("Đánh lại", "Restart"), fill: Theme.white, height: 56, size: 22) { siege.restart() }
                BigButton(title: T("Chọn trại khác", "Other camp"), fill: Theme.white, height: 56, size: 22) { siege.back() }
                BigButton(title: T("Về doanh trại", "Back to base"), fill: Theme.white, height: 56, size: 22) { siege.base() }
            }.padding(.horizontal, 30).padding(.top, 18).padding(.bottom, 28).panel(Theme.paper, radius: 28, line: 4).padding(.horizontal, 44)
        }
    }
}

/// Báo cáo trận gói trong một màn: vì sao, làm gì tiếp, so hai bên, và dòng thời gian.
private struct SiegeResult: View {
    @ObservedObject var siege: SiegeModel
    private let good = Color(red: 0.2, green: 0.47, blue: 0.13)

    /// Thanh so hai bên: mình bên trái, họ bên phải.
    private func versus(_ name: String, _ a: Int, _ b: Int, spoken: String) -> some View {
        let sum = max(1, a + b), part = CGFloat(a) / CGFloat(sum)
        return VStack(spacing: 1) {
            HStack { Text("\(a)").foregroundColor(good); Spacer(); Text(name).font(Theme.hand(17)); Spacer(); Text("\(b)").foregroundColor(Theme.danger) }.font(Theme.title(16)).monospacedDigit()
            GeometryReader { g in
                if a + b == 0 { Capsule().fill(Color(white: 0.8)) } else { HStack(spacing: 2) { Capsule().fill(good).frame(width: max(4, (g.size.width - 2) * part)); Capsule().fill(Theme.danger.opacity(0.8)) } }
            }.frame(height: 9)
        }.accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }
    /// Một hàng của dòng thời gian, mỗi dấu đặt đúng giây nó xảy ra.
    private func lane(_ name: String, _ r: SiegeReport, _ kinds: [(SiegeReport.Mark.Kind, Color)]) -> some View {
        HStack(spacing: 6) {
            Text(name).font(Theme.hand(15)).lineLimit(1).minimumScaleFactor(0.7).frame(width: 74, alignment: .leading)
            GeometryReader { g in
                Capsule().fill(Theme.ink.opacity(0.14)).frame(height: 3).position(x: g.size.width / 2, y: g.size.height / 2)
                ForEach(Array(r.marks.enumerated()), id: \.offset) { _, m in
                    if let c = kinds.first(where: { $0.0 == m.kind })?.1 {
                        Circle().fill(c).overlay(Circle().stroke(Theme.ink, lineWidth: 1.2)).frame(width: 11, height: 11)
                            .position(x: 6 + (g.size.width - 12) * CGFloat(min(1, m.time / SiegeWar.length)), y: g.size.height / 2)
                    }
                }
            }.frame(height: 15)
        }.accessibilityElement(children: .ignore).accessibilityLabel(name)
    }
    /// Đồ nhặt được, và vì sao lần này ít hơn.
    private func loot(_ p: WarPrize) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                gain("k_bag", p.supply, T("Tiếp Tế", "Supplies")).modifier(Enter(wait: 0.3, sound: "loot_tick"))
                gain("gear", p.scrap, T("Phế Liệu", "Scrap")).modifier(Enter(wait: 0.45, sound: "iron"))
                if p.gems > 0 { gain("gem", p.gems, T("Tinh Thạch", "Gems")).modifier(Enter(wait: 0.6, sound: "gem")) }
            }
            if let c = p.champ { Text(p.spare ? T("Thêm \(WarTune.unlock[Champ.all[c].grade.rawValue]) mảnh \(Champ.all[c].name)", "+\(WarTune.unlock[Champ.all[c].grade.rawValue]) \(Champ.all[c].name) shards") : T("\(Champ.all[c].name) gia nhập Sảnh Chiến Binh!", "\(Champ.all[c].name) joins your warriors!")).font(Theme.title(17)).modifier(Enter(wait: 0.85, sound: p.spare ? nil : "unlock")) }
            if p.tickets > 0 || p.rush > 0 { Text([p.tickets > 0 ? T("\(p.tickets) lượt chiêu mộ", "\(p.tickets) recruits") : "", p.rush > 0 ? T("\(p.rush) phiếu tăng tốc 5 phút", "\(p.rush) × 5-min speed-ups") : ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(Theme.hand(16)) }
            else { Text(siege.won ? T("Hôm nay hết phiếu từ trại cũ rồi", "No more speed-ups from old camps today") : T("Thua vẫn được một phần đồ.", "You still get a share of the loot.")).font(Theme.hand(15)) }
        }.padding(.horizontal, 10).padding(.vertical, 4).frame(maxWidth: .infinity).panel(Theme.yellow, radius: 16)
    }
    private func gain(_ icon: String, _ n: Int, _ name: String) -> some View {
        HStack(spacing: 4) {
            Image(decorative: icon).resizable().scaledToFit().frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: -5) { Tally(value: n, from: 0, wait: 0.45, mark: "+").font(Theme.title(18)).monospacedDigit(); Text(name).font(Theme.hand(14)) }.lineLimit(1).minimumScaleFactor(0.9)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
    private func again(_ c: Color, _ h: CGFloat, _ z: CGFloat) -> some View {
        BigButton(title: siege.won ? (siege.save.finished ? T("Đánh lại", "Again") : T("Đánh trại kế", "Next camp")) : T("Thử lại", "Try again"), fill: c, height: h, size: z) { if siege.won { siege.next() } else { siege.retry() } }
    }
    private func count(_ r: SiegeReport, _ k: SiegeReport.Mark.Kind) -> Int { r.marks.filter { $0.kind == k }.count }

    var body: some View {
        let w = siege.war, r = w?.report ?? SiegeReport()
        let mine = w?.convoys.reduce(0) { $0 + $1.ready + $1.aboard } ?? 0, theirs = w?.foes.reduce(0) { $0 + $1.count } ?? 0
        return VStack {
            Spacer()
            VStack(spacing: shortScreen ? 7 : 11) {
                Text(siege.won ? T("Hạ trại rồi!", "The camp has fallen!") : T("Trại họ còn đứng vững", "Their camp still stands")).font(Theme.title(shortScreen ? 25 : 29)).lineLimit(1).minimumScaleFactor(0.7)
                VStack(spacing: 0) {
                    Text(siege.reason).font(Theme.title(shortScreen ? 18 : 19)).lineLimit(shortScreen ? 1 : 2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                    Text(siege.advice).font(Theme.hand(19)).lineLimit(shortScreen ? 1 : 2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                }.padding(.horizontal, 12).padding(.vertical, shortScreen ? 4 : 7).frame(maxWidth: .infinity).panel(siege.won ? Theme.grass : Theme.sand, radius: 16)
                if let p = siege.prize { loot(p) }
                VStack(spacing: 5) {
                    versus(T("Lính còn khỏe", "Fit soldiers"), Int(mine.rounded()), Int(theirs.rounded()), spoken: T("Lính còn khỏe: mình \(Int(mine.rounded())), họ \(Int(theirs.rounded()))", "Fit soldiers: you \(Int(mine.rounded())), them \(Int(theirs.rounded()))"))
                    versus(T("Chuyến khắc chế · bị khắc", "Strong trips · weak trips"), r.strong, r.weak, spoken: T("Chuyến khắc chế \(r.strong), chuyến bị khắc \(r.weak)", "Strong trips \(r.strong), weak trips \(r.weak)"))
                    HStack(spacing: 5) {
                        Text("\(Int(r.grave.rounded()))").font(Theme.title(16)).monospacedDigit().foregroundColor(Theme.danger)
                        Text(T("thương nặng", "badly hurt")).font(Theme.hand(17))
                        Spacer(minLength: 4)
                        if let p = siege.prize, p.laid + p.lost > 0 { Text("\(p.laid)").font(Theme.title(16)).monospacedDigit().foregroundColor(Theme.danger); Text(T("vào Trạm Xá", "to the clinic")).font(Theme.hand(17)); if p.lost > 0 { Text("· \(p.lost)").font(Theme.title(16)).monospacedDigit().foregroundColor(Theme.danger); Text(T("bị ru ngủ", "lost to sleep")).font(Theme.hand(17)) } } else { Text(T("về trại là khỏe lại hết", "all fine back at camp")).font(Theme.hand(17)) }
                    }.lineLimit(1).minimumScaleFactor(0.8)
                }.padding(.horizontal, 14).padding(.vertical, 8).panel(radius: 16)
                VStack(spacing: 2) {
                    lane(count(r, .sharp) + count(r, .blunt) == 0 ? T("Chưa bắn nồi", "No pot fired") : T("Nồi trúng \(count(r, .sharp))/\(count(r, .sharp) + count(r, .blunt))", "Pot \(count(r, .sharp))/\(count(r, .sharp) + count(r, .blunt))"), r, [(.sharp, Theme.yellow), (.blunt, Color(white: 0.7))])
                    lane(T("Né đòn \(count(r, .dodged))", "Dodged \(count(r, .dodged))"), r, [(.dodged, good)])
                    lane(T("Dính đòn \(count(r, .burned))", "Hit \(count(r, .burned))"), r, [(.burned, Theme.danger)])
                    lane(T("Hạ đội \(count(r, .fell))", "Felled \(count(r, .fell))"), r, [(.fell, Theme.flame)])
                    HStack { Text("0:00"); Spacer(); Text(T("dòng thời gian", "timeline")); Spacer(); Text("3:30") }.font(Theme.hand(13)).opacity(0.7).padding(.leading, 80)
                }.padding(.horizontal, 12).padding(.vertical, 6).panel(Theme.paper, radius: 16)
                BigButton(title: T("Về doanh trại", "Back to base"), height: shortScreen ? 50 : 56, size: 23) { siege.base() }
                HStack(spacing: 10) {
                    again(Theme.white, 46, 18)
                    BigButton(title: T("Chọn trại", "Pick camp"), fill: Theme.white, height: 46, size: 18) { siege.back() }
                }
            }
            .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, shortScreen ? 16 : 34)
            .background(ZStack { SketchRect(radius: 28).fill(siege.won ? Theme.sand : Theme.paper); PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28)); SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4) }.padding(.horizontal, -4).padding(.bottom, -40))
        }.ignoresSafeArea(edges: .bottom).overlay { if siege.won { Confetti() } }
    }
}
