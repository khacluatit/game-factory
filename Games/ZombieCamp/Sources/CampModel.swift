import SwiftUI

/// Trại lâu dài: giữ dữ liệu, đồng hồ, lưu trên máy và những gì giao diện trại cần.
@MainActor
final class CampModel: ObservableObject {
    enum Panel: Equatable { case place(Place), people, daily, stage(Int), away, settings }
    struct Toast: Equatable { var text: String; var id = UUID() }

    let camp: Camp
    /// Mở app với -shot <tên> để chụp ảnh kiểm tra.
    let shot: String?
    @Published var panel: Panel?
    @Published var map = false
    @Published private(set) var toast: Toast?
    @Published private(set) var away = AwayReport()
    @Published private(set) var now = Date().timeIntervalSince1970
    /// Người mới thấy màn giới thiệu một lần.
    @Published var title: Bool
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
        title = saved == nil
        camp = Camp(config: config, balance: balance, state: saved, now: Date().timeIntervalSince1970)
        if let s = shot { stage(s) } else { wake() }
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
        if r.hours > 0.25, !title, !r.made.isEmpty || r.finished != nil {
            away = r
            panel = .away
        }
        save()
        objectWillChange.send()
    }

    func sleep() { guard shot == nil else { return }; camp.advance(to: Date().timeIntervalSince1970); save() }

    private func beat() {
        guard shot == nil else { return }
        now = Date().timeIntervalSince1970
        let r = camp.advance(to: now)
        if camp.state.day != Self.day() { camp.openDay(Self.day()) }
        if let p = r.finished {
            Sound.play("upgrade")
            say(T("\(p.name) lên cấp \(r.level)!", "\(p.name) is now level \(r.level)!"))
            save()
        }
    }

    private static func day() -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func save() {
        guard shot == nil, let d = try? JSONEncoder().encode(camp.state) else { return }
        UserDefaults.standard.set(d, forKey: Self.key)
    }

    private func changed() { save(); objectWillChange.send() }

    func say(_ text: String) {
        let t = Toast(text: text)
        toast = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in if self?.toast == t { self?.toast = nil } }
    }

    // MARK: - Thao tác

    func harvest(_ p: Place) {
        let n = camp.harvest(p)
        guard n > 0 else { return }
        Sound.play("collect")
        Sound.tapHaptic()
        say("+\(n) \(p.goodsName)")
        changed()
    }

    func upgrade(_ p: Place) {
        let fresh = camp.level(p) == 0
        guard camp.upgrade(p, now: Date().timeIntervalSince1970) else { return }
        Sound.play("build")
        Sound.tapHaptic()
        if fresh { say(T("Đã dựng \(p.name)!", "\(p.name) is up!")) }
        panel = nil
        changed()
    }

    func assign(_ id: Int, _ p: Place?) {
        guard camp.assign(id, to: p) else { return }
        Sound.play("tap")
        changed()
    }

    func claim(_ t: DailyTask) { if camp.claim(t) { Sound.play("star"); changed() } }
    func claimBonus() { if camp.claimBonus() { Sound.play("win"); changed() } }
    func claimGift() { if camp.claimGift() { Sound.play("win"); changed() } }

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
        Sound.play("tap")
        switch camp.goal {
        case .build(let p), .upgrade(let p), .wait(let p): panel = .place(p)
        case .fireFor: panel = .place(.fire)
        case .stage(let s): map = true; panel = .stage(s)
        case .assign: panel = .people
        case .gather(let p): harvest(p)
        case .done: map = true
        }
    }

    // MARK: - Dựng sẵn để chụp

    private func stage(_ name: String) {
        title = name == "home"
        guard name != "home", name != "camp0" else { camp.openDay("shot"); return }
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
        case "daily": panel = .daily
        case "map": map = true
        case "stage": map = true; panel = .stage(7)
        case "away":
            away = AwayReport(hours: 7.4, made: Goods(wood: 185, iron: 74, food: 62), finished: .tent, level: 3)
            panel = .away
        default: break
        }
    }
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
        let vi = ["Bách", "Mai", "Tư Béo", "Tí", "Sơn", "Lan", "Hai Nồi", "Bin", "Lâm", "Thảo", "Năm Súp", "Tèo"]
        let en = ["Bach", "Mai", "Big Tu", "Ti", "Son", "Lan", "Uncle Hai", "Bin", "Lam", "Thao", "Uncle Nam", "Teo"]
        return T(vi[id % vi.count], en[id % en.count])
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
