import Foundation
// Dao pho nui: tep canh doc duoc, khong cho ket, nhat du sau mon.
var bad = 0
func check(_ ok: Bool, _ s: String) { print(ok ? "dat  \(s)" : "SAI  \(s)"); if !ok { bad += 1 } }
guard let raw = try? Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])), let d = TownData(raw) else { print("SAI khong doc duoc canh"); exit(1) }
check(d.spots.count == 6 && d.lamps.count >= 4 && d.boxCount > 500 && !d.props.isEmpty && d.signs.count >= 10, "canh du mon: \(d.boxCount) hop, \(d.props.count) do vat, \(d.signs.count) bien, \(d.lamps.count) den")
check(TownData(raw.prefix(raw.count / 2)) == nil && TownData(Data([1, 2, 3])) == nil, "tep cut hoac la thi tra ve nil, khong vang")
let nav = TownNav(d.walls), home = nav.snap(d.start), f = nav.flood(home)
check(nav.free(home), "cho bat dau khong nam trong tuong")
for (i, s) in d.spots.enumerated() { let g = nav.snap(s); check(nav.id(g).map { f[$0] > 0 } ?? false, "toi duoc mon \(i)") }
// Ba loi vao that: dau pho duoi, dau pho tren, duong rung
for (n, p) in [("dau pho duoi", SIMD2(TownLand.road(40), 40.0)), ("dau pho tren", SIMD2(TownLand.road(-47), -47.0)), ("duong rung", SIMD2(24.0, 1.0))] { check(nav.id(nav.snap(p)).map { f[$0] >= 0 } ?? false, "thong loi \(n)") }
do {
    let w = TownWalk(d); w.auto = true
    var t = 0.0, still = 0.0, worst = 0.0, wall = 0, was = w.at
    while t < 900 {
        w.step(1.0 / 30); t += 1.0 / 30
        let m = w.at - was
        if (m.x * m.x + m.y * m.y).squareRoot() > 0.5 { was = w.at; still = 0 } else { still += 1.0 / 30 }
        worst = max(worst, still)
        if !nav.free(w.at) { wall += 1 }
    }
    check(w.count == 6, "tu di nhat du 6 mon"); check(worst < 4, "khong dung ket qua 4 giay (lau nhat \(String(format: "%.1f", worst)))"); check(wall == 0, "khong lot vao tuong (\(wall))")
}
do {
    // O luoi co the lo ra khoi mep toi da nua o, nen cho du .8
    // Can gat theo 64 huong tu nhieu cho: khong xuyen tuong, khong ra ngoai
    var out = 0, runs = 0
    for s in d.spots + [d.start] { for a in 0..<64 {
        let w = TownWalk(d); w.place(s); let r = Double(a) / 64 * 2 * .pi; w.stick = SIMD2(cos(r), sin(r)); runs += 1
        for _ in 0..<200 { w.step(1.0 / 60); if !nav.free(w.at) || !(-49.8...42.8).contains(w.at.y) { out += 1; break } }
    } }
    check(out == 0, "can gat khong xuyen tuong (\(out)/\(runs))")
    let w = TownWalk(d); w.stick = SIMD2(0.01, 0); w.step(0.1); check(!w.moving, "can gat cham nhe thi khong troi")
    check(!w.go(to: SIMD2(500, 500)) || w.goal != nil, "cham ngoai canh khong hong")
}
do {
    // May quay: dung o dau, xoay huong nao thi nha va thong cung khong che nguoi
    var hid = 0, close = 0, all = 0
    for k in nav.bad.indices where !nav.bad[k] && k % 7 == 0 && f[k] >= 0 { let p = nav.center(k), e = SIMD3(p.x, TownLand.height(p.x, p.y) + 1.6, p.y)
        for a in 0..<12 { let yaw = Double(a) / 12 * 2 * .pi, c = TownEye.clear(d.tall, e, yaw: yaw, pitch: 0.46, dist: 31); all += 1
            if TownEye.sight(d.tall, e, yaw: c.yaw, pitch: c.pitch, dist: c.dist) < c.dist - 0.01 { hid += 1 }
            if c.dist < 8 { close += 1 } } }
    check(d.tall.count > 50 && hid * 200 < all && close * 50 < all, "may quay khong bi che: \(hid)/\(all), phai lai sat duoi 8: \(close)")
}
if bad > 0 { exit(1) }
