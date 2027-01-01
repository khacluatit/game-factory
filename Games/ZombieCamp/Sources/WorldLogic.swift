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
