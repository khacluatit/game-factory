import Foundation

// Mô phỏng nhiều ngày: người chơi AI vừa quản lý trại vừa đánh ải bằng luật thật.
// swiftc -O Sources/GameLogic.swift Sources/CampLogic.swift Sources/QuestLogic.swift Tests/camp/main.swift -o c && ./c Resources/balance.json Resources/camp.json
func load<T: Decodable>(_ i: Int) throws -> T { try JSONDecoder().decode(T.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[i]))) }
let balance: Balance = try load(1)
var config: CampConfig = try load(2)

struct Player { var name: String; var react, err, idle: Double; var hours: [Double]; var tries: Int; var minutes: Double }
let players = [
    Player(name: "Moi choi, 2 lan/ngay", react: 2.8, err: 25, idle: 0.2, hours: [12, 21], tries: 3, minutes: 6),
    Player(name: "Giai tri, 3 lan/ngay", react: 1.8, err: 15, idle: 0.1, hours: [8, 13, 21], tries: 3, minutes: 8),
    Player(name: "Cham, 5 lan/ngay", react: 1.0, err: 10, idle: 0.03, hours: [7, 12, 17, 20, 23], tries: 5, minutes: 12),
    Player(name: "Cay, 7 lan/ngay", react: 0.3, err: 4, idle: 0, hours: [7, 10, 13, 16, 19, 21, 23], tries: 10, minutes: 25),
]

func fight(_ b: Balance, _ p: Player, seed: UInt64, losses: Int, oneTower: Bool, camp: Camp? = nil) -> Int {
    let g = GameLogic(balance: b, seed: seed, losses: losses)
    if let c = camp { g.apply(c.treeMods); g.setAlly(c.nightAlly.map { AllyBook.make($0.look, bond: c.bond($0)) }) }
    var r = SeededRandom(seed: seed &* 7919 &+ 13)
    g.collectAllNow()
    let plan: [BuildKind?] = oneTower ? [.fence, .fence, .tower, nil] : [nil, nil, .tower, .tower]
    for (i, k) in plan.enumerated() { if let k = k { _ = g.build(k, at: i) } }
    g.moveHero(to: Vec(x: 195, y: 560))
    for _ in 0..<60 { g.step(0.05) }
    g.startWave()
    var timer = 0.0
    for _ in 0..<30_000 {
        switch g.phase {
        case .won: return g.stars
        case .lost, .prep: return 0
        case .cards: g.choose(oneTower ? .fence : .tower)
        case .rest:
            for s in 0..<4 { if let x = g.buildings[s], x.alive, x.hp < x.maxHP * 0.5 { _ = g.repair(s) } }
            for s in [2, 3, 0, 1] where g.canBuild(at: s) {
                let tower = s >= 2 && g.canAfford(.tower) && (!oneTower || g.towerSlots == [s])
                _ = g.build(tower ? .tower : .fence, at: s)
            }
            for s in [2, 3, 0, 1] { _ = g.upgrade(s) }
            g.startWave()
        default:
            timer -= 0.05
            if timer <= 0 {
                timer = p.react * Double.random(in: 0.6...1.4, using: &r)
                if g.enemies.count > 3 { _ = g.useSkill() }
                if Double.random(in: 0..<1, using: &r) >= p.idle, let e = g.mostDangerous {
                    let q = Vec(x: e.pos.x + Double.random(in: -p.err...p.err, using: &r), y: e.pos.y + Double.random(in: -p.err...p.err, using: &r))
                    g.moveHero(to: q.distance(to: e.pos) < 46 ? Vec(x: e.pos.x + (g.heroPos.x < e.pos.x ? -48 : 48), y: e.pos.y + 4) : q)
                }
            }
            g.step(0.05)
        }
        _ = g.drainEvents()
    }
    return 0
}

/// Một việc trên bảng trinh sát: đánh một đợt, xem có đạt không.
func errand(_ b: Balance, _ kind: BoardTask.Kind, _ p: Player, seed: UInt64) -> Bool { errandTime(b, kind, p, seed: seed).0 }
func errandTime(_ b: Balance, _ kind: BoardTask.Kind, _ p: Player, seed: UInt64) -> (Bool, Double) {
    let g = GameLogic(balance: b, seed: seed)
    var r = SeededRandom(seed: seed &* 7919 &+ 13), timer = 0.0, t = 0.0
    BoardTask.setUp(g, kind)
    if g.phase == .prep { _ = g.build(.tower, at: 2); _ = g.build(.fence, at: 1); _ = g.build(.tower, at: 3); _ = g.build(.fence, at: 0); g.startWave() }
    while t < 200 {
        if g.phase == .won { return (BoardTask.ok(g, kind), t) }
        if case .lost = g.phase { return (false, t) }
        timer -= 0.05
        if timer <= 0 {
            timer = p.react * Double.random(in: 0.6...1.4, using: &r)
            if let q = g.pickups.first(where: { !$0.taken }), b.loot == true, (g.mostDangerous?.pos.y ?? 0) < 430 { g.moveHero(to: q.pos) }
            else if let e = g.mostDangerous { g.moveHero(to: Vec(x: e.pos.x + (g.heroPos.x < e.pos.x ? -48 : 48) + Double.random(in: -p.err...p.err, using: &r), y: e.pos.y + 4)) }
            else if let q = g.pickups.first(where: { !$0.taken }), b.loot == true { g.moveHero(to: q.pos) }
        }
        g.step(0.05); t += 0.05
        _ = g.drainEvents()
    }
    return (false, t)
}

struct Log { var nights = 0, tree: [Int] = [], tier: [Int] = []; var fire: [Int] = [], stage: [Int] = [], hero: [Int] = [], people: [Int] = [], stars: [Int] = []; var idleSessions = 0, sessions = 0, upgrades = 0, battles = 0, wins = 0; var chapters: [Int] = [], boardPlayed = 0, boardOK = 0; var endGoods = Goods(); var mood = 0.0; var firstUp = 0 }

/// Một lượt Gác đêm trong ngày của người chơi; trả về số giây đã chơi.
func watch(_ c: Camp, _ p: Player, seed: UInt64) -> Double {
    c.edit { var n = $0.night ?? NightSave(); n.ally = $0.people[Int(seed % UInt64($0.people.count))].id; n.pick = max(1, n.tier - Int(seed % 2)); $0.night = n }
    let run = c.startNight(law: c.law(Int(seed % 7)), seed: seed), g = run.game
    var t = 0.0, timer = 0.0, r = SeededRandom(seed: seed)
    func ready() {
        for s in 0..<4 { if let x = g.buildings[s], x.alive, x.hp < x.maxHP * 0.6 { _ = g.repair(s) } }
        for s in [2, 3, 0, 1] where g.canBuild(at: s) { _ = g.build(s >= 2 && g.canAfford(.tower) ? .tower : .fence, at: s) }
        for s in [2, 3, 0, 1] { _ = g.upgrade(s) }
        g.startWave()
    }
    ready()
    loop: while t < 900 {
        switch g.phase {
        case .won, .lost: break loop
        case .draft: run.deal(); t += 5; run.pick(run.offer.max { (run.cards[$0] ?? 0) + (run.hint($0) == nil ? 0 : 1) < (run.cards[$1] ?? 0) + (run.hint($1) == nil ? 0 : 1) }!)
        case .rest: t += 3; ready()
        default:
            timer -= 0.05
            if timer <= 0 {
                timer = p.react * Double.random(in: 0.6...1.4, using: &r)
                if Double.random(in: 0..<1, using: &r) >= p.idle, let e = g.mostDangerous { g.moveHero(to: Vec(x: e.pos.x + (g.heroPos.x < e.pos.x ? -48 : 48), y: e.pos.y + 4)) }
                if g.enemies.count > 3 { _ = g.useSkill() }
            }
            g.step(0.05); t += 0.05; _ = g.drainEvents()
        }
    }
    c.finishNight(run)
    return t
}

func live(_ p: Player, days: Int, seed: UInt64) -> (Log, Camp) {
    var log = Log(), now = 0.0
    let c = Camp(config: config, balance: balance, state: nil, now: 0)
    var k = seed &* 1000
    func manage() -> Bool {
        var did = false
        for q in Place.work where c.harvest(q) > 0 { did = true }
        for t in DailyTask.allCases where c.claim(t) { did = true }
        if c.claimBonus() { did = true }
        for n in 1...24 where c.buyNode(n) { did = true }
        for a in Camp.Album.allCases where c.claimAlbum(a) != nil { did = true }
        while c.night.tree.count == 24, c.feedFlame() { did = true }
        if c.night.dish == nil, let d = Dish.allCases.filter({ c.canCook($0) }).randomElement() { c.cook(d) }
        while c.claimBook() != nil { did = true }
        if c.openChapter() != nil { did = true; log.chapters.append(Int(now / 86400) + 1) }
        if c.answerTalk() != nil { did = true }
        if c.claimScout(now: now) != nil { did = true }
        if c.state.stars[1] > 0, c.canScout { c.sendScout(now: now) }
        if c.state.board == nil, c.state.stars[1] > 0 { c.openBoard(now: now) }
        for q in Place.allCases where c.level(q) == 0 && c.upgrade(q, now: now) { did = true }
        for m in c.idle { for q in Place.work where m.job == nil && c.assign(m.id, to: q) { did = true; break } }
        if c.state.upgrading == nil {
            for q in [Place.fire, .shop, .wood, .iron, .tent, .kitchen] where c.level(q) > 0 && c.block(q) == .none {
                if c.upgrade(q, now: now) { log.upgrades += 1; did = true; break }
            }
        }
        return did
    }
    for d in 0..<days {
        for h in p.hours {
            now = max(now, Double(d) * 86400 + h * 3600)
            c.openDay("d\(d)")
            c.advance(to: now)
            log.sessions += 1
            var useful = c.claimGift()
            if manage() { useful = true }
            var left = p.minutes * 60, fights = 0, miss = 0
            var nights = 0
            while left > 0 {
                // Kẹt ải thì gác đêm lấy Than hồng
                if c.nightOpen, left > 240, nights < 4, miss > 0 || !c.canPlay(c.frontier) || nights == 0 {
                    k += 1; nights += 1; log.nights += 1
                    let s = watch(c, p, seed: k)
                    now += s; left -= s; useful = true; miss = 0
                    if manage() { useful = true }
                    continue
                }
                // Việc trên bảng trinh sát, xen giữa các ải
                if fights >= p.tries || fights % 2 == 1, let t = c.state.board?.first {
                    k += 1
                    fights += 1
                    log.boardPlayed += 1
                    if errand(c.boardBattle(t), t.kind, p, seed: k) { c.finishBoard(t.id); log.boardOK += 1; useful = true }
                    now += 45; left -= 45
                } else if fights < p.tries {
                    // Ải mới trước; chưa vào được thì đánh lại ải chưa đủ 3 sao, rồi ải cao nhất để kiếm đồ
                    let f = c.frontier
                    let top = max(0, f - (c.finishedAll ? 0 : 1)), new = c.canPlay(f) && !c.finishedAll
                    let star = miss < 2 && !new ? c.state.stars.firstIndex { $0 > 0 && $0 < 3 } : nil
                    let s = new && miss < 3 ? f : star ?? top
                    k += 1
                    let got = fight(c.battle(s), p, seed: k, losses: c.state.losses[s], oneTower: star != nil, camp: c)
                    log.battles += 1
                    if got > 0 { log.wins += 1; let w = c.won(s, stars: got); if w.first || w.newStars { useful = true } } else { c.lost(s); miss += 1 }
                    fights += 1
                    now += 100; left -= 100
                } else { now += 30; left -= 30 }
                c.advance(to: now)
                if manage() { useful = true }
            }
            if !useful { log.idleSessions += 1 }
        }
        log.tree.append(c.night.tree.count + c.flame); log.tier.append(c.night.tier); log.fire.append(c.level(.fire)); log.stage.append(c.state.stars.filter { $0 > 0 }.count); log.hero.append(c.heroLevel); log.people.append(c.state.people.count); log.stars.append(c.state.stars.reduce(0, +))
    }
    log.endGoods = c.state.goods; log.mood = c.state.mood
    return (log, c)
}

// MARK: - Kiểm thử luật trại
var bad = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "  ok   \(name)" : "TEST SAI: \(name)"); if !ok { print("::error::TEST SAI: \(name)"); bad += 1 } }
do {
    let H = 3600.0
    func fresh() -> Camp { Camp(config: config, balance: balance, state: nil, now: 0) }
    let c = fresh()
    c.openDay("a")
    check(c.goal == .assign && c.assign(0, to: .wood) && !c.assign(1, to: .wood), "cấp 1 chỉ có một chỗ làm")
    c.advance(to: 4 * H)
    let four = c.stored(.wood)
    c.advance(to: 100 * H)
    check(four > 40 && c.stored(.wood) >= four * 2 - 1 && c.stored(.wood) <= four * 2 + 1, "vắng 96 giờ vẫn chỉ đầy 8 giờ: \(four), \(c.stored(.wood))")
    let w = c.state.goods.wood, n = c.stored(.wood)
    check(c.harvest(.wood) == n && c.state.goods.wood == w + n && c.stored(.wood) == 0 && c.isDone(.harvest), "gom đồ vào kho và tính việc hằng ngày")
    check(!c.upgrade(.wood, now: 100 * H) && c.block(.wood) == .needFire(2), "không vượt cấp Lửa trại")
    c.edit { $0.goods = Goods(wood: 9999, iron: 9999, food: 9999) }
    let cost = c.cost(.fire)
    check(c.upgrade(.fire, now: 100 * H) && c.state.goods.wood == 9999 - cost.wood && c.block(.tent) != .none, "trừ giá, chỉ một chỗ xây một lúc")
    c.advance(to: 100 * H + 9)
    check(c.level(.fire) == 1, "chưa đủ giờ thì chưa xong")
    let r = c.advance(to: 100 * H + 10.5)
    check(c.level(.fire) == 2 && r.finished == .fire && c.state.upgrading == nil, "đủ 10 giây thì lên cấp 2")
    check(c.block(.iron) == .none && c.upgrade(.iron, now: 101 * H) && c.level(.iron) == 1 && c.crew(.iron).count == 1, "dựng Bãi sắt miễn phí, có người vào làm")
    // Nâng cấp dài hơn 8 giờ vắng mặt vẫn xong
    c.edit { $0.upgrading = Upgrading(place: .fire, start: 101 * H, end: 120 * H); $0.last = 101 * H }
    check(c.advance(to: 130 * H).finished == .fire && c.level(.fire) == 3, "nâng cấp chạy hết dù vắng quá 8 giờ")
    // Chỉnh lùi đồng hồ không được lợi, không kẹt
    let before = c.state.goods, st = c.state.store
    c.advance(to: 50 * H)
    check(c.state.goods == before && c.state.store == st && c.state.last == 50 * H, "lùi đồng hồ không cộng gì")
    // Lưu và đọc lại
    let d = try JSONEncoder().encode(c.state), back = try JSONDecoder().decode(CampState.self, from: d)
    check(back.goods == c.state.goods && back.levels == c.state.levels && back.people == c.state.people && back.stars == c.state.stars, "lưu rồi đọc lại giống hệt")
    // Nâng cấp không bao giờ làm giảm sản lượng khi giữ nguyên số người
    var ok = true
    for q in Place.work { for l in 1..<config.maxLevel { for men in 1...config.crew[l - 1] {
        let k = fresh()
        k.edit { s in s.levels[q.rawValue] = l; s.people = (0..<men).map { Person(id: $0 * 12 + 3, job: q) }; s.mood = 100 }
        if k.rate(q, level: l + 1) < k.rate(q) - 0.001 { ok = false }
    } } }
    check(ok, "nâng cấp không làm giảm sản lượng")
    // Ải, sao, người mới, quà
    let g = fresh()
    check(g.canPlay(0) && !g.canPlay(1), "ải mở lần lượt")
    let a = g.won(0, stars: 2), b = g.won(0, stars: 3), e = g.won(0, stars: 1)
    check(a.first && !b.first && b.newStars && !e.newStars && g.state.stars[0] == 3 && a.goods.wood > e.goods.wood, "lần đầu thưởng nhiều, sao giữ mức cao nhất")
    check(g.won(1, stars: 1).person && g.state.people.count == 3, "thắng ải 2 có người mới")
    g.edit { $0.waiting = 2 }
    g.edit { $0.upgrading = Upgrading(place: .tent, start: 0, end: 5); $0.levels["fire"] = 2 }
    g.advance(to: 10)
    check(g.state.people.count == 4 && g.state.waiting == 1, "Lều lên cấp thì người chờ được vào")
    g.edit { s in for i in 0..<5 { s.stars[i] = 1 } }
    check(!g.canPlay(5) && g.fireNeeded(5) == 3, "chương 2 cần Lửa trại cấp 3")
    g.openDay("x")
    check(g.claimGift() && !g.claimGift(), "mỗi ngày một quà")
    g.openDay("y")
    check(g.giftIndex == 1 && g.claimGift(), "nghỉ ngày vẫn nhận tiếp quà kế")
    check(!g.claim(.win), "chưa làm thì chưa nhận")
    // Bác Tư đi trinh sát
    check(g.sendScout(now: 100) && !g.canScout && g.claimScout(now: 200) == nil, "đi rồi thì chưa về ngay")
    let back8 = 100 + Camp.scoutHours * 3600, front = g.frontier
    let sr = g.claimScout(now: back8 + 9e6)
    check(sr?.goods == Goods(wood: 40, iron: 20, food: 20) && sr?.clue == true && g.state.mystery == front, "về trễ vẫn nhận đủ, có mảnh bản đồ")
    check(!g.canScout && !g.openChest(), "mỗi ngày một chuyến; chưa qua ải thì chưa mở rương")
    g.edit { $0.stars[front] = 1 }
    check(g.openChest() && !g.openChest(), "qua ải thì mở rương một lần")
    g.openDay("z")
    check(g.canScout, "ngày mới đi tiếp")
    // Bản lưu 0.5 chưa có dữ liệu trinh sát vẫn đọc được
    var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(g.state)) as! [String: Any]
    for k in ["scoutDay", "scoutEnd", "scouts", "mystery"] { old[k] = nil }
    let o = try JSONDecoder().decode(CampState.self, from: JSONSerialization.data(withJSONObject: old))
    check(o.scoutEnd == nil && o.levels == g.state.levels, "đọc được bản lưu 0.5")
    // Đêm đầu tiên: không gom, không đánh cũng không thua
    let pro = GameLogic(balance: g.prologue(), seed: 3)
    pro.startWave()
    for _ in 0..<4000 { pro.step(0.05) }
    check(pro.phase == .wave(0) && pro.fireHP >= 1, "đêm đầu tiên không thua được")
    let pro2 = GameLogic(balance: g.prologue(), seed: 4)
    pro2.startWave()
    var t2 = 0.0, firstKill = 0.0
    while pro2.phase != .won, t2 < 200 {
        if case .rest = pro2.phase { check(!pro2.build(.tower, at: 0) && pro2.build(.tower, at: 2), "đêm đầu chỉ dựng ở ô sau"); pro2.startWave() }
        if let e = pro2.mostDangerous { pro2.moveHero(to: Vec(x: e.pos.x + 48, y: e.pos.y)) }
        pro2.step(0.05); t2 += 0.05
        for ev in pro2.drainEvents() { if case .enemyDown = ev, firstKill == 0 { firstKill = t2 } }
    }
    print("    dem dau tien: ha con dau sau \(Int(firstKill)) giay, xong sau \(Int(t2)) giay")
    check(pro2.phase == .won && firstKill < 13, "đêm đầu tiên: hạ con đầu dưới 13 giây")
    // Ải 1 có 2 đợt, không có thẻ
    let s1 = GameLogic(balance: fresh().battle(0), seed: 5)
    s1.collectAllNow(); _ = s1.build(.tower, at: 2); _ = s1.build(.tower, at: 3); s1.startWave()
    var cards = false, guardN = 0
    while s1.phase != .won, guardN < 20000 {
        guardN += 1
        if s1.phase == .cards { cards = true; break }
        if case .lost = s1.phase { break }
        if case .rest = s1.phase { s1.startWave() }
        if let e = s1.mostDangerous { s1.moveHero(to: Vec(x: e.pos.x + 48, y: e.pos.y)) }
        s1.step(0.05)
    }
    check(s1.phase == .won && !cards, "ải 1 xong sau 2 đợt, không chọn thẻ")
    let bank = fresh(); _ = bank.won(0, stars: 1)
    check(bank.block(.fire) == .none, "xong ải 1 là đủ đồ nâng Lửa trại cấp 2")
    // Sổ tay, bảng trinh sát, bong bóng chuyện
    let q = fresh()
    check(q.bookTask == .level(.fire, 1) && q.claimBook() != nil && q.bookTask == .night && !q.bookReady && q.claimBook() == nil, "Sổ tay đi từng việc")
    q.edit { $0.stars[0] = 1; $0.people[0].job = .wood; $0.builtTower = true }
    check(q.claimBook() != nil && q.claimBook() != nil && q.claimBook() != nil && q.bookTask == .level(.fire, 2), "việc đã làm từ trước thì được tính")
    q.edit { $0.levels = ["fire": 9, "wood": 9, "iron": 9, "kitchen": 9, "tent": 9, "shop": 9]; $0.stars = [Int](repeating: 3, count: 20); $0.builtFence = true; $0.scouts = 9; $0.boardDone = 99; $0.hearts = ["1": 40]; $0.xp = 9999; $0.people = (0..<12).map { Person(id: $0, job: nil) }; var n = NightSave(); n.best = 40; n.tree = Array(1...24); $0.night = n }
    var got = 0, chests = 0
    for _ in 0..<60 { if q.claimBook() != nil { got += 1 } else if q.openChapter() != nil { chests += 1 } }
    check(got == Camp.book.reduce(0) { $0 + $1.count } - 4 && chests == 4 && q.bookTask == nil && q.lanterns >= 4, "làm hết cả bốn chương sổ tay: \(got), \(chests)")
    let bd = fresh()
    bd.openBoard(now: 0)
    check(bd.state.board?.count == 5, "mở bảng có 5 việc")
    bd.advance(to: 6 * 3600 + 1)
    check(bd.state.board?.count == 10, "6 giờ thêm 5 việc")
    bd.advance(to: 60 * 3600)
    check(bd.state.board?.count == 15 && Set(bd.state.board!.map { $0.id }).count == 15, "vắng lâu vẫn giữ tối đa 15 việc, không mất việc cũ")
    let first = bd.state.board![0]
    let br = bd.finishBoard(first.id)
    check(br != nil && bd.finishBoard(first.id) == nil && bd.state.board?.count == 14 && bd.state.boardDone == 1, "xong việc nhận thưởng một lần")
    bd.advance(to: 60 * 3600 + 60)
    check(bd.state.board?.count == 14, "bảng vừa đầy thì đủ 6 giờ mới thêm")
    check(bd.state.talk != nil, "có người nhờ chuyện")
    let who = bd.state.talk!.person
    check(bd.answerTalk() != nil && bd.state.talk == nil && bd.heart(bd.state.people.first { $0.id == who }!) == 1, "trả lời thì thêm tim")
    bd.advance(to: 60 * 3600 + 120)
    check(bd.state.talk == nil, "chuyện kế phải chờ")
    var o7 = try JSONSerialization.jsonObject(with: JSONEncoder().encode(bd.state)) as! [String: Any]
    for k in ["bookChapter", "bookDone", "builtTower", "builtFence", "board", "boardDone", "boardAt", "boardNext", "talk", "talkAt", "hearts", "radioHeard"] { o7[k] = nil }
    check((try? JSONDecoder().decode(CampState.self, from: JSONSerialization.data(withJSONObject: o7))) != nil, "đọc được bản lưu 0.6")
    for s in 0..<20 { let m = g.battle(s); if m.waves.count != (s == 0 ? 2 : 3) || m.shambler.hp < balance.shambler.hp { ok = false } }
    check(ok, "20 ải đều đủ đợt")
}
if bad > 0 { exit(1) }

let marks = [1, 2, 3, 5, 7, 10, 14, 21, 30, 45]
func report(_ title: String, n: Int = 4, days: Int = 45) {
    print("== \(title)")
    for p in players {
        let l = (1...n).map { live(p, days: days, seed: UInt64($0)).0 }
        func avg(_ f: (Log) -> [Int]) -> String { marks.map { d in String(format: "%.0f", Double(l.map { f($0)[d - 1] }.reduce(0, +)) / Double(n)) }.joined(separator: "/") }
        let tot = { (f: (Log) -> Int) in l.map(f).reduce(0, +) }
        print("\(p.name): lua \(avg { $0.fire }) | ai \(avg { $0.stage }) | hero \(avg { $0.hero }) | nguoi \(avg { $0.people }) | sao \(avg { $0.stars }) | cay+ngon lua \(avg { $0.tree }) | bac \(avg { $0.tier }) | gac dem \(tot { $0.nights } / n) | tran \(tot { $0.battles } / n) thang \(tot { $0.wins } * 100 / max(1, tot { $0.battles }))% | phien khong co gi de lam \(tot { $0.idleSessions } * 100 / tot { $0.sessions })% | so tay xong ngay \(l[0].chapters) | viec bang \(tot { $0.boardPlayed } / n) dat \(tot { $0.boardOK } * 100 / max(1, tot { $0.boardPlayed }))% | cuoi go/sat/an \(tot { $0.endGoods.wood } / n)/\(tot { $0.endGoods.iron } / n)/\(tot { $0.endGoods.food } / n) vui \(Int(l[0].mood))")
    }
}
print("moc ngay \(marks)")
report("A. SO CUA GD")
print("== B. TI LE THANG TUNG AI voi trai o dung luc toi ai (2T), vai giai tri va moi choi")
for p in [players[0], players[1], players[2]] {
    var win = [Int](repeating: 0, count: 20)
    for s in 0..<20 {
        let c = Camp(config: config, balance: balance, state: nil, now: 0)
        c.edit { st in st.levels["fire"] = config.chapterFire[s / 5]; st.levels["shop"] = max(0, config.chapterFire[s / 5] - 2); st.xp = (0..<s).map { config.xpBase + config.xpStep * $0 }.reduce(0, +) }
        win[s] = (1...100).filter { fight(c.battle(s), p, seed: UInt64($0), losses: 0, oneTower: false) > 0 }.count
    }
    print("\(p.name): \(win)")
}

print("== C. VIEC BANG TRINH SAT: ti le dat va so giay, tai ai 3, 8, 15")
for p in [players[0], players[1], players[2]] {
    for k in BoardTask.Kind.allCases {
        var line = "\(p.name) \(k.rawValue):"
        for s in [2, 7, 14] {
            let c = Camp(config: config, balance: balance, state: nil, now: 0)
            c.edit { st in st.levels["fire"] = max(2, config.chapterFire[s / 5]); st.levels["shop"] = max(0, config.chapterFire[s / 5] - 2); for i in 0..<s { st.stars[i] = 1 }; st.boardDone = s * 2; st.xp = (0..<s).map { config.xpBase + config.xpStep * $0 }.reduce(0, +) }
            let r = (1...80).map { errandTime(c.boardBattle(BoardTask(id: 1, kind: k)), k, p, seed: UInt64($0)) }
            line += " \(r.filter { $0.0 }.count * 100 / 80)%/\(Int(r.map { $0.1 }.reduce(0, +) / 80))s"
        }
        print(line)
    }
}
