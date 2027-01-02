import Foundation
// Người chơi giả lập đánh căn cứ. Không phải người thật.
var bad = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "  ok   \(name)" : "::error::TEST SAI: \(name)"); if !ok { bad += 1 } }
struct Way { var name: String; var out, shot, smart: Bool }
let ways = [Way(name: "lieu, lua bua", out: false, shot: false, smart: false), Way(name: "lieu, khac che, ban dung luc", out: false, shot: true, smart: true),
            Way(name: "rut, lua bua", out: true, shot: false, smart: false), Way(name: "rut, khac che", out: true, shot: false, smart: true), Way(name: "rut, khac che, ban dung luc", out: true, shot: true, smart: true)]
func play(_ grit: Double, _ w: Way, seed: UInt64) -> (won: Bool, trips: Int, hurt: Int, beats: Int) {
    var s = Siege(grit: grit), r = SeededRandom(seed: seed &* 31 &+ 7), sum = 0, beats = 0
    while !s.won, !s.stuck, s.trips < 15 {
        var a = w.smart ? s.next!.arm.hunter : Arm(rawValue: Int.random(in: 0..<3, using: &r))!
        if !s.can(a) { a = Arm.allCases.max { s.ready[$0.rawValue] < s.ready[$1.rawValue] }! }
        let t = s.set(a, seed: seed &* 1000 &+ UInt64(s.trips))
        while t.end == nil {
            if w.shot, t.loaded, t.beat == 11 || t.beat == 21 || t.beat == 31 { t.shoot() }
            if w.out, t.beat == 12 { t.retreat() }
            t.step(); _ = t.drain(); beats += 1
        }
        sum += s.finish(t).hurt
    }
    return (s.won, s.trips, sum, beats)
}
func rate(_ g: Double, _ w: Way, _ n: Int = 300) -> Int { (0..<n).filter { play(g, w, seed: UInt64($0 + 1)).won }.count * 100 / n }
print("== A. Ha duoc trai: trai manh gap may minh")
for w in ways {
    var line = w.name + ":"
    for g in [0.8, 1.0, 1.2, 1.4, 1.6, 1.8] {
        let x = (0..<300).map { play(g, w, seed: UInt64($0 + 1)) }, ok = x.filter { $0.won }
        line += " x\(g) \(ok.count / 3)% (\(ok.isEmpty ? 0 : ok.map { $0.trips }.reduce(0, +) / ok.count) chuyen, thuong \(x.map { $0.hurt }.reduce(0, +) / 300), \(x.map { $0.beats }.reduce(0, +) / 300) nhip)"
    }
    print(line)
}
print("== B. Kiem luat")
check(rate(1.6, ways[0]) <= 5, "trai manh 1,6 lan: danh lieu lua bua thi khong ha duoc")
check(rate(1.6, ways[4]) >= 85, "trai manh 1,6 lan: biet rut, khac che, ban dung luc thi ha duoc")
check(rate(1.0, ways[0]) >= 90, "trai ngang suc: ai cung ha duoc")
for a in Arm.allCases { check(a.prey.hunter == a && a.hunter.prey == a, "vong khac che \(a)") }
do {
    var s = Siege(grit: 1.4); let t = s.set(.sling, seed: 3); let all = s.ready.reduce(0, +)
    for _ in 0..<12 { t.step() }
    t.retreat(); t.step()
    check(t.end == .left, "rut thi chuyen ket thuc"); let n = t.foes[0].count; _ = s.finish(t)
    check(s.ready.reduce(0, +) + s.hurt.reduce(0, +) == all, "khong ai mat: quan cong thuong binh bang luc dau")
    check(s.foes[0].count == n && n < 250, "trai kia giu nguyen cho da mat")
    let d = try! JSONEncoder().encode(s); check(try! JSONDecoder().decode(Siege.self, from: d) == s, "luu va mo lai dung")
    let u = s.set(.sling, seed: 9), v = s.set(.sling, seed: 9); while u.end == nil { u.step() }; while v.end == nil { v.step() }
    check(u.mine == v.mine && u.foes == v.foes, "cung hat giong thi ra cung ket qua")
}
print("== C. Ca tran, ba doi")
func war(_ g: Double, _ set: (inout WarPilot) -> Void, _ seed: UInt64) -> (won: Bool, time: Double, trips: Int) {
    let w = SiegeWar(grit: g, seed: seed); var p = WarPilot(seed: seed); set(&p)
    while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
    return (w.result!, w.time, w.trips)
}
let hands: [(String, (inout WarPilot) -> Void)] = [
    ("lieu, lua bua, o xa", { $0.smart = false; $0.out = false; $0.shot = false; $0.near = false }), ("lieu, lua bua, doi trai sat", { $0.smart = false; $0.out = false; $0.shot = false }),
    ("nut Tu danh trong game", { $0.near = false; $0.miss = 0.3 }), ("nut Tu danh, trai da doi", { $0.miss = 0.3 }),
    ("lieu, khac che, ban xe", { $0.out = false }), ("rut, lua bua", { $0.smart = false; $0.shot = false }), ("rut, khac che", { $0.shot = false }), ("du ca", { _ in }), ("du ca, o xa", { $0.near = false })]
for h in hands {
    var line = h.0 + ":"
    for g in [1.0, 1.15, 1.35, 1.5, 1.6, 1.8] { let x = (0..<120).map { war(g, h.1, UInt64($0 + 1)) }; line += " x\(g) \(x.filter { $0.won }.count * 100 / 120)% \(Int(x.map { $0.time }.reduce(0, +) / 120))s \(x.map { $0.trips }.reduce(0, +) / 120) chuyen |" }
    print(line)
}
do {
    // Lính còn lại sau từng mốc nhịp khi khắc chế, trại mạnh 1,6: xem vì sao lì lại có lợi
    let w = SiegeWar(grit: 1.6, seed: 4); w.send(2); var at = -1, line = "khac che x1.6:"
    while w.time < 60, w.result == nil { w.step(0.05); _ = w.drain(); if let t = w.trip { if t.open, t.loaded { w.shoot() }; if t.beat != at { at = t.beat; if [1, 10, 11, 13, 14, 20, 21, 24].contains(at) { line += " n\(at) \(Int(t.mine.count))-\(Int(t.foe.count))" } } } else if at > 0 { break } }
    print(line)
}
print("== D. Kiem ca tran")
do {
    var even = true, done = true, aid = true
    for k in 1...60 {
        let w = SiegeWar(grit: [1.2, 1.4, 1.6][k % 3], seed: UInt64(k)); var p = WarPilot(seed: UInt64(k)); p.smart = k % 2 == 0
        while w.result == nil {
            p.think(w, 0.05)
            let away = w.convoys.allSatisfy { $0.phase != .home || $0.hurt < 1 }
            w.step(0.05)
            for e in w.drain() { if case .aid(let n) = e, n < 1 || (away && w.convoys.allSatisfy { $0.phase != .home }) { aid = false } }
            for (i, c) in w.convoys.enumerated() {
                let live = w.front == i ? w.trip!.mine.count : c.aboard
                if w.front == i { if live > c.aboard + 0.01 { even = false } } else if abs(c.ready + c.hurt + c.grave + live - 300) > 0.01 { even = false }
            }
        }
        if w.time > SiegeWar.length + 0.1 { done = false }
    }
    check(even, "moi doi luon du 300 nguoi: khoe, thuong binh, thuong nang"); check(done, "tran luon xong trong 210 giay"); check(aid, "trai ban chi chua cho doi dang o nha")
    let w = SiegeWar(grit: 1.2, seed: 5); w.send(0)
    while (w.trip?.beat ?? 0) < 11 { w.step(0.05) }
    _ = w.drain(); w.shoot(); w.retreat()
    var hit = false; for e in w.drain() { if case .beat(_, .shot(_, let s)) = e { hit = s } }
    var wins = 0, guns = 0
    for k in 1...40 {
        let w = SiegeWar(grit: 1.0, seed: UInt64(k)); var p = WarPilot(seed: UInt64(k)); p.shot = false
        while w.result == nil {
            p.think(w, 0.05); w.step(0.05); _ = w.drain()
            if let t = w.trip, t.squad == 2, t.foe.count < 12, t.loaded { w.shoot(); let e = w.drain(); if w.result == true { guns += 1; wins += e.filter { $0 == .won }.count; w.shoot(); w.retreat(); w.step(0.05); wins += w.drain().count } }
        }
    }
    check(guns > 0 && wins == guns, "ban noi ha doi cuoi: thang dung mot lan (\(guns) tran)")
    check(hit && w.trip == nil && w.convoys[0].phase == .back, "ban roi rut lien tay: noi van no trung ho suon")
}
print("== E. Viec rut co gia, va ly do trong bao cao")
do {
    let guards: [[Arm]] = [[.sling, .pot, .bike], [.pot, .bike, .sling], [.bike, .sling, .pot]], grits = [1.15, 1.35, 1.5]
    func run(_ h: Int, _ set: (inout WarPilot) -> Void) -> (won: Int, grave: Double, why: [SiegeWhy: Int], sane: Bool, raw: Int) {
        var won = 0, grave = 0.0, why: [SiegeWhy: Int] = [:], sane = true
        for k in 1...200 {
            let w = SiegeWar(grit: grits[h], squads: guards[h], seed: UInt64(k)); var p = WarPilot(seed: UInt64(k)); set(&p)
            while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
            if w.result == true { won += 1 }
            grave += w.report.grave; why[w.why, default: 0] += 1
            // Bao cao phai khop tran: tren moi dau thoi gian nam trong tran, thuong nang khong qua so nguoi nga
            let t = w.report.marks.map { $0.time }
            if t != t.sorted() || (t.last ?? 0) > SiegeWar.length + 0.1 || w.report.grave > w.report.lost + 0.01 { sane = false }
            if w.report.marks.filter({ $0.kind == .fell }).count != w.foes.filter({ !$0.alive }).count { sane = false }
        }
        return (won * 100 / 200, grave / 200, why, sane, won)
    }
    let ways: [(String, (inout WarPilot) -> Void)] = [
        ("bua, khong bam gi", { $0.smart = false; $0.out = false; $0.shot = false; $0.near = false }), ("nut Tu danh", { $0.near = false; $0.miss = 0.3 }),
        ("khac che, ban noi, o lai", { $0.out = false }), ("khac che, o lai, khong ban", { $0.out = false; $0.shot = false }), ("rut dung, chon bua", { $0.smart = false; $0.shot = false }),
        ("rut, khac che, khong ban", { $0.shot = false }), ("du ca, o xa", { $0.near = false }), ("du ca", { _ in })]
    var seen: Set<SiegeWhy> = [], sane = true, table: [[(won: Int, grave: Double, why: [SiegeWhy: Int], sane: Bool, raw: Int)]] = []
    for (n, f) in ways {
        let x = (0..<3).map { run($0, f) }
        table.append(x)
        print(n + ":" + x.map { a in " \(a.won)% nang \(Int(a.grave)) [" + a.why.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value / 2)%" }.joined(separator: " ") + "] |" }.joined())
        for a in x { seen.formUnion(a.why.keys); sane = sane && a.sane }
    }
    check(table[0][1].raw == 0 && table[0][2].raw == 0, "gui bua van khong ha duoc trai Vua va Kho")
    check(table[7].allSatisfy { $0.won >= 95 }, "du ca thi ha duoc ca ba trai")
    for h in 0..<3 { check(table[2][h].grave >= 2 * table[7][h].grave, "o lai an don lon: thuong nang it nhat gap doi nguoi rut dung (trai \(h))") }
    check(table[7][2].why[.burned] == nil && table[4][2].why[.burned] == nil, "nguoi luon rut dung khong bi trach la o lai an don")
    check(table[0][2].why[.burned, default: 0] >= 150, "nguoi dung i o trai Kho duoc nhac rut")
    check(table[0][0].why[.together] == nil && table[3][0].why[.together] == nil, "khong khen phoi hop khi toan an don lon")
    // Ban noi som thi phai duoc nhac ve noi
    let t = SiegeTrip(mine: Troop(.sling, 300), foes: [Troop(.pot, 250, grit: 1.5)], seed: 2)
    while t.beat < 13, t.end == nil { if t.loaded, !t.open { t.shoot() }; t.step() }
    check(t.tally.missed > 0 && t.tally.sharp == 0, "ban noi som: tinh la lo lan ho suon")
    // Khong con doi nao gom noi mot chuyen: thua luon, khong bat cho het gio
    let w = SiegeWar(grit: 1.5, ready: 70, seed: 1); w.step(0.05)
    check(w.result == false && w.drain().contains(.lost), "het quan thi thua ngay")
    // Het gio giua tran: bao cao van tinh chuyen dang danh
    let z = SiegeWar(grit: 1.8, seed: 3)
    while z.time < SiegeWar.length - 12 { z.step(0.05) }
    z.send(0); while z.result == nil { z.step(0.05) }
    check(z.trip == nil && z.report.lost > 0 && abs(z.convoys[0].aboard + z.convoys[0].hurt + z.convoys[0].grave - 300) < 0.01, "het gio giua tran: chuyen dang danh van vao bao cao")
    check(seen.count == SiegeWhy.allCases.count, "du 9 ly do deu xuat hien (\(seen.count))")
    check(sane, "so trong bao cao khop voi tran")
}
if bad > 0 { exit(1) }
