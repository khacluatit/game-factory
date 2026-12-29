import Foundation

// Các vai người chơi AI, chạy trên luật thật. Tham số hành vi là GIẢ ĐỊNH, không đo từ người thật.
// swiftc -O Sources/GameLogic.swift Tests/personas/main.swift -o p && ./p Resources/balance.json
let balance = try JSONDecoder().decode(Balance.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))

enum Aim { case random, nearest, danger }
struct Persona {
    var name: String
    var react: Double          // giây giữa hai lần chạm
    var err: Double            // lệch ngón tay (điểm)
    var idle: Double           // xác suất bỏ lỡ một nhịp
    var aim: Aim
    var repair: Double, upgrade: Double, rebuild: Double // xác suất nhớ làm mỗi việc khi nghỉ
    var learn: Double          // phản xạ nhanh lên sau mỗi lượt
    var patience: Int          // thua liền bao nhiêu lượt thì bỏ
    var layouts: [[BuildKind?]]
    var smart: Bool            // chọn thẻ hợp với trại
}
let T = BuildKind.tower, F = BuildKind.fence
let TT: [BuildKind?] = [nil, nil, T, T], FFT: [BuildKind?] = [F, F, T, nil], TTf: [BuildKind?] = [T, T, nil, nil], FF: [BuildKind?] = [F, F, nil, nil], FT: [BuildKind?] = [F, nil, nil, T], Tb: [BuildKind?] = [T, nil, T, nil]
let people = [
    Persona(name: "1 Be 7 tuoi", react: 3.5, err: 45, idle: 0.35, aim: .random, repair: 0.2, upgrade: 0.2, rebuild: 0.4, learn: 0.96, patience: 3, layouts: [TTf, FF, FT, Tb, TT], smart: false),
    Persona(name: "2 Nguoi it choi game", react: 2.8, err: 25, idle: 0.2, aim: .nearest, repair: 0.6, upgrade: 0.4, rebuild: 0.7, learn: 0.94, patience: 3, layouts: [TTf, FFT, TT, FT], smart: false),
    Persona(name: "3 Choi giai tri", react: 1.8, err: 15, idle: 0.1, aim: .nearest, repair: 0.9, upgrade: 0.7, rebuild: 0.9, learn: 0.93, patience: 5, layouts: [TT, FFT, TTf], smart: true),
    Persona(name: "4 Quen game thu thanh", react: 1.0, err: 10, idle: 0.03, aim: .danger, repair: 1, upgrade: 1, rebuild: 1, learn: 0.95, patience: 8, layouts: [TT, FFT], smart: true),
    Persona(name: "5 Bro", react: 0.3, err: 4, idle: 0, aim: .danger, repair: 1, upgrade: 1, rebuild: 1, learn: 1, patience: 15, layouts: [TT, FFT], smart: true),
    Persona(name: "6 Luoi, xay xong bo tay", react: -1, err: 0, idle: 0, aim: .danger, repair: 1, upgrade: 1, rebuild: 1, learn: 1, patience: 3, layouts: [TT, FFT], smart: true),
]

struct Result { var won = false, stars = 0, wave = 0; var fight = 0.0, near = 0.0; var heroDmg = 0, allDmg = 0, down = 0; var fire = 0.0; var ups = 0 }

func run(_ p: Persona, _ layout: [BuildKind?], seed: UInt64, react: Double? = nil, hard: Bool = false, card fixed: Card? = nil) -> Result {
    let g = GameLogic(balance: balance, seed: seed, hard: hard)
    var r = SeededRandom(seed: seed &* 7919 &+ 13)
    func chance(_ x: Double) -> Bool { Double.random(in: 0..<1, using: &r) < x }
    g.collectAllNow()
    for (i, k) in layout.enumerated() { if let k = k { _ = g.build(k, at: i) } }
    g.moveHero(to: Vec(x: 195, y: 560))
    for _ in 0..<60 { g.step(0.05) }
    g.startWave()
    var out = Result(), timer = 0.0
    let base = react ?? p.react
    loop: for _ in 0..<30_000 {
        switch g.phase {
        case .won: out.won = true; break loop
        case .lost(let w): out.wave = w + 1; break loop
        case .prep: break loop
        case .cards:
            let best: Card = g.count(.fence) >= 2 ? .fence : .tower
            g.choose(fixed ?? (p.smart ? best : (Card.allCases.randomElement(using: &r) ?? .tower)))
        case .rest:
            if chance(p.repair) { for s in 0..<4 { if let b = g.buildings[s], b.alive, b.hp < b.maxHP * 0.5 { _ = g.repair(s) } } }
            if chance(p.rebuild) {
                let empty = [2, 3, 0, 1].filter { s in !g.buildings.contains { $0.map { $0.alive && GameLogic.lane(of: $0.slot) == GameLogic.lane(of: s) } ?? false } }
                for s in empty + [2, 3, 0, 1].filter({ !empty.contains($0) }) where g.canBuild(at: s) { _ = g.build(s >= 2 && g.canAfford(.tower) ? .tower : .fence, at: s) }
            }
            if chance(p.upgrade) { for s in [2, 3, 0, 1] where g.upgrade(s) { out.ups += 1 } }
            if chance(p.repair) { for _ in 0..<6 { for s in 0..<4 { if let b = g.buildings[s], b.maxHP - b.hp >= 30 { _ = g.repair(s) } } } }
            g.startWave()
        case .wave, .cleared:
            timer -= 0.05
            if base >= 0, timer <= 0 {
                timer = base * Double.random(in: 0.6...1.4, using: &r)
                if !chance(p.idle) {
                    let e: Enemy?
                    switch p.aim {
                    case .random: e = g.enemies.randomElement(using: &r)
                    case .nearest: e = g.enemies.min { $0.pos.distance(to: g.heroPos) < $1.pos.distance(to: g.heroPos) }
                    case .danger: e = g.mostDangerous
                    }
                    if let e = e {
                        // Như trong app: chạm trúng (trong 46 điểm) thì đứng cạnh, trượt thì đi tới chỗ chạm
                        let q = Vec(x: e.pos.x + Double.random(in: -p.err...(p.err + 0.001), using: &r), y: e.pos.y + Double.random(in: -p.err...(p.err + 0.001), using: &r))
                        if q.distance(to: e.pos) < 46 {
                            let side: Double = g.heroPos.x < e.pos.x - 4 ? -1 : g.heroPos.x > e.pos.x + 4 ? 1 : (e.pos.x < 195 ? 1 : -1)
                            g.moveHero(to: Vec(x: e.pos.x + side * 48, y: e.pos.y + 4))
                        } else { g.moveHero(to: q) }
                    }
                }
            }
            if case .wave = g.phase { out.fight += 0.05; if g.enemies.contains(where: { $0.pos.distance(to: g.heroPos) <= 75 }) { out.near += 0.05 } }
            g.step(0.05)
        }
        for e in g.drainEvents() {
            switch e {
            case .heroHit: out.heroDmg += Int(balance.hero.damage * (g.card == .hero ? balance.cards.heroDamage : 1))
            case .enemyHit(_, let d): out.allDmg += d
            case .buildingDown: out.down += 1
            default: break
            }
        }
    }
    out.stars = g.stars
    out.fire = g.fireHP
    return out
}
func pc(_ a: Int, _ b: Int) -> Int { b == 0 ? 0 : Int((Double(a) / Double(b) * 100).rounded()) }
func med(_ v: [Int]) -> String { v.isEmpty ? "-" : String(v.sorted()[v.count / 2]) }

print("== A. LUOT DAU TIEN (600 luot moi vai, bo tri ngau nhien trong cac cach vai do hay chon)")
for p in people {
    var rs: [Result] = []
    for s in 1...600 { rs.append(run(p, p.layouts[s % p.layouts.count], seed: UInt64(s))) }
    let w = rs.filter { $0.won }, l = rs.filter { !$0.won }
    print("\(p.name): thang \(pc(w.count, 600))% | sao 1/2/3 trong luot thang \((1...3).map { k in pc(w.filter { $0.stars == k }.count, w.count) }) | thua o dot 1/2/3 \((1...3).map { k in pc(l.filter { $0.wave == k }.count, l.count) }) | danh \(Int(rs.map { $0.fight }.reduce(0, +) / 600))s | nhan vat co viec \(pc(Int(rs.map { $0.near }.reduce(0, +)), Int(rs.map { $0.fight }.reduce(0, +))))% | nhan vat gay \(pc(rs.map { $0.heroDmg }.reduce(0, +), rs.map { $0.allDmg }.reduce(0, +)))% sat thuong | sap \(String(format: "%.1f", Double(rs.map { $0.down }.reduce(0, +)) / 600)) | nang cap \(String(format: "%.1f", Double(rs.map { $0.ups }.reduce(0, +)) / 600))")
}

print("== B. THEO CACH XAY (400 luot)")
for p in people {
    print("\(p.name): " + [("2T sau", TT), ("2T truoc", TTf), ("2R+1T", FFT), ("2R", FF), ("1R+1T", FT), ("2T mot loi", Tb)].map { n, l in "\(n) \(pc((1...400).filter { run(p, l, seed: UInt64($0)).won }.count, 400))" }.joined(separator: " | "))
}

print("== C. CA HANH TRINH (500 nguoi moi vai): choi toi khi 3 sao, roi che do Kho; thua lien du so luot thi bo")
for p in people {
    var quit0 = 0, got1: [Int] = [], got3: [Int] = [], hardWin: [Int] = [], hard3: [Int] = [], quitHard = 0, plays: [Int] = [], first3 = 0
    for person in 1...500 {
        var r = SeededRandom(seed: UInt64(person) &* 104729)
        var react = p.react, lossRow = 0, n = 0, best = 0, li = Int.random(in: 0..<p.layouts.count, using: &r), hn = 0, hBest = 0
        while n < 40 {
            n += 1
            let hard = best == 3
            if hard { hn += 1 }
            let x = run(p, p.layouts[li], seed: UInt64(person * 1000 + n), react: react, hard: hard)
            react = p.react < 0 ? -1 : max(p.react * 0.6, react * p.learn)
            if x.won {
                lossRow = 0
                if !hard { if best == 0 { got1.append(n); if x.stars == 3 { first3 += 1 } }; if x.stars == 3 { got3.append(n) }; best = max(best, x.stars) }
                else { if hBest == 0 { hardWin.append(hn) }; hBest = max(hBest, x.stars); if hBest == 3 { hard3.append(hn); break } }
            } else {
                lossRow += 1
                li = (li + 1) % p.layouts.count
                if lossRow >= p.patience { if best == 0 { quit0 += 1 }; if hard && hBest == 0 { quitHard += 1 }; break }
            }
        }
        plays.append(n)
    }
    print("\(p.name): bo khi chua thang luot nao \(pc(quit0, 500))% | thang lan dau o luot thu (giua) \(med(got1)), \(pc(got1.count, 500))% nguoi | lan thang dau da 3 sao \(pc(first3, got1.count))% | dat 3 sao \(pc(got3.count, 500))% o luot \(med(got3)) | Kho: thang \(pc(hardWin.count, got3.count))% o luot \(med(hardWin)), bo \(pc(quitHard, got3.count))%, 3 sao \(pc(hard3.count, got3.count))% | tong luot giua \(med(plays))")
}

print("== D. BRO DO MOI CACH XAY (150 luot, phan xa 0,3s): thuong / kho")
let bro = people[4]
var rows: [(String, Int, Int)] = []
for a in [nil, T, F] as [BuildKind?] { for b in [nil, T, F] as [BuildKind?] { for c in [nil, T, F] as [BuildKind?] { for d in [nil, T, F] as [BuildKind?] {
    let l = [a, b, c, d]
    let w = l.compactMap { $0 }.map { $0 == T ? 40 : 30 }.reduce(0, +), s = l.compactMap { $0 }.map { $0 == T ? 30 : 10 }.reduce(0, +)
    if w > 100 || s > 60 { continue }
    let n = pc((1...150).filter { run(bro, l, seed: UInt64($0)).won }.count, 150), h = pc((1...150).filter { run(bro, l, seed: UInt64($0), hard: true).won }.count, 150)
    rows.append((l.map { $0 == nil ? "." : $0 == T ? "T" : "R" }.joined(), n, h))
} } } }
for x in rows.sorted(by: { $0.1 + $0.2 > $1.1 + $1.2 }) { print("\(x.0) \(x.1)/\(x.2)") }

print("== E. PHA GAME")
var only = bro; only.rebuild = 0; only.repair = 0; only.upgrade = 0
let N: [BuildKind?] = [nil, nil, nil, nil]
for (n, r) in [("bro", 0.3), ("kha", 1.0), ("vua", 1.8)] {
    let a = (1...400).map { run(only, N, seed: UInt64($0), react: r) }
    print("chi danh tay, khong xay gi, \(n): thang \(pc(a.filter { $0.won }.count, 400))% 3 sao \(pc(a.filter { $0.stars == 3 }.count, 400))%")
}
for (n, l) in [("2T", TT), ("2R+1T", FFT)] {
    var x = people[2]
    x.repair = 1; x.rebuild = 1; x.upgrade = 1
    let full = pc((1...800).filter { run(x, l, seed: UInt64($0)).won }.count, 800)
    x.upgrade = 0; let noUp = pc((1...800).filter { run(x, l, seed: UInt64($0)).won }.count, 800)
    x.upgrade = 1; x.repair = 0; let noRe = pc((1...800).filter { run(x, l, seed: UInt64($0)).won }.count, 800)
    x.repair = 1; x.rebuild = 0; let noBu = pc((1...800).filter { run(x, l, seed: UInt64($0)).won }.count, 800)
    x.repair = 0; x.upgrade = 0; let none = pc((1...800).filter { run(x, l, seed: UInt64($0)).won }.count, 800)
    print("gia tri tung tinh nang, vai 3, \(n): du ca \(full) | khong nang cap \(noUp) | khong sua \(noRe) | khong xay them \(noBu) | khong lam gi giua dot \(none)")
    x.repair = 1; x.rebuild = 1; x.upgrade = 1
    print("  the: " + Card.allCases.map { c in "\(c.rawValue) \(pc((1...800).filter { run(x, l, seed: UInt64($0), card: c).won }.count, 800))" }.joined(separator: " "))
}
// May rui: cung mot kieu choi, van nao bro cung thua ca hai cach xay?
var never = 0, neverHard = 0
for s in 1...300 {
    if ![TT, FFT].contains(where: { run(bro, $0, seed: UInt64(s)).won }) { never += 1 }
    if ![TT, FFT].contains(where: { run(bro, $0, seed: UInt64(s), hard: true).won }) { neverHard += 1 }
}
print("van ma bro thua voi ca 2 cach xay: thuong \(pc(never, 300))% kho \(pc(neverHard, 300))%")
