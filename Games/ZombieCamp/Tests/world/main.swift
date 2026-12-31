import Foundation

// Người chơi giả lập cho Thế giới. Tiền ở đây chỉ là số Tiếp Tế và Huy Hiệu cộng thêm mỗi ngày để thử cân bằng, chưa bán gì.
struct Bot { var name: String; var react, err: Double; var skill: Bool; var raids: Int; var paid: Int; var slots: Int; var smart: Bool }
let bots = [
    Bot(name: "Choi it", react: 2.2, err: 22, skill: true, raids: 3, paid: 0, slots: 1, smart: false),
    Bot(name: "Cay chay", react: 1.0, err: 10, skill: true, raids: 21, paid: 0, slots: 1, smart: true),
    Bot(name: "Nap nhe", react: 1.4, err: 14, skill: true, raids: 9, paid: 55, slots: 2, smart: true),
    Bot(name: "Nap vua", react: 1.0, err: 10, skill: true, raids: 21, paid: 110, slots: 2, smart: true),
    Bot(name: "Nap tran", react: 1.0, err: 10, skill: true, raids: 21, paid: 186, slots: 2, smart: true),
]
func fight(_ mine: [Fighter], _ camp: WorldCamp, _ b: Bot, seed: UInt64) -> (won: Bool, time: Double) {
    let g = RaidGame(mine: mine, camp: camp, seed: seed)
    var t = 0.0, r = SeededRandom(seed: seed &* 97 &+ 5)
    while g.result == nil {
        t -= 0.05
        if t <= 0 {
            t = b.react * Double.random(in: 0.6...1.4, using: &r)
            let m = g.minh
            let foe = g.units.filter { $0.up && $0.side == 1 && $0.walks }.min { $0.pos.distance(to: m.pos) < $1.pos.distance(to: m.pos) }
            // Máu thấp thì lùi về sau đồng đội
            if m.hp < m.maxHP * 0.18, b.smart, g.units[1..<4].contains(where: { $0.side == 0 && $0.up }), let f = foe, f.pos.distance(to: m.pos) < 90 { g.move(to: Vec(x: m.pos.x, y: m.pos.y + 90)) }
            else { let p = foe?.pos ?? RaidGame.beacon; g.move(to: Vec(x: p.x + Double.random(in: -b.err...b.err, using: &r), y: p.y + 30)) }
            if b.skill, let f = foe, f.pos.distance(to: m.pos) < 200 || foe == nil, let id = (1..<4).first(where: { g.units.indices.contains($0) && g.units[$0].side == 0 && g.ready($0) }) { g.useSkill(id) }
        }
        g.step(0.05); _ = g.drainEvents()
    }
    return (g.result!, g.time)
}
func team(_ a: [Int], _ l: Int, _ s: Int) -> [Fighter] { a.map { Fighter(look: $0, level: l, star: s) } }
func rate(_ mine: [Fighter], _ camp: WorldCamp, _ b: Bot, _ n: Int = 300) -> (Int, Double) {
    var w = 0, t = 0.0
    for i in 0..<n { let x = fight(mine, camp, b, seed: UInt64(i + 1)); if x.won { w += 1 }; t += x.time }
    return (w * 100 / n, t / Double(n))
}
let me = bots[1]
let bench = [0, 1, 2, 12, 3, 10, 7, 9, 5, 4, 8, 6, 11]
/// Luyện đội chính trước; chạm trần thì luyện người dự bị để có đội khắc chế.
func order(_ s: WorldSave, _ b: Bot, _ now: Double) -> [Int] {
    let cap = WorldRule.cap(season: s.season(now)), main = s.team.sorted { s.fighter($0).level < s.fighter($1).level }
    if s.fighter(main[0]).level < cap { return main }
    return bench.filter { s.fighter($0).level < cap }
}
let mix = [0, 1, 2]
print("== A. Tran ngang suc va khac che (cap 15, sao 1)")
for t in Temper.allCases {
    let c = WorldCamp(temper: t, team: team(t.squad, 15, 1))
    var line = "\(t) \(t.squad): can bang \(rate(team(mix, 15, 1), c, me).0)%"
    for (n, q) in [("dot kich", [0, 3, 7]), ("phong thu", [1, 9, 12]), ("ho tro", [2, 10, 5]), ("DK+HT", [0, 3, 10]), ("PT+HT", [1, 12, 10])] { let r = rate(team(q, 15, 1), c, me, 150); line += " | \(n) \(r.0)% \(Int(r.1))s" }
    print(line)
}
print("== B. Chenh cap: minh cap 20, ho cap khac (doi can bang, doi ho trai Cho)")
for d in [-10, -6, -3, 0, 3, 6, 10] { print("ho \(d >= 0 ? "+" : "")\(d): \(rate(team(mix, 20, 1), WorldCamp(temper: .market, team: team(mix, 20 + d, 1)), me).0)%", terminator: " | ") }
print("")
print("== C. Bam chieu va dieu khien dang gia bao nhieu (ngang suc)")
for b in [Bot(name: "de yen, khong bam", react: 60, err: 0, skill: false, raids: 0, paid: 0, slots: 1, smart: false), Bot(name: "cham, co bam", react: 2.2, err: 22, skill: true, raids: 0, paid: 0, slots: 1, smart: false), me, Bot(name: "gioi", react: 0.4, err: 4, skill: true, raids: 0, paid: 0, slots: 1, smart: true)] {
    print("\(b.name): \(rate(team(mix, 15, 1), WorldCamp(temper: .market, team: team(mix, 15, 1)), b).0)%", terminator: " | ")
}
print("")
print("== D. Tien do theo ngay")
var kept: [String: [Int: [Fighter]]] = [:]
let teams = [[0, 1, 2], [0, 3, 10], [1, 12, 10], [0, 7, 3], [2, 10, 5]]
for b in bots {
    var s = WorldSave(); s.start = 0; s.slots = b.slots; s.team = [0, 1, 2]
    var free = 0, money = 0, line = b.name + ":", walls = 0, first = 0, seed: UInt64 = 1, fund = 0.0
    for day in 0..<84 {
        // Chia ba phiên trong ngày để luyện có chỗ chạy
        s.supply += b.paid; money += b.paid
        for part in 0..<4 {
            let now = Double(day) * 86400 + Double(part) * 14400 + 28800
            for k in 0..<((b.raids + 3 - part) / 4) {
                _ = s.settle(now + Double(k) * 180)
                let open = Site.all.filter { !s.held.contains($0.id) && s.open($0) }.min { $0.level < $1.level } ?? Site.all[0]
                seed &+= 1
                let r = fight(s.squad, open.holder(lap: s.lap), b, seed: seed)
                if !r.won { walls += 1; if first == 0 { first = day + 1 } }
                let site = r.won ? open : open
                free += s.finish(site, won: r.won, day: day)
                // Thua thì đánh lại điểm cũ lấy đồ
                if !r.won { free += s.finish(Site.all[0], won: s.held.contains(0), day: day) }
                for l in order(s, b, now) { _ = s.train(l, now: now + Double(k) * 180) }
            }
            for _ in 0..<3 { _ = s.settle(now + 10800); for l in order(s, b, now) { _ = s.train(l, now: now + 10800) } }
        }
        // Huy Hiệu: 5 mỗi 100 Tiếp Tế, chia cho đội đang dùng
        fund += Double(free + money) / 20 - fund - Double(0)
        let total = Int(Double(free + money) / 20)
        let given = s.team.reduce(0) { a, l in a + (s.badges[l] ?? 0) + WorldRule.starCost.prefix(s.fighter(l).star).reduce(0, +) }
        for i in 0..<max(0, total - given) { s.badges[s.team[i % 3], default: 0] += 1 }
        for l in s.team { while s.promote(l) {} }
        kept[b.name, default: [:]][day + 1] = s.squad
        if [1, 3, 7, 14, 28, 42, 84].contains(day + 1) {
            line += " n\(day + 1) cap \(s.squad.map { "\($0.level)" }.joined(separator: "/")) sao \(s.squad.map { $0.star }.reduce(0, +)) diem \(s.lap * 12 + s.held.count) suc \(WorldRule.power(s.squad)) ton \(s.supply) nguoi cham tran \(s.fighters.values.filter { $0.level >= WorldRule.cap(season: day / 14) }.count);"
        }
    }
    print(line + " tien chiem \(money * 100 / max(1, money + free))%, tuong dau ngay \(first), thua \(walls)")
}
print("== E. Cay chay gap tung nguoi (doi thu dung doi nghieng vai; minh cung cap, chon doi)")
let kinds = [[0, 3, 7], [1, 9, 12], [2, 10, 5]]
for day in [7, 14, 42, 84] {
    let a = kept["Cay chay"]![day]!
    for b in bots {
        let c = kept[b.name]![day]!
        var same = 0, best = 0
        for k in kinds {
            let foe = WorldCamp(temper: .market, team: zip(k, c).map { Fighter(look: $0, level: $1.level, star: $1.star) })
            same += rate(a, foe, me, 150).0
            best += (teams + kinds).map { q in rate(zip(q, a).map { Fighter(look: $0, level: $1.level, star: $1.star) }, foe, me, 80).0 }.max()!
        }
        print("ngay \(day) gap \(b.name): doi quen \(same / 3)% chon doi \(best / 3)%", terminator: " | ")
    }
    print("")
}
