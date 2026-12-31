import Foundation

// Luật chơi thuần Swift: không import SpriteKit/SwiftUI để kiểm thử riêng được (Tests/main.swift).
// Toạ độ: hệ 390 × 844, y tăng dần xuống dưới. Phần hiển thị tự đổi sang màn hình thật.

struct Vec: Equatable {
    var x: Double
    var y: Double
    func distance(to o: Vec) -> Double { ((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y)).squareRoot() }
    /// Tiến về đích tối đa `step`; trả về true khi đã tới.
    mutating func move(to o: Vec, step: Double) -> Bool {
        let d = distance(to: o)
        if d <= step { self = o; return true }
        x += (o.x - x) / d * step
        y += (o.y - y) / d * step
        return false
    }
}

struct Balance: Codable {
    struct Hero: Codable { var damage, interval, range, speed, windup: Double }
    struct Build: Codable { var wood, scrap: Int; var hp, damage, interval, range: Double }
    struct Enemy: Codable { var hp, speed, damage, interval, windup: Double }
    struct Reward: Codable { var wood, scrap: Int }
    struct Wave: Codable {
        var shambler, runner: Int
        var gap: Double
        var spawnY: Double?
        /// Ra từng cặp, mỗi lối một con cùng lúc.
        var pair: Bool?
        /// Ra đủ `group` con thì nghỉ `rest` giây rồi mới ra tiếp.
        var group: Int?
        var rest: Double?
        /// Zombie loại mới trong đợt: tên loại → số con.
        var extra: [String: Int]?
        /// Hệ số máu riêng của đợt (Gác đêm).
        var hp: Double?
        var total: Int { shambler + runner + (extra ?? [:]).values.reduce(0, +) }
    }
    /// Nâng một lần lên cấp 2. `power`: hệ số sát thương của Tháp hoặc máu cộng thêm của Hàng rào.
    struct Upgrade: Codable { var wood, scrap: Int; var power: Double }
    struct Cards: Codable { var towerRate, fenceHP, heroDamage: Double }
    struct Pickup: Codable { var kind: String; var x, y: Double; var wood, scrap: Int }
    var startWood, startScrap: Int
    var fireHP, reach, spawnY, clearPause: Double
    var hero: Hero
    var tower, fence: Build
    var towerUp, fenceUp: Upgrade
    /// 2 sao: lửa còn từ `starHP`. 3 sao: thêm điều kiện cả lượt dùng không quá `starTowers` Tháp.
    var starHP: Double
    var starTowers: Int
    /// Hệ số máu zombie ở chế độ Khó.
    var hardHP: Double
    /// Trợ giúp ẩn ở bản thường: mỗi lần thua liền, zombie bớt máu chừng này, tối đa `helpMax`.
    var helpStep, helpMax: Double
    var repairWood: Int
    var repairHP: Double
    var shambler, runner: Enemy
    var waves: [Wave]
    /// Thưởng sau mỗi đợt (trừ đợt cuối).
    var rewards: [Reward]
    var cards: Cards
    var pickups: [Pickup]
    /// Trận mở đầu: lửa không tắt được, chỉ dựng ở các ô này.
    var safe: Bool?
    var onlySlots: [Int]?
    /// Việc thu gom: nhặt đồ ngay giữa trận, không nhặt lúc chuẩn bị.
    var loot: Bool?
    /// Gác đêm: hết đợt thì chọn thẻ rồi đi tiếp, không có đợt cuối.
    var endless: Bool?
}

enum BuildKind: String { case tower, fence }
enum EnemyKind: String, CaseIterable, Codable {
    case shambler, runner, blanket, sneezer, stilts, rider, gate, market
    var boss: Bool { self == .gate || self == .market }
    /// Máu, tốc độ, sát thương so với Lừ Đừ; nhịp đánh tính bằng giây.
    var ratio: (hp: Double, speed: Double, damage: Double, interval: Double) {
        switch self {
        case .shambler, .runner: return (1, 1, 1, 1.5)
        case .blanket: return (1.6, 0.75, 1.4, 1.7)
        case .sneezer: return (0.8, 0.9, 0.7, 2.2)
        case .stilts: return (1.1, 1.25, 1.0, 1.5)
        case .rider: return (1.5, 1.7, 1.2, 1.6)
        case .gate: return (8.5, 0.6, 1.6, 2)
        case .market: return (12.5, 0.7, 1.4, 1.9)
        }
    }
}

/// Mọi thứ làm người chơi mạnh lên: thẻ trong lượt, Cây Lửa, món ăn, luật đêm. Mặc định là không đổi gì.
struct Mods: Equatable {
    var heroDamage = 1.0, heroRate = 1.0, heroRange = 1.0, heroSpeed = 1.0
    var crit = 0.0, echo = 0.0
    var pierce = 0
    var towerDamage = 1.0, towerRate = 1.0, towerRange = 1.0
    var burn = 0.0, twin = 0.0
    var shotPierce = 0
    var fenceHP = 1.0, buildHP = 1.0, armor = 0.0, fireGuard = 0.0, repair = 1.0
    /// Chậm khi đi qua gần công trình.
    var trap = 0.0
    /// Hồi máu công trình yếu nhất và lửa sau mỗi đợt.
    var heal = 0.0, fireHeal = 0.0
    var allyDamage = 1.0, allyCool = 1.0
    /// Cơ hội zombie rơi đồ, và phần thưởng sau đợt.
    var dropRate = 0.0, reward = 1.0
    var foeHP = 1.0, foeSpeed = 1.0, foeDamage = 1.0
    // Thẻ kết hợp
    var whirl = false, spin = false, flame = false, star = false, thorn = false, rain = false
}

/// Người đi cùng: tự đánh, có một chiêu bấm được.
struct Ally {
    let look: Int
    var pos: Vec
    var damage: Double
    var interval: Double
    var range = 170.0
    var cooldown = 0.6
    /// Chiêu: hồi trong `skillEvery` giây, còn `skillLeft` giây.
    var skillEvery: Double
    var skillLeft = 0.0
    var power = 1.0
}
enum Card: String, CaseIterable { case tower, fence, hero }

enum Phase: Equatable {
    case prep            // gom đồ, xây
    case wave(Int)       // đang đánh, 0...2
    case cleared(Int)    // vừa xong đợt: nhịp nghỉ ngắn, nhận thưởng
    case rest(Int)       // nghỉ, sắp vào đợt này: sửa, xây thêm, xây lại
    case cards           // chọn thẻ sau đợt 2
    case draft(Int)      // Gác đêm: chọn 1 trong 3 thẻ sau đợt này
    case won
    case lost(Int)
}

struct Building {
    let kind: BuildKind
    let slot: Int
    var hp: Double
    var maxHP: Double
    var level = 1
    var cooldown: Double = 0
    var alive: Bool { hp > 0 }
}

struct Enemy {
    let id: Int
    let kind: EnemyKind
    let lane: Int
    var pos: Vec
    var hp: Double
    let maxHP: Double
    var leg = 0
    var cooldown: Double = 0
    var attacking = false
    // Trạng thái
    var burn = 0.0, burnRate = 0.0
    var slow = 0.0, slowBy = 1.0
    var stun = 0.0
    /// Mền Bông: còn mền thì đạn Tháp chỉ ăn nửa. Xe Ôm: còn đà thì húc mạnh.
    var fresh = true
    /// Trùm: đếm tới đòn lớn, đang báo trước đòn, đang mệt.
    var special = 5.0, warn = 0.0, tired = 0.0
    var marks = 0
}

struct Pickup {
    let info: Balance.Pickup
    var taken = false
    var pos: Vec { Vec(x: info.x, y: info.y) }
}

enum GameEvent {
    case collected(index: Int, wood: Int, scrap: Int)
    case built(slot: Int)
    case repaired(slot: Int)
    case upgraded(slot: Int)
    case spawned(kind: EnemyKind, lane: Int)
    case towerShot(slot: Int, enemy: Int, at: Vec)
    case heroSwing(at: Vec)
    case heroHit(enemy: Int, at: Vec)
    case enemyHit(enemy: Int, damage: Int)
    case reward(wood: Int, scrap: Int)
    case enemyDown(enemy: Int)
    case buildingHit(slot: Int)
    case buildingDown(slot: Int)
    case fireHit
    case stripped(enemy: Int)
    case burning(enemy: Int)
    case crit(enemy: Int)
    case sneeze(enemy: Int, to: Vec)
    case bossWarn(enemy: Int)
    case bossSlam(enemy: Int, at: Vec)
    case bossCall(enemy: Int)
    case drop(at: Vec, wood: Int, scrap: Int)
    case allyShot(look: Int, enemy: Int, at: Vec)
    case allySkill(look: Int, at: Vec)
    case healed(slot: Int)
    case phase(Phase)
}

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        return state &* 0x2545_F491_4F6C_DD1D
    }
}

final class GameLogic {
    static let fire = Vec(x: 195, y: 620)
    /// Ô 0,2 = lối trái (trước, sau); ô 1,3 = lối phải (trước, sau).
    static let slots = [Vec(x: 110, y: 300), Vec(x: 280, y: 300), Vec(x: 110, y: 440), Vec(x: 280, y: 440)]
    static let bendY = 470.0
    static let pickupRange = 42.0
    static func lane(of slot: Int) -> Int { slot % 2 }
    static func laneX(_ lane: Int) -> Double { lane == 0 ? 110 : 280 }

    let balance: Balance
    /// Chế độ Khó: cùng màn, zombie nhiều máu hơn.
    let hard: Bool
    /// Số lần thua liền trước lượt này.
    let losses: Int
    /// Các ô đã từng xây Tháp. Xây lại Tháp sập ở ô cũ không tính là thêm Tháp.
    private(set) var towerSlots = Set<Int>()
    private(set) var phase: Phase = .prep
    private(set) var wood: Int
    private(set) var scrap: Int
    private(set) var fireHP: Double
    private(set) var buildings: [Building?] = [nil, nil, nil, nil]
    private(set) var enemies: [Enemy] = []
    private(set) var pickups: [Pickup]
    private(set) var card: Card?
    private(set) var heroPos = Vec(x: 135, y: 700)
    private(set) var heroTarget: Vec?
    private(set) var events: [GameEvent] = []

    private var queue: [EnemyKind] = []
    private var waveSize = 1
    private(set) var ally: Ally?
    /// Đang tác dụng của các chiêu, tính bằng giây.
    private(set) var towerRush = 0.0, heroRush = 0.0, cheer = 0.0, aim = 0.0
    private var fireZone: (pos: Vec, left: Double, dps: Double)?
    private var heroSlow = 0.0
    private var spinTimer = 0.0
    private var calls: [(EnemyKind, Int, Double, Int, Double?)] = []
    private(set) var kills: [EnemyKind: Int] = [:]
    private(set) var mods = Mods()
    private var spawnTimer = 0.0
    private var waveGap = 1.8
    private var waveY = 0.0
    private var waveInfo: Balance.Wave?
    private var spawned = 0
    private var heroCooldown = 0.0
    private var heroWindup = 0.0
    private var clearTimer = 0.0
    private var nextID = 1
    private var rng: SeededRandom

    init(balance: Balance, seed: UInt64, hard: Bool = false, losses: Int = 0) {
        self.balance = balance
        self.hard = hard
        self.losses = losses
        wood = balance.startWood
        scrap = balance.startScrap
        fireHP = balance.fireHP
        pickups = balance.pickups.map { Pickup(info: $0) }
        rng = SeededRandom(seed: seed)
    }

    func drainEvents() -> [GameEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }

    // MARK: - Thông tin cho giao diện

    func spec(_ kind: BuildKind) -> Balance.Build { kind == .tower ? balance.tower : balance.fence }
    func canAfford(_ kind: BuildKind) -> Bool { wood >= spec(kind).wood && scrap >= spec(kind).scrap }
    var allCollected: Bool { pickups.allSatisfy { $0.taken } }
    var enemiesLeft: Int { queue.count + enemies.count }
    var standing: Int { buildings.compactMap { $0 }.filter { $0.alive }.count }
    func count(_ kind: BuildKind) -> Int { buildings.compactMap { $0 }.filter { $0.kind == kind && $0.alive }.count }
    /// Ô xây được lúc này: trước đợt 1 hoặc giữa các đợt, ô trống hoặc công trình đã sập.
    func canBuild(at slot: Int) -> Bool {
        guard buildings.indices.contains(slot), balance.onlySlots?.contains(slot) ?? true else { return false }
        switch phase {
        case .prep, .rest: return !(buildings[slot]?.alive ?? false)
        default: return false
        }
    }
    func canRepair(_ slot: Int) -> Bool {
        guard case .rest = phase, let b = buildings[slot], b.alive else { return false }
        return b.hp < b.maxHP && wood >= balance.repairWood
    }

    func upgradeCost(_ kind: BuildKind) -> Balance.Upgrade { kind == .tower ? balance.towerUp : balance.fenceUp }
    /// Còn nâng được (chưa xét đủ đồ).
    func upgradable(_ slot: Int) -> Bool {
        guard case .rest = phase, let b = buildings[slot] else { return false }
        return b.alive && b.level == 1
    }
    func canUpgrade(_ slot: Int) -> Bool {
        guard upgradable(slot), let b = buildings[slot] else { return false }
        let u = upgradeCost(b.kind)
        return wood >= u.wood && scrap >= u.scrap
    }
    /// 0 khi chưa thắng.
    var stars: Int {
        guard phase == .won else { return 0 }
        return fireHP < balance.starHP ? 1 : towerSlots.count > balance.starTowers ? 2 : 3
    }
    var hpScale: Double { hard ? balance.hardHP : 1 - min(balance.helpMax, balance.helpStep * Double(losses)) }
    func towerDamage(_ b: Building) -> Double { balance.tower.damage * (b.level > 1 ? balance.towerUp.power : 1) * mods.towerDamage * (aim > 0 ? 1.25 : 1) }

    /// Đổi sức mạnh giữa chừng: công trình đang đứng được cộng máu theo.
    func apply(_ m: Mods) {
        for i in buildings.indices {
            guard var b = buildings[i], b.alive else { continue }
            let k = buildScale(b.kind, m) / buildScale(b.kind, mods)
            if k > 1 { b.hp += b.maxHP * (k - 1) } else { b.hp *= k }
            b.maxHP *= k
            buildings[i] = b
        }
        mods = m
    }
    private func buildScale(_ k: BuildKind, _ m: Mods) -> Double { m.buildHP * (k == .fence ? m.fenceHP : 1) }
    func setAlly(_ a: Ally?) { ally = a }

    /// Bấm chiêu của đồng đội.
    @discardableResult
    func useSkill() -> Bool {
        guard case .wave = phase, var a = ally, a.skillLeft <= 0, !enemies.isEmpty else { return false }
        a.skillLeft = a.skillEvery * mods.allyCool
        ally = a
        let p = a.power, front = mostDangerous!, hit = balance.hero.damage * mods.allyDamage * p
        func blast(_ at: Vec, _ r: Double, _ d: Double, stun: Double = 0) {
            for i in enemies.indices where enemies[i].pos.distance(to: at) <= r {
                if d > 0 { wound(i, d) }
                enemies[i].stun = max(enemies[i].stun, enemies[i].kind.boss ? stun * 0.4 : stun)
            }
        }
        switch a.look {
        case 0: blast(front.pos, 105, hit * 2.6)
        case 1: towerRush = 7 * p
        case 2: cheer = 9 * p
        case 3: for i in enemies.indices.sorted(by: { enemies[$0].pos.y > enemies[$1].pos.y }).prefix(2) { wound(i, hit * 3.6) }
        case 4: for i in enemies.indices { enemies[i].slow = 6 * p; enemies[i].slowBy = min(enemies[i].slowBy, enemies[i].kind.boss ? 0.75 : 0.5) }
        case 5: blast(front.pos, 95, hit * 1.2, stun: 2.6 * p)
        case 6: heroRush = 8 * p
        case 7: blast(front.pos, 120, hit * 0.5, stun: 3 * p)
        case 8: fireZone = (front.pos, 6 * p, hit * 0.9)
        case 9: for i in buildings.indices { if var b = buildings[i], b.alive { b.hp = min(b.maxHP * 1.25, b.hp + b.maxHP * 0.35 * p); buildings[i] = b; events.append(.healed(slot: i)) } }
        case 10:
            if let i = buildings.indices.filter({ buildings[$0]?.alive == true }).min(by: { buildings[$0]!.hp / buildings[$0]!.maxHP < buildings[$1]!.hp / buildings[$1]!.maxHP }) {
                buildings[i]!.hp = min(buildings[i]!.maxHP, buildings[i]!.hp + buildings[i]!.maxHP * 0.7 * p)
                events.append(.healed(slot: i))
            }
            fireHP = min(balance.fireHP, fireHP + balance.fireHP * 0.07 * p)
        default: aim = 8 * p
        }
        events.append(.allySkill(look: a.look, at: front.pos))
        return true
    }

    /// Trừ máu một con, tính cả lúc trùm mệt.
    private func wound(_ i: Int, _ d: Double) {
        let k = enemies[i].tired > 0 ? 1.5 : 1
        enemies[i].hp -= d * k
        events.append(.enemyHit(enemy: enemies[i].id, damage: max(1, Int(d * k))))
    }

    /// Đồ dựng sẵn hoặc tặng thêm.
    func grant(_ kind: BuildKind, at slot: Int) {
        guard buildings[slot] == nil else { return }
        let hp = spec(kind).hp * buildScale(kind, mods)
        buildings[slot] = Building(kind: kind, slot: slot, hp: hp, maxHP: hp)
        if kind == .tower { towerSlots.insert(slot) }
    }
    func gain(wood w: Int, scrap s: Int) { wood += w; scrap += s }
    /// Chọn thẻ xong thì sang nghỉ, chuẩn bị đợt kế.
    func endDraft() { if case .draft(let i) = phase { set(.rest(i + 1)) } }

    // MARK: - Lệnh của người chơi

    func moveHero(to p: Vec) {
        heroTarget = Vec(x: min(max(p.x, 20), 370), y: min(max(p.y, 130), 730))
    }

    @discardableResult
    func build(_ kind: BuildKind, at slot: Int) -> Bool {
        guard canBuild(at: slot), canAfford(kind) else { return false }
        let s = spec(kind)
        wood -= s.wood
        scrap -= s.scrap
        // Đã chọn thẻ hàng rào thì rào xây sau cũng được cộng máu
        let hp = s.hp * (kind == .fence && card == .fence ? balance.cards.fenceHP : 1) * buildScale(kind, mods)
        buildings[slot] = Building(kind: kind, slot: slot, hp: hp, maxHP: hp)
        if kind == .tower { towerSlots.insert(slot) }
        events.append(.built(slot: slot))
        return true
    }

    @discardableResult
    func repair(_ slot: Int) -> Bool {
        guard canRepair(slot), var b = buildings[slot] else { return false }
        wood -= balance.repairWood
        b.hp = min(b.maxHP, b.hp + balance.repairHP * mods.repair)
        buildings[slot] = b
        events.append(.repaired(slot: slot))
        return true
    }

    @discardableResult
    func upgrade(_ slot: Int) -> Bool {
        guard canUpgrade(slot), var b = buildings[slot] else { return false }
        let u = upgradeCost(b.kind)
        wood -= u.wood
        scrap -= u.scrap
        b.level = 2
        if b.kind == .fence {
            let more = u.power * (card == .fence ? balance.cards.fenceHP : 1)
            b.hp += more
            b.maxHP += more
        }
        buildings[slot] = b
        events.append(.upgraded(slot: slot))
        return true
    }

    func startWave() {
        switch phase {
        case .prep: begin(0)
        case .rest(let next): begin(next)
        default: break
        }
    }

    func choose(_ c: Card) {
        guard phase == .cards else { return }
        card = c
        if c == .fence {
            for i in buildings.indices {
                guard var b = buildings[i], b.alive, b.kind == .fence else { continue }
                b.hp += b.maxHP * (balance.cards.fenceHP - 1)
                b.maxHP *= balance.cards.fenceHP
                buildings[i] = b
            }
        }
        set(.rest(balance.waves.count - 1))
    }

    private func set(_ p: Phase) {
        phase = p
        events.append(.phase(p))
    }

    private func begin(_ i: Int) {
        let w = balance.waves[i]
        queue = Array(repeating: .shambler, count: w.shambler) + Array(repeating: .runner, count: w.runner)
        for k in EnemyKind.allCases { queue += Array(repeating: k, count: w.extra?[k.rawValue] ?? 0) }
        waveSize = max(1, queue.count)
        waveGap = balance.waves[i].gap
        waveInfo = balance.waves[i]
        spawned = 0
        waveY = balance.waves[i].spawnY ?? balance.spawnY
        spawnTimer = 0
        set(.wave(i))
    }

    // MARK: - Vòng lặp

    func step(_ dt: Double) {
        moveHeroStep(dt)
        if phase == .prep, balance.loot != true { collect() }
        if case .cleared(let i) = phase {
            clearTimer -= dt
            if clearTimer <= 0 { advance(i) }
            return
        }
        guard case .wave(let index) = phase else { return }
        if balance.loot == true { collect() }
        spawn(dt)
        moveEnemies(dt)
        if fireHP <= 0, balance.safe == true { fireHP = 1 }
        if fireHP <= 0 {
            fireHP = 0
            set(.lost(index))
            return
        }
        tickStatus(dt)
        fireTowers(dt)
        heroAttack(dt)
        allyStep(dt)
        for e in enemies where e.hp <= 0 {
            events.append(.enemyDown(enemy: e.id))
            kills[e.kind, default: 0] += 1
            if mods.dropRate > 0, e.kind.boss || Double.random(in: 0..<1, using: &rng) < mods.dropRate {
                let w = e.kind.boss ? 30 : Bool.random(using: &rng) ? 6 : 0, s = e.kind.boss ? 20 : w > 0 ? 0 : 4
                wood += w
                scrap += s
                events.append(.drop(at: e.pos, wood: w, scrap: s))
            }
        }
        enemies.removeAll { $0.hp <= 0 }
        if enemies.isEmpty && queue.isEmpty { finish(index) }
    }

    private func finish(_ i: Int) {
        clearTimer = balance.clearPause
        heroWindup = 0
        fireZone = nil
        if mods.fireHeal > 0 { fireHP = min(balance.fireHP, fireHP + balance.fireHP * mods.fireHeal) }
        if mods.heal > 0, let k = buildings.indices.filter({ buildings[$0]?.alive == true }).min(by: { buildings[$0]!.hp / buildings[$0]!.maxHP < buildings[$1]!.hp / buildings[$1]!.maxHP }) {
            buildings[k]!.hp = min(buildings[k]!.maxHP, buildings[k]!.hp + buildings[k]!.maxHP * mods.heal)
            events.append(.healed(slot: k))
        }
        set(.cleared(i))
        if balance.rewards.indices.contains(i), i < balance.waves.count - 1 {
            var r = balance.rewards[i]
            r.wood = Int(Double(r.wood) * mods.reward)
            r.scrap = Int(Double(r.scrap) * mods.reward)
            wood += r.wood
            scrap += r.scrap
            events.append(.reward(wood: r.wood, scrap: r.scrap))
        }
    }

    private func advance(_ i: Int) {
        if balance.endless == true {
            set(i == balance.waves.count - 1 ? .won : .draft(i))
        } else if i == balance.waves.count - 1 {
            set(.won)
        } else if balance.waves.count > 2, i == balance.waves.count - 2 {
            set(.cards)
        } else {
            set(.rest(i + 1))
        }
    }

    private func moveHeroStep(_ dt: Double) {
        guard let t = heroTarget else { return }
        if heroPos.move(to: t, step: balance.hero.speed * mods.heroSpeed * (heroRush > 0 ? 1.4 : 1) * (heroSlow > 0 ? 0.55 : 1) * dt) { heroTarget = nil }
    }

    private func collect() {
        for i in pickups.indices where !pickups[i].taken && pickups[i].pos.distance(to: heroPos) <= Self.pickupRange {
            pickups[i].taken = true
            let p = pickups[i].info
            wood += p.wood
            scrap += p.scrap
            events.append(.collected(index: i, wood: p.wood, scrap: p.scrap))
        }
    }

    private func spawn(_ dt: Double) {
        let left = queue.count
        guard left > 0 else { return }
        spawnTimer -= dt
        guard spawnTimer <= 0 else { return }
        if waveInfo?.pair == true, left > 1 { add(lane: 0); add(lane: 1) } else { add(lane: nil) }
        spawnTimer = waveGap * Double.random(in: 0.6...1.4, using: &rng)
        if let g = waveInfo?.group, let r = waveInfo?.rest, spawned == g { spawnTimer += r }
    }

    func info(_ k: EnemyKind) -> Balance.Enemy {
        if k == .runner { return balance.runner }
        let b = balance.shambler, r = k.ratio
        if k == .shambler { return b }
        return Balance.Enemy(hp: b.hp * r.hp, speed: b.speed * r.speed, damage: b.damage * r.damage, interval: r.interval, windup: b.windup)
    }

    private func add(lane fixed: Int?) {
        // Trùm ra khi đợt đã đi được một phần ba
        var i = Int.random(in: 0..<queue.count, using: &rng)
        let normal = queue.indices.filter { !queue[$0].boss }
        if queue[i].boss, !normal.isEmpty, spawned * 3 < waveSize { i = normal[i % normal.count] }
        else if let b = queue.firstIndex(where: { $0.boss }), spawned * 3 >= waveSize { i = b }
        let kind = queue.remove(at: i)
        spawned += 1
        put(kind, lane: fixed ?? Int.random(in: 0...1, using: &rng), y: waveY, leg: 0)
    }

    private func put(_ kind: EnemyKind, lane: Int, y: Double, leg: Int, x: Double? = nil) {
        let hp = info(kind).hp * hpScale * mods.foeHP * (waveInfo?.hp ?? 1)
        events.append(.spawned(kind: kind, lane: lane))
        var e = Enemy(id: nextID, kind: kind, lane: lane, pos: Vec(x: x ?? Self.laneX(lane), y: y), hp: hp, maxHP: hp)
        e.leg = leg
        enemies.append(e)
        nextID += 1
    }

    /// Cháy, chậm, choáng, vùng lửa và thời gian của các chiêu.
    private func tickStatus(_ dt: Double) {
        towerRush = max(0, towerRush - dt); heroRush = max(0, heroRush - dt); cheer = max(0, cheer - dt); aim = max(0, aim - dt); heroSlow = max(0, heroSlow - dt)
        for i in enemies.indices {
            if enemies[i].burn > 0 { enemies[i].burn -= dt; enemies[i].hp -= enemies[i].burnRate * dt }
            if let z = fireZone, enemies[i].pos.distance(to: z.pos) < 85 { enemies[i].hp -= z.dps * dt }
        }
        if let z = fireZone { fireZone = z.left > dt ? (z.pos, z.left - dt, z.dps) : nil }
        // Lốc Gậy: vừa chạy vừa quét
        if mods.spin, heroTarget != nil {
            spinTimer -= dt
            if spinTimer <= 0 {
                spinTimer = 0.45
                for i in enemies.indices where enemies[i].hp > 0 && enemies[i].pos.distance(to: heroPos) <= balance.hero.range * mods.heroRange { wound(i, heroDamage * 0.6) }
            }
        }
    }

    var heroDamage: Double { balance.hero.damage * (card == .hero ? balance.cards.heroDamage : 1) * mods.heroDamage * (cheer > 0 ? 1.4 : 1) }

    private func allyStep(_ dt: Double) {
        guard var a = ally else { return }
        a.skillLeft = max(0, a.skillLeft - dt)
        a.cooldown -= dt
        // Đi sau lưng Minh một quãng
        let side: Double = heroPos.x < 195 ? 1 : -1, home = Vec(x: min(max(heroPos.x + side * 46, 20), 370), y: min(heroPos.y + 34, 740))
        if a.pos.distance(to: home) > 26 { _ = a.pos.move(to: home, step: balance.hero.speed * 0.92 * dt) }
        if a.cooldown <= 0, let t = enemies.indices.filter({ enemies[$0].hp > 0 && enemies[$0].pos.distance(to: a.pos) <= a.range }).max(by: { enemies[$0].pos.y < enemies[$1].pos.y }) {
            a.cooldown = a.interval
            events.append(.allyShot(look: a.look, enemy: enemies[t].id, at: enemies[t].pos))
            wound(t, a.damage * mods.allyDamage * (cheer > 0 ? 1.4 : 1))
        }
        ally = a
    }

    /// Đòn riêng của trùm: báo trước rồi mới đánh, đánh xong thì mệt.
    private func boss(_ e: inout Enemy, _ dt: Double) {
        if e.warn > 0 {
            e.warn -= dt
            guard e.warn <= 0 else { return }
            e.tired = 2.6
            e.special = e.kind == .gate ? 7.5 : 6.5
            let power = info(e.kind).damage * mods.foeDamage
            var at = e.pos
            if e.kind == .market, let k = buildings.indices.filter({ buildings[$0]?.alive == true }).randomElement(using: &rng) { at = Self.slots[k] }
            events.append(.bossSlam(enemy: e.id, at: at))
            for k in buildings.indices {
                guard var b = buildings[k], b.alive, Self.slots[k].distance(to: at) < (e.kind == .gate ? 125 : 60) else { continue }
                b.hp = max(0, b.hp - power * 1.6 * (1 - mods.armor))
                buildings[k] = b
                events.append(b.alive ? .buildingHit(slot: k) : .buildingDown(slot: k))
            }
            if heroPos.distance(to: at) < 110 { heroSlow = 2.5 }
            if e.pos.distance(to: Self.fire) < 130 { fireHP -= power * (1 - mods.fireGuard); events.append(.fireHit) }
            return
        }
        e.special -= dt
        if e.special <= 0, e.tired <= 0 { e.warn = 1.1; events.append(.bossWarn(enemy: e.id)) }
        // Gác Cổng gọi hai Hớt Hải lúc nửa máu; Bà Chợ Nổi rơi sọt mỗi khi mất một phần ba máu
        let lost = 1 - e.hp / e.maxHP
        if e.kind == .gate, e.marks == 0, lost > 0.5 {
            e.marks = 1
            calls.append((.runner, 1 - e.lane, waveY, 0, nil)); calls.append((.runner, 1 - e.lane, waveY - 40, 0, nil))
            events.append(.bossCall(enemy: e.id))
        }
        if e.kind == .market, lost > Double(e.marks + 1) / 3, e.marks < 2 {
            e.marks += 1
            for d in [-34.0, 0, 34] { calls.append((.shambler, e.lane, e.pos.y - 24, e.leg, e.pos.x + d)) }
            events.append(.bossCall(enemy: e.id))
        }
    }

    private func moveEnemies(_ dt: Double) {
        for i in enemies.indices {
            var e = enemies[i]
            let s = info(e.kind), hurt = s.damage * mods.foeDamage
            if e.slow > 0 { e.slow -= dt; if e.slow <= 0 { e.slowBy = 1 } }
            if e.tired > 0 { e.tired -= dt }
            if e.stun > 0 { e.stun -= dt; e.attacking = false; enemies[i] = e; continue }
            if e.kind.boss { boss(&e, dt); if e.warn > 0 || e.tired > 1.2 { e.attacking = false; enemies[i] = e; continue } }
            e.cooldown -= dt
            let wasAttacking = e.attacking
            e.attacking = false
            let blocker = Self.slots.indices.first { k in
                guard let b = buildings[k], b.alive, Self.lane(of: k) == e.lane, !(e.kind == .stilts && b.kind == .fence) else { return false }
                let dy = Self.slots[k].y - e.pos.y
                return dy >= 0 && dy <= reach(e)
            }
            if let k = blocker, var b = buildings[k] {
                e.attacking = true
                if !wasAttacking { e.cooldown = max(e.cooldown, s.windup) }
                if e.cooldown <= 0 {
                    // Xe Ôm lao thẳng: cú đầu húc rất mạnh rồi khựng lại
                    let ram = e.kind == .rider && e.fresh
                    b.hp -= hurt * (ram ? 2.5 : 1) * (1 - mods.armor)
                    e.cooldown = s.interval
                    if ram { e.fresh = false; e.stun = 2 }
                    if e.kind == .sneezer { events.append(.sneeze(enemy: e.id, to: Self.slots[k])); if heroPos.distance(to: Self.slots[k]) < 90 { heroSlow = 1.6 } }
                    if mods.thorn, b.kind == .fence, e.kind != .sneezer { e.hp -= heroDamage * 0.8; events.append(.enemyHit(enemy: e.id, damage: Int(heroDamage * 0.8))) }
                    events.append(.buildingHit(slot: k))
                    if b.hp <= 0 {
                        b.hp = 0
                        events.append(.buildingDown(slot: k))
                    }
                    buildings[k] = b
                }
            } else if e.pos.distance(to: Self.fire) <= reach(e) {
                e.attacking = true
                if !wasAttacking { e.cooldown = max(e.cooldown, s.windup) }
                if e.cooldown <= 0 {
                    fireHP -= hurt * (1 - mods.fireGuard)
                    e.cooldown = s.interval
                    if e.kind == .sneezer { events.append(.sneeze(enemy: e.id, to: Self.fire)) }
                    events.append(.fireHit)
                }
            } else {
                let goal = e.leg == 0 ? Vec(x: Self.laneX(e.lane), y: Self.bendY) : Self.fire
                let near = mods.trap > 0 && buildings.indices.contains { buildings[$0]?.alive == true && Self.slots[$0].distance(to: e.pos) < 85 }
                if e.pos.move(to: goal, step: s.speed * mods.foeSpeed * e.slowBy * (near ? 1 - mods.trap : 1) * (e.kind == .market ? 1 + 0.25 * Double(e.marks) : 1) * dt) { e.leg = 1 }
            }
            enemies[i] = e
        }
        for c in calls { put(c.0, lane: c.1, y: c.2, leg: c.3, x: c.4) }
        calls = []
    }

    private func reach(_ e: Enemy) -> Double { e.kind == .sneezer ? 120 : e.kind.boss ? balance.reach + 14 : balance.reach }

    private func shot(_ t: Int, from k: Int, _ damage: Double) {
        // Mền Bông: còn mền thì đạn chỉ ăn nửa
        let d = damage * (enemies[t].kind == .blanket && enemies[t].fresh ? 0.5 : 1)
        events.append(.towerShot(slot: k, enemy: enemies[t].id, at: enemies[t].pos))
        wound(t, d)
        guard mods.burn > 0, Double.random(in: 0..<1, using: &rng) < mods.burn else { return }
        for i in enemies.indices where i == t || (mods.flame && enemies[i].pos.distance(to: enemies[t].pos) < 58) {
            enemies[i].burn = 3
            enemies[i].burnRate = max(enemies[i].burnRate, damage * (mods.flame ? 0.4 : 0.28))
            events.append(.burning(enemy: enemies[i].id))
        }
    }

    private func fireTowers(_ dt: Double) {
        let rate = (card == .tower ? balance.cards.towerRate : 1) * mods.towerRate * (towerRush > 0 ? 1.8 : 1)
        let range = balance.tower.range * mods.towerRange * (aim > 0 ? 1.4 : 1)
        for k in buildings.indices {
            guard var b = buildings[k], b.kind == .tower, b.alive else { continue }
            b.cooldown -= dt
            if b.cooldown <= 0 {
                let from = Self.slots[k]
                let list = enemies.indices
                    .filter { enemies[$0].hp > 0 && enemies[$0].pos.distance(to: from) <= range }
                    .sorted { enemies[$0].pos.y > enemies[$1].pos.y }
                if let t = list.first {
                    let damage = towerDamage(b)
                    b.cooldown = balance.tower.interval / rate
                    shot(t, from: k, damage)
                    // Xuyên: trúng thêm các con cùng lối phía sau
                    let more = list.dropFirst().filter { enemies[$0].lane == enemies[t].lane }
                    let n = mods.star ? more.count : mods.shotPierce
                    for (j, i) in more.prefix(n).enumerated() { shot(i, from: k, damage * (mods.star ? 0.9 + 0.1 * Double(j) : 0.8)) }
                    if mods.rain || (mods.twin > 0 && Double.random(in: 0..<1, using: &rng) < mods.twin) { shot(list.count > 1 ? list[1] : t, from: k, damage * 0.8) }
                }
            }
            buildings[k] = b
        }
    }

    /// Gậy của Minh trúng một con.
    private func bash(_ t: Int, _ k: Double) {
        var d = heroDamage * k
        if enemies[t].kind == .stilts { d *= 1.5 }
        if mods.crit > 0, Double.random(in: 0..<1, using: &rng) < mods.crit { d *= 2; events.append(.crit(enemy: enemies[t].id)) }
        if enemies[t].kind == .blanket, enemies[t].fresh { enemies[t].fresh = false; events.append(.stripped(enemy: enemies[t].id)) }
        events.append(.heroHit(enemy: enemies[t].id, at: enemies[t].pos))
        wound(t, d)
    }

    /// Lấy đà rồi mới trúng: đòn được tính khi gậy quất tới.
    private func heroAttack(_ dt: Double) {
        let range = balance.hero.range * mods.heroRange
        heroCooldown -= dt
        if heroWindup > 0 {
            heroWindup -= dt
            guard heroWindup <= 0, let t = heroTargetIndex(range * 1.2) else { return }
            bash(t, 1)
            let near = enemies.indices.filter { $0 != t && enemies[$0].hp > 0 && enemies[$0].pos.distance(to: heroPos) <= range * 1.1 }
                .sorted { enemies[$0].pos.distance(to: heroPos) < enemies[$1].pos.distance(to: heroPos) }
            for i in near.prefix(mods.whirl ? near.count : mods.pierce) { bash(i, mods.whirl ? 0.45 : 0.8) }
            if mods.echo > 0, enemies[t].hp > 0, Double.random(in: 0..<1, using: &rng) < mods.echo { bash(t, 0.8) }
            return
        }
        guard heroCooldown <= 0, let t = heroTargetIndex(range) else { return }
        heroCooldown = balance.hero.interval / (mods.heroRate * (heroRush > 0 ? 1.5 : 1))
        heroWindup = min(balance.hero.windup, heroCooldown * 0.4)
        events.append(.heroSwing(at: enemies[t].pos))
    }

    private func heroTargetIndex(_ range: Double) -> Int? {
        enemies.indices
            .filter { enemies[$0].hp > 0 && enemies[$0].pos.distance(to: heroPos) <= range }
            .min { enemies[$0].pos.distance(to: heroPos) < enemies[$1].pos.distance(to: heroPos) }
    }

    /// Zombie gần lửa trại nhất (dùng cho chế độ tự chơi khi chụp ảnh và kiểm thử).
    var mostDangerous: Enemy? { enemies.max { $0.pos.y < $1.pos.y } }

    /// Chỉ dùng khi chụp ảnh/kiểm thử: nhận đủ tài nguyên ngay.
    func collectAllNow() {
        for i in pickups.indices where !pickups[i].taken {
            pickups[i].taken = true
            wood += pickups[i].info.wood
            scrap += pickups[i].info.scrap
        }
    }
}
