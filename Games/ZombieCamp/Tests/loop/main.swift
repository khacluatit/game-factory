import Foundation
// Người chơi giả lập sống nhiều ngày trong doanh trại: xây nhà, luyện lính, chờ giờ, tăng tốc, đánh trại. Không phải người thật.
var bad = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "  ok   \(name)" : "::error::TEST SAI: \(name)"); if !ok { bad += 1 } }
func two(_ x: Double) -> String { String(format: "%.1f", x) }

struct Hand { var name: String; var smart = true, out = true, shot = true, near = true; var miss = 0.0 }
let clumsy = Hand(name: "vung", smart: false, out: false, shot: false, near: false)
let usual = Hand(name: "thuong", miss: 0.3), skilled = Hand(name: "gioi")

@discardableResult func play(_ w: SiegeWar, _ h: Hand, _ seed: UInt64) -> Bool {
    var p = WarPilot(seed: seed); p.smart = h.smart; p.out = h.out; p.shot = h.shot; p.near = h.near; p.miss = h.miss
    while w.result == nil { p.think(w, 0.05); w.step(0.05); _ = w.drain() }
    return w.result!
}

// MARK: A. Luật

print("== A. Luat")
do {
    var s = WarSave(); s.supply = 1_000_000; s.scrap = 1_000_000
    check(s.block(.house(.pot)) == .need(.hq, 2), "trai linh khong vuot nha chinh")
    check(s.upgrade(.house(.hq), now: 0) && s.block(.house(.hq)) == .busy && s.jobs.count == 1, "nha chinh vao hang cho, mot doi tho")
    let sup = s.supply; check(!s.upgrade(.house(.pot), now: 0) && s.supply == sup, "dang xay thi khong xay them, khong mat do")
    s.settle(s.jobs[0].end - 1); check(s.hq == 1, "chua toi gio thi chua len cap")
    s.settle(s.jobs[0].end); check(s.hq == 2 && s.jobs.isEmpty, "toi gio thi len cap")
    check(s.block(.house(.hq)) == .need(WarSave.gates(2)[0], 2), "nha chinh cap 2 cho mot nha khac theo kip")
    check((1...30).map { WarSave.tier($0) } == (1...30).map { ($0 + 2) / 3 } && WarSave.tier(18) == 6 && WarSave.tier(30) == 10, "bac linh theo cap trai linh nhu Dark War: 18 bac 6, 30 bac 10")

    var t = WarSave(); t.supply = 10_000; let n = t.men(.pot)
    check(!t.train(.pot, t.batch(.pot) + 1, now: 0), "khong luyen qua mot dot")
    check(t.train(.pot, t.batch(.pot), now: 0) && !t.train(.pot, 1, now: 0) && t.train(.bike, 10, now: 0), "moi trai linh mot hang cho rieng")
    t.settle(1e9); check(t.men(.pot) == n + t.batch(.pot) && t.troops[0][0] == t.men(.pot), "linh moi dung bac cua trai linh")
    t.houses = [4, 4, 4, 4, 4, 4]
    check(t.train(.pot, 20, now: 0), "luyen bac 2"); t.settle(1e9); check(t.troops[0][1] == 20, "trai cap 4 ra linh bac 2")
    let old = t.troops[0][0], pay = t.supply; check(t.oldest(.pot) == 1 && t.promote(.pot, tier: 1, 30, now: 0) && t.troops[0][0] == old - 30, "nang bac: linh cu roi doi trong luc luyen")
    check(pay - t.supply == t.promotePrice(1, 30) && t.promotePrice(1, 30) < t.trainPrice(2, 30), "nang bac re hon luyen moi"); t.settle(1e9); check(t.troops[0][1] == 50 && t.troops[0][0] == old - 30, "nang xong len dung mot bac")
    check(!t.promote(.pot, tier: 2, 10, now: 0), "khong nang qua bac cua trai linh")

    var r = WarSave(); r.supply = 1_000_000; r.scrap = 1_000_000; r.houses = [13, 13, 11, 13, 13, 13]
    r.upgrade(.house(.bike), now: 1000); let w = r.jobs[0].work, e = r.jobs[0].end
    check(r.help(w) && !r.help(w) && r.jobs[0].end <= e - 30, "nho giup mot lan moi viec")
    let have = r.rush; check(!r.hurry(w, .train, 0) && r.rush == have, "phieu luyen khong dung cho xay")
    r.rush = [[9, 9, 9, 9], [3, 3, 3, 3], [0, 0, 0, 0], [0, 0, 0, 0]]
    let plan = r.plan(r.jobs[0], now: 1000), cut = plan.reduce(0.0) { $0 + Double($1.2 * WarTune.rushSizes[$1.1]) * 60 }, left = r.jobs[0].left(1000)
    check(cut >= left - 60 && cut <= left + 60, "chon phieu vua du: con \(Int(left)) giay, dung \(Int(cut))")
    for p in plan { r.hurry(w, p.0, p.1, p.2) }
    r.gems = 0; check(r.gemCost(r.jobs[0], now: 1000) == 0 && r.finish(w, now: 1000) && r.gems == 0, "duoi mot phut thi xong mien phi")
    r.settle(1000); check(r.level(.bike) == 12, "xong thi len cap")
    r.upgrade(.house(.pot), now: 2000); check(r.jobs.isEmpty, "van bi nha chinh chan")
    r.train(.pot, 100, now: 2000); let cost = r.gemCost(r.jobs[0], now: 2000); r.gems = cost - 1
    check(cost > 0 && !r.finish(r.jobs[0].work, now: 2000), "thieu Tinh Thach thi khong xong ngay"); r.gems = cost; check(r.finish(r.jobs[0].work, now: 2000) && r.gems == 0, "du thi xong, tru dung")

    var h = WarSave(); h.supply = 100_000; h.ward[0][0] = h.beds + 20
    let over = h.healPrice(h.pick(h.laid)), n0 = h.laid; h.ward[0][0] = h.beds; let fit = h.healPrice(h.pick(h.beds)); h.ward[0][0] = n0; check(Double(over) / Double(h.laid) > Double(fit) / Double(h.beds) * 1.1, "tran sang Cap Cuu thi chua dat hon")
    let m = h.men(.pot), q = h.laid; check(h.heal(q, now: 0) && h.laid == 0 && !h.heal(1, now: 0), "chua mot dot mot luc"); h.settle(1e9); check(h.men(.pot) == m + q, "chua xong ve lai doi")
    var g = WarSave(); g.supply = 0; g.ward[1][2] = 50; check(g.healable == 0 && !g.heal(10, now: 0), "het Tiep Te thi khong chua duoc")

    var c = WarSave(); c.tickets = 500; var s1 = 0, gap = 0, worst = 0
    for k in 0..<500 { let who = c.recruit(seed: UInt64(k) &* 7919 &+ 11)!; if Champ.all[who].grade == .s { s1 += 1; gap = 0 } else { gap += 1; worst = max(worst, gap) } }
    check(worst < WarTune.pity && c.recruit(seed: 1) == nil, "chieu mo: nhieu nhat \(WarTune.pity) luot phai co hang S; 500 luot ra \(s1)")
    check(c.upgrade(.unlock(0), now: 0) && c.own(0) && c.block(.unlock(0)) == .full, "du manh thi co tuong S")
    check(c.block(.level(6)) == (c.own(6) ? nil : .locked), "chua co tuong thi khong len cap duoc")
    var b = WarSave(); let one = b.lead(.pot); b.champs[0].own = true; b.champs[1].own = true; check(b.bond(.pot) && b.lead(.pot) > one * 1.15, "du ba tuong cung binh chung duoc them 15%")
    var y = WarSave(); y.settle(1000); y.gather(1000); check(y.stored(1000 + 3600).supply == Int(WarTune.yieldSupply * 1.05) && y.stored(1e9).full, "kho sinh do theo gio va co tran")
    check(y.daily(5) && !y.daily(5) && y.daily(6), "qua moi ngay mot lan")

    // Lính không tự sinh ra hay biến mất: trước trận = sau trận + Trạm Xá + mất hẳn
    var even = true, lost = 0, cap = true
    for k in 1...40 {
        var z = WarSave(); z.houses = [10, 10, 10, 10, 3, 10]; z.troops = [[90, 60, 80, 0, 0, 0, 0, 0, 0, 0], [0, 0, 200, 50, 0, 0, 0, 0, 0, 0], [300, 0, 0, 0, 0, 0, 0, 0, 0, 0]]
        for _ in 0..<4 {
            let before = WarSave.sum(z.troops) + z.laid; let w = z.war(9, seed: UInt64(k)); play(w, clumsy, UInt64(k)); let p = z.finish(w, camp: 9, now: 0); lost += p.lost
            if WarSave.sum(z.troops) + z.laid + p.lost != before || z.troops.joined().contains(where: { $0 < 0 }) { even = false }
            if z.laid > z.beds + z.icu { cap = false }
            if !z.canFight { break }
        }
    }
    check(even, "so linh truoc va sau tran khop"); check(cap && lost > 0, "Tram Xa va Cap Cuu day thi moi mat linh (\(lost))")
    do {
        // QA vòng 1: chữa xong giữa trận thì trả giường; chia đợt nhỏ không né được giờ; vặn đồng hồ lùi không khóa việc; phiếu không dùng phí
        var v = WarSave(); v.supply = 9999; v.houses[4] = 3; v.ward[0][0] = 200; v.heal(200, now: 0); let end = v.jobs[0].end
        check(v.room(end - 1) == v.beds + v.icu - 200 && v.room(end) == v.beds + v.icu, "chua xong giua tran thi tra lai giuong")
        v = WarSave(); v.supply = 9999; v.train(.pot, 4, now: 0); check(v.gemCost(v.jobs[0], now: 0) > 0, "dot luyen nho khong duoc mien phi")
        v = WarSave(); v.supply = 9999; v.scrap = 999; v.settle(1e8); v.upgrade(.house(.hq), now: 1e8); let gap = v.jobs[0].end - 1e8; v.daily(1157); v.settle(1e8 - 180, day: 1157); check(!v.daily(1157), "van lui vai phut khong duoc nhan qua lan nua"); v.settle(1e6)
        check(abs(v.jobs[0].end - 1e6 - gap) < 1 && v.gathered <= 1e6 && v.gift <= Int(1e6 / 86400) && v.stored(1e6 + 7200).supply > 0, "van dong ho lui: viec, kho, qua van chay")
        v = WarSave(); v.rush = [[0, 2, 1, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
        let p = v.plan(Job(work: .train(.pot, tier: 1, n: 1), start: 0, end: 720), now: 0); check(p.count == 1 && p[0].1 == 2 && p[0].2 == 1, "con 12 phut thi chi dung mot phieu 15 phut")
        v = WarSave(); v.ward[0][0] = v.beds + 40; let whole = v.healPrice(v.pick(v.laid)), one = v.healPrice(v.pick(v.laid / 2)); check(one * 2 >= whole - 2, "phi Cap Cuu tinh theo so dang nam")
        v = WarSave(); v.beaten = 5; var t0 = v.tickets; for k in 1...30 { v.troops = WarSave().troops; v.ward = WarSave().ward; let w = v.war(0, seed: UInt64(k)); play(w, usual, UInt64(k)); v.finish(w, camp: 0, now: 5) }; t0 = v.tickets - t0; check(t0 <= 3, "danh lai trai cu: luot chieu mo co tran moi ngay (\(t0))")
    }
    var z = WarSave(); z.ward[0][0] = 500; let kind = z.war(3, seed: 4); play(kind, clumsy, 4); check(z.finish(kind, camp: 3, now: 0).lost == 0, "Tram Xa chua cap 3 thi khong mat linh")
    var f = WarSave(); let w0 = f.war(0, seed: 1); check(play(w0, usual, 1), "nguoi moi thang tran dau"); let p0 = f.finish(w0, camp: 0, now: 0); check(p0.tickets == 2 && f.beaten == 1 && f.supply == 300 + p0.supply, "thuong tran dau dung mot lan")

    var full = s; full.jobs = [Job(work: .heal(full.ward), start: 0, end: 5), Job(work: .promote(.sling, tier: 2, n: 4), start: 1, end: 9, helped: true), Job(work: .build(.garage), start: 0, end: 7)]; full.champs[3] = Warrior(level: 9, star: 2, shards: 7, own: true)
    check(try! JSONDecoder().decode(WarSave.self, from: JSONEncoder().encode(full)) == full, "luu va mo lai dung het")
    check((try? JSONDecoder().decode(WarSave.self, from: Data("{}".utf8))) == WarSave(), "ban luu rong thi nhu moi choi")
    let broken = #"{"houses":[99],"troops":[[1]],"ward":[],"rush":[[1]],"parts":[1],"champs":[],"beaten":-4,"car":0,"supply":-9}"#
    let x = try! JSONDecoder().decode(WarSave.self, from: Data(broken.utf8)); check(x.houses == WarSave().houses && x.strength == WarSave().strength && x.supply == 0, "ban luu hong van mo duoc")
}
do {
    // Không mang đồ gì thì trận y như bản trước, so với số CI của 0.8.10
    func sum(_ g: Double, near: Bool, miss: Double) -> [Int] {
        var won = 0, time = 0.0, trips = 0
        for k in 1...120 { let w = SiegeWar(grit: g, seed: UInt64(k)); if play(w, Hand(name: "", near: near, miss: miss), UInt64(k)) { won += 1 }; time += w.time; trips += w.trips }
        return [won * 100 / 120, Int(time / 120), trips / 120]
    }
    check(sum(1.5, near: false, miss: 0.3) == [37, 199, 11] && sum(1.5, near: true, miss: 0.3) == [77, 176, 11] && sum(1.35, near: true, miss: 0) == [100, 68, 8], "khong mang do thi tran y nhu ban 0.8.10")
}

// MARK: B. Sống nhiều ngày

struct Life {
    /// Ngày hạ từng trại; số đo cuối mỗi ngày.
    var at: [Double] = [], days: [(beaten: Int, hq: Int, power: Int, tier: Int, hero: Int, supply: Int)] = []
    var fights = 0, wins = 0, lost = 0, gems = 0.0, stuck = 0, wait = 0.0, idle = 0
    /// Ngày đầu: số việc làm được trong 30 phút đầu, và giây chờ dài nhất lúc không còn gì để làm.
    var first = 0
}

/// `slots` là giờ mở game trong ngày, mỗi lần chơi `len` phút. `buy` là Tinh Thạch mua thêm mỗi ngày.
func live(_ h: Hand, days: Int, slots: [Double] = [8, 12.5, 18, 21.5], len: Double = 20, buy: Int = 0, builders: Int = 1, seed: UInt64) -> Life {
    var s = WarSave(), o = Life(), losses = 0, farm = false
    s.builders = builders
    func chores(_ now: Double) {
        s.settle(now); s.gather(now)
        while s.tickets > 0 { _ = s.recruit(seed: seed &* 31 &+ UInt64(s.pulls) &* 977 &+ UInt64(s.fights) &* 13 &+ UInt64(s.tickets)) }
        for c in Champ.all { s.upgrade(.unlock(c.id), now: now); while s.upgrade(.star(c.id), now: now) {} }
        if s.healing == nil, s.laid > 0 { s.heal(s.healable, now: now) }
        // Nhà: đẩy nhà chính, không được thì đẩy nhà đang chặn, rồi nhà thấp nhất
        func raise(_ x: House) -> Bool { s.upgrade(.house(x), now: now) }
        if !raise(.hq) { if let g = s.gate() { _ = raise(g) } else if s.block(.house(.hq)) != .short { for x in House.allCases.dropFirst().sorted(by: { s.level($0) < s.level($1) }) where s.level(x) < s.hq - 1 { if raise(x) { break } } } }
        for a in Arm.allCases where s.job(a) == nil {
            let want = s.carry(a) * 5 / 4
            if s.men(a) + s.ward[a.rawValue].reduce(0, +) < want { s.train(a, min(s.batch(a), Int(Double(s.supply) / WarSave.cost(s.tier(a)))), now: now) }
            else if let t = s.oldest(a) { s.promote(a, tier: t, min(s.batch(a), min(s.troops[a.rawValue][t - 1], Int(Double(s.supply) / (WarSave.cost(t + 1) - WarSave.cost(t))))), now: now) }
        }
        while s.upgrade(.car, now: now) {}
        for p in CarPart.allCases where s.price(.part(p)).scrap * 2 < s.scrap { s.upgrade(.part(p), now: now) }
        // Tướng: giữ lại đủ cho lần xây kế
        let keep = s.price(.house(.hq)).supply
        while let k = Champ.all.filter({ s.block(.level($0.id)) == nil }).min(by: { s.price(.level($0.id)).supply < s.price(.level($1.id)).supply }), s.price(.level(k.id)).supply < max(keep / 3, s.supply / 4) { s.upgrade(.level(k.id), now: now) }
        while let k = Champ.all.filter({ s.block(.level($0.id)) == nil }).min(by: { s.price(.level($0.id)).supply < s.price(.level($1.id)).supply }), s.supply - s.price(.level(k.id)).supply > keep { s.upgrade(.level(k.id), now: now) }
        // Nhờ giúp, rồi dùng phiếu và Tinh Thạch
        for j in s.jobs { s.help(j.work) }
        for j in s.jobs { if case .build = j.work { let p = s.plan(s.jobs.first { $0.work == j.work }!, now: now); let cut = p.reduce(0.0) { $0 + Double($1.2 * WarTune.rushSizes[$1.1]) * 60 }; if cut >= s.jobs.first(where: { $0.work == j.work })!.left(now) - 60 { for q in p { s.hurry(j.work, q.0, q.1, q.2) } } } }
        if buy > 0 { while let j = s.jobs.filter({ $0.left(now) > 4000 }).max(by: { $0.left(now) < $1.left(now) }), s.gems >= WarTune.hourPrice { s.buyHour(); o.gems += Double(WarTune.hourPrice); s.hurry(j.work, .any, 3) } }
        for j in s.jobs { let c = s.gemCost(j, now: now); if c == 0 || (buy > 0 && c <= s.gems) || c <= 2 { o.gems += Double(c); s.finish(j.work, now: now) } }
        s.settle(now)
    }
    for d in 0..<days {
        s.daily(d + 1); s.gems += buy
        for (i, at) in slots.enumerated() {
            var now = 86400 * Double(d) + 3600 * at + 1
            let end = now + 60 * len
            while now < end {
                for _ in 0..<(buy > 0 ? 6 : 2) { chores(now) }
                let camp = farm ? s.beaten - 1 : s.beaten
                // Chỉ đánh khi đủ quân: hai phần ba sức chở
                let ready = Arm.allCases.allSatisfy { Double(s.men($0)) >= 0.6 * Double(min(s.carry($0), s.men($0) + s.ward[$0.rawValue].reduce(0, +) + 60)) }
                // Trạm Xá sắp tràn thì chờ chữa, như người chơi thật sẽ làm
                let room = s.room(now), safe = Double(room) > 0.5 * Double(s.carry(.pot)) || s.level(.clinic) < WarTune.graceClinic
                guard ready, safe, !s.finished, Double(s.need(min(camp, 29))) < 1.45 * Double(s.strength) else { o.idle += 1; now += 120; if s.beaten > 0, !farm, ready, Double(s.need(min(camp, 29))) >= 1.45 * Double(s.strength) { farm = true }; continue }
                let k = seed &* 100_003 &+ UInt64(o.fights), w = s.war(camp, seed: k)
                let won = play(w, h, k); now += w.time + 20; o.fights += 1
                let old = s.beaten, p = s.finish(w, camp: camp, now: now); o.lost += p.lost
                if won { o.wins += 1 }
                if s.beaten > old { o.at.append(now / 86400); losses = 0 } else if !farm { losses += 1; o.stuck = max(o.stuck, losses) }
                if farm { farm = false } else if !won, losses % 2 == 0, s.beaten > 0 { farm = true }
                if d == 0, i == 0 { o.first = s.beaten }
            }
        }
        o.days.append((s.beaten, s.hq, s.strength, Arm.allCases.map { s.tier($0) }.min()!, s.champs.reduce(0) { $0 + $1.level } / 9, s.supply))
    }
    return o
}
func mid(_ x: [Double]) -> Double { x.sorted()[x.count / 2] }
struct Crowd {
    let lives: [Life]
    init(_ h: Hand, days: Int, slots: [Double] = [8, 12.5, 18, 21.5], len: Double = 20, buy: Int = 0, builders: Int = 1, n: Int = 5) { lives = (1...n).map { live(h, days: days, slots: slots, len: len, buy: buy, builders: builders, seed: UInt64($0)) } }
    func show(_ name: String) {
        let marks = [0, 1, 2, 4, 6, 9, 13, 20, 29].filter { $0 < lives[0].days.count }
        print("\(name): " + marks.map { d in let x = lives.map { $0.days[d] }; return "N\(d + 1) trai \(Int(mid(x.map { Double($0.beaten) }))) nha \(Int(mid(x.map { Double($0.hq) }))) bac \(Int(mid(x.map { Double($0.tier) }))) suc \(Int(mid(x.map { Double($0.power) }))) tuong \(Int(mid(x.map { Double($0.hero) }))) du \(Int(mid(x.map { Double($0.supply) })))" }.joined(separator: " | ") + " || tran/ngay \(two(mid(lives.map { Double($0.fights) / Double($0.days.count) }))), thang \(Int(mid(lives.map { 100 * Double($0.wins) / Double(max(1, $0.fights)) })))%, mat linh \(Int(mid(lives.map { Double($0.lost) }))), thua lien mot trai \(Int(mid(lives.map { Double($0.stuck) }))), 20 phut dau ha \(Int(mid(lives.map { Double($0.first) }))), Tinh Thach dung \(Int(mid(lives.map { $0.gems })))")
    }
    func beaten(_ day: Int) -> Double { mid(lives.map { Double($0.days[day - 1].beaten) }) }
    func power(_ day: Int) -> Double { mid(lives.map { Double($0.days[day - 1].power) }) }
}
print("== B. Song 30 ngay (gia lap, khong phai nguoi that)")
let free = Crowd(usual, days: 30), few = Crowd(usual, days: 30, slots: [20], len: 20), pro = Crowd(skilled, days: 30), rich = Crowd(usual, days: 30, buy: 300, builders: 2), some = Crowd(usual, days: 30, buy: 60, builders: 2), weak = Crowd(clumsy, days: 30)
free.show("cay chay, 4 luot x 20 phut"); few.show("cay chay, 1 luot x 20 phut"); pro.show("cay chay gioi"); weak.show("choi vung"); some.show("nap nhe: doi tho 2, 60 vien/ngay"); rich.show("nap nhieu: doi tho 2, 300 vien/ngay")
check(free.lives.allSatisfy { $0.first >= 3 }, "20 phut dau ha it nhat 3 trai")
check((7...14).contains(free.beaten(1)), "ngay dau ha 7 den 14 trai")
check((16...24).contains(free.beaten(7)), "mot tuan ha 16 den 24 trai")
check(free.beaten(30) >= 24, "mot thang gan het thang trai")
check(rich.beaten(7) >= free.beaten(7) + 1 && rich.power(7) > 1.15 * free.power(7), "tien mua thoi gian: nap nhieu manh hon ro o ngay 7 (\(Int(100 * rich.power(7) / free.power(7)))%)")
check(rich.power(30) < 2.2 * free.power(30), "nguoi cay chay khong bi bo qua xa o ngay 30 (\(Int(100 * rich.power(30) / free.power(30)))%)")
check(few.beaten(7) >= 10, "choi 20 phut moi ngay van tien bo")

print("== C. Bang so")
do {
    var s = WarSave()
    func clock(_ x: Double) -> String { x < 90 ? "\(Int(x))s" : x < 5400 ? "\(Int(x / 60))p" : x < 172800 ? "\(two(x / 3600))h" : "\(two(x / 86400)) ngay" }
    for l in [1, 3, 6, 9, 12, 15, 18, 21, 24, 27, 29] { s.houses = Array(repeating: l, count: 6); print("cap \(l) len \(l + 1): nha chinh \(s.price(.house(.hq)).supply)/\(s.price(.house(.hq)).scrap) \(clock(s.time(.hq))), trai linh \(s.price(.house(.pot)).supply) \(clock(s.time(.pot))); mot dot \(s.batch(.pot)) linh bac \(s.tier(.pot)): \(s.trainPrice(s.tier(.pot), s.batch(.pot))) Tiep Te \(clock(s.trainTime(s.tier(.pot), s.batch(.pot)))); cho \(s.carry(.pot)); trai may \(l): can \(s.need(l)), \(Int(WarSave.each(l))) nguoi, thuong \(s.prize(l).supply)/\(s.prize(l).scrap)") }
}
if bad > 0 { exit(1) }
