import Foundation

// Người chơi giả lập cho Gác đêm: 6 kiểu người, chọn thẻ khác nhau, chơi hàng nghìn lượt trên luật thật.
func load<T: Decodable>(_ i: Int) throws -> T { try JSONDecoder().decode(T.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[i]))) }
let balance: Balance = try load(1)
let config: CampConfig = try load(2)

struct Bot {
    var name: String
    /// Phản xạ (giây), lệch tay, tỉ lệ đứng yên, có biết bấm chiêu và sửa chữa không.
    var react, err, idle: Double
    var skill, fix: Bool
    /// Cách chọn thẻ.
    var taste: (NightCard, NightRun) -> Double
    /// Số lượt mỗi ngày, số ngày chơi.
    var perDay: Int
}
let heroCards: Set<NightCard> = [.heavy, .quick, .pierce, .crit, .wide, .echo, .swift]
let towerCards: Set<NightCard> = [.tower, .reload, .shot, .range, .fire, .twin]
let buildCards: Set<NightCard> = [.wall, .mend, .guardFire, .trap, .heart]
func near(_ c: NightCard, _ r: NightRun) -> Double {
    var x = 0.0
    for k in Combo.allCases where !r.combos.contains(k) {
        if k.parts.0 == c, (r.cards[k.parts.1] ?? 0) > 0 { x += 1 }
        if k.parts.1 == c, (r.cards[k.parts.0] ?? 0) > 0 { x += 1 }
    }
    return x
}
let bots = [
    Bot(name: "Moi choi", react: 2.6, err: 25, idle: 0.2, skill: false, fix: false, taste: { _, _ in 0 }, perDay: 3),
    Bot(name: "Giai tri", react: 1.6, err: 15, idle: 0.1, skill: true, fix: true, taste: { c, r in (r.cards[c] ?? 0) > 0 ? 0.5 : 0 }, perDay: 4),
    Bot(name: "Thich xay", react: 1.6, err: 15, idle: 0.1, skill: true, fix: true, taste: { c, _ in towerCards.contains(c) ? 1 : buildCards.contains(c) ? 0.8 : 0 }, perDay: 4),
    Bot(name: "Thich danh", react: 0.8, err: 8, idle: 0.03, skill: true, fix: true, taste: { c, _ in heroCards.contains(c) ? 1 : 0 }, perDay: 6),
    Bot(name: "San the", react: 1.0, err: 10, idle: 0.05, skill: true, fix: true, taste: { c, r in near(c, r) + ((r.cards[c] ?? 0) > 0 ? 0.6 : 0) }, perDay: 8),
    Bot(name: "Cay", react: 0.35, err: 4, idle: 0, skill: true, fix: true, taste: { c, r in near(c, r) + ((r.cards[c] ?? 0) > 0 ? 0.6 : 0) + (heroCards.contains(c) || towerCards.contains(c) ? 0.4 : 0) }, perDay: 20),
]

/// Chơi trọn một lượt; trả về số giây.
func play(_ r: NightRun, _ p: Bot, seed: UInt64, stop: Int = 200) -> Double {
    let g = r.game
    var t = 0.0, timer = 0.0, rng = SeededRandom(seed: seed &* 7919 &+ 13)
    func prepare() {
        if p.fix { for s in 0..<4 { if let x = g.buildings[s], x.alive, x.hp < x.maxHP * 0.6 { _ = g.repair(s) } } }
        for s in [2, 3, 0, 1] where g.canBuild(at: s) { _ = g.build(s >= 2 && g.canAfford(.tower) ? .tower : .fence, at: s) }
        for s in [2, 3, 0, 1] { _ = g.upgrade(s) }
    }
    prepare(); g.startWave()
    while t < 3600 {
        switch g.phase {
        case .won, .lost: return t
        case .draft:
            if r.cleared >= stop { return t }
            r.deal()
            t += 6
            r.pick(r.offer.max { p.taste($0, r) + Double.random(in: 0..<0.3, using: &rng) < p.taste($1, r) + Double.random(in: 0..<0.3, using: &rng) }!)
        case .rest: prepare(); t += 4; g.startWave()
        default:
            timer -= 0.05
            if timer <= 0 {
                timer = p.react * Double.random(in: 0.6...1.4, using: &rng)
                if Double.random(in: 0..<1, using: &rng) >= p.idle, let e = g.mostDangerous {
                    g.moveHero(to: Vec(x: e.pos.x + (g.heroPos.x < e.pos.x ? -48 : 48) + Double.random(in: -p.err...p.err, using: &rng), y: e.pos.y + 4 + Double.random(in: -p.err...p.err, using: &rng)))
                }
                if p.skill, g.enemies.count >= 4 || g.enemies.contains(where: { $0.kind.boss }) { _ = g.useSkill() }
            }
            g.step(0.05); t += 0.05
            _ = g.drainEvents()
        }
    }
    return t
}

func camp(_ stage: Int) -> Camp {
    let c = Camp(config: config, balance: balance, state: nil, now: 0)
    c.edit { s in
        for i in 0..<stage { s.stars[i] = 2 }
        s.levels["fire"] = stage < 5 ? 2 : stage < 10 ? 4 : 7
        s.levels["shop"] = stage < 6 ? 0 : 3
        s.people = (0..<min(12, 3 + stage / 2)).map { Person(id: $0, job: nil) }
        s.xp = (0..<stage).map { config.xpBase + config.xpStep * $0 }.reduce(0, +)
    }
    return c
}

var bad = 0
func check(_ ok: Bool, _ s: String) { if !ok { bad += 1; print("SAI: \(s)"); print("::error::TEST SAI: \(s)") } }

// MARK: Luật
do {
    let c = camp(3)
    let r = c.startNight(law: .warm, seed: 5)
    _ = r.game.build(.tower, at: 2)
    r.game.startWave()
    for _ in 0..<20000 { if case .wave = r.game.phase {} else if case .cleared = r.game.phase {} else { break }; if let e = r.game.mostDangerous { r.game.moveHero(to: Vec(x: e.pos.x + 48, y: e.pos.y)) }; r.game.step(0.05) }
    check(r.game.phase == .draft(0), "hết đợt 1 thì chọn thẻ")
    r.deal()
    check(r.offer.count == 3 && Set(r.offer).count == 3, "ba thẻ khác nhau")
    let k = r.offer[0]
    r.pick(k)
    check(r.cards[k] == 1 && r.game.phase == .rest(1) && r.offer.isEmpty, "chọn xong thì nghỉ, chờ đợt 2")
    let rep = c.finishNight(r)
    check(rep.wave == 1 && c.night.embers == rep.embers && rep.embers >= 1, "về sớm vẫn giữ Than hồng")
    c.edit { $0.night?.embers = 400 }
    check(!c.buyNode(2) && c.buyNode(1) && c.buyNode(2) && !c.buyNode(1), "Cây Lửa mở từ gốc lên")
    for _ in 0..<30 { for n in 1...23 { c.edit { $0.night?.embers = 100 }; c.buyNode(n) } }
    check(c.night.tree.count == 23 && c.treeState(24).open, "đủ 23 nút thì mở nút cuối")
    let d = try JSONEncoder().encode(c.state), b = try JSONDecoder().decode(CampState.self, from: d)
    check(b.night == c.state.night, "lưu và đọc lại Gác đêm")
    for k in EnemyKind.allCases {
        var bb = balance; bb.waves = [Balance.Wave(shambler: 0, runner: 0, gap: 1, extra: k == .shambler || k == .runner ? nil : [k.rawValue: 1])]
        if k == .shambler { bb.waves[0].shambler = 1 }; if k == .runner { bb.waves[0].runner = 1 }
        let g = GameLogic(balance: bb, seed: 3); g.collectAllNow(); _ = g.build(.tower, at: 2); _ = g.build(.tower, at: 3); g.startWave()
        var t = 0.0
        while t < 240, g.phase != .won, g.phase != .lost(0) { if let e = g.mostDangerous { g.moveHero(to: Vec(x: e.pos.x + 48, y: e.pos.y)) }; g.step(0.05); t += 0.05 }
        print("    mot con \(k.rawValue): \(g.phase == .won ? "thang" : "THUA") sau \(Int(t))s, lua con \(Int(g.fireHP))")
    }
}
if bad > 0 { exit(1) }

// MARK: A. Một lượt
print("== A. MOT LUOT o trai vua xong ai 3 (chua co Cay Lua): dot trung binh, phut, qua dot 5, qua dot 10")
for p in bots {
    var w: [Int] = [], m = 0.0
    for s in 1...150 {
        let c = camp(3)
        c.edit { $0.night = NightSave(); $0.night?.ally = 1 }
        let r = c.startNight(law: NightLaw(rawValue: s % 7)!, seed: UInt64(s))
        m += play(r, p, seed: UInt64(s)); w.append(r.cleared)
    }
    print("\(p.name): dot \(w.reduce(0, +) * 10 / 150)/10, \(String(format: "%.1f", m / 9000)) phut, >=5 \(w.filter { $0 >= 5 }.count * 100 / 150)%, >=10 \(w.filter { $0 >= 10 }.count * 100 / 150)%, cao nhat \(w.max()!)")
}

// MARK: B. Sức mạnh từng thẻ và thẻ kết hợp
print("== B. THE: so dot them duoc khi co san the cap 2 tu dau (nguoi Giai tri, moc 0)")
func average(_ give: [NightCard]) -> Double {
    var x = 0
    for s in 1...80 {
        let c = camp(3)
        c.edit { $0.night = NightSave(); $0.night?.ally = 1 }
        let r = c.startNight(law: .warm, seed: UInt64(s))
        r.cheat(give)
        _ = play(r, bots[1], seed: UInt64(s)); x += r.cleared
    }
    return Double(x) / 80
}
let zero = average([])
print("khong co gi: \(String(format: "%.1f", zero))")
print(NightCard.allCases.map { "\($0.rawValue) \(String(format: "%+.1f", average([$0, $0]) - zero))" }.joined(separator: ", "))
print(Combo.allCases.map { k in "\(k.rawValue) \(String(format: "%+.1f", average([k.parts.0, k.parts.0, k.parts.1, k.parts.1]) - zero))" }.joined(separator: ", "))

// MARK: C. Đồng đội
print("== C. DONG DOI: dot trung binh (Giai tri)")
print((0..<12).map { a in
    var x = 0
    for s in 1...80 { let c = camp(3); c.edit { $0.people = (0..<12).map { Person(id: $0, job: nil) }; $0.night = NightSave(); $0.night?.ally = a }; let r = c.startNight(law: .warm, seed: UInt64(s)); _ = play(r, bots[1], seed: UInt64(s)); x += r.cleared }
    return "\(a): \(String(format: "%.1f", Double(x) / 80))"
}.joined(separator: ", "))

// MARK: D. Chơi nhiều ngày: Cây Lửa, bậc đêm, đối thủ, thẻ kết hợp
print("== D. NHIEU NGAY (12 nguoi moi kieu): ngay 1/3/7/14/30")
for p in bots {
    var tree = [Double](repeating: 0, count: 5), tier = tree, best = tree, riv = tree, comb = tree, mins = 0.0, runs = 0, fl = 0, taken: [String: Int] = [:], picks = 0
    for q in 1...12 {
        let c = camp(3)
        c.edit { $0.night = NightSave() }
        for d in 1...30 {
            let st = min(20, 3 + d)
            c.edit { s in for i in 0..<st { s.stars[i] = 2 }; s.levels["fire"] = min(10, 2 + d / 3); s.levels["shop"] = min(8, d / 3); s.xp = (0..<st).map { config.xpBase + config.xpStep * $0 }.reduce(0, +) + d * 6; s.people = (0..<min(12, 3 + d / 2)).map { Person(id: $0, job: nil) } }
            for k in 0..<p.perDay {
                c.edit { var n = $0.night!; n.ally = (d + k) % min(12, 3 + d / 2); n.pick = n.tier; $0.night = n }
                let r = c.startNight(law: c.law(d), seed: UInt64(q * 100000 + d * 100 + k))
                mins += play(r, p, seed: UInt64(q * 7 + d * 31 + k)) / 60; runs += 1
                for x in r.combos { taken[x.rawValue, default: 0] += 1 }; picks += 1
                c.finishNight(r)
                for _ in 0..<4 { for n in 1...24 { c.buyNode(n) } }
                if p.name != "Moi choi" { while c.night.tree.count == 24, c.feedFlame() {} }
                for a in Camp.Album.allCases { c.claimAlbum(a) }
            }
            if let i = [1, 3, 7, 14, 30].firstIndex(of: d) { tree[i] += Double(c.night.tree.count) / 12; tier[i] += Double(c.night.tier) / 12; best[i] += Double(c.night.best) / 12; riv[i] += Double(c.night.beaten.count) / 12; comb[i] += Double(c.night.combos.count) / 12 }
        }
        fl += c.flame
    }
    func f(_ a: [Double]) -> String { a.map { String(format: "%.0f", $0) }.joined(separator: "/") }
    let top = taken.sorted { $0.value > $1.value }.prefix(3).map { "\($0.key) \($0.value * 100 / picks)%" }.joined(separator: " ")
    print("\(p.name): Cay Lua \(f(tree)) | bac \(f(tier)) | ky luc \(f(best)) | doi thu \(f(riv)) | ket hop \(f(comb)) | \(String(format: "%.1f", mins / Double(runs))) phut/luot | Ngon lua ngay 30: \(fl / 12) | hay gap: \(top)")
}
// MARK: E. Ải với zombie mới, có Cây Lửa và đồng đội
print("== E. AI 1-20 (Giai tri, 60 luot): chua co gi / co 8 nut Cay Lua va dong doi")
for full in [false, true] {
    print((0..<20).map { s in
        let c = camp(max(3, s))
        c.edit { st in st.levels["fire"] = max(st.levels["fire"]!, config.chapterFire[s / 5]); st.levels["shop"] = max(0, config.chapterFire[s / 5] - 2); if full { st.night = NightSave(); st.night?.tree = [1, 2, 3, 4, 7, 8, 9, 10] } }
        var w = 0
        for x in 1...60 {
            let g = GameLogic(balance: c.battle(s), seed: UInt64(x))
            if full { g.apply(c.treeMods); g.setAlly(AllyBook.make(x % 4, bond: 2)) }
            g.collectAllNow(); _ = g.build(.tower, at: 2); _ = g.build(.tower, at: 3); g.startWave()
            var t = 0.0, timer = 0.0
            loop: while t < 900 {
                switch g.phase {
                case .won: w += 1; break loop
                case .lost: break loop
                case .cards: g.choose(.tower)
                case .rest: for k in [2, 3, 0, 1] where g.canBuild(at: k) { _ = g.build(k >= 2 && g.canAfford(.tower) ? .tower : .fence, at: k) }; for k in 0..<4 { _ = g.upgrade(k) }; g.startWave()
                default:
                    timer -= 0.05
                    if timer <= 0 { timer = 1.6; if let e = g.mostDangerous { g.moveHero(to: Vec(x: e.pos.x + 48, y: e.pos.y + 4)) }; _ = g.useSkill() }
                    g.step(0.05); t += 0.05; _ = g.drainEvents()
                }
            }
        }
        return "\(w * 100 / 60)"
    }.joined(separator: " "))
}
