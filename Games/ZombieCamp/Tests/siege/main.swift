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
print("== C. Ca tran tren ban do, 210 giay, ba doi")
func war(_ g: Double, _ set: (inout WarPilot) -> Void, _ seed: UInt64) -> (won: Bool, time: Double, trips: Int) {
    let w = SiegeWar(grit: g, seed: seed); var p = WarPilot(seed: seed); set(&p)
    while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
    return (w.result!, w.time, w.trips)
}
let hands: [(String, (inout WarPilot) -> Void)] = [
    ("lieu, lua bua, o xa", { $0.smart = false; $0.out = false; $0.shot = false; $0.near = false }), ("lieu, lua bua, doi trai sat", { $0.smart = false; $0.out = false; $0.shot = false }),
    ("lieu, khac che, ban xe", { $0.out = false }), ("rut, lua bua", { $0.smart = false; $0.shot = false }), ("rut, khac che", { $0.shot = false }), ("du ca", { _ in }), ("du ca, o xa", { $0.near = false })]
for h in hands {
    var line = h.0 + ":"
    for g in [1.0, 1.2, 1.4, 1.6, 1.8, 2.0] { let x = (0..<120).map { war(g, h.1, UInt64($0 + 1)) }; line += " x\(g) \(x.filter { $0.won }.count * 100 / 120)% \(Int(x.map { $0.time }.reduce(0, +) / 120))s \(x.map { $0.trips }.reduce(0, +) / 120) chuyen |" }
    print(line)
}
if bad > 0 { exit(1) }
