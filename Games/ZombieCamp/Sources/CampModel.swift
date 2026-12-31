import SwiftUI

/// Trại lâu dài: giữ dữ liệu, đồng hồ, lưu trên máy và những gì giao diện trại cần.
@MainActor
final class CampModel: ObservableObject {
    enum Panel: Equatable { case place(Place), people, daily, stage(Int), away, settings, scout, scoutBack, notify, chest, board, book, chapter, talk, radio, night, tree, cook, album }
    struct Toast: Equatable { var text: String; var id = UUID() }

    let camp: Camp
    /// Mở app với -shot <tên> để chụp ảnh kiểm tra.
    let shot: String?
    @Published var panel: Panel?
    @Published var map = false
    @Published private(set) var toast: Toast?
    @Published private(set) var away = AwayReport()
    @Published private(set) var now = Date().timeIntervalSince1970
    /// Bước của 10 phút đầu; người chơi cũ là `.done`.
    @Published private(set) var ftu: Ftu
    /// Nhịp nhỏ bên trong một bước (số khúc củi đã ném, tên game đã hiện...).
    @Published var beatN = 0
    /// Đang chạy đoạn phim ngắn: ẩn nút, không nhận chạm.
    @Published private(set) var scene = false
    @Published private(set) var logo = false
    @Published private(set) var report = Camp.ScoutReport()
    let stage3D = CampStage()
    /// GameModel gắn vào để kịch bản mở được trận.
    var startPrologue: () -> Void = {}
    var playStage: (Int) -> Void = { _ in }
    var playTask: (BoardTask) -> Void = { _ in }
    var playNight: () -> Void = {}
    /// Người đang trò chuyện và câu chuyện thứ mấy.
    @Published var talking: Talk?
    /// Trang truyện đang xem trong rương chương.
    @Published var page = 0
    var chapterGain = Goods()
    var demoTasks = 0
    private var timer: Timer?
    private static let key = "camp.v1"

    init(balance: Balance) {
        guard let url = Bundle.main.url(forResource: "camp", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(CampConfig.self, from: data) else { fatalError("Thiếu camp.json") }
        shot = UserDefaults.standard.string(forKey: "shot")
        let raw = shot == nil ? UserDefaults.standard.data(forKey: Self.key) : nil
        let saved = raw.flatMap { try? JSONDecoder().decode(CampState.self, from: $0) }
        // Bản lưu không đọc được thì giữ lại một bản sao, không ghi đè mất
        if let r = raw, saved == nil { UserDefaults.standard.set(r, forKey: Self.key + ".broken") }
        let step = UserDefaults.standard.object(forKey: Self.ftuKey) as? Int
        // Chưa có bản lưu là người mới. Bản lưu cũ từ 0.5 thì không phải xem lại mở đầu
        ftu = shot != nil ? .done : saved == nil ? .fire : step.flatMap { Ftu(rawValue: $0) } ?? .done
        camp = Camp(config: config, balance: balance, state: saved, now: Date().timeIntervalSince1970)
        if ftu == .fight { ftu = .fire }
        if let s = shot { stage(s) } else { wake() }
        refreshStage(first: true)
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.beat() }
        }
    }

    // MARK: - Thời gian

    /// Mở app hoặc quay lại app: tính phần làm được lúc vắng, sang ngày mới thì đổi việc.
    func wake() {
        guard shot == nil else { return }
        now = Date().timeIntervalSince1970
        let r = camp.advance(to: now)
        camp.openDay(Self.day())
        if camp.scoutBack(now), ftu == .done { returnScout() }
        else if r.hours > 0.25, ftu == .done, !r.made.isEmpty || r.finished != nil {
            away = r
            panel = .away
        }
        save()
        objectWillChange.send()
        if atCamp { enter() }
    }

    func sleep() { guard shot == nil else { return }; camp.advance(to: Date().timeIntervalSince1970); save() }

    private func beat() {
        guard shot == nil else { return }
        now = Date().timeIntervalSince1970
        let r = camp.advance(to: now)
        if camp.state.day != Self.day() { camp.openDay(Self.day()) }
        if let p = r.finished {
            finished(p, r.level)
            save()
        }
        if hammer > 0, camp.state.upgrading != nil, atCamp, panel == nil { hammer -= 1; if let u = camp.state.upgrading { stage3D.dust(CampStage.spots[u.place]!.at); stage3D.bounce(u.place) }; Sound.play("mend", volume: 0.6) }
        if atCamp, ftu == .done, panel == nil, camp.scoutBack(now) { returnScout() }
        questBeat()
        // Ngoài hàng rào thỉnh thoảng có động tĩnh; trong trại vẫn yên
        if atCamp, ftu == .done, panel == nil, Int(now) % 19 == 0 { Sound.play(Bool.random() ? "crow" : "rustle", volume: 0.5); stage3D.stir() }
        pulse()
        if Self.demo, Int(now) % 2 == 0 { demoStep() }
    }

    private static func day() -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    func save() {
        guard shot == nil, let d = try? JSONEncoder().encode(camp.state) else { return }
        UserDefaults.standard.set(d, forKey: Self.key)
    }

    private func changed() { save(); refreshStage(); objectWillChange.send(); check() }

    func say(_ text: String) {
        let t = Toast(text: text)
        toast = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in if self?.toast == t { self?.toast = nil } }
    }

    // MARK: - Cho kịch bản (Story.swift)

    /// Màn trại đang hiện.
    @Published var visible = false { didSet { if visible != oldValue { if visible { enter() } else { stage3D.stop() } } } }
    @Published var gained: Gain?
    /// Số nhịp búa còn gõ sau khi bắt đầu nâng cấp.
    var hammer = 0
    /// Nơi vừa dựng: chờ bụi bay mới hiện.
    private var born: Place?
    /// Người mới từ ải, chờ chạy vào khi về trại.
    private(set) var fresh: [Int] = []
    func clearFresh() { fresh = [] }

    /// Ô tài nguyên đang nảy vì đồ vừa về tới.
    @Published private(set) var bump: String?
    func landed(_ icon: String) {
        bump = icon
        after(0.09) { [weak self] in self?.bump = nil }
    }

    func setFtu(_ f: Ftu) { ftu = f; if shot == nil { UserDefaults.standard.set(f.rawValue, forKey: Self.ftuKey) } }
    func setScene(_ on: Bool) { scene = on }
    func setLogo(_ on: Bool) { withAnimation(.easeOut(duration: 0.6)) { logo = on } }
    func setReport(_ r: Camp.ScoutReport) { report = r }
    func persist() { save() }

    /// Ghép trạng thái trại vào cảnh 3D.
    func refreshStage(first: Bool = false) {
        for p in Place.allCases where p != born { stage3D.show(p, visible: shows(p), level: camp.level(p)) }
        refreshProps()
        let list = ftu < .dawn ? [] : camp.state.people.filter { !($0.id == 0 && camp.scoutAway && !stage3D.isLeaving(0)) }
        let known = Set(stage3D.people.keys)
        stage3D.sync(list, arrive: false)
        if !first, !visible { fresh += list.map { $0.id }.filter { !known.contains($0) && $0 != 0 } }
    }

    /// Mỗi giây: đổi ngày đêm theo giờ máy.
    private func pulse() {
        guard atCamp, ftu == .done, (stage3D.night > 0.5) != isNight, stage3D.night == 0 || stage3D.night == 1 else { return }
        mood()
    }

    private func ftuShot(_ name: String) {
        camp.openDay("shot")
        switch name {
        case "ftu_fire": ftu = .fire; beatN = 1
        case "ftu_burst": ftu = .fire; beatN = 3; scene = true
        case "ftu_dawn": ftu = .dawn; scene = true; logo = true
        case "ftu_gather": ftu = .gather; camp.edit { $0.store["wood"] = 12 }
        case "ftu_upgrade": ftu = .upgrade; camp.edit { $0.goods = Goods(wood: 112, iron: 40, food: 35); $0.stars[0] = 2; $0.people[0].job = .wood }
        case "ftu_iron": ftu = .iron; beatN = 1; camp.edit { $0.levels["fire"] = 2; $0.goods = Goods(wood: 12, iron: 0, food: 5); $0.people[0].job = .wood }
        default: ftu = .scout; camp.edit { $0.levels["fire"] = 2; $0.levels["iron"] = 1; $0.people = (0..<3).map { Person(id: $0, job: [.wood, .iron, nil][$0]) } }
        }
    }

    /// Mở app với -demo 1: tự chơi trọn 10 phút đầu, để kiểm tra mạch chuyển cảnh trên máy ảo.
    static let demo = UserDefaults.standard.bool(forKey: "demo")
    /// -stress 1: chơi nhanh gấp 8, ra vào trại liên tục để bắt lỗi hiếm.
    static let stress = UserDefaults.standard.bool(forKey: "stress")
    private func demoStep() {
        guard Self.demo, !scene else { return }
        if panel == .notify { answerNotify(false); return }
        if panel == .place(.fire) { upgrade(.fire); return }
        if panel == .chapter { closeChapter(); return }
        if panel == .tree { panel = nil; return }
        guard atCamp else { if map { map = false }; return }
        if panel != nil { return }
        switch ftu {
        case .stage1: playStage(0)
        case .stage2: playStage(1)
        case .gift: claimGift()
        case .map: beatN = 1; map = true
        case .scout: if !camp.scoutAway { sendScout() }
        case .done: demoQuest()
        default: if let t = target { tap(t) }
        }
    }

    /// Đặt cảnh 3D cho ảnh kiểm tra, sau khi khung nhìn đã có cỡ thật.
    func poseShot() {
        guard let s = shot else { return }
        refreshStage(first: true)
        switch s {
        case "ftu_fire": stage3D.setFlame(2); stage3D.setNight(1, over: 0); stage3D.shoot(x: 0, z: -1.2, k: 0.38, over: 0)
        case "ftu_burst": stage3D.showZombies(true); stage3D.setFlame(6, flare: 1); stage3D.setNight(1, over: 0); stage3D.shoot(x: 0, z: -4.6, k: 0.74, over: 0)
        case "ftu_dawn": stage3D.setNight(0.45, over: 0); stage3D.shoot(over: 0)
        case "ftu_gather": stage3D.focus(.wood, k: 0.66, over: 0); stage3D.put(0, SIMD2(0.4, -2.4)); stage3D.pose(0, "tu_point", 99)
        case "ftu_upgrade": stage3D.focus(.fire, k: 0.7, over: 0)
        case "ftu_iron": stage3D.focus(.iron, k: 0.62, over: 0); stage3D.shine(CampStage.spots[.iron]!.at)
        case "ftu_scout": stage3D.shoot(x: 0.6, z: 2.6, k: 0.7, over: 0); stage3D.put(0, SIMD2(1.9, 1.2)); stage3D.pose(0, "tu_wave", 99)
        case "camp_night": stage3D.setNight(1, over: 0)
        case "place", "fire": break
        default: break
        }
    }

    // MARK: - Thao tác

    func harvest(_ p: Place) {
        let n = camp.harvest(p)
        guard n > 0 else { return }
        let s = CampStage.spots[p]!, count = min(7, 2 + n / 6)
        stage3D.bounce(p)
        stage3D.fly(p.icon, from: s.at, count: count)
        for i in 0..<min(4, count) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09 * Double(i)) { Sound.play(p == .iron ? "iron" : p == .kitchen ? "food" : "wood", volume: 0.6, shift: Float(i) * 0.07) }
        }
        Sound.tapHaptic()
        gained = Gain(place: p, amount: n)
        changed()
    }

    func upgrade(_ p: Place) {
        let fresh = camp.level(p) == 0
        guard camp.upgrade(p, now: Date().timeIntervalSince1970) else { return }
        panel = nil
        Sound.midHaptic()
        if fresh {
            stage3D.focus(p, k: 0.6)
            Sound.play("mend")
            after(0.75) { [self] in
                refreshStage()
                stage3D.pop(p)
                Sound.play("build")
                Sound.midHaptic()
                say(T("Đã dựng \(p.name)!", "\(p.name) is up!"))
            }
            after(2.3) { [self] in stage3D.shoot(over: 1.2) }
        } else {
            hammer = 6
            Sound.play("mend")
            stage3D.bounce(p)
            stage3D.dust(CampStage.spots[p]!.at)
        }
        born = fresh ? p : nil
        changed()
        born = nil
    }

    func assign(_ id: Int, _ p: Place?) {
        guard camp.assign(id, to: p) else { return }
        Sound.play("ui_tap")
        changed()
    }

    func claim(_ t: DailyTask) { if camp.claim(t) { Sound.play("task"); Sound.tapHaptic(); changed() } }
    func claimBonus() { if camp.claimBonus() { Sound.play("unlock"); Sound.winHaptic(); changed() } }
    func claimGift() { if camp.claimGift() { Sound.play("unlock"); Sound.winHaptic(); changed() } }

    func won(_ stage: Int, stars: Int) -> Camp.WinReport { defer { changed() }; return camp.won(stage, stars: stars) }
    func lost(_ stage: Int) { camp.lost(stage); changed() }

    /// Có quà hoặc việc xong chưa nhận.
    var dailyDot: Bool { camp.giftReady || camp.bonusReady || DailyTask.allCases.contains { camp.isDone($0) && !camp.isClaimed($0) } }
    var peopleDot: Bool { !camp.idle.isEmpty && Place.work.contains { camp.crew($0).count < camp.crewMax($0) } }

    var goalText: String {
        switch camp.goal {
        case .build(let p): return T("Dựng \(p.name) (miễn phí)", "Set up the \(p.name) (free)")
        case .upgrade(let p): return T("Nâng \(p.name) lên cấp \(camp.level(p) + 1)", "Upgrade the \(p.name) to level \(camp.level(p) + 1)")
        case .fireFor(let n):
            if case .poor(let g) = camp.block(.fire) { return T("Lửa trại cấp \(camp.level(.fire) + 1): thiếu ", "Campfire \(camp.level(.fire) + 1): need ") + g.text }
            return T("Nâng Lửa trại lên cấp \(n)", "Get the Campfire to level \(n)")
        case .stage(let s): return T("Vượt ải \(s + 1)", "Beat stage \(s + 1)")
        case .assign: return T("Giao việc cho người đang rảnh", "Give your idle survivor a job")
        case .gather(let p): return T("Gom \(p.goodsName) ở \(p.name)", "Collect \(p.goodsName) from the \(p.name)")
        case .wait(let p): return T("Chờ \(p.name) nâng xong", "Wait for the \(p.name)")
        case .done: return T("Trại đã mạnh nhất. Lấy đủ 60 sao nhé!", "Camp maxed out. Go for all 60 stars!")
        }
    }

    func followGoal() {
        Sound.play("ui_tap")
        switch camp.goal {
        case .build(let p), .upgrade(let p), .wait(let p): panel = .place(p)
        case .fireFor: panel = .place(.fire)
        case .stage(let s): map = true; panel = .stage(s)
        case .assign: panel = .people
        case .gather(let p): stage3D.focus(p, k: 0.75, over: 0.6); harvest(p)
        case .done: map = true
        }
    }

    // MARK: - Dựng sẵn để chụp

    private func stage(_ name: String) {
        if name == "home" || name == "camp0" { camp.openDay("shot"); return }
        if name.hasPrefix("ftu") { ftuShot(name); return }
        camp.edit { s in
            s.goods = Goods(wood: 640, iron: 215, food: 180)
            s.levels = ["fire": 4, "wood": 4, "iron": 3, "kitchen": 3, "tent": 3, "shop": 2]
            s.people = (0..<5).map { Person(id: $0, job: [.wood, .iron, .kitchen, .wood, nil][$0]) }
            s.store = ["wood": 96, "iron": 41, "kitchen": 7]
            s.stars = [3, 3, 2, 3, 2, 3, 1] + [Int](repeating: 0, count: 13)
            s.xp = 100
            s.last = now
            s.gifts = 2
            s.upgrading = Upgrading(place: .shop, start: now - 14, end: now + 10)
        }
        camp.openDay("shot")
        _ = camp.harvest(.kitchen)
        switch name {
        case "place": panel = .place(.wood)
        case "fire": panel = .place(.fire)
        case "people": panel = .people
        case "settings": panel = .settings
        case "daily": panel = .daily
        case "map": map = true
        case "stage": map = true; panel = .stage(7)
        case "scout": panel = .scout
        case "back": report = Camp.ScoutReport(goods: Goods(wood: 40, iron: 20, food: 20), clue: true, first: true); panel = .scoutBack
        case "mystery": camp.edit { $0.mystery = 7 }; map = true
        case "board", "errand", "talk", "radio", "book", "chapter", "camp": questShot(name)
        case "night", "tree", "cook", "album", "draft", "watch", "boss", "endnight": nightShot(name)
        case "away":
            away = AwayReport(hours: 7.4, made: Goods(wood: 185, iron: 74, food: 62), finished: .tent, level: 3)
            panel = .away
        default: break
        }
    }
}

/// 10 phút đầu, đúng thứ tự kịch bản GD chốt ngày 30/12/2026.
enum Ftu: Int, Comparable {
    case fire, fight, dawn, gather, assign, stage1, upgrade, iron, stage2, newcomer, gift, map, scout, done
    static func < (a: Ftu, b: Ftu) -> Bool { a.rawValue < b.rawValue }
}

extension Place {
    var name: String {
        switch self {
        case .fire: return T("Lửa trại", "Campfire")
        case .wood: return T("Trại gỗ", "Lumber hut")
        case .iron: return T("Bãi sắt", "Scrapyard")
        case .kitchen: return T("Bếp", "Kitchen")
        case .tent: return T("Lều", "Tents")
        case .shop: return T("Xưởng", "Workshop")
        }
    }
    var image: String { "c_" + rawValue }
    var icon: String { self == .iron ? "gear" : self == .kitchen ? "i_food" : "log" }
    var goodsName: String { self == .iron ? scrapName : self == .kitchen ? foodName : woodName }
}

var foodName: String { T("Đồ ăn", "Food") }

extension Goods {
    var text: String {
        var a: [String] = []
        if wood > 0 { a.append("\(wood) \(woodName)") }
        if iron > 0 { a.append("\(iron) \(scrapName)") }
        if food > 0 { a.append("\(food) \(foodName)") }
        return a.joined(separator: ", ")
    }
}

extension Person {
    var name: String {
// Theo cốt truyện: mỗi người đến từ một nước, tranh vẽ đúng quê
        let vi = ["Bác Anton", "Nina", "Chú Karim", "Theo", "Cô Sina", "Ama", "Bà Asha", "Arun", "Idris", "Cô Ewa", "Bà Rosa", "Mila"]
        let en = ["Uncle Anton", "Nina", "Uncle Karim", "Theo", "Sina", "Ama", "Grandma Asha", "Arun", "Idris", "Ewa", "Grandma Rosa", "Mila"]
        return T(vi[look], en[look])
    }
    var home: String {
        let vi = ["Slovenia", "Argentina", "Uzbekistan", "Canada", "Samoa", "Ghana", "Ấn Độ", "Thái Lan", "Morocco", "Ba Lan", "Argentina", "Slovenia"]
        let en = ["Slovenia", "Argentina", "Uzbekistan", "Canada", "Samoa", "Ghana", "India", "Thailand", "Morocco", "Poland", "Argentina", "Slovenia"]
        return T(vi[look], en[look])
    }
}

/// 75 → "1:15"; 5400 → "1:30:00".
func clock(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return s < 3600 ? String(format: "%d:%02d", s / 60, s % 60) : String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
}

/// 75 → "1 phút 15 giây"; 5400 → "1 giờ 30 phút".
func span(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    if s < 60 { return T("\(s) giây", "\(s)s") }
    if s < 3600 { return s % 60 == 0 ? T("\(s / 60) phút", "\(s / 60)m") : T("\(s / 60) phút \(s % 60) giây", "\(s / 60)m \(s % 60)s") }
    let m = (s % 3600) / 60
    return m == 0 ? T("\(s / 3600) giờ", "\(s / 3600)h") : T("\(s / 3600) giờ \(m) phút", "\(s / 3600)h \(m)m")
}
