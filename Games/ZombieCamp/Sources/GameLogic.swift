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
}

enum BuildKind: String { case tower, fence }
enum EnemyKind: String { case shambler, runner }
enum Card: String, CaseIterable { case tower, fence, hero }

enum Phase: Equatable {
    case prep            // gom đồ, xây
    case wave(Int)       // đang đánh, 0...2
    case cleared(Int)    // vừa xong đợt: nhịp nghỉ ngắn, nhận thưởng
    case rest(Int)       // nghỉ, sắp vào đợt này: sửa, xây thêm, xây lại
    case cards           // chọn thẻ sau đợt 2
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

    private var queueShambler = 0
    private var queueRunner = 0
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
    var enemiesLeft: Int { queueShambler + queueRunner + enemies.count }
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
    func towerDamage(_ b: Building) -> Double { balance.tower.damage * (b.level > 1 ? balance.towerUp.power : 1) }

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
        let hp = s.hp * (kind == .fence && card == .fence ? balance.cards.fenceHP : 1)
        buildings[slot] = Building(kind: kind, slot: slot, hp: hp, maxHP: hp)
        if kind == .tower { towerSlots.insert(slot) }
        events.append(.built(slot: slot))
        return true
    }

    @discardableResult
    func repair(_ slot: Int) -> Bool {
        guard canRepair(slot), var b = buildings[slot] else { return false }
        wood -= balance.repairWood
        b.hp = min(b.maxHP, b.hp + balance.repairHP)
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
        queueShambler = balance.waves[i].shambler
        queueRunner = balance.waves[i].runner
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
        fireTowers(dt)
        heroAttack(dt)
        for e in enemies where e.hp <= 0 { events.append(.enemyDown(enemy: e.id)) }
        enemies.removeAll { $0.hp <= 0 }
        if enemies.isEmpty && queueShambler + queueRunner == 0 { finish(index) }
    }

    private func finish(_ i: Int) {
        clearTimer = balance.clearPause
        heroWindup = 0
        set(.cleared(i))
        if balance.rewards.indices.contains(i), i < balance.waves.count - 1 {
            let r = balance.rewards[i]
            wood += r.wood
            scrap += r.scrap
            events.append(.reward(wood: r.wood, scrap: r.scrap))
        }
    }

    private func advance(_ i: Int) {
        if i == balance.waves.count - 1 {
            set(.won)
        } else if balance.waves.count > 2, i == balance.waves.count - 2 {
            set(.cards)
        } else {
            set(.rest(i + 1))
        }
    }

    private func moveHeroStep(_ dt: Double) {
        guard let t = heroTarget else { return }
        if heroPos.move(to: t, step: balance.hero.speed * dt) { heroTarget = nil }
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
        let left = queueShambler + queueRunner
        guard left > 0 else { return }
        spawnTimer -= dt
        guard spawnTimer <= 0 else { return }
        if waveInfo?.pair == true, left > 1 { add(lane: 0); add(lane: 1) } else { add(lane: nil) }
        spawnTimer = waveGap * Double.random(in: 0.6...1.4, using: &rng)
        if let g = waveInfo?.group, let r = waveInfo?.rest, spawned == g { spawnTimer += r }
    }

    private func add(lane fixed: Int?) {
        let isRunner = Int.random(in: 0..<(queueShambler + queueRunner), using: &rng) >= queueShambler
        if isRunner { queueRunner -= 1 } else { queueShambler -= 1 }
        let lane = fixed ?? Int.random(in: 0...1, using: &rng)
        spawned += 1
        let kind: EnemyKind = isRunner ? .runner : .shambler
        let hp = (isRunner ? balance.runner.hp : balance.shambler.hp) * hpScale
        events.append(.spawned(kind: kind, lane: lane))
        enemies.append(Enemy(id: nextID, kind: kind, lane: lane, pos: Vec(x: Self.laneX(lane), y: waveY), hp: hp, maxHP: hp))
        nextID += 1
    }

    private func moveEnemies(_ dt: Double) {
        for i in enemies.indices {
            var e = enemies[i]
            let s = e.kind == .runner ? balance.runner : balance.shambler
            e.cooldown -= dt
            let wasAttacking = e.attacking
            e.attacking = false
            let blocker = Self.slots.indices.first { k in
                guard let b = buildings[k], b.alive, Self.lane(of: k) == e.lane else { return false }
                let dy = Self.slots[k].y - e.pos.y
                return dy >= 0 && dy <= balance.reach
            }
            if let k = blocker, var b = buildings[k] {
                e.attacking = true
                if !wasAttacking { e.cooldown = max(e.cooldown, s.windup) }
                if e.cooldown <= 0 {
                    b.hp -= s.damage
                    e.cooldown = s.interval
                    events.append(.buildingHit(slot: k))
                    if b.hp <= 0 {
                        b.hp = 0
                        events.append(.buildingDown(slot: k))
                    }
                    buildings[k] = b
                }
            } else if e.pos.distance(to: Self.fire) <= balance.reach {
                e.attacking = true
                if !wasAttacking { e.cooldown = max(e.cooldown, s.windup) }
                if e.cooldown <= 0 {
                    fireHP -= s.damage
                    e.cooldown = s.interval
                    events.append(.fireHit)
                }
            } else {
                let goal = e.leg == 0 ? Vec(x: Self.laneX(e.lane), y: Self.bendY) : Self.fire
                if e.pos.move(to: goal, step: s.speed * dt) { e.leg = 1 }
            }
            enemies[i] = e
        }
    }

    private func fireTowers(_ dt: Double) {
        let rate = card == .tower ? balance.cards.towerRate : 1
        for k in buildings.indices {
            guard var b = buildings[k], b.kind == .tower, b.alive else { continue }
            b.cooldown -= dt
            if b.cooldown <= 0 {
                let from = Self.slots[k]
                let target = enemies.indices
                    .filter { enemies[$0].hp > 0 && enemies[$0].pos.distance(to: from) <= balance.tower.range }
                    .max { enemies[$0].pos.y < enemies[$1].pos.y }
                if let t = target {
                    let damage = towerDamage(b)
                    enemies[t].hp -= damage
                    b.cooldown = balance.tower.interval / rate
                    events.append(.towerShot(slot: k, enemy: enemies[t].id, at: enemies[t].pos))
                    events.append(.enemyHit(enemy: enemies[t].id, damage: Int(damage)))
                }
            }
            buildings[k] = b
        }
    }

    /// Lấy đà rồi mới trúng: đòn được tính khi gậy quất tới.
    private func heroAttack(_ dt: Double) {
        heroCooldown -= dt
        if heroWindup > 0 {
            heroWindup -= dt
            guard heroWindup <= 0, let t = heroTargetIndex(balance.hero.range * 1.2) else { return }
            let damage = balance.hero.damage * (card == .hero ? balance.cards.heroDamage : 1)
            enemies[t].hp -= damage
            events.append(.heroHit(enemy: enemies[t].id, at: enemies[t].pos))
            events.append(.enemyHit(enemy: enemies[t].id, damage: Int(damage)))
            return
        }
        guard heroCooldown <= 0, let t = heroTargetIndex(balance.hero.range) else { return }
        heroCooldown = balance.hero.interval
        heroWindup = balance.hero.windup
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
