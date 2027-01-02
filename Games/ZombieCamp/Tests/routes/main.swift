import Foundation

// Cầu Sắt hai đường (ZC-29 đợt 1): máy chơi thử từng đường với từng kiểu đội, và kiểm luật địa hình.
var bad = 0
func check(_ ok: Bool, _ s: String) { print((ok ? "  ok   " : "  SAI  ") + s); if !ok { bad += 1 } }
struct Hand { var name: String; var react, err: Double; var skill: Bool }
let hands = [Hand(name: "cham", react: 2.2, err: 22, skill: true), Hand(name: "cay chay", react: 1.0, err: 10, skill: true), Hand(name: "gioi", react: 0.4, err: 4, skill: true)]
let squads: [(String, [Int])] = [("can bang", [0, 1, 2]), ("dot kich", [0, 3, 7]), ("phong thu", [1, 9, 12]), ("ho tro", [2, 10, 5]), ("DK+HT", [0, 3, 10]), ("PT+HT", [1, 12, 10]), ("PT+DK", [1, 12, 0]), ("HT+DK", [2, 10, 0])]
struct Sum { var win = 0, n = 0, time = 0.0, falls = 0, hurts = 0, arrive = 0.0, hpIn = 0.0; var rate: Int { win * 100 / max(1, n) } }
func team(_ a: [Int], _ l: Int = 15) -> [Fighter] { a.map { Fighter(look: $0, level: l, star: 1) } }
var inside = 0, late = 0, pierce = 0, bursts = 0
func play(_ mine: [Int], _ h: Hand, left: Bool?, n: Int = 200, foe: Int = 15, tune: RouteTune = RouteTune()) -> Sum {
    var s = Sum()
    for i in 1...n {
        let g = RaidGame(mine: team(mine), camp: WorldCamp(temper: .iron, team: team(Temper.iron.squad, foe)), seed: UInt64(i), routes: left != nil, tune: tune)
        var p = RaidPilot(seed: UInt64(i), eye: min(3, 0.15 + 0.25 * h.react), miss: min(1, 0.02 + 0.13 * h.react), react: h.react, err: h.err, skill: h.skill)
        p.left = left
        var came = false
        while g.result == nil {
            p.think(g, 0.05)
            // Chiêu và Bùng Lửa vừa bấm, chưa ai nhúc nhích: không được trúng ai khuất sau trụ
            for e in g.drainEvents() { if case .burst = e { bursts += 1 }; if left != nil, case .hit(let a, let b, _, _) = e, !g.field.sees(g.units[a].pos, g.units[b].pos) { pierce += 1 } }
            g.step(0.05); _ = g.drainEvents()
            if !came, g.minh.up, g.minh.pos.y < 325 { came = true; s.arrive += g.time; s.hpIn += g.units.filter { $0.side == 0 }.map { $0.hp / $0.maxHP }.reduce(0, +) / 4 }
            if left != nil { for u in g.units where u.up && u.walks && !g.field.free(u.pos) { inside += 1 } }
        }
        if !came { s.arrive += g.time; late += 1 }
        s.n += 1; if g.result! { s.win += 1 }; s.time += g.time; s.falls += g.falls; s.hurts += g.hurts
    }
    return s
}
func say(_ s: Sum) -> String { let n = Double(s.n); return String(format: "%3d%% %3.0fs toi %2.0fs con %2.0f%% guc %.1f trung %.1f", s.rate, s.time / n, s.arrive / n, s.hpIn / n * 100, Double(s.falls) / n, Double(s.hurts) / n) }
print("== A. Tung doi, tung duong (cap 15; nguoi gioi gap trai cap 23 cho khoi kich tran)")
var old = 0, mine = 0, leftWins = [0, 0, 0], rightWins = [0, 0, 0], widest = [0, 0, 0], means = [0, 0, 0], drop = 0
for h in hands {
    print(h.name)
    var o = 0, l = 0, r = 0
    for (n, q) in squads {
        let e = h.name == "gioi" ? 23 : 15, m = h.name == "cham" ? 150 : 400
        let a = play(q, h, left: nil, n: m, foe: e), b = play(q, h, left: true, n: m, foe: e), c = play(q, h, left: false, n: m, foe: e)
        print("  \(n): cu \(say(a)) | trai \(say(b)) | phai \(say(c))")
        o += a.rate; l += b.rate; r += c.rate
        if h.name == "cay chay" { old += a.rate; mine += max(b.rate, c.rate); drop = max(drop, a.rate - max(b.rate, c.rate)) }
        do { let k = ["cay chay", "gioi", "cham"].firstIndex(of: h.name)!; means[k] += b.rate - c.rate; if b.rate > c.rate + 4 { leftWins[k] += 1 }; if c.rate > b.rate + 4 { rightWins[k] += 1 }; widest[k] = max(widest[k], abs(b.rate - c.rate)) }
    }
    print("  trung binh: cu \(o / 8)% trai \(l / 8)% phai \(r / 8)%")
}
print("== B. Kiem luat")
do {
    let f = RaidField.bridge
    check(!f.sees(Vec(x: 90, y: 450), Vec(x: 250, y: 450)), "tru cau che tam nhin giua hai duong")
    check(f.sees(Vec(x: 90, y: 280), Vec(x: 250, y: 280)), "qua khoi tru thi thay nhau")
    var ok = true
    for a in [Vec(x: 195, y: 760), Vec(x: 90, y: 600), Vec(x: 40, y: 560), Vec(x: 30, y: 440), Vec(x: 200, y: 450)] { for b in [Vec(x: 195, y: 200), Vec(x: 30, y: 440), Vec(x: 200, y: 600), Vec(x: 340, y: 400)] {
        var p = a, n = 0
        while p.distance(to: b) > 1, n < 2000 { _ = p.move(to: f.next(from: p, to: b), step: 5); if !f.free(p) { ok = false }; n += 1 }
        if n >= 2000 { ok = false }
    } }
    check(ok, "tim duong: diem nao cung toi duoc, khong xuyen khoi")
    // Còn rào thì không lọt qua được
    let g = RaidGame(mine: team([0, 1, 2]), camp: WorldCamp(temper: .iron, team: []), seed: 3, routes: true)
    var through = false
    while g.time < 30, g.result == nil {
        g.move(to: Vec(x: 90, y: g.minh.pos.y > 560 ? 560 : 300)); g.step(0.05)
        if g.units.contains(where: { $0.look == -5 && $0.up }), g.minh.up, g.minh.pos.x < 128, g.minh.pos.y < 400, g.minh.pos.y > 330 { through = true }
    }
    check(!through && !g.units.contains { $0.look == -5 && $0.up }, "hang rao chan loi trai cho toi khi bi pha")
    check(inside == 0, "khong ai dung trong khoi (\(inside))")
    // Cần điều khiển và lăn né cũng không lọt qua rào hay khối
    var leak = 0, rng = SeededRandom(seed: 9)
    for k in 1...150 {
        let g = RaidGame(mine: team([0, 1, 2]), camp: WorldCamp(temper: .iron, team: []), seed: UInt64(k), routes: true)
        while g.time < 25, g.result == nil {
            if Double.random(in: 0..<1, using: &rng) < 0.1 { let a = Double.random(in: 0..<6.28, using: &rng); g.steer(Vec(x: cos(a), y: min(0.4, sin(a)))) }
            if Double.random(in: 0..<1, using: &rng) < 0.05 { g.roll() }
            g.step(0.05)
            let fence = g.units.contains { $0.look == -5 && $0.up }
            let p = g.minh.pos
            if !g.field.free(p) || p.x < 20 || p.x > 370 || (fence && p.x < 128 && p.y > 380 && p.y < 420) { leak += 1 }
        }
    }
    check(leak == 0, "keo va lan khong lot qua rao hay khoi (\(leak))")
    check(pierce == 0 && bursts > 100, "chieu va Bung Lua khong xuyen tru cau (\(pierce), da bung \(bursts) lan)")
    var lone = 0
    for k in 1...60 { let g = RaidGame(mine: team([0, 1, 2]), camp: WorldCamp(temper: .iron, team: team(Temper.iron.squad)), seed: UInt64(k), routes: true); while g.result == nil { g.step(0.05) }; if g.result! { lone += 1 } }
    check(lone == 0, "khong dieu khien gi thi khong thang")
}
print("== C. Can bang")
print("cay chay: chon dung duong \(mine / 8)%, san cu \(old / 8)%, doi tut nhieu nhat \(drop) diem")
for (k, n) in ["cay chay", "gioi", "cham"].enumerated() {
    print("\(n): trai hon o \(leftWins[k]) doi, phai hon o \(rightWins[k]) doi, chenh nhat \(widest[k]), trung binh trai tru phai \(Double(means[k]) / 8)")
    check(k == 2 || (leftWins[k] >= 2 - k && rightWins[k] >= 2 - k), "\(n): moi duong hop voi it nhat \(2 - k) kieu doi")
    check(widest[k] <= 35 && abs(means[k]) <= (k == 2 ? 120 : 80), "\(n): hai duong khong lech nhau qua \(k == 2 ? 15 : 10) diem")
}
check(abs(mine - old) <= 24, "chon dung duong: do kho khong lech san cu qua 3 diem")
check(drop <= 15, "khong kieu doi nao bi bo roi")
if bad > 0 { exit(1) }
