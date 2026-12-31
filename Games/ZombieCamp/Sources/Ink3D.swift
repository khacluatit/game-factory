import MetalKit
import SwiftUI
import simd

/// Lớp vẽ 3D nằm dưới CampScene. CampScene vẫn lo luật hiển thị, hiệu ứng, số sát thương; ở đây chỉ dựng khối.
/// Mặt đất được đặt sao cho mọi điểm trên màn hình trùng khít với bản 2D, nên chạm và nút bấm không đổi.
@MainActor
final class Ink3D: NSObject, MTKViewDelegate {
    static var on: Bool {
        get { UserDefaults.standard.bool(forKey: "ink3D") }
        set { UserDefaults.standard.set(newValue, forKey: "ink3D") }
    }
    /// Áo thử của Minh, chỉ đổi hình.
    static var suit: Bool {
        get { UserDefaults.standard.bool(forKey: "ink3DSuit") }
        set { UserDefaults.standard.set(newValue, forKey: "ink3DSuit") }
    }
    /// nil khi máy không dựng được; khi đó game tự về 2D.
    static let shared: Ink3D? = Ink3D(start: true)
    /// Lý do không dựng được, để đọc trên ảnh chụp.
    static var fault = ""
    static var active: Ink3D? { on ? shared : nil }

    struct Thing { var model: String; var at: SIMD2<Float>; var yaw: Float = 0; var scale = SIMD3<Float>(1, 1, 1); var lean: Float = 0; var dim: Float = 0; var lift: Float = 0; var flash: Float = 0 }
    /// Tranh dựng đứng: chân ở `foot` (điểm trên màn hình), cỡ tính bằng điểm.
    struct Card { var image: String; var foot: CGPoint; var size: CGSize; var flip = false; var turn: CGFloat = 0; var dim: Float = 1; var anchor: CGFloat = 0.06; var shadow = true }
    /// Tranh nằm trên đất.
    struct Decal { var image: String; var center: CGPoint; var size: CGSize; var alpha: Float }

    let view: MTKView
    /// Màn đang giữ lớp vẽ này.
    weak var owner: CampScene?
    var things: [Thing] = []
    var cards: [Card] = []
    var decals: [Decal] = []
    var actors: [Actor] = []
    var backdrop = "ground_1"
    var night: Float = 0
    var fireAt = CGPoint.zero
    /// 0 là tắt, 1 là cháy đầy.
    var fire: Float = 1
    /// Vòng chỉ chỗ nhân vật đang tới.
    var target: (at: CGPoint, size: CGFloat)?
    var shake = SIMD4<Float>(1, 1, 0, 0)
    private(set) var clock: Float = 0

    private struct Joint { let parent: Int; let at: SIMD3<Float> }
    private struct Model { let joints: [Joint]; let vertices: MTLBuffer; let indices: MTLBuffer; let count: Int; let top: Float }
    private struct Uni { var vp: simd_float4x4; var cam, fire, shake, misc: SIMD4<Float> }
    private struct Ins {
        var j: (simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4)
        var fx = SIMD4<Float>(0, 0, 1, 0), mood = SIMD4<Float>(0, 0, 0, 0)
    }

    private let device: MTLDevice, queue: MTLCommandQueue
    private var models: [String: Model] = [:]
    private var textures: [String: MTLTexture] = [:]
    private let loader: MTKTextureLoader
    private let hatch: MTLTexture
    private let paint, ink, shade, flame, ground, picture, glow, blob: MTLRenderPipelineState
    private let solid, stay, once: MTLDepthStencilState
    private let wrap, edge: MTLSamplerState
    private var pools: [[MTLBuffer]] = [[], [], []]
    private var turn = 0
    private let gate = DispatchSemaphore(value: 3)

    // MARK: - Nạp

    private init?(start: Bool) {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue(),
              let u = Bundle.main.url(forResource: "cast3d", withExtension: "bin"), let data = try? Data(contentsOf: u),
              let hu = Bundle.main.url(forResource: "hatch3d", withExtension: "png") else { return nil }
        let lib: MTLLibrary
        do { lib = try d.makeLibrary(source: Ink3DShaders.source, options: nil) } catch { Self.fault = "\(error)"; return nil }
        let l = MTKTextureLoader(device: d)
        guard let h = try? l.newTexture(URL: hu, options: [.generateMipmaps: true, .SRGB: false, .allocateMipmaps: true]) else { Self.fault = "hatch"; return nil }
        let samples = d.supportsTextureSampleCount(4) ? 4 : 1
        func pipe(_ v: String, _ f: String, blend: Int = 0) -> MTLRenderPipelineState? {
            let p = MTLRenderPipelineDescriptor()
            p.vertexFunction = lib.makeFunction(name: v)
            p.fragmentFunction = lib.makeFunction(name: f)
            p.rasterSampleCount = samples
            p.depthAttachmentPixelFormat = .depth32Float_stencil8
            p.stencilAttachmentPixelFormat = .depth32Float_stencil8
            guard let c = p.colorAttachments[0] else { return nil }
            c.pixelFormat = .bgra8Unorm_srgb
            if blend > 0 {
                c.isBlendingEnabled = true
                c.sourceRGBBlendFactor = blend == 2 ? .one : .sourceAlpha
                c.destinationRGBBlendFactor = blend == 2 ? .one : .oneMinusSourceAlpha
                c.sourceAlphaBlendFactor = .zero
                c.destinationAlphaBlendFactor = .one
            }
            do { return try d.makeRenderPipelineState(descriptor: p) } catch { Self.fault = "\(v) \(f) \(error)"; return nil }
        }
        guard let a1 = pipe("paintV", "paintF"), let a2 = pipe("inkV", "inkF"), let a3 = pipe("shadeV", "shadeF", blend: 1), let a4 = pipe("flameV", "flameF"),
              let a5 = pipe("quadV", "groundF"), let a6 = pipe("quadV", "pictureF", blend: 1), let a7 = pipe("quadV", "glowF", blend: 2), let a8 = pipe("quadV", "blobF", blend: 1) else { return nil }
        func depth(write: Bool, test: Bool, stencil: Bool = false) -> MTLDepthStencilState? {
            let s = MTLDepthStencilDescriptor()
            s.isDepthWriteEnabled = write
            s.depthCompareFunction = test ? .lessEqual : .always
            if stencil {
                let o = MTLStencilDescriptor()
                o.stencilCompareFunction = .notEqual
                o.depthStencilPassOperation = .replace
                s.frontFaceStencil = o
                s.backFaceStencil = o
            }
            return d.makeDepthStencilState(descriptor: s)
        }
        func sampler(_ m: MTLSamplerAddressMode) -> MTLSamplerState? {
            let s = MTLSamplerDescriptor()
            s.minFilter = .linear; s.magFilter = .linear; s.mipFilter = .linear
            s.sAddressMode = m; s.tAddressMode = m
            return d.makeSamplerState(descriptor: s)
        }
        guard let d1 = depth(write: true, test: true), let d2 = depth(write: false, test: false), let d3 = depth(write: false, test: false, stencil: true),
              let s1 = sampler(.repeat), let s2 = sampler(.clampToEdge) else { return nil }
        device = d; queue = q; loader = l; hatch = h
        paint = a1; ink = a2; shade = a3; flame = a4; ground = a5; picture = a6; glow = a7; blob = a8
        solid = d1; stay = d2; once = d3; wrap = s1; edge = s2
        view = MTKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), device: d)
        super.init()
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.depthStencilPixelFormat = .depth32Float_stencil8
        view.sampleCount = samples
        view.clearColor = MTLClearColor(red: 0.15, green: 0.18, blue: 0.1, alpha: 1)
        // CampScene gọi vẽ, để hai lớp cùng nhịp
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.isUserInteractionEnabled = false
        view.delegate = self
        guard read(data) else { Self.fault = "cast"; return nil }
    }

    private func read(_ data: Data) -> Bool {
        var o = 0
        func int() -> Int { let v = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Int32.self) }; o += 4; return Int(v) }
        func float() -> Float { let v = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Float.self) }; o += 4; return v }
        guard data.count > 8, int() == 0x4433435a else { return false }
        let n = int()
        for _ in 0..<n {
            let name = String(decoding: data[o..<(o + 16)].prefix { $0 != 0 }, as: UTF8.self)
            o += 16
            let nj = int(), nv = int(), ni = int()
            let joints = (0..<nj).map { _ in Joint(parent: int(), at: SIMD3(float(), float(), float())) }
            guard o + nv * 44 + ni * 4 <= data.count else { return false }
            let made: (MTLBuffer, MTLBuffer)? = data.withUnsafeBytes { b in
                guard let p = b.baseAddress, let v = device.makeBuffer(bytes: p + o, length: nv * 44), let i = device.makeBuffer(bytes: p + o + nv * 44, length: ni * 4) else { return nil }
                return (v, i)
            }
            guard let m = made else { return false }
            o += nv * 44 + ni * 4
            // Đỉnh cao nhất nhìn từ máy quay khi đứng thẳng, để quy ra chiều cao trên màn hình
            var base: [SIMD3<Float>] = []
            for j in joints { base.append((j.parent >= 0 ? base[j.parent] : .zero) + j.at) }
            let raw = m.0.contents(), ca = cos(Self.tilt), sa = sin(Self.tilt)
            var top: Float = 0.1
            for i in 0..<nv {
                let q = raw + i * 44, b = base[Int(q.load(fromByteOffset: 42, as: UInt8.self))]
                let y = q.load(fromByteOffset: 4, as: Float.self) + b.y, z = q.load(fromByteOffset: 8, as: Float.self) + b.z
                top = max(top, y * ca - z * sa)
            }
            models[name] = Model(joints: joints, vertices: m.0, indices: m.1, count: ni, top: top)
        }
        return true
    }

    private func texture(_ name: String) -> MTLTexture? {
        if let t = textures[name] { return t }
        guard let c = UIImage(named: name)?.cgImage,
              let t = try? loader.newTexture(cgImage: c, options: [.generateMipmaps: true, .allocateMipmaps: true, .SRGB: true]) else { return nil }
        textures[name] = t
        return t
    }

    /// Hệ số phóng để khối cao đúng `points` điểm trên màn rộng 390.
    func size(_ model: String, tall points: CGFloat) -> Float { Float(points) / (Self.grain * (models[model]?.top ?? 2)) }

    func reset() { things = []; cards = []; decals = []; actors = []; target = nil; night = 0; fire = 1; shake = SIMD4(1, 1, 0, 0) }

    // MARK: - Máy quay

    private static let tilt: Float = 0.6, lens: Float = 7 * .pi / 180, grain: Float = 40
    /// Một đơn vị trong cảnh dài bao nhiêu điểm ở giữa màn.
    private var unit: Float { Self.grain * Float(min(size.width / 390, size.height / 844 * 1.08)) }
    private(set) var size = CGSize(width: 390, height: 844)
    private var far: Float { Float(size.height) / (2 * unit * tan(Self.lens)) }
    private var eye: SIMD3<Float> { SIMD3(0, sin(Self.tilt), cos(Self.tilt)) * far }
    private static let up = SIMD3<Float>(0, cos(tilt), -sin(tilt))
    func fit(_ s: CGSize) { if s.width > 10 { size = s } }

    /// Điểm trên màn hình (gốc dưới trái, như SpriteKit) xuống mặt đất.
    func land(_ p: CGPoint) -> SIMD2<Float> {
        let x = Float(p.x / size.width * 2 - 1), y = Float(p.y / size.height * 2 - 1), t = tan(Self.lens)
        let side = SIMD3<Float>(x * t * Float(size.width / size.height), 0, 0)
        let d: SIMD3<Float> = side + Self.up * (y * t) - simd_normalize(eye)
        let e = eye, k = e.y / -d.y
        return SIMD2(e.x + d.x * k, e.z + d.z * k)
    }

    private var sight: simd_float4x4 {
        let near = max(1, far - 30), end = far + 50, ys = 1 / tan(Self.lens), xs = ys / Float(size.width / size.height), z = end / (near - end)
        let p = simd_float4x4(columns: (SIMD4(xs, 0, 0, 0), SIMD4(0, ys, 0, 0), SIMD4(0, 0, z, -1), SIMD4(0, 0, z * near, 0)))
        let f = simd_normalize(eye), r = SIMD3<Float>(1, 0, 0), u = Self.up, e = eye
        let v = simd_float4x4(columns: (SIMD4(r.x, u.x, f.x, 0), SIMD4(r.y, u.y, f.y, 0), SIMD4(r.z, u.z, f.z, 0), SIMD4(-dot(r, e), -dot(u, e), -dot(f, e), 1)))
        return p * v
    }

    // MARK: - Ma trận khớp

    private static func turn(_ a: SIMD3<Float>) -> simd_float3x3 {
        let (sx, cx, sy, cy, sz, cz) = (sin(a.x), cos(a.x), sin(a.y), cos(a.y), sin(a.z), cos(a.z))
        let x = simd_float3x3(columns: (SIMD3(1, 0, 0), SIMD3(0, cx, sx), SIMD3(0, -sx, cx)))
        let y = simd_float3x3(columns: (SIMD3(cy, 0, -sy), SIMD3(0, 1, 0), SIMD3(sy, 0, cy)))
        let z = simd_float3x3(columns: (SIMD3(cz, sz, 0), SIMD3(-sz, cz, 0), SIMD3(0, 0, 1)))
        return y * x * z
    }
    private static func matrix(_ r: simd_float3x3, _ t: SIMD3<Float>) -> simd_float4x4 {
        simd_float4x4(columns: (SIMD4(r.columns.0, 0), SIMD4(r.columns.1, 0), SIMD4(r.columns.2, 0), SIMD4(t, 1)))
    }
    private static func pack(_ m: [simd_float4x4]) -> Ins {
        let i = matrix_identity_float4x4
        func g(_ k: Int) -> simd_float4x4 { k < m.count ? m[k] : i }
        return Ins(j: (g(0), g(1), g(2), g(3), g(4), g(5), g(6), g(7), g(8), g(9)))
    }

    private var lots: [String: [Ins]] = [:]
    private var glows: [(SIMD3<Float>, Float, SIMD4<Float>)] = []
    private var blobs: [(SIMD2<Float>, Float)] = []

    private func pose(_ b: Body3D, _ m: Model, rise: Float, squash s: Float) -> [simd_float4x4] {
        var out: [simd_float4x4] = []
        let k: Float = b.size, wide: Float = k / max(0.5, s).squareRoot()
        let lie: Float = b.kind == .boss ? 0.55 : 0.4
        let low: Float = b.down.map { min(1, $0 * 4) * lie * k } ?? 0
        for (i, j) in m.joints.enumerated() {
            if i == 0 {
                let r = Self.turn(SIMD3(b.pitch, b.yaw, 0)) * simd_float3x3(diagonal: SIMD3(wide, k * s, wide))
                out.append(Self.matrix(r, SIMD3(b.spot.x, low - rise, b.spot.y)))
            } else {
                var t = j.at
                if i == 1 { t.y += b.y }
                out.append(out[j.parent] * Self.matrix(Self.turn(i <= 9 ? b.joints[i - 1] : .zero), t))
            }
        }
        return out
    }

    // MARK: - Mỗi khung hình

    /// CampScene gọi sau khi cập nhật mọi thứ của nó.
    func render(_ dt: Float) {
        clock += dt
        lots.removeAll(keepingCapacity: true)
        glows.removeAll(keepingCapacity: true)
        blobs.removeAll(keepingCapacity: true)
        var stand = cards
        actors.removeAll { $0.root.parent == nil }
        let glowNight: Float = 0.08 + 0.32 * night
        for a in actors {
            guard let b = a.twin else { continue }
            let p = CGPoint(x: a.root.position.x + a.shove.dx, y: a.root.position.y + a.shove.dy * 0.25)
            b.step(dt, at: land(p), clip: a.clip, phase: Float(a.pace) / 6 * 2 * .pi)
            guard a.root.alpha > 0.03 else { continue }
            if b.kind == .paper {
                let t = a.body.size
                stand.append(Card(image: a.image, foot: CGPoint(x: p.x, y: p.y), size: t, flip: a.side < 0, dim: 1, anchor: 0.02))
                continue
            }
            guard let m = models[b.model] else { continue }
            // Trồi khỏi đất lúc hiện ra, chìm xuống lúc tan
            let hidden: Float = 1 - Float(a.root.yScale), gone: Float = b.down == nil ? 0 : 1 - Float(a.root.alpha)
            let rise: Float = (hidden * 2.6 + gone * 1.4) * b.size
            let j = pose(b, m, rise: rise, squash: 1 + Float(a.spring))
            var i = Self.pack(j)
            i.fx = SIMD4(b.going, min(0.75, b.flash), 1, 0)
            switch a.tone {
            case .none: break
            case .stun: i.mood = SIMD4(1, 0.8, 0.13, 0.4)
            case .burn: i.mood = SIMD4(1, 0.17, 0.02, 0.35)
            case .slow: i.mood = SIMD4(0.17, 0.45, 1, 0.35)
            }
            lots[b.model, default: []].append(i)
            func spot(_ k: Int, _ v: SIMD3<Float>) -> SIMD3<Float> { let q = j[k] * SIMD4(v, 1); return SIMD3(q.x, q.y, q.z) }
            guard j.count > 9 else { continue }
            if b.kind == .hero {
                if b.model == "minhvip" {
                    let tip = spot(7, SIMD3(0, -0.29, 0.8)), n = 1 + 0.12 * sin(clock * 11)
                    lots["torch", default: []].append(Self.pack([Self.matrix(simd_float3x3(diagonal: SIMD3(repeating: b.size * n)), tip)]))
                    glows.append((tip + SIMD3(0, 0.25, 0), 2.2, SIMD4(1, 0.35, 0.07, glowNight + 0.1)))
                    glows.append((spot(2, SIMD3(0.34, -0.2, 0.36)), 1.3, SIMD4(1, 0.5, 0.1, glowNight)))
                }
            } else {
                for k in [5, 7] { glows.append((spot(k, SIMD3(0, -0.2, 0)), b.size * 1.0, SIMD4(0.05, 0.75, 0.5, glowNight * 0.8))) }
            }
        }
        for t in things where t.scale.y > 0.03 {
            let r = Self.turn(SIMD3(0, t.yaw, t.lean)) * simd_float3x3(diagonal: t.scale)
            var i = Self.pack([Self.matrix(r, SIMD3(t.at.x, t.lift, t.at.y))])
            i.fx = SIMD4(0, t.flash, 1, t.dim)
            lots[t.model, default: []].append(i)
        }
        let hearth = land(fireAt)
        lots["fire", default: []].append(Self.pack([Self.matrix(simd_float3x3(diagonal: SIMD3(repeating: 0.92)), SIMD3(hearth.x, 0, hearth.y))]))
        let flick = 1 + 0.07 * sin(clock * 9) + 0.05 * sin(clock * 23 + 1)
        if fire > 0.01 {
            let s = 0.45 + 0.5 * fire
            lots["flame", default: []].append(Self.pack([Self.matrix(simd_float3x3(diagonal: SIMD3(s, s * flick, s)), SIMD3(hearth.x, 0, hearth.y))]))
            let wide: Float = (4 + 4 * night) * (0.5 + 0.5 * fire) * flick
            glows.append((SIMD3<Float>(hearth.x, 1, hearth.y), wide, SIMD4<Float>(1, 0.42, 0.1, 0.16 + 0.3 * night)))
            for i in 0..<12 {
                let p: Float = (Float(i) / 12 + clock * 0.33).truncatingRemainder(dividingBy: 1)
                let a: Float = Float(i) * 2.4, r: Float = 0.45 * (0.4 + p)
                let at = SIMD3<Float>(hearth.x + sin(a + p * 5) * r, 1 + p * 2.6, hearth.y + cos(a + p * 4) * r)
                glows.append((at, 0.3 * (1 - p) + 0.05, SIMD4<Float>(1, 0.45, 0.08, (1 - p) * fire)))
            }
        }
        power = (fire > 0.01 ? 0.35 + 0.65 * fire : 0.05) * flick
        shown = stand
        for c in stand where c.shadow { blobs.append((land(c.foot), Float(c.size.width) / unit * 0.3)) }
        view.draw()
    }
    private var power: Float = 1
    private var shown: [Card] = []

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    nonisolated func draw(in view: MTKView) { MainActor.assumeIsolated { paintAll() } }

    /// Vùng nhớ tạm cho khung hình này.
    private func scratch(_ bytes: Int, _ k: inout Int) -> MTLBuffer? {
        while pools[turn].count <= k {
            guard let b = device.makeBuffer(length: 1 << 18, options: .storageModeShared) else { return nil }
            pools[turn].append(b)
        }
        if pools[turn][k].length < bytes {
            guard let b = device.makeBuffer(length: bytes * 2, options: .storageModeShared) else { return nil }
            pools[turn][k] = b
        }
        k += 1
        return pools[turn][k - 1]
    }

    private func paintAll() {
        guard let pass = view.currentRenderPassDescriptor, let target = view.currentDrawable, let cmd = queue.makeCommandBuffer() else { return }
        gate.wait()
        let g = gate
        cmd.addCompletedHandler { _ in g.signal() }
        turn = (turn + 1) % 3
        guard let e = cmd.makeRenderCommandEncoder(descriptor: pass) else { cmd.commit(); return }
        let h = land(fireAt)
        var u = Uni(vp: sight, cam: SIMD4(eye, night), fire: SIMD4(h.x, 1.3, h.y, power), shake: shake,
                    misc: SIMD4(clock, Float(size.width), Float(size.height), 0.052))
        e.setVertexBytes(&u, length: MemoryLayout<Uni>.stride, index: 2)
        e.setFragmentBytes(&u, length: MemoryLayout<Uni>.stride, index: 2)
        e.setFragmentSamplerState(wrap, index: 0)
        e.setFragmentSamplerState(edge, index: 1)
        e.setFrontFacing(.counterClockwise)

        // Mặt đất
        func corners(_ a: CGPoint, _ b: CGPoint) -> [Float] {
            // hai tam giác; uv gốc trên trái
            let q: [(CGFloat, CGFloat, Float, Float)] = [(a.x, b.y, 0, 0), (a.x, a.y, 0, 1), (b.x, b.y, 1, 0), (b.x, b.y, 1, 0), (a.x, a.y, 0, 1), (b.x, a.y, 1, 1)]
            return q.flatMap { v -> [Float] in let w = land(CGPoint(x: v.0, y: v.1)); return [w.x, 0, w.y, v.2, v.3] }
        }
        func quad(_ v: [Float], _ tint: SIMD4<Float>) {
            var t = tint
            e.setVertexBytes(v, length: v.count * 4, index: 0)
            e.setFragmentBytes(&t, length: 16, index: 3)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: v.count / 5)
        }
        if let t = texture(backdrop) {
            e.setRenderPipelineState(ground)
            e.setDepthStencilState(solid)
            e.setCullMode(.none)
            e.setFragmentTexture(t, index: 0)
            e.setFragmentTexture(hatch, index: 1)
            quad(corners(CGPoint(x: -40, y: -40), CGPoint(x: size.width + 40, y: size.height + 40)), SIMD4(1.12, 1.1, 1.05, 1))
        }
        e.setDepthStencilState(stay)
        e.setRenderPipelineState(picture)
        for d in decals {
            guard let t = texture(d.image) else { continue }
            e.setFragmentTexture(t, index: 0)
            let a = CGPoint(x: d.center.x - d.size.width / 2, y: d.center.y - d.size.height / 2)
            quad(corners(a, CGPoint(x: a.x + d.size.width, y: a.y + d.size.height)), SIMD4(1, 1, 1, d.alpha))
        }
        e.setRenderPipelineState(blob)
        func disc(_ c: SIMD2<Float>, _ r: Float, _ z: Float, _ tint: SIMD4<Float>) {
            let q: [(Float, Float)] = [(-1, -1), (-1, 1), (1, -1), (1, -1), (-1, 1), (1, 1)]
            quad(q.flatMap { v -> [Float] in
                let x: Float = c.x + v.0 * r
                let y: Float = c.y + v.1 * r * z
                let a: Float = v.0 * 0.5 + 0.5, b: Float = v.1 * 0.5 + 0.5
                return [x, 0.01, y, a, b]
            }, tint)
        }
        for b in blobs { disc(b.0, max(0.3, b.1), 0.5, SIMD4(0.012, 0.012, 0.02, 0.42)) }
        if let t = self.target {
            let c = land(t.at), r = Float(t.size) / unit
            disc(c, r, 1, SIMD4(0.02, 0.03, 0.05, 0.55)); disc(c, r * 0.82, 1, SIMD4(1, 0.95, 0.8, 0.9)); disc(c, r * 0.5, 1, SIMD4(0.75, 0.05, 0.03, 0.9))
        }

        // Khối
        var k = 0, sets: [(Model, MTLBuffer, Int)] = [], fires: [(Model, MTLBuffer, Int)] = []
        for name in lots.keys.sorted() {
            guard let list = lots[name], !list.isEmpty, let m = models[name], let b = scratch(list.count * MemoryLayout<Ins>.stride, &k) else { continue }
            list.withUnsafeBytes { if let p = $0.baseAddress { b.contents().copyMemory(from: p, byteCount: $0.count) } }
            if name == "flame" || name == "torch" { fires.append((m, b, list.count)) } else { sets.append((m, b, list.count)) }
        }
        func run(_ s: [(Model, MTLBuffer, Int)]) {
            for (m, b, n) in s {
                e.setVertexBuffer(m.vertices, offset: 0, index: 0)
                e.setVertexBuffer(b, offset: 0, index: 1)
                e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: m.indices, indexBufferOffset: 0, instanceCount: n)
            }
        }
        e.setFragmentTexture(hatch, index: 0)
        e.setCullMode(.none)
        e.setRenderPipelineState(shade)
        e.setDepthStencilState(once)
        e.setStencilReferenceValue(1)
        run(sets)
        e.setDepthStencilState(solid)
        e.setRenderPipelineState(paint)
        run(sets)
        e.setRenderPipelineState(ink)
        e.setCullMode(.front)
        run(sets)
        e.setCullMode(.none)
        e.setRenderPipelineState(flame)
        run(fires)

        // Tranh dựng đứng
        e.setRenderPipelineState(picture)
        for c in shown {
            guard let t = texture(c.image) else { continue }
            e.setFragmentTexture(t, index: 0)
            let o = land(c.foot), s: Float = 1 / unit
            let half: Float = Float(c.size.width) * s * 0.5
            let w: Float = c.flip ? -half : half
            let hgt: Float = Float(c.size.height) * s
            let base: Float = -hgt * Float(c.anchor), top: Float = base + hgt
            let ca: Float = cos(Float(c.turn)), sa: Float = sin(Float(c.turn))
            let foot = SIMD3<Float>(o.x, 0, o.y) + simd_normalize(eye) * (0.35 + hgt * 0.08)
            let q: [SIMD4<Float>] = [SIMD4(-w, top, 0, 0), SIMD4(-w, base, 0, 1), SIMD4(w, top, 1, 0), SIMD4(w, top, 1, 0), SIMD4(-w, base, 0, 1), SIMD4(w, base, 1, 1)]
            // Đã nhích về phía máy quay để chân tranh không lún xuống đất
            quad(q.flatMap { v -> [Float] in
                let x: Float = v.x * ca - v.y * sa
                let y: Float = v.x * sa + v.y * ca
                let p: SIMD3<Float> = foot + SIMD3<Float>(x, 0, 0) + Self.up * y
                return [p.x, p.y, p.z, v.z, v.w]
            }, SIMD4(c.dim, c.dim, c.dim, 1))
        }

        // Quầng sáng
        e.setRenderPipelineState(glow)
        e.setDepthStencilState(stay)
        for v in glows {
            let q: [(Float, Float)] = [(-1, 1), (-1, -1), (1, 1), (1, 1), (-1, -1), (1, -1)]
            let half: Float = v.1 * 0.5
            quad(q.flatMap { c -> [Float] in
                let side = SIMD3<Float>(c.0 * half, 0, 0)
                let p: SIMD3<Float> = v.0 + side + Self.up * (c.1 * half)
                let a: Float = c.0 * 0.5 + 0.5, b: Float = c.1 * 0.5 + 0.5
                return [p.x, p.y, p.z, a, b]
            }, v.2)
        }
        e.endEncoding()
        cmd.present(target)
        cmd.commit()
    }
}

/// Khung chứa lớp 3D; màn mới nhất giữ lớp vẽ.
struct Ink3DView: UIViewRepresentable {
    final class Holder: UIView {
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let v = Ink3D.shared?.view, window != nil else { return }
            if v.superview !== self { addSubview(v) }
            v.contentScaleFactor = min(2.5, window?.screen.scale ?? 2)
            v.frame = bounds
        }
        override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
    }
    func makeUIView(context: Context) -> Holder { let h = Holder(); h.isUserInteractionEnabled = false; return h }
    func updateUIView(_ v: Holder, context: Context) { v.setNeedsLayout() }
}
