import Foundation

// Chạy trên CI: swiftc Sources/GameLogic.swift Tests/main.swift -o t && ./t Resources/balance.json
var balance = try JSONDecoder().decode(Balance.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
var failures = 0
func check(_ ok: Bool, _ name: String) {
    print(ok ? "  ok   \(name)" : "::error::TEST SAI: \(name)")
    if !ok { failures += 1 }
}

/// react < 0: không điều khiển.
func play(_ layout: [BuildKind?], _ card: Card, react: Double, seed: UInt64, hard: Bool = false, onEvent: ((GameEvent, GameLogic) -> Void)? = nil) -> (won: Bool, g: GameLogic) {
    let g = GameLogic(balance: balance, seed: seed, hard: hard)
    g.collectAllNow()
    for (i, k) in layout.enumerated() { if let k = k { _ = g.build(k, at: i) } }
    g.moveHero(to: Vec(x: 195, y: 560))
    for _ in 0..<60 { g.step(0.05) }
    g.startWave()
    var timer = 0.0
    for _ in 0..<20_000 {
        switch g.phase {
        case .won: return (true, g)
        case .lost: return (false, g)
        case .cards: g.choose(card)
        case .rest:
            // Cứu công trình sắp sập, xây thêm và xây lại, nâng cấp, còn gỗ thì sửa tiếp
            for s in 0..<4 { if let b = g.buildings[s], b.alive, b.hp < b.maxHP * 0.5 { _ = g.repair(s) } }
            // Ưu tiên lối chưa có công trình
            let empty = [2, 3, 0, 1].filter { s in !g.buildings.contains { $0.map { $0.alive && GameLogic.lane(of: $0.slot) == GameLogic.lane(of: s) } ?? false } }
            for s in empty + [2, 3, 0, 1].filter({ !empty.contains($0) }) where g.canBuild(at: s) { _ = g.build(s >= 2 && g.canAfford(.tower) ? .tower : .fence, at: s) }
            for s in [2, 3, 0, 1] { _ = g.upgrade(s) }
            var again = true
            while again {
                again = false
                for s in 0..<4 { if let b = g.buildings[s], b.maxHP - b.hp >= 100, g.repair(s) { again = true } }
            }
            g.startWave()
        case .prep, .draft: return (false, g)
        case .wave, .cleared:
            timer -= 0.05
            if react >= 0, timer <= 0 {
                timer = react
                if let e = g.mostDangerous { g.moveHero(to: e.pos) }
            }
            g.step(0.05)
        }
        for e in g.drainEvents() { onEvent?(e, g) }
    }
    return (false, g)
}
func rate(_ l: [BuildKind?], _ c: Card, _ react: Double, n: Int = 1000, hard: Bool = false) -> Double {
    Double((1...n).filter { play(l, c, react: react, seed: UInt64($0), hard: hard).won }.count) / Double(n)
}

print("Luật")
do {
    let g = GameLogic(balance: balance, seed: 1)
    check(g.wood == 0 && g.scrap == 0, "bắt đầu tay không")
    check(!g.build(.tower, at: 0), "không đủ đồ thì không xây được")
    for p in g.pickups {
        g.moveHero(to: p.pos)
        for _ in 0..<200 { g.step(0.05) }
    }
    check(g.wood == 100 && g.scrap == 60, "đi gom được đúng 100 Wood 60 Scrap")
    g.moveHero(to: g.pickups[0].pos)
    for _ in 0..<200 { g.step(0.05) }
    check(g.wood == 100, "không gom lại lần hai")
    g.moveHero(to: Vec(x: 60, y: 200))
    g.step(0.1)
    g.moveHero(to: Vec(x: 300, y: 600))
    for _ in 0..<200 { g.step(0.05) }
    check(g.heroPos == Vec(x: 300, y: 600), "đổi hướng giữa đường")
}
for a in [BuildKind.tower, .fence] { for b in [BuildKind.tower, .fence] { for c in [BuildKind.tower, .fence] { for d in [BuildKind.tower, .fence] {
    let g = GameLogic(balance: balance, seed: 1)
    g.collectAllNow()
    let ok = [a, b, c, d].enumerated().map { g.build($1, at: $0) }.allSatisfy { $0 }
    if ok { check(false, "không xây kín được 4 ô") }
}}}}
do {
    var phases: [Phase] = []
    let A: [BuildKind?] = [nil, nil, .tower, .tower]
    let r = play(A, .tower, react: 0.3, seed: 5) { e, _ in if case .phase(let p) = e { phases.append(p) } }
    check(r.won, "một lượt chơi tốt thì thắng")
    check(phases == [.wave(0), .cleared(0), .rest(1), .wave(1), .cleared(1), .cards, .rest(2), .wave(2), .cleared(2), .won], "đúng thứ tự giai đoạn")
    let before = r.g.card
    r.g.choose(.hero)
    check(r.g.card == before, "không đổi được thẻ")
}
do {
    // Đếm số zombie thật sự xuất hiện ở mỗi đợt
    let g = GameLogic(balance: balance, seed: 9)
    g.collectAllNow()
    _ = g.build(.tower, at: 2)
    _ = g.build(.tower, at: 3)
    var ids = Set<Int>(), shambler = [0, 0, 0], runner = [0, 0, 0]
    loop: for _ in 0..<20_000 {
        switch g.phase {
        case .prep, .rest: g.startWave()
        case .cards: g.choose(.tower)
        case .won, .lost, .draft: break loop
        case .cleared: g.step(0.05)
        case .wave(let w):
            if let e = g.mostDangerous { g.moveHero(to: e.pos) }
            g.step(0.05)
            for z in g.enemies where ids.insert(z.id).inserted {
                if z.kind == .runner { runner[w] += 1 } else { shambler[w] += 1 }
            }
        }
    }
    check(g.phase == .won && shambler == [5, 4, 6] && runner == [0, 4, 6], "đúng số zombie từng đợt: \(shambler) \(runner)")
}
do {
    let g = GameLogic(balance: balance, seed: 3)
    g.collectAllNow()
    g.startWave()
    for _ in 0..<20_000 where g.phase == .wave(0) { g.step(0.05) }
    var lost = false
    if case .lost = g.phase { lost = true }
    check(lost && g.fireHP == 0, "lửa trại hết máu là thua ngay")
}
do {
    // Thưởng và xây giữa đợt
    let g = GameLogic(balance: balance, seed: 5)
    g.collectAllNow()
    _ = g.build(.tower, at: 2)
    _ = g.build(.tower, at: 3)
    g.startWave()
    check(!g.build(.fence, at: 0), "đang đánh thì không xây được")
    let before = (g.wood, g.scrap)
    for _ in 0..<20_000 {
        if case .rest = g.phase { break }
        if let e = g.mostDangerous { g.moveHero(to: e.pos) }
        g.step(0.05)
    }
    check(g.phase == .rest(1) && g.wood == before.0 + 20 && g.scrap == before.1 + 5, "xong đợt 1 thưởng 20 Wood 5 Scrap")
    check(!g.canBuild(at: 2), "ô đang có công trình thì không xây đè")
}
do {
    // Nâng cấp và xây giữa đợt, với nhiều đồ để thử đủ trường hợp
    var rich = balance
    rich.startWood = 500
    rich.startScrap = 500
    let g = GameLogic(balance: rich, seed: 5)
    for (i, k) in [BuildKind.fence, .fence, .tower, .tower].enumerated() { _ = g.build(k, at: i) }
    check(!g.canUpgrade(2), "trước đợt 1 chưa nâng cấp được")
    g.startWave()
    check(!g.upgrade(2), "đang đánh thì không nâng cấp được")
    for _ in 0..<20_000 { if case .rest = g.phase { break }; g.step(0.05) }
    let w = g.wood, s = g.scrap, hp = g.buildings[0]?.maxHP ?? 0
    check(g.upgrade(2) && g.wood == w - 20 && g.scrap == s - 20 && g.buildings[2]?.level == 2, "nâng Tháp trừ 20 Wood 20 Scrap")
    check(g.buildings[2].map { g.towerDamage($0) } == 30, "Tháp cấp 2 gây 30 sát thương")
    check(!g.upgrade(2), "mỗi công trình chỉ nâng một lần")
    check(g.upgrade(0) && g.buildings[0]?.maxHP == hp + 120 && g.wood == w - 40 && g.scrap == s - 30, "nâng Hàng rào thêm 120 máu, trừ 20 Wood 10 Scrap")
}
do {
    let r = play([nil, nil, .tower, .tower], .tower, react: 0.3, seed: 5)
check(r.won && r.g.stars == (r.g.fireHP < 245 ? 1 : r.g.towerSlots.count > 1 ? 2 : 3), "2 Tháp: \(r.g.stars) sao, lửa \(Int(r.g.fireHP))")
    check((1...60).contains { let x = play([.fence, .fence, .tower, nil], .fence, react: 0.3, seed: UInt64($0)); return x.won && x.g.stars == 3 && x.g.towerSlots == [2] }, "1 Tháp + Hàng rào đạt được 3 sao")
    let hp = [0, 1, 2, 3, 9].map { GameLogic(balance: balance, seed: 1, losses: $0).hpScale }
    check(zip(hp, [1, 0.88, 0.76, 0.7, 0.7]).allSatisfy { abs($0 - $1) < 0.001 }, "thua liền thì zombie bớt 12, 24, tối đa 30% máu")
    check(GameLogic(balance: balance, seed: 1, hard: true, losses: 5).hpScale == balance.hardHP, "chế độ Khó không có trợ giúp")
    check(GameLogic(balance: balance, seed: 1).stars == 0, "chưa thắng thì chưa có sao")
}
print("Cân bằng (phản ứng 2,5 giây / 0,3 giây / bỏ máy)")
let layouts: [(String, [BuildKind?])] = [("2 Tháp sau", [nil, nil, .tower, .tower]), ("2 Rào trước + 1 Tháp sau", [.fence, .fence, .tower, nil]), ("1 Tháp", [.tower, nil, nil, nil]), ("để dành, xây sau đợt 1", [nil, nil, nil, nil])]
for (name, l) in layouts {
    let mid = Card.allCases.map { rate(l, $0, 2.5) }
    let good = Card.allCases.map { rate(l, $0, 0.3, n: 300) }
    let idle = rate(l, .tower, -1, n: 300)
    print("::notice::\(name): vừa T/F/H \(mid.map { Int($0 * 100) }) giỏi \(good.map { Int($0 * 100) }) bỏ máy \(Int(idle * 100))")
    if name.hasPrefix("2") {
        let m = mid.reduce(0, +) / 3
        check(m > 0.66 && m < 0.95, "\(name): người chơi vừa thắng \(Int(m * 100))%")
        check((mid.min() ?? 0) > (mid.max() ?? 1) - 0.2, "\(name): ba thẻ không chênh quá 20 điểm")
        let h = Card.allCases.map { Int(rate(l, $0, 2.5, n: 500, hard: true) * 100) }, hg = Card.allCases.map { Int(rate(l, $0, 0.3, n: 200, hard: true) * 100) }
        print("::notice::\(name), chế độ Khó: vừa \(h) giỏi \(hg)")
        check((h.max() ?? 0) < 60 && (hg.max() ?? 0) > 50, "\(name): chế độ Khó khó hơn mà vẫn thắng được")
        check((good.max() ?? 0) > 0.95, "\(name): chơi giỏi thì thắng")
    } else {
        check((mid.max() ?? 1) < 0.9, "\(name): không trội hơn cách chơi chính")
    }
    check(idle < 0.1, "\(name): bỏ máy thì thua")
}
print(failures == 0 ? "TẤT CẢ ĐẠT" : "\(failures) lỗi")
exit(failures == 0 ? 0 : 1)
