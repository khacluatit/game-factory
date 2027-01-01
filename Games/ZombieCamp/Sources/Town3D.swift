import MetalKit
import simd
import UIKit

/// Vẽ một cảnh phố đã đóng gói, trong cùng khung hình nhiều mẫu của `Ink3D`. Không biết gì về luật.
@MainActor
final class Town3D {
    /// Máy quay nhìn vào `focus`, đứng cách `dist`, xoay `yaw`, chúi `pitch`.
    struct Eye { var focus = SIMD3<Float>.zero, yaw: Float = 0.42, pitch: Float = 0.5, dist: Float = 25 }
    private struct Uni4 { var who, sky, rt, up: SIMD4<Float> }
    private struct PropI { var m: simd_float4x4, tint: SIMD4<Float> }
    private struct Lot { let vertices: MTLBuffer, indices: MTLBuffer, count: Int, items: MTLBuffer, n: Int }

    let data: TownData
    var eye = Eye()
    /// 0 ngày, 1 đêm.
    var night: Float = 0
    /// Lúc bay lên nhìn toàn cảnh thì không khoét tường và sương lùi ra xa.
    var high: Float = 0
    var clock: Float = 0
    var body: Body3D
    var bodyAt = SIMD3<Float>.zero
    var hop: Float = 0
    /// Món chưa nhặt, và dấu chỗ đang tới.
    var items: [Int] = []
    var mark: SIMD3<Float>?
    private(set) var triangles = 0
    private let boxPaint, boxInk, boxShade, propPaint, propInk, propShade, bodyShade, soil, sign, flare: MTLRenderPipelineState
    private let boxes: MTLBuffer
    private var lots: [Lot] = []
    private var loose: [(vertices: MTLBuffer, indices: MTLBuffer, count: Int)] = []
    private let soilAt: MTLBuffer, soilIn: MTLBuffer, soilCount: Int
    private let signs: MTLBuffer, signCount: Int, atlas: MTLTexture
    private static let dayTone = SIMD3<Float>(0.63, 0.70, 0.58), duskTone = SIMD3<Float>(0.012, 0.022, 0.058)
    static let keepsakes = ["i_needle", "i_wood", "i_seed", "i_photo", "i_card", "i_tin"]
    var sky: SIMD3<Float> { simd_mix(Self.dayTone, Self.duskTone, SIMD3(repeating: night)) }

    init?(_ d: TownData, _ ink: Ink3D) {
        guard let a = ink.pipe("boxV", "townF"), let b = ink.pipe("boxInkV", "townInkF"), let c = ink.pipe("boxShadeV", "townShadeF", blend: 1),
              let e = ink.pipe("propV", "townF"), let f = ink.pipe("propInkV", "townInkF"), let g = ink.pipe("propShadeV", "townShadeF", blend: 1),
              let h = ink.pipe("bodyShadeV", "townShadeF", blend: 1), let i = ink.pipe("soilV", "soilF"), let j = ink.pipe("signV", "signF"), let k = ink.pipe("flareV", "sparkF", blend: 2) else { return nil }
        boxPaint = a; boxInk = b; boxShade = c; propPaint = e; propInk = f; propShade = g; bodyShade = h; soil = i; sign = j; flare = k
        data = d
        body = Body3D(.hero, model: Ink3D.suit ? "minhvip" : "minh", size: 1, yaw: 0.3)
        let dev = ink.device
        func buffer(_ x: Data) -> MTLBuffer? { x.isEmpty ? nil : x.withUnsafeBytes { p in p.baseAddress.flatMap { dev.makeBuffer(bytes: $0, length: p.count) } } }
        func list<V>(_ x: [V]) -> MTLBuffer? { x.isEmpty ? nil : x.withUnsafeBytes { p in p.baseAddress.flatMap { dev.makeBuffer(bytes: $0, length: p.count) } } }
        guard let bx = buffer(d.boxes) else { return nil }
        boxes = bx
        var made: [Lot] = [], spare: [(vertices: MTLBuffer, indices: MTLBuffer, count: Int)] = [], tris = d.boxCount * 12
        for (n, m) in d.meshes.enumerated() {
            guard let v = buffer(m.vertices), let x = buffer(m.indices) else { return nil }
            let mine = d.props.filter { $0.mesh == n }.map { PropI(m: Self.place($0.at, $0.yaw, $0.size), tint: SIMD4($0.tint, 1)) }
            if let s = list(mine) { made.append(Lot(vertices: v, indices: x, count: m.count, items: s, n: mine.count)); tris += m.count / 3 * mine.count }
            if Self.keepsakes.contains(m.name) { spare.append((v, x, m.count)) }
        }
        lots = made
        // Thứ tự món theo `keepsakes`
        let names = d.meshes.map { $0.name }.filter { Self.keepsakes.contains($0) }
        loose = Self.keepsakes.compactMap { k in names.firstIndex(of: k).map { spare[$0] } }
        // Mặt đất: lưới theo độ cao, thưa dần không cần vì cảnh nhỏ
        let n = 120, wide: Float = 200
        var at: [Float] = [], ids: [UInt32] = []
        for r in 0...n { for c in 0...n {
            let x = (Float(c) / Float(n) - 0.5) * wide, z = (Float(r) / Float(n) - 0.5) * wide
            at += [x, Float(TownLand.height(Double(x), Double(z))), z]
        } }
        for r in 0..<n { for c in 0..<n {
            let p = UInt32(r * (n + 1) + c), q = p + UInt32(n) + 1
            ids += [p, q, p + 1, p + 1, q, q + 1]
        } }
        // Chữ trên biển
        var s: [Float] = []
        for g in d.signs {
            let c = cos(g.yaw), w = sin(g.yaw), u0 = Float(g.text % 2) * 0.5, v0 = Float(g.text / 2) * 0.125
            for (a, b) in [(-1, 1), (-1, -1), (1, 1), (1, 1), (-1, -1), (1, -1)] as [(Float, Float)] {
                let side: Float = a * g.w / 2, lift: Float = b * g.h / 2, tu: Float = u0 + (a + 1) * 0.25, tv: Float = v0 + (1 - b) * 0.0625
                s.append(contentsOf: [g.at.x + c * side, g.at.y + lift, g.at.z - w * side] as [Float])
                s.append(contentsOf: [w, 0, c, tu, tv] as [Float])
            }
        }
        guard let g1 = list(at), let g2 = list(ids), let g3 = list(s), let t = Self.letters(dev) else { return nil }
        soilAt = g1; soilIn = g2; soilCount = ids.count; signs = g3; signCount = d.signs.count * 6; atlas = t
        triangles = tris * 2 + n * n * 2
    }

    private static func place(_ p: SIMD3<Float>, _ yaw: Float, _ s: SIMD3<Float>) -> simd_float4x4 {
        let c = cos(yaw), w = sin(yaw)
        return simd_float4x4(columns: (SIMD4(c * s.x, 0, -w * s.x, 0), SIMD4(0, s.y, 0, 0), SIMD4(w * s.z, 0, c * s.z, 0), SIMD4(p, 1)))
    }

    /// Một tấm chữ chung cho mọi biển hiệu, xếp 2 cột 8 hàng.
    nonisolated private static func letters(_ dev: MTLDevice) -> MTLTexture? {
        let list: [(String, UInt32, UInt32)] = [("TẠP HÓA", 0x4f7a42, 0xfdf6e3), ("PHỞ NÚI", 0xc8402c, 0xfdf0c8), ("SỬA XE", 0xe9b93c, 0x26272c), ("MAY ĐO", 0xd98c9a, 0x3a2230), ("BÁNH MÌ", 0xe0762c, 0xfff3cf), ("NHÀ THUỐC", 0xf3ecd8, 0x2f7d54), ("RAU CỦ", 0x7c9a4e, 0xfdf6e3), ("CẮT TÓC", 0x3f7f8f, 0xfdf6e3), ("NHÀ NGHỈ", 0x2d3a5c, 0xffd98a), ("CHĂN LEN", 0x7a5c99, 0xfdf6e3), ("VÒNG RU", 0x23675f, 0x8ff0da), ("TUẦN NGỦ BÙ", 0xe9e2d0, 0x23675f)]
        func tone(_ h: UInt32) -> UIColor { UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 1024), format: f).image { g in
            for (i, (text, back, fore)) in list.enumerated() {
                let r = CGRect(x: CGFloat(i % 2) * 512, y: CGFloat(i / 2) * 128, width: 512, height: 128)
                tone(back).setFill(); g.fill(r)
                let edge = UIBezierPath(rect: r.insetBy(dx: 12, dy: 12)); edge.lineWidth = 5; tone(fore).setStroke(); edge.stroke()
                var size: CGFloat = 74
                func look() -> [NSAttributedString.Key: Any] { [.font: UIFont(name: "Baloo2-ExtraBold", size: size) ?? .boldSystemFont(ofSize: size), .foregroundColor: tone(fore)] }
                let s = text as NSString
                while s.size(withAttributes: look()).width > 456, size > 30 { size -= 4 }
                let w = s.size(withAttributes: look())
                s.draw(at: CGPoint(x: r.midX - w.width / 2, y: r.midY - w.height / 2 + 4), withAttributes: look())
            }
        }
        guard let c = img.cgImage else { return nil }
        return try? MTKTextureLoader(device: dev).newTexture(cgImage: c, options: [.generateMipmaps: true, .allocateMipmaps: true, .SRGB: true])
    }

    // MARK: - Máy quay

    private static let lens: Float = 18 * .pi / 180
    /// Màn dọc thì lùi ra để vẫn thấy hai bên phố.
    private func reach(_ s: CGSize) -> Float { let a = Float(s.width / max(1, s.height)); return eye.dist * (a < 0.8 ? 1 + (0.8 - a) * (0.5 + 0.9 * high) : 1) }
    private func basis(_ s: CGSize) -> (at: SIMD3<Float>, r: SIMD3<Float>, u: SIMD3<Float>, f: SIMD3<Float>) {
        let d = reach(s), back = SIMD3<Float>(sin(eye.yaw) * cos(eye.pitch), sin(eye.pitch), cos(eye.yaw) * cos(eye.pitch))
        var at = eye.focus + back * d
        at.y = max(at.y, Float(TownLand.height(Double(at.x), Double(at.z))) + 2)
        let f = simd_normalize(at - eye.focus), r = simd_normalize(simd_cross(SIMD3(0, 1, 0), f))
        return (at, r, simd_cross(f, r), f)
    }
    /// Điểm chạm trên màn (gốc trên trái) rơi xuống đâu trên mặt đất.
    func ground(_ p: CGPoint, in s: CGSize) -> SIMD2<Double>? {
        let b = basis(s), t = tan(Self.lens), x = Float(p.x / s.width * 2 - 1) * t * Float(s.width / s.height), y = Float(1 - p.y / s.height * 2) * t
        let d = simd_normalize(b.r * x + b.u * y - b.f)
        var k: Float = 1
        while k < 300 {
            let q = b.at + d * k
            if Double(q.y) < TownLand.height(Double(q.x), Double(q.z)) { return SIMD2(Double(q.x), Double(q.z)) }
            k += 0.2
        }
        return nil
    }

    // MARK: - Vẽ

    func paint(_ e: MTLRenderCommandEncoder, _ ink: Ink3D) {
        let size = ink.view.bounds.size
        guard size.width > 10, size.height > 10 else { return }
        let b = basis(size), d = reach(size), near = max(1, d * 0.08), end: Float = 420
        let ys = 1 / tan(Self.lens), xs = ys / Float(size.width / size.height), z = end / (near - end)
        let p = simd_float4x4(columns: (SIMD4(xs, 0, 0, 0), SIMD4(0, ys, 0, 0), SIMD4(0, 0, z, -1), SIMD4(0, 0, z * near, 0)))
        let v = simd_float4x4(columns: (SIMD4(b.r.x, b.u.x, b.f.x, 0), SIMD4(b.r.y, b.u.y, b.f.y, 0), SIMD4(b.r.z, b.u.z, b.f.z, 0), SIMD4(-dot(b.r, b.at), -dot(b.u, b.at), -dot(b.f, b.at), 1)))
        let flick = 1 + 0.06 * sin(clock * 9) + 0.04 * sin(clock * 23 + 1)
        let fx = Float(data.fire.x), fz = Float(data.fire.y), fy = Float(TownLand.height(data.fire.x, data.fire.y))
        let none = SIMD4<Float>.zero
        var u = Ink3D.Uni(vp: p * v, cam: SIMD4(b.at, night), fire: SIMD4(fx, fy + 1.4, fz, flick), shake: SIMD4(1, 1, 0, 0),
                          misc: SIMD4(clock, Float(size.width), Float(size.height), 0.04 * min(3.2, d / 11)), lp: (none, none, none, none), lc: (none, none, none, none))
        // Bốn ngọn đèn gần người nhất
        let lit = data.lamps.sorted { simd_distance_squared(SIMD3($0.x, $0.y, $0.z), bodyAt) < simd_distance_squared(SIMD3($1.x, $1.y, $1.z), bodyAt) }.prefix(4).map { $0 }
        let tone = SIMD4<Float>(1.3, 0.72, 0.3, 0.12 + 0.95 * night)
        if lit.count > 3 { u.lp = (lit[0], lit[1], lit[2], lit[3]); u.lc = (tone, tone, tone, tone) }
        var t = Uni4(who: SIMD4(bodyAt + SIMD3(0, 1.5, 0), 1 - high), sky: SIMD4(sky, d + 30 + 90 * high), rt: SIMD4(b.r, 0), up: SIMD4(b.u, 0))
        e.setVertexBytes(&u, length: MemoryLayout<Ink3D.Uni>.stride, index: 2)
        e.setFragmentBytes(&u, length: MemoryLayout<Ink3D.Uni>.stride, index: 2)
        e.setVertexBytes(&t, length: MemoryLayout<Uni4>.stride, index: 4)
        e.setFragmentBytes(&t, length: MemoryLayout<Uni4>.stride, index: 4)
        e.setFragmentSamplerState(ink.wrap, index: 0)
        e.setFragmentSamplerState(ink.edge, index: 1)
        e.setFragmentTexture(ink.hatch, index: 0)
        e.setFrontFacing(.counterClockwise)
        e.setCullMode(.none)

        // Đất có dốc nên ghi cả chiều sâu
        e.setRenderPipelineState(soil)
        e.setDepthStencilState(ink.solid)
        e.setVertexBuffer(soilAt, offset: 0, index: 0)
        e.drawIndexedPrimitives(type: .triangle, indexCount: soilCount, indexType: .uint32, indexBuffer: soilIn, indexBufferOffset: 0)

        // Người: bẻ khớp trong hệ trục của máy quay rồi xoay về cảnh, nên luôn hơi quay mặt ra ngoài
        let turn = Self.place(.zero, eye.yaw, SIMD3(1, 1, 1))
        var who: Ink3D.Ins?, hero: Ink3D.Model?
        if let m = ink.models[body.model] {
            let j = ink.pose(body, m, rise: 0, lift: bodyAt.y + hop, squash: 1).map { turn * $0 }
            var i = Ink3D.pack(j)
            i.fx = SIMD4(body.going, 0, 1, 0); i.fy = SIMD4(0, 1, 0, 0)
            who = i; hero = m
        }
        // Món kỷ niệm xoay chậm
        let picks: [(Int, PropI)] = items.filter { $0 < loose.count && $0 < data.spots.count }.map { k in
            let s = data.spots[k], y = Float(TownLand.height(s.x, s.y)) + 0.25 + 0.1 * sin(clock * 2.4 + Float(k))
            return (k, PropI(m: Self.place(SIMD3(Float(s.x), y, Float(s.y)), clock * 1.2, SIMD3(repeating: 1.35)), tint: SIMD4(1, 1, 1, 1)))
        }
        func run(_ box: MTLRenderPipelineState, _ prop: MTLRenderPipelineState) {
            e.setRenderPipelineState(box)
            e.setVertexBuffer(boxes, offset: 0, index: 0)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 36, instanceCount: data.boxCount)
            e.setRenderPipelineState(prop)
            for l in lots {
                e.setVertexBuffer(l.vertices, offset: 0, index: 0)
                e.setVertexBuffer(l.items, offset: 0, index: 1)
                e.drawIndexedPrimitives(type: .triangle, indexCount: l.count, indexType: .uint32, indexBuffer: l.indices, indexBufferOffset: 0, instanceCount: l.n)
            }
            for (k, p) in picks {
                var one = p
                e.setVertexBuffer(loose[k].vertices, offset: 0, index: 0)
                e.setVertexBytes(&one, length: MemoryLayout<PropI>.stride, index: 1)
                e.drawIndexedPrimitives(type: .triangle, indexCount: loose[k].count, indexType: .uint32, indexBuffer: loose[k].indices, indexBufferOffset: 0, instanceCount: 1)
            }
        }
        func person(_ s: MTLRenderPipelineState) {
            guard var i = who, let m = hero else { return }
            e.setRenderPipelineState(s)
            e.setVertexBuffer(m.vertices, offset: 0, index: 0)
            e.setVertexBytes(&i, length: MemoryLayout<Ink3D.Ins>.stride, index: 1)
            e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0, instanceCount: 1)
        }
        e.setDepthStencilState(ink.fall)
        e.setStencilReferenceValue(1)
        run(boxShade, propShade)
        person(bodyShade)
        e.setDepthStencilState(ink.solid)
        run(boxPaint, propPaint)
        person(ink.paint)
        e.setCullMode(.front)
        run(boxInk, propInk)
        person(ink.ink)
        e.setCullMode(.none)
        e.setRenderPipelineState(sign)
        e.setVertexBuffer(signs, offset: 0, index: 0)
        e.setFragmentTexture(atlas, index: 1)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: signCount)

        // Lửa, quầng đèn, sương, dấu đích
        var l: [Spark3D.Raw] = []
        func glow(_ p: SIMD3<Float>, _ r: Float, _ c: SIMD4<Float>) { l.append(Spark3D.Raw(a: SIMD4(p, r), b: SIMD4(1, 1, 1, 0), c: c, d: .zero)) }
        if let m = mark {
            let r: Float = 0.62 + 0.06 * sin(clock * 6)
            l.append(Spark3D.Raw(a: SIMD4(m + SIMD3(0, 0.12, 0), 1), b: SIMD4(r, 1, r, Spark3D.Look.ring.rawValue), c: SIMD4(1.6, 0.9, 0.2, 1), d: SIMD4(0, 0.05, 0.2, 0.2)))
        }
        if high < 0.5 {
            for i in 0..<14 {
                let k = Float(i), x = (Float(i % 4) - 1.5) * 22 + 8 * sin(clock * 0.05 + k), zz = -42 + k * 6
                l.append(Spark3D.Raw(a: SIMD4(x, Float(TownLand.height(Double(x), Double(zz))) + 2, zz, 1), b: SIMD4(15, 3.2, 1, 0), c: SIMD4(sky, 0.34 - 0.14 * night), d: SIMD4(0, 0, 0, 1)))
            }
        }
        for k in data.lamps { glow(SIMD3(k.x, k.y + 0.1, k.z), 1 + 0.8 * night, SIMD4(1, 0.52, 0.16, 0.05 + 0.34 * night)) }
        for (k, _) in picks { let s = data.spots[k]; glow(SIMD3(Float(s.x), Float(TownLand.height(s.x, s.y)) + 0.7, Float(s.y)), 1.5, SIMD4(1, 0.7, 0.25, 0.26)) }
        glow(SIMD3(fx, fy + 1.3, fz), (2.6 + 3 * night) * flick, SIMD4(1, 0.36, 0.07, 0.07 + 0.16 * night))
        l.append(Spark3D.Raw(a: SIMD4(fx, fy + 1.35, fz, 1.25), b: SIMD4(1, 1.15 * (0.96 + 0.04 * flick), 1, Spark3D.Look.flame.rawValue), c: SIMD4(1, 1, 1, 1), d: SIMD4(0, 0, 0.3, 1)))
        e.setRenderPipelineState(flare)
        e.setDepthStencilState(ink.veil)
        // setVertexBytes nhận tối đa 4 KB, mỗi hạt 64 byte
        for from in stride(from: 0, to: l.count, by: 60) {
            let part = Array(l[from..<min(l.count, from + 60)])
            part.withUnsafeBytes { if let p = $0.baseAddress { e.setVertexBytes(p, length: $0.count, index: 0) } }
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: part.count)
        }
    }
}
