import Foundation
// Người chơi giả lập đi hết vòng lõi: đánh trại, nhận thưởng, nâng cấp, đánh trại khó hơn. Không phải người thật.
var bad = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "  ok   \(name)" : "::error::TEST SAI: \(name)"); if !ok { bad += 1 } }
func two(_ x: Double) -> String { String(format: "%.1f", x) }

// MARK: Người chơi

struct Hand { var name: String; var smart = true, out = true, shot = true, near = true; var miss = 0.0 }
let clumsy = Hand(name: "vung: chon bua, khong rut, khong ban", smart: false, out: false, shot: false, near: false)
let slow = Hand(name: "cham tay: lo 60% luc can bam", near: false, miss: 0.6)
let usual = Hand(name: "thuong: lo 30%", miss: 0.3)
let skilled = Hand(name: "gioi")
let stay = Hand(name: "gioi nhung o lai", out: false)
let usualStay = Hand(name: "thuong nhung o lai", out: false, miss: 0.3)

/// Thói quen nâng cấp: thích loại nào thì mua món rẻ nhất trong loại đó, hết tiền mới thôi.
struct Habit {
    var name: String
    var hero = false, tier = false, car = false
    var parts: [CarPart] = []
    func likes(_ i: WarItem) -> Bool {
        switch i {
        case .level, .star: return hero
        case .tier: return tier
        case .car: return car
        case .part(let p): return parts.contains(p)
        }
    }
}
let even = Habit(name: "can bang", hero: true, tier: true, car: true, parts: CarPart.allCases)
let heroOnly = Habit(name: "chi tuong", hero: true), tierOnly = Habit(name: "chi linh", tier: true)
let carOnly = Habit(name: "chi xe", car: true, parts: CarPart.allCases), never = Habit(name: "khong nang")

struct Life {
    /// Số trận đã đánh lúc hạ từng trại.
    var at: [Int] = []
    var fights = 0, wins = 0, ups = 0
    /// Nhiều nhất bao nhiêu trận thua ở cùng một trại trước khi hạ được, và nhiều nhất bao nhiêu trận thua liền nhau.
    var stuck = 0, row = 0
    /// Trong 15 trận đầu: số trận xong mà không mua được gì, và số trận chỉ mua được cấp tướng.
    var dry = 0, small = 0
    var laid = 0.0
}

func live(_ h: Hand, _ b: Habit, fights: Int, goal: Int = 20, seed: UInt64) -> Life {
    var s = WarSave(), o = Life(), now = 1000.0, losses = 0, row = 0, farm = false
    while o.fights < fights, s.beaten < min(goal, WarTune.camps) {
        s.rest(now)
        // Có người nằm nhiều mà đủ Tiếp Tế thì gọi dậy; không đủ thì cứ đánh với số quân còn lại, không ngồi chờ
        if s.laid.max()! > 30 { s.mend() }
        let camp = farm ? s.beaten - 1 : s.beaten, k = seed &* 1000 &+ UInt64(o.fights)
        let w = s.war(camp, seed: k)
        var p = WarPilot(seed: k)
        p.smart = h.smart; p.out = h.out; p.shot = h.shot; p.near = h.near; p.miss = h.miss
        while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
        now += w.time + 30
        o.fights += 1
        let won = w.result == true, old = s.beaten
        s.finish(w, camp: camp, now: now)
        if won { o.wins += 1; row = 0 } else { row += 1; o.row = max(o.row, row) }
        if s.beaten > old { o.at.append(o.fights); losses = 0 }
        if !farm, !won { losses += 1; o.stuck = max(o.stuck, losses) }
        // Thua hai trận ở một trại thì quay về trại cũ kiếm đồ một trận rồi thử lại
        if farm { farm = false } else if !won, losses % 2 == 0, s.beaten > 0 { farm = true }
        o.laid += s.laid.reduce(0, +)
        var n = 0, big = false
        while let i = s.items.filter({ b.likes($0) && s.block($0) == nil }).min(by: { price(s, $0) < price(s, $1) }) {
            s.upgrade(i); n += 1
            if case .level = i {} else { big = true }
        }
        o.ups += n
        if o.fights <= 15 { if n == 0 { o.dry += 1 }; if !big { o.small += 1 } }
        // Mỗi lượt chơi sáu trận rồi nghỉ ba giờ
        if o.fights % 6 == 0 { now += 3 * 3600 }
    }
    return o
}
/// Sao tốn Huy Hiệu riêng, có là nâng.
func price(_ s: WarSave, _ i: WarItem) -> Int { if case .star = i { return 0 }; return s.cost(i) }

struct Crowd {
    let lives: [Life]
    let fights: Int
    init(_ h: Hand, _ b: Habit, fights: Int = 100, goal: Int = 20, n: Int = 60) { self.fights = fights; lives = (1...n).map { live(h, b, fights: fights, goal: goal, seed: UInt64($0)) } }
    /// Số trận của người đứng giữa để hạ xong trại thứ `k`; nil là hơn nửa chưa tới.
    func need(_ k: Int) -> Int? { let x = lives.map { $0.at.count >= k ? $0.at[k - 1] : Int.max }.sorted()[lives.count / 2]; return x == Int.max ? nil : x }
    func share(_ f: (Life) -> Bool) -> Double { Double(lives.filter(f).count) / Double(lives.count) }
    func mean(_ f: (Life) -> Double) -> Double { lives.map(f).reduce(0, +) / Double(lives.count) }
    func top(_ part: Double, _ f: (Life) -> Int) -> Int { lives.map(f).sorted()[min(lives.count - 1, Int(Double(lives.count) * part))] }
    var far: Double { mean { Double($0.at.count) } }
    /// Trung bình hạ được bao nhiêu trại sau `n` trận đầu.
    func after(_ n: Int) -> Double { mean { Double($0.at.filter { $0 <= n }.count) } }
    func line(_ name: String) -> String {
        "\(name): trai 10 sau \(need(10).map(String.init) ?? "-") tran, trai 20 sau \(need(20).map(String.init) ?? "-") | \(fights) tran ha \(two(far)) trai | thang \(Int(100 * mean { Double($0.wins) / Double($0.fights) }))% | thua o mot trai: giua \(top(0.5) { $0.stuck }), 95% \(top(0.95) { $0.stuck }), nhieu nhat \(top(1) { $0.stuck }); thua lien \(top(1) { $0.row }) | nang \(two(mean { Double($0.ups) / Double($0.fights) })) mon/tran | 15 tran dau: \(two(mean { Double($0.dry) })) tran khong mua duoc gi, \(two(mean { Double($0.small) })) tran chi them cap tuong | nam Cap Cuu \(Int(mean { $0.laid / Double($0.fights) }))"
    }
}

// MARK: Kiểm luật

print("== A. Luat luu va nang cap")
func fight(_ s: WarSave, _ camp: Int, seed: UInt64, out: Bool = true) -> SiegeWar {
    let w = s.war(camp, seed: seed); var p = WarPilot(seed: seed); p.out = out
    while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
    return w
}
do {
    var rich = WarSave(); rich.supply = 1_000_000; rich.scrap = 1_000_000; rich.badges = [0: 999, 1: 999, 2: 999]
    // Mua từng món tới trần: mỗi lần trừ đúng giá một lần, chỉ đổi đúng món đó
    var once = true, steps = 0
    for i in rich.items {
        while true {
            if case .needCar? = rich.block(i) { rich.upgrade(.car) ; continue }
            guard rich.block(i) == nil else { break }
            var want = rich; let c = rich.cost(i)
            switch i {
            case .level(let l): want.supply -= c; var f = want.hero(l); f.level += 1; want.heroes[l] = f
            case .star(let l): want.badges[l]! -= c; var f = want.hero(l); f.star += 1; want.heroes[l] = f
            case .tier(let a): want.supply -= c; want.tiers[a.rawValue] += 1
            case .car: want.scrap -= c; want.car += 1
            case .part(let p): want.scrap -= c; want.parts[p.rawValue] += 1
            }
            if !rich.upgrade(i) || rich != want || c <= 0 { once = false }
            steps += 1
        }
    }
    check(once && steps > 90, "moi lan nang tru dung gia mot lan, chi doi dung mon do (\(steps) lan)")
    check(rich.items.allSatisfy { rich.block($0) == .full } && rich.car == WarTune.carMax && rich.parts.allSatisfy { $0 == WarTune.partMax }, "moi mon toi tran thi bao da day")
    let top = rich; for i in rich.items { rich.upgrade(i) }
    check(rich == top, "toi tran thi bam nua khong mat do")

    var poor = WarSave(); let empty = poor
    check(poor.items.allSatisfy { !poor.upgrade($0) } && poor == empty, "khong du do thi khong nang duoc, khong mat gi")
    check(poor.block(.car) == .short && poor.block(.level(0)) == .short && poor.block(.part(.pot)) == .needCar(2), "ly do chan: thieu do, xe chua du cap")
    poor.scrap = poor.cost(.car) - 1; check(!poor.upgrade(.car), "thieu mot Phe Lieu van khong nang duoc")
    poor.scrap += 1; check(poor.upgrade(.car) && poor.scrap == 0 && poor.car == 2, "du dung gia thi nang duoc, con 0")
    poor.scrap = 10_000; check(poor.upgrade(.part(.bed)) && poor.block(.part(.bed)) == .needCar(4) && !poor.upgrade(.part(.bed)), "phu tung can xe len hai cap moi them mot nac")

    var s = WarSave(); s.supply = 500; s.scrap = 500; s.badges = [1: 12]
    for i in s.items { s.upgrade(i) }
    s.laid = [12.5, 0, 40]; s.clock = 77; s.beaten = 6; s.fights = 9
    check(try! JSONDecoder().decode(WarSave.self, from: JSONEncoder().encode(s)) == s, "luu va mo lai dung het")
    let old = try? JSONDecoder().decode(WarSave.self, from: Data(#"{"supply":31,"car":4}"#.utf8))
    check(old?.supply == 31 && old?.car == 4 && old?.parts == [0, 0, 0] && old?.leads == [1, 0, 2] && old?.beaten == 0, "ban luu cu thieu truong van mo duoc, giu so cu")
    check((try? JSONDecoder().decode(WarSave.self, from: Data("{}".utf8))) == WarSave(), "ban luu rong thi nhu moi choi")
}
do {
    var s = WarSave(); s.laid = [75, 30, 0]; s.rest(1000)
    check(s.laid == [75, 30, 0], "lan dau chi ghi gio, khong tru")
    s.rest(1000 + 600)
    check(abs(s.laid[0] - (75 - 10 * WarTune.gravePerMinute)) < 1e-9 && s.laid[1] == 0 && s.laid[2] == 0, "nam Cap Cuu day dan theo gio that, khong am")
    let mid = s.laid; s.rest(500); check(s.laid == mid, "van dong ho lui khong lam sai")
    s.rest(500 + 86400); check(s.laid == [0, 0, 0], "de qua dem thi day het")
    s.laid = [50, 20, 5]; s.supply = s.mendCost - 1
    check(!s.mend() && s.laid == [50, 20, 5], "thieu Tiep Te thi khong goi day duoc")
    s.supply += 1; check(s.mendCost == Int((75 / WarTune.mendPer).rounded(.up)) && s.mend() && s.supply == 0 && s.laid == [0, 0, 0], "tra du thi ca Cap Cuu day ngay, tru mot lan")
    check(!s.mend(), "khong ai nam thi khong thu gi")

    var calm = true, cap = true, hurt = false, again = true
    for k in 1...20 {
        for c in 0..<WarTune.gentle { var s = WarSave(); let w = fight(s, c, seed: UInt64(k), out: false); let p = s.finish(w, camp: c, now: 1000); if p.laid != 0 || s.laid != [0, 0, 0] { calm = false } }
        var s = WarSave(); s.parts[2] = 5
        for j in 0..<6 {
            let w = fight(s, 9, seed: UInt64(k * 10 + j), out: false); s.finish(w, camp: 9, now: 1000)
            for i in 0..<3 { if s.laid[i] > s.men * WarTune.graveLimit + 1e-9 { cap = false } }
            if s.laid.reduce(0, +) > 0 { hurt = true }
            if !Arm.allCases.allSatisfy({ s.kit($0).ready >= Double(SiegeRule.least) }) { again = false }
        }
    }
    check(calm, "\(WarTune.gentle) trai dau khong ai phai nam Cap Cuu"); check(cap && hurt, "sau do nguoi nam co that va khong qua tran")
    check(again, "nam Cap Cuu day tran thi ca ba doi van ra tran duoc, khong bat cho")

    // Thưởng: lần đầu đủ phần, đánh lại và thua được một phần, mọi trận đều có gì đó
    var a = WarSave(); let w = fight(a, 0, seed: 1), first = a.finish(w, camp: 0, now: 1000), b0 = a.badges
    let twice = a.finish(fight(a, 0, seed: 2), camp: 0, now: 1100)
    check(w.result == true && a.beaten == 1 && a.fights == 2 && first.supply == Int(WarTune.supplyBase) && twice.supply == Int((WarTune.supplyBase * WarTune.again).rounded()) && twice.badge == 0 && a.badges == b0 && a.supply == first.supply + twice.supply, "danh lai trai cu duoc mot phan, khong them Huy Hieu")
    var d = WarSave(); let lose = fight(d, 15, seed: 3), pay = d.finish(lose, camp: 15, now: 1000)
    check(d.cracks == 1 && abs(d.crack(0) - 0.03) < 1e-9 && d.crack(1) == 0 && d.need(0) < WarSave().need(0), "thua thi trai dang danh yeu di 3%, trai khac khong doi")
    for k in 0..<9 { d.finish(fight(d, 15, seed: UInt64(k + 20)), camp: 15, now: 1000) }
    check(abs(d.crack(0) - 0.15) < 1e-9, "Vet nut toi da 15%"); d.finish(fight(d, 0, seed: 5), camp: 0, now: 1000)
    check(d.beaten != 1 || d.cracks == 0, "ha duoc trai thi Vet nut ve 0")
    d = WarSave(); d.finish(lose, camp: 15, now: 1000)
    do {
        let bad = #"{"leads":[1],"tiers":[],"parts":[1,2],"laid":[-5,0,0],"beaten":-3,"car":0,"supply":-9}"#
        let x = try! JSONDecoder().decode(WarSave.self, from: Data(bad.utf8))
        check(x.leads == [1, 0, 2] && x.tiers == [1, 1, 1] && x.parts == [0, 0, 0] && x.laid == [0, 0, 0] && x.beaten == 0 && x.car == 1 && x.supply == 0 && x.strength == 1000, "ban luu hong van mo duoc, ve muc dau")
        var top = WarSave(); top.beaten = WarTune.camps - 1; top.supply = 9_999_999; top.scrap = 9_999_999
        for l in top.leads { top.badges[l] = WarTune.badge * (WarTune.camps - 1) }
        while let i = top.items.first(where: { top.block($0) == nil }) { top.upgrade(i) }
        let n = (1...60).filter { k in let w = top.war(WarTune.camps - 1, seed: UInt64(k)); var p = WarPilot(seed: UInt64(k)); p.miss = 0.3; while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }; return w.result! }.count
        print("trai cuoi, nang het, nguoi thuong: thang \(n * 100 / 60)%, suc \(top.strength) / can \(top.need(WarTune.camps - 1))")
        check(n >= 20, "trai cuoi van ha duoc khi da nang het")
        for (m, set) in [("khong nang", WarSave()), ("nang het", top)] { for q in CarPart.allCases { let y = set.after(q); check(y >= set.strength, "\(m): mon \(q) khong lam so Suc tut") } }
    }
    check(lose.result == false && d.beaten == 0 && pay.supply > 0 && pay.scrap > 0 && pay.badge == 0, "thua van co Tiep Te va Phe Lieu, trai ke chua mo")
}
do {
    // Không mang đồ gì thì trận y như bản trước, so với số CI của 0.8.10 và 0.8.11
    var same = true
    for k in 1...30 {
        let g = [1.15, 1.35, 1.5][k % 3]
        let u = SiegeWar(grit: g, seed: UInt64(k)), v = SiegeWar(grit: g, kits: Arm.allCases.map { _ in ArmKit() }, pot: 1, pace: 1, seed: UInt64(k))
        for w in [u, v] { var p = WarPilot(seed: UInt64(k)); while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() } }
        if u.result != v.result || u.time != v.time || u.convoys != v.convoys || u.foes != v.foes || u.report != v.report { same = false }
    }
    check(same, "doi moi choi (moi thu cap 1) danh y het tran khong mang do")
    func sum(_ g: Double, near: Bool, miss: Double) -> [Int] {
        var won = 0, time = 0.0, trips = 0
        for k in 1...120 { let w = SiegeWar(grit: g, seed: UInt64(k)); var p = WarPilot(seed: UInt64(k)); p.near = near; p.miss = miss; while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }; if w.result! { won += 1 }; time += w.time; trips += w.trips }
        return [won * 100 / 120, Int(time / 120), trips / 120]
    }
    check(sum(1.5, near: false, miss: 0.3) == [37, 199, 11] && sum(1.5, near: true, miss: 0.3) == [77, 176, 11] && sum(1.6, near: true, miss: 0) == [79, 186, 13] && sum(1.35, near: true, miss: 0) == [100, 68, 8], "khong mang do thi ti le thang, so giay, so chuyen dung nhu ban 0.8.10")
}

extension WarSave {
    func after(_ p: CarPart) -> Int { var s = self; s.scrap = 1 << 40; s.car = WarTune.carMax; let base = s.strength; s.upgrade(.part(p)); return strength + s.strength - base }
}
// MARK: Người chơi đi hết thang trại

print("== B. Tay choi khac nhau, cung nang can bang, 100 tran (gia lap, khong phai nguoi that)")
let u = Crowd(usual, even, n: 100), g = Crowd(skilled, even), c = Crowd(clumsy, even), l = Crowd(slow, even), st = Crowd(stay, even), us = Crowd(usualStay, even)
for (h, x) in [(clumsy, c), (slow, l), (usual, u), (skilled, g), (stay, st), (usualStay, us)] { print(x.line(h.name)) }
let ten = u.need(10) ?? 999, twenty = u.need(20) ?? 999
check(u.share { $0.at.count >= 3 && $0.at[2] == 3 } >= 0.99, "nguoi thuong thang lien ba trai dau")
check((15...25).contains(ten), "nguoi thuong xong trai 10 trong 15 den 25 tran (\(ten))")
check((45...80).contains(twenty), "nguoi thuong xong trai 20 trong 45 den 80 tran (\(twenty))")
check(u.mean { Double($0.dry) } <= 1, "15 tran dau: nguoi thuong gan nhu tran nao cung nang duoc it nhat mot mon")
check((g.need(20) ?? 999) < twenty && twenty < (l.need(20) ?? 999) && u.after(twenty) >= c.after(twenty) + 6, "tay nghe co gia: luc nguoi thuong xong trai 20 thi nguoi choi vung moi ha \(two(c.after(twenty))) trai")
check(Double(st.need(20) ?? 999) >= 1.2 * Double(g.need(20) ?? 999) && Double(us.need(20) ?? 999) >= 1.1 * Double(twenty), "rut dung loi hon o lai, tinh ca chang")
// Mục tiêu "không quá khoảng 4": chưa đạt thì in ra, không sửa cách đếm cho đẹp
let heavy = u.share { $0.stuck > 4 }
print("  \(heavy <= 0.05 ? "dat " : "CHUA DAT") khong qua 4 tran thua o mot trai: \(Int((100 * heavy).rounded()))% nguoi thuong co it nhat mot trai thua tren 4 tran (dem ca khi xen mot tran danh trai cu)")
check(u.top(0.95) { $0.stuck } <= 7 && u.top(0.5) { $0.stuck } <= 5, "nguoi thuong khong bi chan qua lau: giua 5, 95% khong qua 7 tran thua o mot trai")

print("== C. Nguoi thuong, thoi quen nang khac nhau, 70 tran (gia lap)")
let pool = [even, heroOnly, tierOnly, carOnly, never].map { ($0.name, Crowd(usual, $0, fights: 70, goal: 30, n: 30)) }
for (n, x) in pool { print(x.line(n)) }
let best = pool[0].1.far
check(pool[1...].allSatisfy { $0.1.far <= best - 5 }, "nang can bang hon han moi kieu chi nang mot loai")
check(pool[4].1.lives.allSatisfy { (4...7).contains($0.at.count) }, "khong nang gi thi dung o trai 4 den 7")
let lazy = Crowd(clumsy, never, fights: 40, n: 30); print(lazy.line("vung va khong nang"))
for (n, h) in [("bo tuong", Habit(name: "", tier: true, car: true, parts: CarPart.allCases)), ("bo linh", Habit(name: "", hero: true, car: true, parts: CarPart.allCases)), ("bo xe", Habit(name: "", hero: true, tier: true))] { print(Crowd(usual, h, n: 40).line(n)) }

print("== D. Ba mon cua Xe Lua, nguoi thuong (gia lap)")
let sets: [(String, [CarPart])] = [("khong mon nao", []), ("chi Noi ap suat", [.pot]), ("chi Dau may", [.engine]), ("chi Thung xe", [.bed]), ("du ba mon", CarPart.allCases)]
let cars = sets.map { s in Crowd(usual, Habit(name: "", hero: true, tier: true, car: true, parts: s.1), n: 100) }
for (k, x) in cars.enumerated() { print(x.line(sets[k].0)) }
let runs = cars.map { Double($0.need(20) ?? 999) }
check(runs[1...3].allSatisfy { $0 < runs[0] }, "mon nao mua cung dang: xong trai 20 som hon khong mua")
check(runs[1...3].allSatisfy { $0 > runs[4] }, "khong mon nao mot minh bang du ba mon")
check(runs[1...3].max()! <= 1.25 * runs[1...3].min()!, "ba mon chenh nhau khong qua 25%")

print("== E. Bang so")
do {
    var s = WarSave(); s.supply = 9_999_999; s.scrap = 9_999_999
    var car: [String] = [], sum = 0
    while s.block(.car) == nil { let c = s.cost(.car); s.upgrade(.car); sum += c; if [2, 5, 8, 10, 15, 16, 20, 24, 25, 30].contains(s.car) { car.append("cap \(s.car): \(c) (tong \(sum))") } }
    print("xe, Phe Lieu: " + car.joined(separator: ", "))
    var part: [Int] = []; while s.block(.part(.pot)) == nil { part.append(s.cost(.part(.pot))); s.upgrade(.part(.pot)) }
    print("phu tung, Phe Lieu: \(part) tong \(part.reduce(0, +))")
    var tier: [Int] = []; while s.block(.tier(.pot)) == nil { tier.append(s.cost(.tier(.pot))); s.upgrade(.tier(.pot)) }
    print("bac linh, Tiep Te: \(tier) tong \(tier.reduce(0, +))")
    func pay(_ b: Double, _ g: Double, _ c: Int) -> Int { Int((b * pow(g, Double(c))).rounded()) }
    print("trai 1, 5, 10, 15, 20: suc \([0, 4, 9, 14, 19].map { WarSave().need($0) }), Tiep Te \([0, 4, 9, 14, 19].map { pay(WarTune.supplyBase, WarTune.supplyGrow, $0) }), Phe Lieu \([0, 4, 9, 14, 19].map { pay(WarTune.scrapBase, WarTune.scrapGrow, $0) })")
}
if bad > 0 { exit(1) }
