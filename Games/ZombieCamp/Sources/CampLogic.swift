import Foundation

// Trại lâu dài: công trình có cấp, người sống sót, sản xuất cả khi tắt máy, 20 ải, việc hằng ngày.
// Thuần Swift, không import giao diện, để kiểm thử và mô phỏng nhiều ngày trên Linux (Tests/main.swift, Tests/camp).

enum Place: String, CaseIterable, Codable {
    case fire, wood, iron, kitchen, tent, shop
    /// Nơi cần người làm và sinh ra đồ.
    static let work: [Place] = [.wood, .iron, .kitchen]
}

struct Goods: Codable, Equatable {
    var wood = 0, iron = 0, food = 0
    static func + (a: Goods, b: Goods) -> Goods { Goods(wood: a.wood + b.wood, iron: a.iron + b.iron, food: a.food + b.food) }
    func times(_ k: Double) -> Goods { Goods(wood: Int((Double(wood) * k).rounded()), iron: Int((Double(iron) * k).rounded()), food: Int((Double(food) * k).rounded())) }
    func covers(_ c: Goods) -> Bool { wood >= c.wood && iron >= c.iron && food >= c.food }
    var isEmpty: Bool { wood == 0 && iron == 0 && food == 0 }
}

struct CampConfig: Codable {
    struct Stage: Codable { var waves: [Balance.Wave] }
    struct Gift: Codable { var wood, iron, food, people: Int }
    var maxLevel: Int
    /// Giá nâng cấp 1 lên 2 của từng nơi; mỗi cấp sau nhân `costGrowth`.
    var baseCost: [String: Goods]
    var costGrowth: Double
    var baseSeconds, timeGrowth: Double
    /// Lửa trại phải đạt cấp này thì nơi đó mới dựng được (dựng xong là cấp 1, miễn phí).
    var opensAt: [String: Int]
    /// Sản lượng mỗi giờ theo cấp, khi đủ người.
    var perHour: [String: [Double]]
    /// Số người làm tối đa theo cấp.
    var crew: [Int]
    var beds: [Int]
    var shopBonus: [Double]
    var offlineHours: Double
    /// Mỗi người ăn bao nhiêu mỗi giờ, khi đã có Bếp.
    var eatPerHour: Double
    var moodDrop, moodRise: Double
    /// Người hợp việc làm nhanh hơn chừng này; thiếu người thì sản lượng giảm tối đa chừng `shortCrew`
    /// (không giảm nhiều hơn, để nâng cấp không bao giờ làm sản lượng tụt).
    var skillBonus, shortCrew: Double
    var start: Goods
    var startPeople: Int
    var stages: [Stage]
    var hpPerStage, damagePerStage: Double
    /// Cấp Lửa trại để vào từng chương (mỗi chương 5 ải).
    var chapterFire: [Int]
    var stageReward, stageRewardStep: Goods
    var replayShare, threeStarShare: Double
    /// Thắng các ải này lần đầu thì có thêm một người xin vào trại.
    var peopleStages: [Int]
    var xpBase, xpStep: Int
    var heroXP: [Int]
    var heroStep: Double
    /// Mỗi cấp Lửa trại thêm chừng này máu lửa trong trận.
    var fireStep: Double
    var gifts: [Gift]
    var dailyReward: Goods
    var dailyBonus: Goods
}

struct Person: Codable, Equatable {
    var id: Int
    /// Mười hai người theo thứ tự vào trại: Anton, Nina, Karim, Theo, Sina, Ama, Asha, Arun, Idris, Ewa, Rosa, Mila.
    var look: Int { id % 12 }
    var job: Place?
    var skill: Place? { [.wood, .iron, .kitchen, nil, .wood, .iron, nil, .wood, .kitchen, .iron, .kitchen, .iron][look] }
}

struct Upgrading: Codable, Equatable {
    var place: Place
    var start, end: Double
}

enum DailyTask: Int, CaseIterable, Codable { case harvest, win, upgrade }

struct CampState: Codable {
    var version = 1
    var goods = Goods()
    var levels: [String: Int] = [:]
    /// Đồ đã làm ra, đang chờ gom.
    var store: [String: Double] = [:]
    var people: [Person] = []
    /// Người đang chờ vì hết chỗ ngủ.
    var waiting = 0
    var upgrading: Upgrading?
    var last = 0.0
    var mood = 80.0
    var stars: [Int] = []
    var losses: [Int] = []
    var xp = 0
    var day = ""
    var done: [Int] = []
    var claimed: [Int] = []
    var bonusClaimed = false
    var gifts = 0
    var giftDay = ""
    var foodDebt = 0.0
    /// Bác Anton đi trinh sát: ngày đã đi, lúc về, số chuyến đã xong, ải đang giấu rương.
    var scoutDay: String?
    var scoutEnd: Double?
    var scouts: Int?
    var mystery: Int?
    // Bản 0.7, xem QuestLogic.swift. Để tùy chọn cho bản lưu cũ vẫn đọc được.
    var bookChapter: Int?
    var bookDone: Int?
    var builtTower: Bool?
    var builtFence: Bool?
    var board: [BoardTask]?
    var boardDone: Int?
    var boardAt: Double?
    var boardNext: Int?
    var talk: Talk?
    var talkAt: Double?
    var hearts: [String: Int]?
    var radioHeard: Int?
    /// Bản 0.8, xem NightLogic.swift.
    var night: NightSave?
}

/// Những gì xảy ra trong lúc vắng mặt.
struct AwayReport: Equatable {
    var hours = 0.0
    var made = Goods()
    var finished: Place?
    var level = 0
}

final class Camp {
    let config: CampConfig
    let base: Balance
    /// Chỉ các tệp luật được đổi trực tiếp; giao diện gọi qua lệnh.
    var state: CampState

    init(config: CampConfig, balance: Balance, state: CampState?, now: Double) {
        self.config = config
        base = balance
        if let s = state {
            self.state = s
        } else {
            var s = CampState()
            s.goods = config.start
            s.levels = [Place.fire.rawValue: 1, Place.wood.rawValue: 1, Place.tent.rawValue: 1]
            s.people = (0..<config.startPeople).map { Person(id: $0, job: nil) }
            s.last = now
            self.state = s
        }
        while self.state.stars.count < config.stages.count { self.state.stars.append(0) }
        while self.state.losses.count < config.stages.count { self.state.losses.append(0) }
    }

    // MARK: - Thông tin

    func level(_ p: Place) -> Int { state.levels[p.rawValue] ?? 0 }
    var beds: Int { config.beds[max(0, level(.tent) - 1)] }
    func crewMax(_ p: Place) -> Int { level(p) == 0 ? 0 : config.crew[level(p) - 1] }
    func crew(_ p: Place) -> [Person] { state.people.filter { $0.job == p } }
    var idle: [Person] { state.people.filter { $0.job == nil } }
    func stored(_ p: Place) -> Int { Int((state.store[p.rawValue] ?? 0) + 1e-6) }
    var moodFactor: Double { state.mood < 30 ? 0.75 : state.mood < 70 ? 0.9 : 1 }

    /// Sản lượng mỗi giờ hiện tại, tính cả người làm, người hợp việc và tinh thần.
    func rate(_ p: Place) -> Double { rate(p, level: level(p)) }
    func rate(_ p: Place, level l: Int) -> Double {
        guard l > 0, let table = config.perHour[p.rawValue] else { return 0 }
let cap = config.crew[l - 1], men = crew(p).prefix(cap)
        guard !men.isEmpty else { return 0 }
        let n = Double(men.count), skilled = Double(men.filter { $0.skill == p }.count)
        let share = 1 - config.shortCrew * (Double(cap) - n) / Double(cap)
        return table[l - 1] * share * (1 + config.skillBonus * skilled / n) * moodFactor
    }
    func storeCap(_ p: Place) -> Double { rate(p) * config.offlineHours }

    func cost(_ p: Place) -> Goods {
        let l = level(p)
        guard l > 0, let c = config.baseCost[p.rawValue] else { return Goods() }
        let k = pow(config.costGrowth, Double(l - 1))
        return Goods(wood: Int((Double(c.wood) * k).rounded(.up)), iron: Int((Double(c.iron) * k).rounded(.up)), food: Int((Double(c.food) * k).rounded(.up)))
    }
    func seconds(_ p: Place) -> Double { config.baseSeconds * pow(config.timeGrowth, Double(max(1, level(p)) - 1)) }

    enum Block: Equatable { case none, locked(Int), max, needFire(Int), busy, poor(Goods) }
    /// Vì sao chưa nâng được; `.none` là nâng được.
    func block(_ p: Place) -> Block {
        let l = level(p)
        if l == 0 { let n = config.opensAt[p.rawValue] ?? 1; return level(.fire) >= n ? .none : .locked(n) }
        if l >= config.maxLevel { return .max }
        if p != .fire, l >= level(.fire) { return .needFire(l + 1) }
        if state.upgrading != nil { return .busy }
        let c = cost(p)
        if !state.goods.covers(c) {
            return .poor(Goods(wood: max(0, c.wood - state.goods.wood), iron: max(0, c.iron - state.goods.iron), food: max(0, c.food - state.goods.food)))
        }
        return .none
    }

    // MARK: - Thời gian trôi

    /// Đưa trại tới thời điểm `now`. Vắng mặt bao lâu cũng chỉ tính tối đa `offlineHours` giờ làm và ăn; nâng cấp thì chạy hết.
    @discardableResult
    func advance(to now: Double) -> AwayReport {
        var report = AwayReport()
        let gone = now - state.last
        guard gone > 0 else {
            // Đồng hồ bị chỉnh lùi: không cộng gì, bắt đầu tính lại từ bây giờ
            if gone < -60 {
                if var u = state.upgrading { u.start += gone; u.end += gone; state.upgrading = u }
                if let e = state.scoutEnd { state.scoutEnd = e + gone }
                if let e = state.boardAt { state.boardAt = e + gone }
                if let e = state.talkAt { state.talkAt = e + gone }
                state.last = now
            }
            return report
        }
        report.hours = gone / 3600
        let before = Place.work.map { state.store[$0.rawValue] ?? 0 }
        let active = min(gone, config.offlineHours * 3600)
        var t = 0.0
        while t < active {
            var dt = min(600, active - t)
            if let u = state.upgrading {
                let left = u.end - (state.last + t)
                if left <= 0 { finish(u, &report); continue }
                dt = min(dt, left)
            }
            work(dt)
            t += dt
        }
        if let u = state.upgrading, u.end <= now + 1e-6 { finish(u, &report) }
        state.last = now
        fillBoard(now)
        tickTalk(now)
        let after = Place.work.map { state.store[$0.rawValue] ?? 0 }
        report.made = Goods(wood: Int(after[0]) - Int(before[0]), iron: Int(after[1]) - Int(before[1]), food: max(0, Int(after[2]) - Int(before[2])))
        return report
    }

    private func finish(_ u: Upgrading, _ report: inout AwayReport) {
        state.levels[u.place.rawValue] = level(u.place) + 1
        state.upgrading = nil
        report.finished = u.place
        report.level = level(u.place)
        if u.place == .tent { settle() }
    }

    private func work(_ dt: Double) {
        let h = dt / 3600
        for p in Place.work {
            let cap = storeCap(p), now = state.store[p.rawValue] ?? 0
            if now < cap { state.store[p.rawValue] = min(cap, now + rate(p) * h) }
        }
        guard level(.kitchen) > 0 else { return }
        // Ăn từ kho trước, thiếu thì lấy nồi đang nấu
        state.foodDebt += Double(state.people.count) * config.eatPerHour * h
        let bite = Int(state.foodDebt)
        var short = false
        if bite > 0 {
            state.foodDebt -= Double(bite)
            let a = min(bite, state.goods.food)
            state.goods.food -= a
            let pot = state.store[Place.kitchen.rawValue] ?? 0, b = min(Double(bite - a), pot)
            state.store[Place.kitchen.rawValue] = pot - b
            short = Double(bite - a) - b > 0.5
        }
        let hungry = short || (state.goods.food == 0 && stored(.kitchen) == 0)
        state.mood = min(100, max(0, state.mood + (hungry ? -config.moodDrop : config.moodRise) * h / 24))
    }

    // MARK: - Lệnh của người chơi

    /// Gom đồ ở một nơi, trả về số đã gom.
    @discardableResult
    func harvest(_ p: Place) -> Int {
        let n = stored(p)
        guard n > 0 else { return 0 }
        state.store[p.rawValue] = (state.store[p.rawValue] ?? 0) - Double(n)
        switch p {
        case .wood: state.goods.wood += n
        case .iron: state.goods.iron += n
        default: state.goods.food += n
        }
        mark(.harvest)
        return n
    }

    /// Dựng nơi mới (miễn phí, có ngay) hoặc bắt đầu nâng cấp.
    @discardableResult
    func upgrade(_ p: Place, now: Double) -> Bool {
        guard block(p) == .none else { return false }
        if level(p) == 0 {
            state.levels[p.rawValue] = 1
            if Place.work.contains(p), let free = idle.first(where: { $0.skill == p }) ?? idle.first { assign(free.id, to: p) }
            mark(.upgrade)
            return true
        }
        let c = cost(p)
        state.goods.wood -= c.wood
        state.goods.iron -= c.iron
        state.goods.food -= c.food
        state.upgrading = Upgrading(place: p, start: now, end: now + seconds(p))
        mark(.upgrade)
        return true
    }

    @discardableResult
    func assign(_ id: Int, to p: Place?) -> Bool {
        guard let i = state.people.firstIndex(where: { $0.id == id }) else { return false }
        if let p = p { guard Place.work.contains(p), crew(p).count < crewMax(p), state.people[i].job != p else { return false } }
        state.people[i].job = p
        return true
    }

    func newcomer() { state.waiting += 1; settle() }
    /// Có giường trống thì người đang chờ được vào.
    private func settle() {
        while state.waiting > 0, state.people.count < beds {
            state.waiting -= 1
            let p = Person(id: (state.people.map { $0.id }.max() ?? -1) + 1, job: nil)
            state.people.append(p)
            if let open = Place.work.first(where: { $0 == p.skill && crew($0).count < crewMax($0) }) ?? Place.work.first(where: { crew($0).count < crewMax($0) }) { assign(p.id, to: open) }
        }
    }

    // MARK: - Nhân vật và ải

    var heroLevel: Int { 1 + config.heroXP.filter { state.xp >= $0 }.count }
    /// (đã có, cần) trong cấp hiện tại; nil khi đã tối đa.
    var heroProgress: (Int, Int)? {
        let l = heroLevel
        guard l <= config.heroXP.count else { return nil }
        let from = l == 1 ? 0 : config.heroXP[l - 2]
        return (state.xp - from, config.heroXP[l - 1] - from)
    }
    /// Ải cao nhất đã mở theo thứ tự (chưa xét cấp Lửa trại), từ 0.
    var frontier: Int { state.stars.firstIndex(of: 0) ?? config.stages.count - 1 }
    var finishedAll: Bool { !state.stars.contains(0) }
    func fireNeeded(_ stage: Int) -> Int { config.chapterFire[min(config.chapterFire.count - 1, stage / 5)] }
    func canPlay(_ stage: Int) -> Bool { stage <= frontier && level(.fire) >= fireNeeded(stage) }

    /// Số liệu trận của một ải: zombie mạnh dần, công trình và nhân vật mạnh theo trại.
    func battle(_ stage: Int) -> Balance {
        var b = base
        let n = Double(stage), hp = 1 + config.hpPerStage * n, dmg = 1 + config.damagePerStage * n
        b.waves = config.stages[stage].waves
        b.shambler.hp *= hp
        b.runner.hp *= hp
        b.shambler.damage *= dmg
        b.runner.damage *= dmg
        let fire = 1 + config.fireStep * Double(level(.fire) - 1)
        b.fireHP = (b.fireHP * fire).rounded()
        b.starHP = (b.starHP * fire).rounded()
        let shop = 1 + (level(.shop) > 0 ? config.shopBonus[level(.shop) - 1] : 0)
        b.tower.damage *= shop
        b.fence.hp *= shop
        b.hero.damage *= 1 + config.heroStep * Double(heroLevel - 1)
        return b
    }

    func reward(_ stage: Int) -> Goods {
        let s = config.stageRewardStep, k = Double(stage)
        return config.stageReward + s.times(k)
    }

    struct WinReport: Equatable { var goods = Goods(); var xp = 0; var newStars = false; var person = false; var heroUp = false; var first = false }
    func won(_ stage: Int, stars: Int) -> WinReport {
        var r = WinReport()
        let old = state.stars[stage], before = heroLevel
        r.first = old == 0
        r.goods = reward(stage).times(r.first ? 1 : config.replayShare)
        if old < 3, stars == 3 { r.goods = r.goods + reward(stage).times(config.threeStarShare) }
        r.xp = Int(Double(config.xpBase + config.xpStep * stage) * (r.first ? 1 : config.replayShare))
        r.newStars = stars > old
        state.stars[stage] = max(old, stars)
        state.losses[stage] = 0
        state.goods = state.goods + r.goods
        state.xp += r.xp
        if r.first, config.peopleStages.contains(stage + 1) { newcomer(); r.person = true }
        r.heroUp = heroLevel > before
        mark(.win)
        return r
    }
    func lost(_ stage: Int) { state.losses[stage] += 1 }

    // MARK: - Hằng ngày

    /// Gọi khi mở app hoặc sang ngày mới. `day` dạng yyyy-MM-dd theo giờ của máy.
    func openDay(_ day: String) {
        guard state.day != day else { return }
        state.day = day
        state.done = []
        state.claimed = []
        state.bonusClaimed = false
    }
    private func mark(_ t: DailyTask) { if !state.done.contains(t.rawValue) { state.done.append(t.rawValue) } }
    func isDone(_ t: DailyTask) -> Bool { state.done.contains(t.rawValue) }
    func isClaimed(_ t: DailyTask) -> Bool { state.claimed.contains(t.rawValue) }
    /// Quà lớn dần theo cấp Lửa trại để không thành vô nghĩa về sau.
    var dailyScale: Double { Double(level(.fire)) }
    var dailyGoods: Goods { config.dailyReward.times(dailyScale) }
    var bonusGoods: Goods { config.dailyBonus.times(dailyScale) }
    @discardableResult
    func claim(_ t: DailyTask) -> Bool {
        guard isDone(t), !isClaimed(t) else { return false }
        state.claimed.append(t.rawValue)
        state.goods = state.goods + dailyGoods
        return true
    }
    var bonusReady: Bool { state.claimed.count == DailyTask.allCases.count && !state.bonusClaimed }
    @discardableResult
    func claimBonus() -> Bool {
        guard bonusReady else { return false }
        state.bonusClaimed = true
        state.goods = state.goods + bonusGoods
        return true
    }

    /// Quà ngày thứ mấy trong bảng 7 ngày, tính theo số ngày đã mở app, không cần liên tiếp.
    var giftIndex: Int { state.gifts % config.gifts.count }
    var giftReady: Bool { !state.day.isEmpty && state.giftDay != state.day }
    /// Tuần đầu có người vào trại; từ tuần sau thay bằng đồ.
    func gift(_ i: Int, week: Int) -> (goods: Goods, people: Int) {
        let g = config.gifts[i]
        var goods = Goods(wood: g.wood, iron: g.iron, food: g.food).times(week == 0 ? 1 : dailyScale)
        if week > 0, g.people > 0 { goods = bonusGoods.times(2) }
        return (goods, week == 0 ? g.people : 0)
    }
    @discardableResult
    func claimGift() -> Bool {
        guard giftReady else { return false }
        let g = gift(giftIndex, week: state.gifts / config.gifts.count)
        state.goods = state.goods + g.goods
        for _ in 0..<g.people { newcomer() }
        state.gifts += 1
        state.giftDay = state.day
        return true
    }

    // MARK: - Bác Anton đi trinh sát (mỗi ngày một chuyến, không thất bại, về trễ vẫn nhận đủ)

    static let scoutHours = 8.0
    var scoutAway: Bool { state.scoutEnd != nil }
    var canScout: Bool { state.scoutEnd == nil && !state.day.isEmpty && state.scoutDay != state.day }
    func scoutBack(_ now: Double) -> Bool { state.scoutEnd.map { now >= $0 } ?? false }

    @discardableResult
    func sendScout(now: Double) -> Bool {
        guard canScout else { return false }
        state.scoutDay = state.day
        state.scoutEnd = now + Self.scoutHours * 3600
        return true
    }

    struct ScoutReport: Equatable { var goods = Goods(); var clue = false; var first = false }
    /// Mảnh bản đồ chỉ tới rương giấu ở ải chưa qua gần nhất.
    func claimScout(now: Double) -> ScoutReport? {
        guard scoutBack(now) else { return nil }
        state.scoutEnd = nil
        let n = state.scouts ?? 0
        state.scouts = n + 1
        var r = ScoutReport(goods: Goods(wood: 40, iron: 20, food: 20).times(n == 0 ? 1 : 1 + 0.5 * Double(level(.fire) - 1)), first: n == 0)
        if state.mystery == nil, !finishedAll { state.mystery = frontier; r.clue = true }
        state.goods = state.goods + r.goods
        return r
    }

    var chestGoods: Goods { Goods(wood: 60, iron: 30, food: 30).times(dailyScale) }
    var chestReady: Bool { state.mystery.map { state.stars[$0] > 0 } ?? false }
    @discardableResult
    func openChest() -> Bool {
        guard chestReady else { return false }
        state.goods = state.goods + chestGoods
        state.mystery = nil
        return true
    }

    // MARK: - Đêm đầu tiên

    /// Trận mở đầu: không tính vào 20 ải, không thua được, dựng đúng một Tháp.
    func prologue() -> Balance {
        var b = base
        b.pickups = []
        b.startWood = b.tower.wood
        b.startScrap = b.tower.scrap
        b.rewards = []
        b.waves = [Balance.Wave(shambler: 3, runner: 0, gap: 1.5, spawnY: 430), Balance.Wave(shambler: 3, runner: 1, gap: 1.5, spawnY: 215)]
        b.shambler.hp = 42
        b.runner.hp = 38
        b.clearPause = 1.1
        b.safe = true
        b.onlySlots = [2, 3]
        return b
    }

    // MARK: - Mục tiêu gần nhất

    enum Goal: Equatable { case build(Place), upgrade(Place), fireFor(Int), stage(Int), assign, gather(Place), wait(Place), done }
    /// Luôn có một việc nên làm tiếp.
    var goal: Goal {
        if let p = Place.allCases.first(where: { level($0) == 0 && block($0) == .none }) { return .build(p) }
        if !idle.isEmpty, Place.work.contains(where: { crew($0).count < crewMax($0) }) { return .assign }
        if state.upgrading == nil, block(.fire) == .none { return .upgrade(.fire) }
        if canPlay(frontier), !finishedAll, state.losses[frontier] < 2 { return .stage(frontier) }
        if state.upgrading == nil {
            let order: [Place] = [.shop, .wood, .iron, .kitchen, .tent]
            if let p = order.first(where: { level($0) > 0 && block($0) == .none }) { return .upgrade(p) }
        }
        if let p = Place.work.first(where: { stored($0) >= 5 }) { return .gather(p) }
        if canPlay(frontier), !finishedAll { return .stage(frontier) }
        if !finishedAll, level(.fire) < fireNeeded(frontier) { return .fireFor(fireNeeded(frontier)) }
        if let u = state.upgrading { return .wait(u.place) }
        return finishedAll && level(.fire) >= config.maxLevel ? .done : .fireFor(min(config.maxLevel, level(.fire) + 1))
    }

    /// Chỉ dùng khi chụp ảnh và kiểm thử.
    func edit(_ f: (inout CampState) -> Void) { f(&state) }
}
