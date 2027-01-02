import SwiftUI

// Doanh trại: nhà, trại lính, Trạm Xá, xưởng xe, hàng chờ, tăng tốc, tướng và chọn trại để đánh. Luật nằm ở WarLogic.swift.

/// Bản lưu doanh trại: khóa riêng, không đụng bản lưu của trại.
enum WarStore {
    private static let key = "war.v2", old = "war.v1"
    /// Lần này vừa chuyển từ bản lưu cũ sang.
    private(set) static var moved = false
    static func load() -> WarSave {
        let u = UserDefaults.standard
        guard let d = u.data(forKey: key) else {
            guard let b = u.data(forKey: old).flatMap({ try? JSONDecoder().decode(Before.self, from: $0) }) else { return WarSave() }
            moved = true
            return b.moved
        }
        moved = false
        if let s = try? JSONDecoder().decode(WarSave.self, from: d) { return s }
        // Bản lưu không đọc được thì giữ lại một bản sao, không ghi đè mất
        u.set(d, forKey: key + ".broken")
        return WarSave()
    }
    static func save(_ s: WarSave) { if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: key) } }

    /// Tiến độ của bản 0.8.11: bậc lính thành cấp trại lính, xe và món xe giữ nguyên.
    private struct Before: Decodable {
        var supply: Int?, scrap: Int?, tiers: [Int]?, car: Int?, parts: [Int]?, beaten: Int?, heroes: [Int: Fighter]?, badges: [Int: Int]?
        var moved: WarSave {
            var s = WarSave()
            s.supply += 6 * max(0, supply ?? 0); s.scrap += 6 * max(0, scrap ?? 0)
            // Cấp, sao, huy hiệu của người dẫn cũ chuyển sang tướng hạng B cùng binh chủng: Nina, Bác Anton, Chú Karim
            for (from, to) in [(1, 2), (0, 5), (2, 8)] {
                if let f = heroes?[from] { s.champs[to].level = min(WarTune.heroMax, max(1, f.level)); s.champs[to].star = min(5, max(0, f.star)) }
                s.champs[to].shards += max(0, badges?[from] ?? 0)
            }
            guard let t = tiers, t.count == 3 else { return s }
            for i in 0..<3 where t[i] > 1 {
                let k = min(WarTune.tierMax, max(1, t[i]))
                s.houses[i + 1] = (k - 1) * WarTune.tierStep + 1
                s.troops[i] = s.troops[i].map { _ in 0 }
                s.troops[i][k - 1] = 250
            }
            s.car = min(WarTune.houseMax, max(1, car ?? 1))
            s.houses[House.garage.rawValue] = s.car
            s.houses[0] = s.houses.max()!
            s.houses[House.clinic.rawValue] = max(1, s.hq - 2)
            if let p = parts, p.count == 3 { s.parts = p.map { min(WarTune.partMax, max(0, $0)) } }
            // Đứng ở trại vừa sức; trại đã hạ thì coi như đã nhận tướng tặng
            s.beaten = min(beaten ?? 0, (0..<WarTune.camps).first { s.need($0) > s.strength } ?? 0)
            for (c, who) in WarSave.milestone where c < s.beaten { s.champs[who].own = true }
            return s
        }
    }
}

extension WarSave {
    /// Bản lưu giữa chừng để chụp màn hình.
    static func sample(_ now: Double) -> WarSave {
        var s = WarSave()
        s.beaten = 7; s.fights = 11; s.wins = 8
        s.supply = 2140; s.scrap = 1320; s.gems = 86; s.tickets = 3
        s.houses = [9, 9, 8, 7, 7, 6]
        s.champs[4].own = true; s.champs[1] = Warrior(level: 5, star: 0, shards: 5, own: true); s.champs[2] = Warrior(level: 8, star: 1, shards: 15, own: true); s.champs[5].level = 7; s.champs[8].level = 6; s.champs[0].shards = 15
        s.troops = [[40, 110, 90, 0, 0, 0, 0, 0, 0, 0], [30, 190, 0, 0, 0, 0, 0, 0, 0, 0], [60, 140, 30, 0, 0, 0, 0, 0, 0, 0]]
        s.ward = [[0, 34, 20, 0, 0, 0, 0, 0, 0, 0], [0, 41, 0, 0, 0, 0, 0, 0, 0, 0], [12, 0, 0, 0, 0, 0, 0, 0, 0, 0]]
        s.car = 5; s.parts = [2, 1, 0]
        s.rush = [[6, 9, 2, 1], [0, 2, 0, 0], [3, 0, 1, 0], [0, 0, 0, 0]]
        s.gathered = now - 9000
        s.jobs = [Job(work: .train(.pot, tier: 3, n: 120), start: now - 200, end: now + 312), Job(work: .build(.hq), start: now - 300, end: now + 1122)]
        return s
    }
}

// MARK: - Chữ

extension Champ {
    private static let text: [(name: String, vi: String, en: String, sVi: String, sEn: String)] = [
        ("Hạnh", "Việt Nam", "Vietnam", "Thành Đồng", "Iron Wall"), ("Rune", "Bắc Âu", "Nordics", "Búa Sấm", "Thunder Hammer"), ("Sione", "Tonga", "Tonga", "Chùy Địa Chấn", "Earthshaker"),
        ("Sarnai", "Mông Cổ", "Mongolia", "Thương Bão", "Storm Lance"), ("Zola", "Nam Phi", "South Africa", "Song Rìu", "Twin Axes"), ("Toro", "Mexico", "Mexico", "Thiết Quyền", "Iron Fist"),
        ("Killa", "Andes", "Andes", "Huaraca Nguyệt", "Moon Sling"), ("Kaede", "Nhật Bản", "Japan", "Mưa Tên", "Arrow Rain"), ("Mack", "Canada", "Canada", "Nỏ Săn", "Hunter's Crossbow"),
    ]
    var name: String { Self.text[id].name }
    var from: String { T(Self.text[id].vi, Self.text[id].en) }
    var skill: String { T(Self.text[id].sVi, Self.text[id].sEn) }
    var art: String { "v_\(id)" }
    func gift(_ n: Int) -> String {
        switch perk {
        case .build: return T("Xây nhà nhanh +\(n)%", "Build speed +\(n)%")
        case .train: return T("Luyện lính nhanh +\(n)%", "Training speed +\(n)%")
        case .heal: return T("Chữa thương nhanh +\(n)%", "Healing speed +\(n)%")
        case .yield: return T("Kho sinh đồ +\(n)%", "Storehouse +\(n)%")
        case .loot: return T("Đồ nhặt sau trận +\(n)%", "Battle loot +\(n)%")
        }
    }
}

extension Grade {
    var letter: String { ["B", "A", "S"][rawValue] }
    var color: Color { [Color(red: 0.55, green: 0.76, blue: 0.95), Color(red: 0.8, green: 0.65, blue: 0.95), Color(red: 1, green: 0.78, blue: 0.25)][rawValue] }
}

extension House {
    var name: String { [T("Lửa Trại Trung Tâm", "Main Campfire"), T("Trại Khiên", "Shield Camp"), T("Trại Cơ Động", "Rider Camp"), T("Trại Xạ Thủ", "Shooter Camp"), T("Trạm Xá", "Clinic"), T("Xưởng Cơ Giới", "Workshop")][rawValue] }
    var short: String { [T("Lửa Trại", "Campfire"), T("Trại Khiên", "Shields"), T("Cơ Động", "Riders"), T("Xạ Thủ", "Shooters"), T("Trạm Xá", "Clinic"), T("Xưởng xe", "Workshop")][rawValue] }
    var art: String { ["b_hq", "b_pot", "b_bike", "b_sling", "b_clinic", "b_garage"][rawValue] }
    /// Tiếng riêng khi chạm vào nhà.
    var voice: String { ["log_throw", "drill", "drill", "drill", "mend", "iron"][rawValue] }
}

extension Job.Work {
    /// Việc đang làm, và câu báo khi xong.
    var title: String {
        switch self {
        case .build(let h): return T("Xây \(h.name)", "Building \(h.name)")
        case .train(let a, let t, let n): return T("Luyện \(n) \(a.soldier) bậc \(t)", "Training \(n) tier \(t) \(a.soldier)")
        case .promote(let a, let t, let n): return T("Nâng \(n) \(a.soldier) bậc \(t) lên \(t + 1)", "Promoting \(n) \(a.soldier) to tier \(t + 1)")
        case .heal(let g): return T("Chữa \(WarSave.sum(g)) thương binh", "Healing \(WarSave.sum(g)) wounded")
        }
    }
    func done(_ s: WarSave) -> String {
        switch self {
        case .build(let h): return T("\(h.name) lên cấp \(s.level(h))!", "\(h.name) reached level \(s.level(h))!")
        case .train(let a, let t, let n): return T("Xong \(n) \(a.soldier) bậc \(t)", "\(n) tier \(t) \(a.soldier) ready")
        case .promote(let a, let t, let n): return T("\(n) \(a.soldier) lên bậc \(t + 1)", "\(n) \(a.soldier) now tier \(t + 1)")
        case .heal(let g): return T("\(WarSave.sum(g)) lính đã khỏe", "\(WarSave.sum(g)) soldiers healed")
        }
    }
    /// Nhà mà việc này diễn ra.
    var house: House {
        switch self {
        case .build(let h): return h
        case .train(let a, _, _), .promote(let a, _, _): return .camp(a)
        case .heal: return .clinic
        }
    }
    var art: String {
        switch self {
        case .build(let h): return h.art
        case .train(let a, _, _), .promote(let a, _, _): return House.camp(a).art
        case .heal: return "b_clinic"
        }
    }
}

extension Arm {
    var soldier: String { [T("lính Nồi", "Pots"), T("lính Cơ Động", "Riders"), T("lính Ná", "Slings")][rawValue] }
}

/// Giờ còn lại kiểu 1:02:03, quá một ngày thì ghi số ngày.
func tock(_ s: Double) -> String {
    let n = max(0, Int(s.rounded(.up))), h = n / 3600, m = n / 60 % 60
    if n >= 86400 { return T("\(n / 86400) ngày \(h % 24)g", "\(n / 86400)d \(h % 24)h") }
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, n % 60) : String(format: "%d:%02d", m, n % 60)
}
/// Số lớn rút gọn: 12,4K.
func lean(_ n: Int) -> String { n < 10_000 ? "\(n)" : n < 1_000_000 ? String(format: n < 100_000 ? "%.1fK" : "%.0fK", Double(n) / 1000) : String(format: "%.1fM", Double(n) / 1_000_000) }

// MARK: - Mảnh dùng chung

/// Con số chạy dần tới giá trị mới. Chỉ con số chạy, chỗ đứng đổi ngay theo màn hình.
private struct Count: View {
    let value: Int
    @State private var shown: Double?
    var body: some View {
        Rolling(value: shown ?? Double(value)).onAppear { shown = Double(value) }.onChange(of: value) { v in withAnimation(.easeOut(duration: 0.6)) { shown = Double(v) } }
    }
    private struct Rolling: View, Animatable {
        var value: Double
        var animatableData: Double { get { value } set { value = newValue } }
        var body: some View { Text("\(Int(value.rounded()))").monospacedDigit() }
    }
}


private struct TopButton: View {
    let title: String
    var width: CGFloat?
    let go: () -> Void
    var body: some View {
        Button(action: go) { Text(title).font(Theme.title(19)).padding(.horizontal, width == nil ? 14 : 0).frame(width: width, height: 44).panel(radius: 15).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
}

/// Lún nhẹ khi nhấn.
private struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.95 : 1).animation(.easeOut(duration: 0.08), value: c.isPressed) }
}


private struct Stocks: View {
    let save: WarSave
    private func one(_ icon: String, _ name: String, _ n: Int) -> some View {
        HStack(spacing: 4) {
            Image(icon).resizable().scaledToFit().frame(width: 25, height: 25)
            Spacer(minLength: 0)
            Tally(value: n).font(Theme.title(18)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }.padding(.horizontal, 9).frame(maxWidth: .infinity).frame(height: 38).panel(radius: 13, line: 2.5).spot(icon).modifier(Hop(value: n, power: 1.07, wait: 0.42)).accessibilityElement(children: .ignore).accessibilityLabel("\(name) \(n)")
    }
    var body: some View {
        HStack(spacing: 7) { one("k_bag", T("Tiếp Tế", "Supplies"), save.supply); one("gear", T("Phế Liệu", "Scrap"), save.scrap); one("gem", T("Tinh Thạch Lửa", "Fire Gems"), save.gems) }
    }
}

private struct Cost: View {
    let icon: String, need: Int, have: Int
    var body: some View {
        HStack(spacing: 2) { Image(decorative: icon).resizable().scaledToFit().frame(width: 19, height: 19); Text(lean(need)).font(Theme.title(15)).foregroundColor(have < need ? Theme.danger : Theme.ink) }.fixedSize()
            .accessibilityElement(children: .ignore).accessibilityLabel("\(need) \(icon == "k_bag" ? T("Tiếp Tế", "supplies") : icon == "gear" ? T("Phế Liệu", "scrap") : T("Tinh Thạch", "gems"))" + (have < need ? T(", thiếu", ", not enough") : ""))
    }
}

/// Nút việc: tên, giờ làm và giá; mờ đi khi chưa làm được.
private struct Act: View {
    let title: String
    var time: Double?
    var costs: [(String, Int, Int)] = []
    var on = true
    var color = Theme.yellow
    let go: () -> Void
    var body: some View {
        Button(action: go) {
            VStack(spacing: -1) {
                Text(title).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 7) {
                    if let t = time { HStack(spacing: 2) { Image(decorative: "watch").resizable().scaledToFit().frame(width: 17, height: 17); Text(tock(t)).font(Theme.title(15)).monospacedDigit() }.fixedSize() }
                    ForEach(costs.indices, id: \.self) { Cost(icon: costs[$0].0, need: costs[$0].1, have: costs[$0].2) }
                }.minimumScaleFactor(0.7)
            }.padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 54).panel(on ? color : Color(white: 0.88), radius: 15, line: on ? 3.5 : 2).contentShape(Rectangle())
        }.buttonStyle(Press())
    }
}

/// Thanh tiến độ của một việc, kèm đồng hồ.
private struct Meter: View {
    let job: Job, now: Double
    var height: CGFloat = 22
    var body: some View {
        ZStack {
            GeometryReader { g in
                RoundedRectangle(cornerRadius: 7).fill(Theme.white)
                RoundedRectangle(cornerRadius: 7).fill(Theme.grass).frame(width: max(6, g.size.width * job.part(now))).animation(.easeOut(duration: 0.5), value: job.end)
                RoundedRectangle(cornerRadius: 7).stroke(Theme.ink, lineWidth: 2)
            }
            Text(tock(job.left(now))).font(Theme.title(height * 0.66)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 3)
        }.frame(height: height)
    }
}

/// Khối một việc đang chờ: nhờ giúp, tăng tốc, xong ngay.
private struct Waiting: View {
    @ObservedObject var siege: SiegeModel
    let job: Job
    var body: some View {
        let free = siege.save.gemCost(job, now: siege.now) == 0
        return VStack(spacing: 7) {
            Text(job.work.title).font(Theme.title(16)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
            Meter(job: job, now: siege.now, height: 26)
            HStack(spacing: 7) {
                if free { Act(title: T("Xong miễn phí", "Finish free"), color: Theme.grass) { siege.end(job.work) } }
                else {
                    if !job.helped { small("heart", T("Nhờ giúp", "Ask help"), Theme.sky) { siege.help(job.work) } }
                    small("rush", T("Tăng tốc", "Speed up"), Theme.yellow) { Sound.play("ui_open"); siege.panel = .rush(job.work) }
                }
            }
        }.padding(10).panel(Theme.paper, radius: 16, line: 2.5)
    }
    private func small(_ icon: String, _ t: String, _ c: Color, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { HStack(spacing: 5) { Image(decorative: icon).resizable().scaledToFit().frame(width: 26, height: 26); Text(t).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity).frame(height: 46).panel(c, radius: 14).contentShape(Rectangle()) }.buttonStyle(Press())
    }
}

// MARK: - Doanh trại

struct WarBase: View {
    @ObservedObject var siege: SiegeModel
    @State private var guide = false
    @State private var asked = false
    private let beat = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Chỗ đứng của từng nhà trên bản đồ, tính theo phần của khung.
    private static let spots: [(House, CGFloat, CGFloat)] = [(.pot, 0.19, 0.2), (.bike, 0.5, 0.13), (.sling, 0.81, 0.2), (.hq, 0.5, 0.45), (.garage, 0.82, 0.58), (.clinic, 0.24, 0.84)]

    var body: some View {
        let s = siege.save
        return VStack(spacing: shortScreen ? 6 : 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: -7) {
                    Text(T("Doanh trại", "War base")).font(Theme.title(23))
                    Text(T("Sức quân \(s.strength)", "Army power \(s.strength)")).font(Theme.hand(17))
                }.lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                if s.gift < siege.today { Button { siege.daily() } label: { Image("i_gift").resizable().scaledToFit().padding(6).frame(width: 44, height: 44).panel(Theme.yellow, radius: 15) }.buttonStyle(Press()).accessibilityLabel(T("Nhận quà hôm nay", "Daily gift")) }
                TopButton(title: "?", width: 44) { Sound.play("ui_open"); guide = true }.accessibilityLabel(T("Cách chơi", "How to play"))
                TopButton(title: T("Về trại", "Camp")) { Sound.play("ui_close"); siege.quit() }
            }
            Stocks(save: s)
            map
            queue
            HStack(spacing: 10) {
                BigButton(title: T("Tướng", "Warriors"), fill: Theme.white, height: shortScreen ? 50 : 58, size: 20) { siege.hall() }.frame(width: 104)
                    .overlay(alignment: .topTrailing) { if hero { Circle().fill(Theme.danger).overlay(Circle().stroke(Theme.ink, lineWidth: 2)).frame(width: 18, height: 18).offset(x: 4, y: -5) } }
                BigButton(title: s.canFight ? T("Đánh trại \(siege.camp + 1)", "Attack camp \(siege.camp + 1)") : T("Hết lính: luyện thêm", "No soldiers: train more"), height: shortScreen ? 50 : 58, size: 22) { if s.canFight { siege.map() } else { siege.panel = .house(.camp(Arm.allCases.min { s.men($0) < s.men($1) }!)) } }
            }.padding(.bottom, 10)
        }
        .padding(.horizontal, 14).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
        .overlayPreferenceValue(Spots.self) { a in GeometryReader { g in BaseFx(siege: siege, frames: a.mapValues { g[$0] }, spots: Self.spots) } }
        .overlay(alignment: .top) { if !siege.news.isEmpty { Text(siege.news).font(Theme.title(17)).foregroundColor(Theme.white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7).padding(.horizontal, 16).padding(.vertical, 8).background(SketchRect(radius: 14).fill(Theme.ink.opacity(0.9))).padding(.top, 100).padding(.horizontal, 20).allowsHitTesting(false).transition(.move(edge: .top).combined(with: .opacity)) } }
        .overlay {
            switch siege.panel {
            case .house(let h)?: HouseSheet(siege: siege, house: h).id(h).transition(.move(edge: .bottom))
            case .rush(let w)?: RushSheet(siege: siege, work: w).transition(.move(edge: .bottom))
            default: EmptyView()
            }
        }
        .overlay { if guide { WarGuide(moved: WarStore.moved) { guide = false }.transition(.opacity) } }
        .animation(.easeInOut(duration: 0.2), value: guide).animation(.easeOut(duration: 0.22), value: siege.panel).animation(.easeOut(duration: 0.25), value: siege.news)
        .onReceive(beat) { _ in siege.breathe() }
        // Người mới: cách chơi tự mở một lần trước trận đầu
        .onAppear { siege.breathe(); SiegeModel.hum(); if s.fights == 0, !asked, siege.panel == nil { asked = true; guide = true } }
    }
    private var hero: Bool { siege.save.tickets > 0 || Champ.all.contains { siege.save.block(.star($0.id)) == nil || siege.save.block(.unlock($0.id)) == nil } }

    private var map: some View {
        GeometryReader { g in
            let u = min(g.size.width / 3.5, g.size.height / 4.9)
            ZStack {
                Image("ground_2").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                ForEach(Self.spots, id: \.0) { h, x, y in
                    HousePin(siege: siege, house: h, size: h == .hq ? u * 1.25 : u).position(x: g.size.width * x, y: g.size.height * y)
                }
                Button { siege.hall() } label: { Pin(art: "b_hall", name: T("Sảnh Tướng", "Warrior Hall"), level: nil, size: u) }.buttonStyle(Squash()).position(x: g.size.width * 0.18, y: g.size.height * 0.53)
                store(u).spot("store").position(x: g.size.width * 0.74, y: g.size.height * 0.88)
            }
        }.clipShape(SketchRect(radius: 18)).overlay(SketchRect(radius: 18).stroke(Theme.ink, lineWidth: 3).allowsHitTesting(false)).spot("map")
    }
    /// Kho tự sinh đồ theo giờ.
    private func store(_ u: CGFloat) -> some View {
        let k = siege.save.stored(siege.now)
        return Button { siege.gather() } label: {
            VStack(spacing: 0) {
                HStack(spacing: 4) { Image("k_bag").resizable().scaledToFit().frame(width: u * 0.4); Image("gear").resizable().scaledToFit().frame(width: u * 0.34) }
                Text(k.full ? T("Kho đầy!", "Full!") : T("Lấy +\(lean(k.supply))", "Take +\(lean(k.supply))")).font(Theme.title(14)).lineLimit(1)
            }.padding(.horizontal, 10).padding(.vertical, 4).panel(k.full ? Theme.yellow : Theme.white, radius: 13, line: 2.5).contentShape(Rectangle())
        }.buttonStyle(Press()).disabled(k.supply == 0).opacity(k.supply == 0 ? 0.6 : 1).accessibilityLabel(T("Kho: \(k.supply) Tiếp Tế, \(k.scrap) Phế Liệu", "Storehouse: \(k.supply) supplies, \(k.scrap) scrap"))
    }
    /// Năm hàng chờ: thợ xây, ba trại lính, Trạm Xá. Hàng nào rảnh thì sáng lên để nhắc.
    private var queue: some View {
        let s = siege.save, b = s.jobs.first { if case .build = $0.work { return true }; return false }
        return HStack(spacing: 6) {
            chip("b_hq", T("Thợ", "Build"), b) { Sound.play("ui_open"); siege.panel = b.map { .rush($0.work) } ?? .house(next) }
            ForEach(Arm.allCases, id: \.self) { a in chip(House.camp(a).art, T("Luyện", "Train"), s.job(a)) { Sound.play("ui_open"); siege.panel = s.job(a).map { .rush($0.work) } ?? .house(.camp(a)) } }
            chip("b_clinic", s.laid > 0 ? "\(s.laid)" : T("Chữa", "Heal"), s.healing, idle: s.laid > 0) { Sound.play("ui_open"); siege.panel = s.healing.map { .rush($0.work) } ?? .house(.clinic) }
        }
    }
    /// Nhà nên xây kế: nhà chính, hoặc nhà đang chặn nó.
    private var next: House { if case .need(let h, _)? = siege.save.block(.house(.hq)) { return h }; return .hq }
    private func chip(_ art: String, _ name: String, _ j: Job?, idle: Bool = true, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            VStack(spacing: 1) {
                Image(art).resizable().scaledToFit().frame(height: 26)
                if let j = j { Meter(job: j, now: siege.now, height: 17).padding(.horizontal, 3) } else { Text(idle ? T("Rảnh", "Idle") : name).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.7).frame(height: 17) }
            }.frame(maxWidth: .infinity).frame(height: 54).panel(j == nil && idle ? Theme.yellow : Theme.white, radius: 13, line: 2.5).contentShape(Rectangle())
        }.buttonStyle(Press()).accessibilityLabel("\(name) \(j.map { tock($0.left(siege.now)) } ?? T("rảnh", "idle"))")
    }
}

private struct Pin: View {
    let art: String, name: String, level: Int?, size: CGFloat
    var body: some View {
        VStack(spacing: -4) {
            Image(art).resizable().scaledToFit().frame(width: size * 1.12, height: size)
            HStack(spacing: 4) {
                if let n = level { Text("\(n)").font(Theme.title(14)).frame(minWidth: 20).frame(height: 20).background(SketchRect(radius: 6).fill(Theme.yellow)) }
                Text(name).font(Theme.title(13)).lineLimit(1)
            }.padding(.horizontal, 6).frame(height: 24).background(SketchRect(radius: 8).fill(Theme.white.opacity(0.94))).overlay(SketchRect(radius: 8).stroke(Theme.ink, lineWidth: 1.5)).fixedSize()
        }.contentShape(Rectangle())
    }
}

private struct HousePin: View {
    @ObservedObject var siege: SiegeModel
    let house: House, size: CGFloat
    var body: some View {
        let s = siege.save, b = s.jobs.first { $0.work == .build(house) }, t = house.arm.flatMap { s.job($0) } ?? (house == .clinic ? s.healing : nil)
        let free = [b, t].compactMap { $0 }.first { s.gemCost($0, now: siege.now) == 0 }
        return Button {
            if let j = free { siege.end(j.work) } else { Sound.play("ui_open"); Sound.play(house.voice, volume: 0.55); siege.panel = .house(house) }
        } label: {
            Pin(art: house.art, name: house.short, level: s.level(house), size: size)
                .overlay(alignment: .top) {
                    VStack(spacing: 2) {
                        if free != nil { Text(T("Xong!", "Done!")).font(Theme.title(15)).padding(.horizontal, 9).frame(height: 26).panel(Theme.grass, radius: 9, line: 2.5) }
                        else {
                            if let j = b { row("gear", j) }
                            if let j = t { row(house == .clinic ? "heart" : "k_horn", j) }
                        }
                    }.offset(y: -10)
                }
                .overlay(alignment: .topTrailing) { if b == nil, t == nil, s.block(.house(house)) == nil { Text("↑").font(Theme.title(19)).offset(y: -1).frame(width: 27, height: 27).background(Circle().fill(Theme.grass)).overlay(Circle().stroke(Theme.ink, lineWidth: 2)) } }
        }.buttonStyle(Squash()).modifier(Hop(value: s.level(house), power: 1.22)).accessibilityLabel(T("\(house.name), cấp \(s.level(house))", "\(house.name), level \(s.level(house))") + (free != nil ? T(", chạm để hoàn tất", ", tap to finish") : [b, t].compactMap { $0 }.map { ", \($0.work.title), \(tock($0.left(siege.now)))" }.joined()))
    }
    private func row(_ icon: String, _ j: Job) -> some View { HStack(spacing: 2) { Image(decorative: icon).resizable().scaledToFit().frame(width: 18, height: 18); Meter(job: j, now: siege.now, height: 19).frame(width: 66) } }
}

// MARK: - Bảng của một nhà

private struct HouseSheet: View {
    @ObservedObject var siege: SiegeModel
    let house: House
    var body: some View {
        let s = siege.save, n = s.level(house)
        return Sheet(title: house.name, close: { siege.panel = nil }) {
            HStack(spacing: 10) {
                Image(house.art).resizable().scaledToFit().frame(width: shortScreen ? 74 : 92, height: shortScreen ? 62 : 80)
                VStack(alignment: .leading, spacing: 0) {
                    Text(T("Cấp \(n)/\(WarTune.houseMax)", "Level \(n)/\(WarTune.houseMax)")).font(Theme.title(19))
                    ForEach(effects, id: \.self) { Text($0).font(Theme.hand(18)).lineLimit(1).minimumScaleFactor(0.7) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            if let a = house.arm { CampBlock(siege: siege, arm: a) }
            if house == .clinic { clinic }
            if house == .garage { GarageBlock(siege: siege) }
            build
        }
    }
    /// Lên cấp được gì: số trước và số sau.
    private var effects: [String] {
        let s = siege.save, n = s.level(house); var t = s; t.houses[house.rawValue] = min(WarTune.houseMax, n + 1)
        if n >= WarTune.houseMax { return [T("Đã lên cấp cao nhất", "At the top level")] }
        switch house {
        case .hq: return [T("Mọi nhà lên được tới cấp \(n) → \(n + 1)", "Buildings capped at \(n) → \(n + 1)"), T("Tướng tới cấp \(s.heroCap) → \(t.heroCap)", "Warriors up to level \(s.heroCap) → \(t.heroCap)"), T("Mỗi đội chở \(s.carry) → \(t.carry) lính", "Each squad carries \(s.carry) → \(t.carry)")]
        case .clinic: return [T("Giường \(s.beds) → \(t.beds)", "Beds \(s.beds) → \(t.beds)"), T("Cấp Cứu \(s.icu) → \(t.icu), chữa đắt gấp đôi", "Emergency \(s.icu) → \(t.icu), double cost")]
        case .garage: return [T("Xe Lửa lên được tới cấp \(n) → \(n + 1)", "Fire Truck capped at \(n) → \(n + 1)")]
        default:
            let a = house.arm!, k = WarSave.tier(n), up = (1...WarTune.houseMax).first { WarSave.tier($0) > k }
            return [T("Ra lính bậc \(k)", "Trains tier \(k)") + (up.map { T(" · bậc \(k + 1) mở ở cấp \($0)", " · tier \(k + 1) at level \($0)") } ?? ""), T("Mỗi đợt \(s.batch(a)) → \(t.batch(a)) người", "Batch \(s.batch(a)) → \(t.batch(a))")]
        }
    }
    @ViewBuilder private var build: some View {
        let s = siege.save, item = WarItem.house(house), b = s.block(item), p = s.price(item)
        if let j = s.jobs.first(where: { $0.work == .build(house) }) { Waiting(siege: siege, job: j) }
        else {
            switch b {
            case .full?: Text(T("Đã cao nhất", "Max level")).font(Theme.title(18))
            case .need(let h, let n)?:
                Button { Sound.play("ui_tap"); siege.panel = .house(h) } label: {
                    HStack(spacing: 8) { Image(h.art).resizable().scaledToFit().frame(width: 34, height: 34); Text(T("Cần \(h.name) cấp \(n)", "Needs \(h.name) level \(n)")).font(Theme.title(17)).foregroundColor(Theme.danger).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 2); Text(T("Tới đó", "Go")).font(Theme.title(16)).underline() }.padding(.horizontal, 12).frame(height: 50).panel(Theme.paper, radius: 15).contentShape(Rectangle())
                }.buttonStyle(Press())
            default:
                Act(title: b == .busy ? T("Thợ đang bận nhà khác", "Builder is busy") : T("Nâng lên cấp \(s.level(house) + 1)", "Upgrade to level \(s.level(house) + 1)"), time: s.time(house), costs: [("k_bag", p.supply, s.supply), ("gear", p.scrap, s.scrap)], on: b == nil) { siege.buy(item) }
            }
        }
    }
    @ViewBuilder private var clinic: some View {
        let s = siege.save
        if let j = s.healing { Waiting(siege: siege, job: j) }
        VStack(spacing: 6) {
            HStack { Text(T("Thương binh chờ · còn \(s.room(siege.now)) chỗ", "Wounded · \(s.room(siege.now)) beds left")).font(Theme.hand(19)).lineLimit(1).minimumScaleFactor(0.7); Spacer(); Text("\(s.laid)/\(s.beds)").font(Theme.title(18)).foregroundColor(s.laid > s.beds ? Theme.danger : Theme.ink) }
            if s.laid > s.beds { Text(T("Tràn sang Cấp Cứu: \(s.laid - s.beds)/\(s.icu). Đầy nữa là mất lính!", "Overflow to Emergency: \(s.laid - s.beds)/\(s.icu). Past that you lose men!")).font(Theme.hand(17)).foregroundColor(Theme.danger).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
            if s.laid > 0, s.healing == nil {
                let all = s.pick(s.laid), few = (s.laid + 1) / 2, half = s.pick(s.healable > 0 ? min(few, s.healable) : few)
                HStack(spacing: 8) {
                    Act(title: T("Chữa \(WarSave.sum(half))", "Heal \(WarSave.sum(half))"), time: s.healTime(half), costs: [("k_bag", s.healPrice(half), s.supply)], on: s.supply >= s.healPrice(half), color: Theme.white) { siege.heal(WarSave.sum(half)) }
                    Act(title: T("Chữa hết \(s.laid)", "Heal all \(s.laid)"), time: s.healTime(all), costs: [("k_bag", s.healPrice(all), s.supply)], on: s.supply >= s.healPrice(all)) { siege.heal(s.laid) }
                }
            }
        }.padding(10).panel(radius: 16, line: 2.5)
    }
}

/// Trại lính: lính theo bậc, luyện đợt mới, nâng bậc lính cũ.
private struct CampBlock: View {
    @ObservedObject var siege: SiegeModel
    let arm: Arm
    /// Phần của một đợt, từ 0 tới 1.
    @State private var share = 1.0
    var body: some View {
        let s = siege.save, top = s.tier(arm), n = max(1, Int((Double(s.batch(arm)) * share).rounded()))
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                ArmIcon(arm: arm, size: 44)
                VStack(alignment: .leading, spacing: -2) {
                    Text(T("\(s.men(arm)) lính khỏe, xe chở \(s.carry(arm))", "\(s.men(arm)) fit, truck carries \(s.carry(arm))")).font(Theme.title(16))
                    HStack(spacing: 5) { ForEach((1...WarTune.tierMax).filter { s.troops[arm.rawValue][$0 - 1] > 0 }.suffix(4), id: \.self) { t in Text(T("bậc \(t): \(s.troops[arm.rawValue][t - 1])", "T\(t): \(s.troops[arm.rawValue][t - 1])")).font(Theme.hand(16)).padding(.horizontal, 6).background(SketchRect(radius: 6).fill(t == top ? Theme.yellow : Theme.sand)) } }
                }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
            }
            if let j = s.job(arm) { Waiting(siege: siege, job: j) }
            else {
                HStack(spacing: 8) { Slider(value: $share, in: 0.1...1).tint(Theme.flame).accessibilityLabel(T("Số lính mỗi đợt", "Batch size")); Text("\(n)").font(Theme.title(19)).monospacedDigit().frame(width: 52) }
                HStack(spacing: 8) {
                    Act(title: T("Luyện \(n) lính bậc \(top)", "Train \(n) T\(top)"), time: s.trainTime(top, n), costs: [("k_bag", s.trainPrice(top, n), s.supply)], on: s.supply >= s.trainPrice(top, n)) { siege.train(arm, n) }
                    if let t = s.oldest(arm) {
                        let m = min(n, s.troops[arm.rawValue][t - 1])
                        Act(title: T("Nâng \(m) lên bậc \(t + 1)", "\(m) to T\(t + 1)"), time: s.promoteTime(t, m), costs: [("k_bag", s.promotePrice(t, m), s.supply)], on: s.supply >= s.promotePrice(t, m), color: Theme.sky) { siege.promote(arm, t, m) }
                    }
                }
            }
        }.padding(10).panel(radius: 16, line: 2.5)
    }
}

private struct GarageBlock: View {
    @ObservedObject var siege: SiegeModel
    var body: some View {
        let s = siege.save, b = s.block(.car), c = s.price(.car).scrap
        return VStack(spacing: 7) {
            HStack(spacing: 10) {
                Cut.truck(.pot, 5).resizable().scaledToFit().frame(width: 76, height: 76).frame(width: 66, height: 52)
                VStack(alignment: .leading, spacing: -3) {
                    Text(T("Xe Lửa cấp \(s.car)", "Fire Truck level \(s.car)")).font(Theme.title(17))
                    Text(T("Đánh +\(3 * (s.car - 1))% · máu +\(2 * (s.car - 1))%", "Hit +\(3 * (s.car - 1))% · HP +\(2 * (s.car - 1))%")).font(Theme.hand(17))
                }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                Act(title: need(b) ?? T("Lên cấp \(s.car + 1)", "To level \(s.car + 1)"), costs: b == .full ? [] : [("gear", c, s.scrap)], on: b == nil) { siege.buy(.car) }.frame(width: 118)
            }
            HStack(spacing: 7) { ForEach(CarPart.allCases, id: \.self) { part($0) } }
        }.padding(10).panel(radius: 16, line: 2.5)
    }
    private func need(_ b: WarBlock?) -> String? {
        switch b {
        case .full?: return T("Tối đa", "Max")
        case .need(_, let n)?: return T("Cần xưởng \(n)", "Workshop \(n)")
        case .needCar(let n)?: return T("Cần xe \(n)", "Truck \(n)")
        default: return nil
        }
    }
    private func part(_ p: CarPart) -> some View {
        let s = siege.save, n = s.parts[p.rawValue], b = s.block(.part(p))
        let name = [T("Nồi áp suất", "Pot"), T("Đầu máy", "Engine"), T("Thùng xe", "Bed")][p.rawValue], gain = [T("bắn +\(20 * n)%", "shot +\(20 * n)%"), T("nhanh +\(5 * n)%", "speed +\(5 * n)%"), T("chở +\(3 * n)%", "load +\(3 * n)%")][p.rawValue]
        return VStack(spacing: 1) {
            Text(name).font(Theme.title(14)); Text(T("nấc \(n) · ", "\(n) · ") + gain).font(Theme.hand(15))
            Button { siege.buy(.part(p)) } label: { Group { if let t = need(b) { Text(t).font(Theme.title(13)) } else { Cost(icon: "gear", need: s.price(.part(p)).scrap, have: s.scrap) } }.frame(maxWidth: .infinity).frame(height: 36).panel(b == nil ? Theme.yellow : Color(white: 0.88), radius: 11, line: 2.5).contentShape(Rectangle()) }.buttonStyle(Press()).disabled(b == .full)
        }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
    }
}

// MARK: - Tăng tốc

private struct RushSheet: View {
    @ObservedObject var siege: SiegeModel
    let work: Job.Work
    var body: some View {
        let s = siege.save
        return Sheet(title: T("Tăng tốc", "Speed up"), close: { siege.panel = nil }) {
            if let j = s.jobs.first(where: { $0.work == work }) {
                let gems = s.gemCost(j, now: siege.now), plan = s.plan(j, now: siege.now), cut = plan.reduce(0) { $0 + $1.2 * WarTune.rushSizes[$1.1] }
                HStack(spacing: 10) {
                    Image(work.art).resizable().scaledToFit().frame(width: 62, height: 56)
                    VStack(alignment: .leading, spacing: 4) { Text(work.title).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.7); Meter(job: j, now: siege.now, height: 27) }
                }
                let have = [Rush.any, j.rush].flatMap { k in (0..<4).filter { s.tickets(k, $0) > 0 }.map { (k, $0) } }
                if have.isEmpty { Text(T("Hết Phiếu Tăng Tốc. Hạ trại và nhận quà ngày để có thêm.", "Out of speed-ups. Beat camps and claim daily gifts for more.")).font(Theme.hand(18)).multilineTextAlignment(.center) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(have.indices, id: \.self) { i in
                        let (k, z) = have[i], m = WarTune.rushSizes[z]
                        Button { siege.hurry(work, k, z) } label: {
                            VStack(spacing: -3) {
                                Image("rush").resizable().scaledToFit().frame(height: 30)
                                Text(m < 60 ? T("\(m) phút", "\(m) min") : T("1 giờ", "1 hour")).font(Theme.title(15))
                                Text(k == .any ? T("mọi việc", "any") : k == .build ? T("xây", "build") : k == .train ? T("luyện", "train") : T("chữa", "heal")).font(Theme.hand(14))
                            }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).frame(height: 76).panel(k == .any ? Theme.white : Theme.sky, radius: 14, line: 2.5)
                                .overlay(alignment: .topTrailing) { Text("\(s.tickets(k, z))").font(Theme.title(14)).foregroundColor(Theme.white).padding(.horizontal, 6).frame(minWidth: 22).frame(height: 22).background(Capsule().fill(Theme.ink)).offset(x: 4, y: -6) }.contentShape(Rectangle())
                        }.buttonStyle(Press())
                    }
                }
                HStack(spacing: 8) {
                    if gems == 0 { Act(title: T("Xong miễn phí", "Finish free"), color: Theme.grass) { siege.end(work) } }
                    else {
                        Act(title: T("Dùng vừa đủ", "Use just enough"), time: plan.isEmpty ? nil : Double(cut * 60), on: !plan.isEmpty) { siege.fill(work) }
                        Act(title: T("Xong ngay", "Finish now"), costs: [("gem", gems, s.gems)], on: s.gems >= gems, color: Color(red: 1, green: 0.72, blue: 0.5)) { siege.end(work) }
                    }
                }
                if gems > 60 {
                    Button { siege.buyHour() } label: { HStack(spacing: 6) { Image("rush").resizable().scaledToFit().frame(width: 24, height: 24); Text(T("Đổi lấy phiếu 1 giờ", "Trade for a 1-hour ticket")).font(Theme.title(16)); Cost(icon: "gem", need: WarTune.hourPrice, have: s.gems) }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).frame(height: 44).panel(Theme.white, radius: 14, line: 2.5).contentShape(Rectangle()) }.buttonStyle(Press())
                }
                if !j.helped, gems > 0 { Button { siege.help(work) } label: { HStack(spacing: 6) { Image("heart").resizable().scaledToFit().frame(width: 24, height: 24); Text(T("Nhờ trại bạn (máy) giúp, miễn phí", "Ask allied camps (computer), free")).font(Theme.title(16)).lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity).frame(height: 44).panel(Theme.sky, radius: 14, line: 2.5).contentShape(Rectangle()) }.buttonStyle(Press()) }
            }
        }
    }
}

// MARK: - Sảnh Chiến Binh

struct WarHall: View {
    @ObservedObject var siege: SiegeModel
    private let beat = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        let s = siege.save
        return VStack(spacing: shortScreen ? 7 : 10) {
            HStack {
                Text(T("Sảnh Chiến Binh", "Warrior Hall")).font(Theme.title(24)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                TopButton(title: T("Doanh trại", "Base")) { Sound.play("ui_close"); siege.base() }
            }
            Stocks(save: s)
            Button { Sound.play("ui_open"); siege.panel = .recruit } label: {
                HStack(spacing: 8) { Image("k_horn").resizable().scaledToFit().frame(width: 32, height: 32); Text(T("Chiêu mộ tướng", "Recruit warriors")).font(Theme.title(19)); Spacer(); Text(T("\(s.tickets) lượt", "\(s.tickets) left")).font(Theme.title(17)).padding(.horizontal, 10).frame(height: 28).background(SketchRect(radius: 10).fill(s.tickets > 0 ? Theme.danger : Color(white: 0.75))).foregroundColor(Theme.white) }.lineLimit(1).padding(.horizontal, 12).frame(height: 50).panel(s.tickets > 0 ? Theme.yellow : Theme.white, radius: 16).contentShape(Rectangle())
            }.buttonStyle(Press())
            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(Arm.allCases, id: \.self) { a in
                        HStack(spacing: 6) { ArmIcon(arm: a, size: 28); Text(a.name).font(Theme.title(18)); Spacer(); Text(s.bond(a) ? T("Đủ ba tướng: +15% sức", "Full trio: +15% power") : T("Đủ ba tướng thì +15% sức", "Collect all three: +15%")).font(Theme.hand(17)).foregroundColor(s.bond(a) ? Color(red: 0.2, green: 0.47, blue: 0.13) : Theme.ink.opacity(0.75)) }.lineLimit(1).minimumScaleFactor(0.7)
                        ForEach(Champ.squad(a), id: \.id) { ChampCard(siege: siege, champ: $0) }
                    }
                }.padding(3).padding(.bottom, 20)
            }.padding(-3)
        }
        .padding(.horizontal, 14).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
        .overlay { if siege.panel == .recruit { RecruitSheet(siege: siege).transition(.move(edge: .bottom)) } }
        .animation(.easeOut(duration: 0.22), value: siege.panel)
        .onReceive(beat) { _ in siege.breathe() }
    }
}

private struct ChampCard: View {
    @ObservedObject var siege: SiegeModel
    let champ: Champ
    var body: some View {
        let s = siege.save, i = champ.id, w = s.champs[i], g = champ.grade
        let now = Int((100 * s.worth(i)).rounded())
        return HStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                Image(decorative: champ.art).resizable().scaledToFit().padding(4).frame(width: shortScreen ? 92 : 104, height: shortScreen ? 112 : 126).grayscale(w.own ? 0 : 1).opacity(w.own ? 1 : 0.55)
                    .background(SketchRect(radius: 14).fill(g.color.opacity(w.own ? 0.6 : 0.25))).overlay(SketchRect(radius: 14).stroke(Theme.ink, lineWidth: 2))
                Text(g.letter).font(Theme.title(18)).frame(width: 28, height: 28).background(SketchRect(radius: 8).fill(g.color)).overlay(SketchRect(radius: 8).stroke(Theme.ink, lineWidth: 2)).offset(x: -4, y: -4)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(champ.name).font(Theme.title(20)); Text(champ.from).font(Theme.hand(16)).opacity(0.75)
                    Spacer(minLength: 0)
                    if w.own { ForEach(0..<5, id: \.self) { Image($0 < w.star ? "star_on" : "star_off").resizable().scaledToFit().frame(width: 15, height: 15) } }
                }.lineLimit(1).minimumScaleFactor(0.7)
                Text(T("Chiêu \(champ.skill): bùng lửa +\(Int((100 * WarTune.skill[g.rawValue] * (1 + 0.2 * Double(w.star))).rounded()))%", "\(champ.skill): flare +\(Int((100 * WarTune.skill[g.rawValue] * (1 + 0.2 * Double(w.star))).rounded()))%")).font(Theme.hand(17)).lineLimit(1).minimumScaleFactor(0.65)
                Text(champ.gift(Int((100 * WarSave.perk(g, star: w.star)).rounded()))).font(Theme.hand(17)).lineLimit(1).minimumScaleFactor(0.65)
                if w.own {
                    HStack(spacing: 7) {
                        up(.level(i), T("Cấp \(w.level) → \(w.level + 1)", "Lv \(w.level) → \(w.level + 1)"), T("sức đội +\(now)%", "squad +\(now)%"), "k_bag", s.supply)
                        up(.star(i), T("Lên \(w.star + 1) sao", "Star \(w.star + 1)"), T("mảnh", "shards"), "badge2", w.shards)
                    }
                } else {
                    let n = s.price(.unlock(i)).shards, can = s.block(.unlock(i)) == nil
                    if let c = WarSave.milestone.first(where: { $0.value == i })?.key { Text(T("Hạ trại \(c + 1) là có", "Beat camp \(c + 1) to recruit")).font(Theme.title(15)).foregroundColor(Theme.danger) }
                    Button { siege.buy(.unlock(i)) } label: { HStack(spacing: 4) { Image("badge2").resizable().scaledToFit().frame(width: 20, height: 20); Text(can ? T("Gọi về!", "Recruit!") : T("Mảnh \(w.shards)/\(n)", "Shards \(w.shards)/\(n)")).font(Theme.title(16)) }.frame(maxWidth: .infinity).frame(height: 42).panel(can ? Theme.yellow : Color(white: 0.9), radius: 13, line: 2.5).contentShape(Rectangle()) }.buttonStyle(Press())
                }
            }
        }.padding(8).panel(radius: 18).modifier(Pop(value: w.level * 10 + w.star + (w.own ? 1000 : 0), text: w.own ? T("Mạnh lên!", "Stronger!") : ""))
    }
    private func up(_ i: WarItem, _ t: String, _ sub: String, _ icon: String, _ have: Int) -> some View {
        let s = siege.save, b = s.block(i), p = s.price(i), need = p.supply + p.shards
        return Button { siege.buy(i) } label: {
            VStack(spacing: -3) {
                Text(b == .full ? T("Tối đa", "Max") : t).font(Theme.title(15))
                if case .need(_, let n)? = b { Text(T("cần Lửa Trại \(n)", "Campfire \(n)")).font(Theme.hand(15)).foregroundColor(Theme.danger) }
                else if b != .full { if icon == "badge2" { HStack(spacing: 2) { Image("badge2").resizable().scaledToFit().frame(width: 17, height: 17); Text("\(have)/\(need)").font(Theme.title(14)) } } else { Cost(icon: icon, need: need, have: have) } }
                Text(sub).font(Theme.hand(14)).opacity(0.8)
            }.lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth: .infinity).frame(height: 54).panel(b == nil ? Theme.yellow : Color(white: 0.9), radius: 13, line: b == nil ? 3 : 2).contentShape(Rectangle())
        }.buttonStyle(Press()).disabled(b == .full)
    }
}

/// Chiêu mộ: nói rõ tỉ lệ, và bao nhiêu lượt nữa chắc chắn có mảnh hạng S.
private struct RecruitSheet: View {
    @ObservedObject var siege: SiegeModel
    @Environment(\.accessibilityReduceMotion) private var still
    /// Đang thổi kèn gọi; xong thì lộ tướng.
    @State private var calling = false
    @State private var turn = 0
    @State private var flash = 0.0
    @State private var shown: Int?
    private var tall: CGFloat { shortScreen ? 190 : 236 }
    var body: some View {
        let s = siege.save, pct = WarTune.odds.map { Int(($0 * 100).rounded()) }
        return Sheet(title: T("Chiêu mộ tướng", "Recruit"), close: { siege.panel = nil }) {
            ZStack {
                if calling { blow.transition(.opacity) }
                else if let d = shown { card(d, s).id(turn).transition(still ? .opacity : .scale(scale: 0.35).combined(with: .opacity)) }
                else { HStack(spacing: -6) { ForEach([3, 0, 6], id: \.self) { Image(Champ.all[$0].art).resizable().scaledToFit().frame(height: shortScreen ? 130 : 170) } } }
                Color.white.opacity(flash).clipShape(SketchRect(radius: 18)).allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity).frame(height: tall).panel(shown.map { calling ? Theme.ink.opacity(0.85) : Champ.all[$0].grade.color.opacity(0.7) } ?? (calling ? Theme.ink.opacity(0.85) : Theme.white), radius: 18)
            .overlay { if !calling, let d = shown, Champ.all[d].grade != .b { Confetti(gold: Champ.all[d].grade == .s).id(turn) } }
            .contentShape(Rectangle()).onTapGesture { if calling { reveal(turn) } }
            Text(T("Mỗi lượt \(WarTune.shardPull) mảnh của một tướng. Hạng S \(pct[2])%, A \(pct[1])%, B \(pct[0])%. Còn nhiều nhất \(WarTune.pity - s.pulls) lượt nữa là có hạng S.", "Each recruit gives \(WarTune.shardPull) shards of one warrior. S \(pct[2])%, A \(pct[1])%, B \(pct[0])%. Rank S within \(WarTune.pity - s.pulls) more.")).font(Theme.hand(18)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).opacity(calling ? 0.01 : 1)
            Color.clear.frame(height: 0).onAppear { if siege.pulls { call(); Timer.scheduledTimer(withTimeInterval: 3.2, repeats: true) { _ in Task { @MainActor in call() } } } }
            BigButton(title: calling ? T("Đang thổi kèn…", "Calling…") : s.tickets > 0 ? T("Chiêu mộ (còn \(s.tickets) lượt)", "Recruit (\(s.tickets) left)") : T("Hết lượt: hạ trại để có thêm", "Out of recruits: beat camps"), fill: s.tickets > 0 && !calling ? Theme.yellow : Color(white: 0.85), height: 56, size: 21) { call() }.disabled(s.tickets == 0 || calling)
        }
    }
    /// Kèn rung mỗi lúc một mạnh, tia sáng lớn dần.
    private var blow: some View {
        TimelineView(.animation) { c in
            let t = c.date.timeIntervalSince1970, p = min(1, max(0, t - began))
            ZStack {
                Image(decorative: "fx_shine").resizable().scaledToFit().frame(height: tall * (0.5 + 0.55 * p)).rotationEffect(.radians(still ? 0 : t * 1.6)).opacity(0.4 + 0.6 * p)
                Image(decorative: "k_horn").resizable().scaledToFit().frame(height: tall * (0.42 + 0.14 * p)).rotationEffect(.radians(still ? 0 : sin(t * 42) * 0.03 * (1 + 4 * p)))
            }
        }
    }
    @State private var began = 0.0
    private func card(_ d: Int, _ s: WarSave) -> some View {
        let c = Champ.all[d]
        return VStack(spacing: 2) {
            ZStack {
                if c.grade != .b { Spinner(size: shortScreen ? 170 : 215) }
                Image(c.art).resizable().scaledToFit().frame(height: shortScreen ? 122 : 162)
            }.frame(height: shortScreen ? 122 : 162)
            Text(T("\(c.name) hạng \(c.grade.letter): +\(WarTune.shardPull) mảnh", "\(c.name), rank \(c.grade.letter): +\(WarTune.shardPull) shards")).font(Theme.title(20))
            Text(s.own(d) ? T("Đang có \(s.champs[d].shards) mảnh để lên sao", "\(s.champs[d].shards) shards to raise stars") : T("Có \(s.champs[d].shards)/\(s.price(.unlock(d)).shards) mảnh để gọi về", "\(s.champs[d].shards)/\(s.price(.unlock(d)).shards) shards to recruit")).font(Theme.hand(18))
        }
    }
    private func call() {
        guard !calling, siege.recruit(), let d = siege.drawn else { return }
        turn += 1
        let t = turn, g = Champ.all[d].grade
        began = Date().timeIntervalSince1970
        withAnimation(.easeOut(duration: 0.12)) { calling = true; shown = d }
        // Tướng càng quý, kèn càng dài
        DispatchQueue.main.asyncAfter(deadline: .now() + (g == .s ? 1.45 : g == .a ? 1.15 : 0.9)) { reveal(t) }
    }
    private func reveal(_ t: Int) {
        guard calling, t == turn, let d = shown else { return }
        flash = still ? 0 : 0.9
        withAnimation(.spring(response: 0.38, dampingFraction: 0.5)) { calling = false }
        withAnimation(.easeOut(duration: 0.4)) { flash = 0 }
        switch Champ.all[d].grade {
        case .s: Sound.play("reveal"); Sound.winHaptic()
        case .a: Sound.play("unlock"); Sound.midHaptic()
        default: Sound.play("card"); Sound.play("reward"); Sound.tapHaptic()
        }
    }
}
/// Tia sáng quay chậm sau lưng tướng quý.
private struct Spinner: View {
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    var body: some View {
        Image(decorative: "fx_shine").resizable().scaledToFit().frame(width: size, height: size).rotationEffect(.degrees(on ? 360 : 0))
            .onAppear { if !still { withAnimation(.linear(duration: 9).repeatForever(autoreverses: false)) { on = true } } }
    }
}

// MARK: - Chọn trại để đánh

struct WarMap: View {
    @ObservedObject var siege: SiegeModel
    private let beat = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        let s = siege.save, room = s.room(siege.now)
        return VStack(spacing: shortScreen ? 8 : 12) {
            HStack {
                Text(T("Chọn trại", "Pick a camp")).font(Theme.title(25))
                Spacer()
                TopButton(title: T("Doanh trại", "Base")) { Sound.play("ui_close"); siege.base() }
            }
            CampCard(siege: siege)
            HStack(spacing: 7) {
                ForEach(Arm.allCases, id: \.self) { a in
                    let n = s.aboard(a).reduce(0, +), lead = s.squad(a).max { $0.grade.rawValue < $1.grade.rawValue }!
                    VStack(spacing: 0) {
                        HStack(spacing: -4) { Image(lead.art).resizable().scaledToFit().frame(height: 50); ArmIcon(arm: a, size: 34) }
                        Text(a.name).font(Theme.title(14))
                        Text("\(n)/\(s.carry(a))").font(Theme.title(16)).monospacedDigit().foregroundColor(n * 2 < s.carry(a) ? Theme.danger : Theme.ink)
                    }.lineLimit(1).minimumScaleFactor(0.7).padding(.vertical, 5).frame(maxWidth: .infinity).panel(radius: 15, line: 2.5)
                }
            }
            if s.risky(siege.now) { Text(T("Trạm Xá chỉ còn \(max(0, room)) chỗ. Đầy là mất lính, nên chữa trước!", "Only \(max(0, room)) beds left. Heal first or you will lose men!")).font(Theme.title(15)).foregroundColor(Theme.danger).multilineTextAlignment(.center).lineLimit(2) }
            BigButton(title: s.canFight ? T("Hành quân!", "March!") : T("Hết lính: về luyện thêm", "No soldiers: go train"), height: shortScreen ? 54 : 64) { if s.canFight { siege.start() } else { siege.base() } }.padding(.bottom, 10)
        }
        .padding(.horizontal, 16).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
        .onReceive(beat) { _ in siege.breathe() }
    }
}

/// Trại sắp đánh: tên, ba đội giữ theo thứ tự ra trận, sức hai bên.
private struct CampCard: View {
    @ObservedObject var siege: SiegeModel
    private func arrow(_ by: Int, _ on: Bool) -> some View {
        Button { siege.choose(by) } label: { Text(by < 0 ? "‹" : "›").font(Theme.title(30)).offset(y: -2).frame(width: 46, height: 46).panel(radius: 14, line: 2.5).contentShape(Rectangle()) }
            .buttonStyle(Press()).disabled(!on).opacity(on ? 1 : 0.25).accessibilityLabel(by < 0 ? T("Trại trước", "Previous camp") : T("Trại sau", "Next camp"))
    }
    /// Lời nói thường về chênh lệch sức. Mốc theo ba mức Dễ, Vừa, Khó đã đo ở bản thử đầu.
    private var odds: (String, Color) {
        if siege.save.finished { return (T("Hết bản thử: đã hạ cả \(WarTune.camps) trại!", "End of the test: all \(WarTune.camps) camps beaten!"), Theme.grass) }
        let r = Double(siege.need) / Double(max(1, siege.save.strength))
        if r <= 0.95 { return (T("Mình mạnh hơn họ", "You are stronger"), Theme.grass) }
        if r <= 1.02 { return (T("Ngang sức, đánh khéo là thắng", "Even match, play well to win"), Theme.grass) }
        if r <= 1.2 { return (T("Họ hơn một chút, đánh khéo là thắng", "A bit tougher, play well to win"), Theme.yellow) }
        if r <= 1.55 { return (T("Trận khó: rút và bắn nồi đúng lúc", "Hard: time your pull-outs and shots"), Theme.yellow) }
        return (T("Quá sức: về luyện quân đã", "Too strong: train first"), Color(red: 1, green: 0.75, blue: 0.68))
    }
    private func side(_ t: String, _ n: Int, _ c: Color) -> some View {
        VStack(spacing: -6) { Text(t).font(Theme.hand(16)); Count(value: n).font(Theme.title(27)).foregroundColor(c) }.lineLimit(1).fixedSize().accessibilityElement(children: .combine)
    }
    var body: some View {
        let old = siege.camp < siege.save.beaten, v = odds, guards = WarSave.guards(siege.camp), gift = siege.save.prize(siege.camp), crack = Int((siege.save.crack(siege.camp) * 100).rounded())
        return VStack(spacing: shortScreen ? 6 : 10) {
            HStack {
                arrow(-1, siege.camp > 0)
                VStack(spacing: -4) {
                    Text(T("Trại \(siege.camp + 1): \(siege.name)", "Camp \(siege.camp + 1): \(siege.name)")).font(Theme.title(20))
                    HStack(spacing: 4) {
                        Text(old ? T("Máy · đã hạ, còn \(Int((WarTune.again * 100).rounded()))%:", "Computer · \(Int((WarTune.again * 100).rounded()))%:") : T("Máy · thưởng", "Computer · loot")).font(Theme.hand(16))
                        Image(decorative: "k_bag").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.supply)").font(Theme.title(15))
                        Image(decorative: "gear").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.scrap)").font(Theme.title(15))
                        if gift.gems > 0 { Image(decorative: "gem").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.gems)").font(Theme.title(15)) }
                    }
                }.lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity)
                arrow(1, siege.camp < siege.save.front)
            }
            GeometryReader { g in
                let u = min(g.size.width / 5, g.size.height * 0.44)
                ZStack {
                    Image("ground_\(WarSave.temper(siege.camp).ground)").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    HStack(alignment: .bottom, spacing: 0) {
                        Image("tower").resizable().scaledToFit().frame(width: u * 1.1, height: u)
                        Image("c_iron").resizable().scaledToFit().frame(width: u * 1.9, height: u * 1.25)
                        Image("tower").resizable().scaledToFit().frame(width: u * 1.1, height: u)
                    }.frame(maxHeight: .infinity, alignment: .top).padding(.top, 4)
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(guards.enumerated()), id: \.offset) { i, a in
                            VStack(spacing: -2) {
                                ArmIcon(arm: a, foe: true, size: u)
                                Text("\(i + 1). \(a.name)").font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal, 6).frame(height: 21).background(SketchRect(radius: 8).fill(Theme.white.opacity(0.92)))
                            }.frame(maxWidth: .infinity)
                        }
                    }.frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 5)
                }
            }
            .overlay(alignment: .topLeading) {
                if crack > 0 { Text(T("Vết nứt: họ yếu đi \(crack)%", "Cracked: \(crack)% weaker")).font(Theme.title(14)).padding(.horizontal, 8).frame(height: 24).background(SketchRect(radius: 8).fill(Theme.yellow)).padding(6) }
            }
            .frame(minHeight: 110, maxHeight: .infinity).clipShape(SketchRect(radius: 14)).overlay(SketchRect(radius: 14).stroke(Theme.ink, lineWidth: 2))
            .accessibilityElement(children: .ignore).accessibilityLabel(T("Ba đội giữ trại, lần lượt: ", "Three defending squads in order: ") + guards.map { $0.name }.joined(separator: ", "))
            HStack(spacing: 8) {
                side(T("Sức mình", "You"), siege.save.strength, Theme.ink)
                Text("/").font(Theme.title(24)).opacity(0.4)
                side(T("Trại cần", "Camp"), siege.need, siege.need > siege.save.strength ? Theme.danger : Theme.ink)
                Text(v.0).font(Theme.title(15)).lineSpacing(-4).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 48).panel(v.1, radius: 12, line: 2)
            }
        }.padding(.horizontal, 12).padding(.vertical, 10).panel(radius: 20)
    }
}

/// Cách chơi: tự mở trước trận đầu, sau đó nằm trong nút dấu hỏi.
private struct WarGuide: View {
    var moved = false
    let close: () -> Void
    private func row(_ n: String, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 9) { Text(n).font(Theme.title(16)).frame(width: 25, height: 25).panel(Theme.yellow, radius: 8, line: 2); Text(t).font(Theme.hand(shortScreen ? 18 : 20)).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }
    }
    var body: some View {
        Sheet(title: T("Cách chơi", "How to play"), close: close) {
            if moved { Text(T("Quân, xe, tướng và đồ của bạn đã chuyển sang đây. Trại máy mạnh hơn trước nên bạn có thể đứng ở trại thấp hơn.", "Your army, truck, warriors and loot moved here. Camps are tougher now, so you may stand at a lower one.")).font(Theme.hand(18)).padding(8).frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true).panel(Theme.yellow, radius: 12, line: 2) }
            row("1", T("Trại lính sinh ra lính. Cứ ba cấp trại thì mở một bậc lính mạnh hơn. Chạm vào trại để luyện.", "Camps train soldiers. Every three camp levels unlock a stronger tier. Tap a camp to train."))
            row("2", T("Việc gì cũng cần thời gian: nhờ trại bạn giúp, dùng Phiếu Tăng Tốc, xây còn dưới một phút thì miễn phí.", "Everything takes time: ask allies for help or use speed-ups. The last minute of building is free."))
            row("3", T("Lửa Trại chặn cấp mọi nhà. Nâng nó trước, rồi tới nhà nó đòi.", "The Campfire caps every building. Raise it first, then whatever it asks for."))
            row("4", T("Ra trận: Nồi thắng Cơ Động, Cơ Động thắng Ná, Ná thắng Nồi. Đất đỏ lên thì rút.", "In battle: Pots beat Riders, Riders beat Slings, Slings beat Pots. Pull out on red ground."))
            row("5", T("Thương binh vào Trạm Xá, tràn sang Cấp Cứu. Đầy cả hai thì mất lính.", "Wounded go to the Clinic, then Emergency. When both are full you lose men."))
            BigButton(title: T("Hiểu rồi", "Got it"), height: 54, size: 23, action: close).padding(.top, 2)
        }
    }
}

/// Vừa nâng xong: thẻ nảy lên, viền lửa, hiện mức mới.
private struct Pop: ViewModifier {
    let value: Int
    let text: String
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    @State private var turn = 0
    func body(content: Content) -> some View {
        content
            .overlay { if on { SketchRect(radius: 18).stroke(Theme.flame, lineWidth: 6).allowsHitTesting(false) } }
            .overlay(alignment: .topTrailing) {
                if on { Text(text).font(Theme.title(20)).foregroundColor(Theme.white).padding(.horizontal, 12).frame(height: 34).background(SketchRect(radius: 12).fill(Theme.flame)).padding(8).transition(.scale.combined(with: .opacity)).allowsHitTesting(false) }
            }
            .scaleEffect(on && !still ? 1.02 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: on)
            .onChange(of: value) { _ in
                on = true
                turn += 1
                let t = turn
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if t == turn { on = false } }
            }
    }
}

