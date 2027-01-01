import Foundation

// Vòng Lửa Thế Giới: luật thuần Swift, không vẽ gì ở đây. Bản 2D và 3D cùng đọc một luật này.
// Trại của máy và trại của người thật sau này dùng chung khuôn `WorldCamp`.

/// Ba vai khắc chế vòng tròn: Đột kích thắng Hỗ trợ, Hỗ trợ thắng Phòng thủ, Phòng thủ thắng Đột kích.
enum Role: Int, Codable, CaseIterable {
    case strike, guardian, support
    func beats(_ o: Role) -> Bool {
        switch self {
        case .strike: return o == .support
        case .support: return o == .guardian
        case .guardian: return o == .strike
        }
    }
}

/// Mười hai người trong trại theo thứ tự cũ (Anton … Mila), thêm 12 là Ủng.
enum Roster {
    static let count = 13
    static let boot = 12
    static let roles: [Role] = [.strike, .guardian, .support, .strike, .support, .support, .support, .strike, .guardian, .guardian, .support, .support, .guardian]
    /// Giây hồi chiêu.
    static let cool = [14.0, 16, 20, 12, 20, 18, 18, 16, 17, 20, 20, 20, 16]
}

/// Một đồng đội: cấp tốn Tiếp Tế, sao tốn Huy Hiệu của chính người đó.
struct Fighter: Codable, Equatable {
    var look: Int
    var level = 1
    var star = 0
    var role: Role { Roster.roles[look % Roster.count] }
}

/// Mọi con số cân bằng để một chỗ.
enum WorldRule {
    static let levelGain = 1.012, starGain = 1.02
    static let edge = 1.18
    static let costBase = 20.0, costGrow = 1.10
    static let starCost = [10, 20, 40, 80, 160]
    /// Trần cấp mỗi mùa 14 ngày: người nạp chạm trần sớm, người cày chay đuổi theo.
    static func cap(season: Int) -> Int { min(60, 20 + 4 * season) }
    static func cost(_ level: Int) -> Int { Int((costBase * pow(costGrow, Double(level - 1))).rounded()) }
    /// Phút luyện từ cấp này lên cấp kế.
    static func minutes(_ level: Int) -> Double { min(480, 2 * pow(1.22, Double(level - 1))) }
    static func might(_ f: Fighter) -> Double { pow(levelGain, Double(f.level - 1)) * pow(starGain, Double(f.star)) }
    /// Số Sức hiện cho người chơi, tính giống nhau cho hai bên.
    static func power(_ team: [Fighter], station: Int = 0) -> Int {
        Int((team.reduce(0) { $0 + 100 * pow(might($1), 4) } * (1 + 0.01 * Double(station))).rounded())
    }
    /// Tiếp Tế cho trận thắng thứ n trong ngày: không khóa lượt, chỉ giảm dần.
    static func reward(nth: Int) -> Int { nth < 4 ? 10 : nth < 10 ? 4 : 1 }
}

/// Tính cách trại đối phương, quyết định cách bày phòng thủ.
enum Temper: Int, Codable, CaseIterable { case iron, market, rail, forest, wind, light }

struct WorldCamp: Codable, Equatable {
    var temper: Temper
    var team: [Fighter]
    /// Trại do máy điều khiển, giao diện luôn ghi rõ.
    var machine = true
}

/// Một điểm trên bản đồ thử 12 điểm.
struct Site: Equatable {
    let id: Int
    let camp: Temper
    /// Cấp và sao của đội giữ điểm.
    let level: Int
    let star: Int
    /// Phải chiếm một trong các điểm này trước.
    let after: [Int]
    static let all: [Site] = [
        Site(id: 0, camp: .market, level: 1, star: 0, after: []), Site(id: 1, camp: .rail, level: 1, star: 0, after: []),
        Site(id: 2, camp: .forest, level: 2, star: 0, after: [0, 1]), Site(id: 3, camp: .iron, level: 3, star: 0, after: [0, 1]),
        Site(id: 4, camp: .market, level: 5, star: 0, after: [2, 3]), Site(id: 5, camp: .wind, level: 6, star: 0, after: [2, 3]),
        Site(id: 6, camp: .rail, level: 8, star: 0, after: [4, 5]), Site(id: 7, camp: .light, level: 10, star: 1, after: [4, 5]),
        Site(id: 8, camp: .forest, level: 12, star: 1, after: [6, 7]), Site(id: 9, camp: .iron, level: 14, star: 1, after: [6, 7]),
        Site(id: 10, camp: .wind, level: 17, star: 1, after: [8, 9]), Site(id: 11, camp: .light, level: 20, star: 2, after: [8, 9]),
    ]
    /// Vòng sau cả bản đồ khó thêm, để không bao giờ hết việc.
    func holder(lap: Int) -> WorldCamp {
        WorldCamp(temper: camp, team: camp.squad.prefix(lap > 0 ? 3 : min(3, id + 1)).map { Fighter(look: $0, level: level + 8 * lap, star: min(5, star + lap)) })
    }
}

extension Temper {
    /// Đội quen dùng của từng trại: mỗi trại nghiêng về một vai để người chơi đoán và khắc chế.
    var squad: [Int] {
        switch self {
        case .iron: return [9, 1, 8]
        case .market: return [2, 10, 0]
        case .rail: return [6, 5, 1]
        case .forest: return [7, 8, 4]
        case .wind: return [0, 7, 3]
        case .light: return [12, 9, 11]
        }
    }
}

// MARK: - Trận đột kích 90 giây

struct RaidUnit {
    let id: Int
    /// 0 đội mình, 1 đội giữ điểm, 2 zombie lang thang.
    let side: Int
    /// Tranh: 0…12 đồng đội, −1 Minh, −2 trưởng trại kia, −3 zombie, −4 Tháp, −5 Hàng rào.
    let look: Int
    var role: Role?
    var star = 0
    var pos: Vec
    var home: Vec
    var hp: Double
    var maxHP: Double
    var damage: Double
    var interval = 1.0
    var range: Double
    var speed: Double
    var cooldown = 0.5
    var skillLeft = 0.0
    var stun = 0.0, slow = 0.0, rage = 0.0, haste = 0.0
    /// Khiên đỡ thay máu.
    var shield = 0.0
    var up: Bool { hp > 0 }
    var walks: Bool { speed > 0 }
}

enum RaidEvent {
    case hit(from: Int, to: Int, damage: Int, strong: Bool)
    case down(Int)
    case rise(Int)
    case skill(unit: Int, look: Int, star: Int)
    case counter
    case won, lost
}

final class RaidGame {
    static let beacon = Vec(x: 195, y: 170)
    static let length = 90.0
    static let zeal = 0.92
    /// Minh gục thì ngồi thở chừng này giây rồi đứng dậy với nửa máu, để người chơi luôn còn việc làm.
    static let rest = 7.0
    private(set) var nap = 0.0
    private(set) var units: [RaidUnit] = []
    private(set) var time = 0.0
    /// Lửa ở đài: đầy là chiếm được điểm.
    private(set) var flame = 0.0
    private(set) var result: Bool?
    private(set) var events: [RaidEvent] = []
    private var target: Vec?
    private var countered = false
    private var rng: SeededRandom
    private var next = 0

    init(mine: [Fighter], camp: WorldCamp, station: Int = 0, seed: UInt64) {
        rng = SeededRandom(seed: seed)
        let lead = { (t: [Fighter]) in t.isEmpty ? 1 : t.map { WorldRule.might($0) }.reduce(0, +) / Double(t.count) }
        // Bù cho việc Minh gục rồi lại dậy được, còn bên giữ đài thì không
        let extra = pow(1 + 0.01 * Double(station), 0.25) * Self.zeal
        add(side: 0, look: -1, role: nil, star: 0, at: Vec(x: 195, y: 760), hp: 600, damage: 18, range: 62, speed: 118, k: lead(mine) * extra)
        for (i, f) in mine.enumerated() { add(f, side: 0, at: Vec(x: [130, 260, 195][i % 3], y: 790), k: extra) }
        add(side: 1, look: -2, role: nil, star: 0, at: Vec(x: 195, y: 215), hp: 330, damage: 17, range: 62, speed: 96, k: lead(camp.team))
        for (i, f) in camp.team.enumerated() { add(f, side: 1, at: Vec(x: [115, 275, 195][i % 3], y: i == 2 ? 130 : 235)) }
        let k = lead(camp.team)
        // Chỗ đứng, có phải Hàng rào không (không thì là Tháp), máu. Số ở D17; thưởng đủ ba vai và Vết nứt còn chờ GD duyệt
        let walls: [(Double, Double, Bool, Double)]
        switch camp.temper {
        case .iron: walls = [(115, 420, true, 315), (275, 420, true, 315)]
        case .market: walls = [(115, 400, true, 546)]
        case .rail: walls = [(115, 330, false, 260), (275, 420, true, 420)]
        case .forest: walls = [(275, 360, false, 130)]
        case .wind: walls = []
        case .light: walls = [(115, 330, false, 260), (275, 330, false, 260)]
        }
        for w in walls { add(side: 1, look: w.2 ? -5 : -4, role: nil, star: 0, at: Vec(x: w.0, y: w.1), hp: w.3, damage: w.2 ? 0 : 11, range: w.2 ? 0 : 165, speed: 0, k: k) }
        // Zombie ngủ gật giữa đường, đánh bất cứ ai lại gần
        for i in 0..<(camp.temper == .forest || camp.temper == .wind ? 4 : 3) {
            add(side: 2, look: -3, role: nil, star: 0, at: Vec(x: 80 + Double.random(in: 0..<230, using: &rng), y: 520 - Double(i % 3) * 45), hp: 80, damage: 6, range: 40, speed: 42, k: k)
        }
    }

    private func add(side: Int, look: Int, role: Role?, star: Int, at p: Vec, hp: Double, damage: Double, range: Double, speed: Double, k: Double) {
        units.append(RaidUnit(id: next, side: side, look: look, role: role, star: star, pos: p, home: p, hp: hp * k, maxHP: hp * k, damage: damage * k, range: range, speed: speed))
        next += 1
    }
    private func add(_ f: Fighter, side: Int, at p: Vec, k extra: Double = 1) {
        let b: (Double, Double, Double) = f.role == .strike ? (420, 26, 66) : f.role == .guardian ? (500, 17, 66) : (360, 20, 165)
        add(side: side, look: f.look, role: f.role, star: f.star, at: p, hp: b.0, damage: b.1, range: b.2, speed: 98, k: WorldRule.might(f) * extra)
        units[units.count - 1].skillLeft = side == 0 ? 4 : 9
    }

    func drainEvents() -> [RaidEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    var minh: RaidUnit { units[0] }
    /// Minh đang đi tới chỗ người chơi chạm.
    var heading: Bool { target != nil }
    var timeLeft: Double { max(0, Self.length - time) }
    func foes(of side: Int) -> [RaidUnit] { units.filter { $0.up && $0.side != side } }
    func ready(_ id: Int) -> Bool { units[id].up && units[id].look >= 0 && units[id].skillLeft <= 0 && units[id].stun <= 0 }

    /// Người chơi chạm đất: Minh đi tới, cả đội theo.
    func move(to p: Vec) { target = Vec(x: min(370, max(20, p.x)), y: min(810, max(60, p.y))) }

    // MARK: Chiêu

    /// Chiêu của đồng đội. Sao 1 mạnh hơn, sao 3 thêm một tác dụng mới, sao 5 thành chiêu lớn.
    @discardableResult func useSkill(_ id: Int) -> Bool {
        guard result == nil, ready(id) else { return false }
        let u = units[id], k = u.star >= 1 ? 1.15 : 1, three = u.star >= 3, five = u.star >= 5
        let near = units.indices.filter { units[$0].up && units[$0].side != u.side && units[$0].pos.distance(to: u.pos) < 240 }.sorted { units[$0].pos.distance(to: u.pos) < units[$1].pos.distance(to: u.pos) }
        guard !near.isEmpty || u.look == 10 else { return false }
        // Chiêu chỉ để choáng thì không phí vào Tháp và Hàng rào
        if u.look == 5 || u.look == 11, !near.contains(where: { units[$0].walks }) { return false }
        let own = units.indices.filter { units[$0].up && units[$0].side == u.side }
        func blast(_ n: Int, _ m: Double) { for i in near.prefix(n) { hurt(i, by: id, u.damage * m * k) } }
        func hold(_ n: Int, _ s: Double) { for i in near.filter({ units[$0].walks }).prefix(n) { units[i].stun = max(units[i].stun, s) } }
        func guardAll(_ x: Double) { for i in own { units[i].shield = max(units[i].shield, units[i].maxHP * x * k) } }
        func mend(_ x: Double) { for i in own { units[i].hp = min(units[i].maxHP, units[i].hp + units[i].maxHP * x * k) } }
        switch u.look {
        case 0: blast(three ? 4 : 2, 2.6); if five { blast(4, 1.4); guardAll(0.10) }                     // Rìu bay, nảy, quay về
        case 1: for i in own { units[i].haste = 6 * k }; if three { blast(2, 1.8) }; if five { mend(0.16) }
        case 2: for i in own { units[i].rage = 6 * k }; if three { mend(0.08) }; if five { for i in own { units[i].haste = 4 } }
        case 3: blast(1, 4.2); if three { blast(2, 1.6) }; if five { hold(2, 1.6) }
        case 4: for i in near { units[i].slow = 5 * k }; blast(3, 1); if three { hold(2, 1.2) }; if five { blast(5, 1.5) }
        case 5: hold(3, 2 * k); if three { blast(3, 1.4) }; if five { guardAll(0.12) }
        case 6: for i in own { units[i].haste = 5 * k; if three { units[i].rage = 3 } }; if five { mend(0.12) }
        case 7: hold(2, 2.4 * k); blast(2, 1.2); if three { blast(2, 1.4) }; if five { hold(4, 2) }
        case 8: blast(3, 2 * k); if three { for i in near.prefix(3) { units[i].slow = 4 } }; if five { blast(4, 1.8) }
        case 9: guardAll(0.12); if three { mend(0.042) }; if five { for i in own { units[i].rage = 4 } }
        case 10: mend(0.20); if three { guardAll(0.08) }; if five { for i in own { units[i].stun = 0; units[i].haste = 4 } }
        case 11: hold(3, 2.2 * k); if three { for i in own { units[i].haste = 3 } }; if five { blast(4, 1.6) }
        default: hold(three ? 3 : 1, 1.44 * k); units[id].shield = u.maxHP * 0.24 * k; if five { guardAll(0.176) }   // Ủng dậm chân
        }
        units[id].skillLeft = Roster.cool[u.look % Roster.count]
        events.append(.skill(unit: id, look: u.look, star: u.star))
        return true
    }

    private func hurt(_ i: Int, by j: Int, _ raw: Double) {
        guard units[i].up else { return }
        var d = raw * Double.random(in: 0.9...1.1, using: &rng), strong = false
        if let a = units[j].role, let b = units[i].role {
            if a.beats(b) { d *= WorldRule.edge; strong = true } else if b.beats(a) { d /= WorldRule.edge }
        }
        if units[j].rage > 0 { d *= 1.35 }
        let s = min(units[i].shield, d)
        units[i].shield -= s
        units[i].hp -= d - s
        events.append(.hit(from: units[j].id, to: units[i].id, damage: Int(d.rounded()), strong: strong))
        if !units[i].up { units[i].hp = 0; events.append(.down(units[i].id)) }
    }

    // MARK: Bước thời gian

    func step(_ dt: Double) {
        guard result == nil else { return }
        time += dt
        if !units[0].up {
            nap += dt
            if nap >= Self.rest { nap = 0; units[0].hp = units[0].maxHP * 0.5; units[0].stun = 0; units[0].slow = 0; target = nil; events.append(.rise(0)) }
        }
        if time > 45, !countered { countered = true; if units.contains(where: { $0.side == 1 && $0.up && $0.walks }) { events.append(.counter) } }
        for i in units.indices where units[i].up {
            units[i].cooldown -= dt * (units[i].haste > 0 ? 1.35 : 1)
            units[i].skillLeft -= dt
            units[i].stun -= dt; units[i].slow -= dt; units[i].rage -= dt; units[i].haste -= dt
            guard units[i].stun <= 0 else { continue }
            let u = units[i]
            var foe = -1, gap = Double.infinity
            for j in units.indices where units[j].up && units[j].side != u.side {
                // Đội giữ điểm và zombie không đuổi nhau: zombie đang ngủ trên đất của họ
                if u.side + units[j].side == 3 { continue }
                let d = units[j].pos.distance(to: u.pos)
                if d < gap { gap = d; foe = j }
            }
            if foe >= 0, gap <= u.range, u.damage > 0 {
                if u.cooldown <= 0 { units[i].cooldown = u.interval; hurt(foe, by: i, u.damage) }
                if u.look != -1 { continue }
            }
            guard u.walks else { continue }
            let pace = u.speed * dt * (u.slow > 0 ? 0.55 : 1)
            if u.look == -1 {
                if let t = target, units[i].pos.move(to: t, step: pace) { target = nil }
            } else if u.side == 0 {
                // Thấy địch thì xông vào, không thì theo Minh; Minh gục thì tự tiến lên đài
                let spot = units[0].up ? Vec(x: units[0].pos.x + [0, -52, 52, 0][min(3, i)], y: units[0].pos.y + (i == 3 ? 58 : 36)) : Self.beacon
                _ = units[i].pos.move(to: foe >= 0 && gap < 215 ? units[foe].pos : spot, step: pace)
            } else if foe >= 0, gap < (u.side == 2 ? 130 : countered ? 420 : 205) {
                _ = units[i].pos.move(to: units[foe].pos, step: pace)
            } else {
                _ = units[i].pos.move(to: u.home, step: pace * 0.6)
            }
        }
        for u in units where u.side == 1 && u.look >= 0 && ready(u.id) && units.contains(where: { $0.side == 0 && $0.up && $0.pos.distance(to: u.pos) < 190 }) { useSkill(u.id) }
        let mine = units.contains { $0.side == 0 && $0.up && $0.pos.distance(to: Self.beacon) < 85 }
        let theirs = units.contains { $0.side == 1 && $0.up && $0.walks && $0.pos.distance(to: Self.beacon) < 120 }
        if mine, !theirs { flame = min(1, flame + dt / 7) }
        if flame >= 1 { result = true; events.append(.won) }
        else if time >= Self.length || !units.contains(where: { $0.side == 0 && $0.up }) { result = false; events.append(.lost) }
    }
}

/// Người máy chơi giúp: nút Tự đánh và các lượt tự kiểm tra dùng chung, đi cùng luật với người chơi.
struct RaidPilot {
    private var rng: SeededRandom
    private var wait = 0.0
    init(seed: UInt64) { rng = SeededRandom(seed: seed &* 97 &+ 5) }
    mutating func think(_ g: RaidGame, _ dt: Double) {
        wait -= dt
        guard wait <= 0, g.result == nil else { return }
        wait = Double.random(in: 0.5...1.1, using: &rng)
        let m = g.minh, foe = g.units.filter { $0.up && $0.side == 1 && $0.walks }.min { $0.pos.distance(to: m.pos) < $1.pos.distance(to: m.pos) }
        let p = foe?.pos ?? RaidGame.beacon
        g.move(to: Vec(x: p.x + Double.random(in: -10...10, using: &rng), y: p.y + 30))
        if let f = foe, f.pos.distance(to: m.pos) < 200, let id = g.units.first(where: { $0.side == 0 && g.ready($0.id) })?.id { g.useSkill(id) }
    }
}

// MARK: - Tiến độ lưu trên máy

struct Drill: Codable, Equatable { var look: Int; var end: Double }

struct WorldSave: Codable, Equatable {
    var supply = 0
    var badges: [Int: Int] = [:]
    var fighters: [Int: Fighter] = [:]
    var team: [Int] = []
    var held: [Int] = []
    var lap = 0
    var drills: [Drill] = []
    /// Số chỗ luyện. Chỗ thứ hai: mua một lần, hoặc thuê theo ngày bằng Tiếp Tế.
    var slots = 1
    var rentEnd = 0.0
    var winsToday = 0
    var day = 0
    /// Lần đầu mở Thế giới, để tính mùa.
    var start: Double?

    func season(_ now: Double) -> Int { max(0, Int((now - (start ?? now)) / 1_209_600)) }
    func fighter(_ look: Int) -> Fighter { fighters[look] ?? Fighter(look: look) }
    var squad: [Fighter] { team.prefix(3).map { fighter($0) } }
    func open(_ s: Site) -> Bool { s.after.isEmpty || s.after.contains { held.contains($0) } }
    func places(_ now: Double) -> Int { max(slots, rentEnd > now ? 2 : 1) }

    func canTrain(_ look: Int, now: Double) -> Bool {
        let f = fighter(look)
        return f.level < WorldRule.cap(season: season(now)) && supply >= WorldRule.cost(f.level) && drills.count < places(now) && !drills.contains { $0.look == look }
    }
    mutating func train(_ look: Int, now: Double) -> Bool {
        guard canTrain(look, now: now) else { return false }
        let f = fighter(look)
        supply -= WorldRule.cost(f.level)
        drills.append(Drill(look: look, end: now + 60 * WorldRule.minutes(f.level)))
        return true
    }
    /// Ai luyện xong thì lên cấp. Trả về những người vừa xong.
    mutating func settle(_ now: Double) -> [Int] {
        let done = drills.filter { $0.end <= now }.map { $0.look }
        drills.removeAll { $0.end <= now }
        for l in done { var f = fighter(l); f.level += 1; fighters[l] = f }
        return done
    }
    mutating func promote(_ look: Int) -> Bool {
        var f = fighter(look)
        guard f.star < 5, (badges[look] ?? 0) >= WorldRule.starCost[f.star] else { return false }
        badges[look]! -= WorldRule.starCost[f.star]
        f.star += 1
        fighters[look] = f
        return true
    }
    /// Kết trận: thắng thì giữ điểm mãi, thua vẫn được một phần. Trả về Tiếp Tế nhận được.
    mutating func finish(_ site: Site, won: Bool, day d: Int) -> Int {
        if d != day { day = d; winsToday = 0 }
        guard won else { supply += 1; return 1 }
        var got = WorldRule.reward(nth: winsToday)
        winsToday += 1
        if !held.contains(site.id) {
            held.append(site.id)
            got += 10
            for l in team.prefix(3) { badges[l, default: 0] += 3 }
        }
        supply += got
        if held.count == Site.all.count { held = []; lap += 1 }
        return got
    }
}
