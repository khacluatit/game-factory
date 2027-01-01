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
    static let shared: Ink3D? = {
        let t = CACurrentMediaTime(), i = Ink3D(start: true)
        i?.loaded = CACurrentMediaTime() - t
        return i
    }()
    /// Giây dựng lớp vẽ lúc mở app, để soi khi kiểm tra.
    private var loaded = 0.0, seenFrames = 0, seenTime = 0.0, worst = 0.0
    /// Lý do không dựng được, để đọc trên ảnh chụp.
    static var fault = ""
    static var active: Ink3D? { on ? shared : nil }

    struct Thing { var model: String; var at: SIMD2<Float>; var yaw: Float = 0; var scale = SIMD3<Float>(1, 1, 1); var lean: Float = 0; var dim: Float = 0; var lift: Float = 0; var flash: Float = 0; var glow: Float = 0 }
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
    /// Cảnh đứng yên quanh trại, xếp lại khi đổi cỡ màn.
    var scenery: [Thing] = []
    let sparks = Spark3D()
    var backdrop = "ground_1"
    var night: Float = 0
    var fireAt = CGPoint.zero
    /// 0 là tắt, 1 là cháy đầy.
    var fire: Float = 1
    /// Vòng chỉ chỗ nhân vật đang tới.
    var target: (at: CGPoint, size: CGFloat)?
    var shake = SIMD4<Float>(1, 1, 0, 0)
    private(set) var clock: Float = 0

    struct Joint { let parent: Int; let at: SIMD3<Float> }
    struct Model { let joints: [Joint]; let vertices: MTLBuffer; let indices: MTLBuffer; let count: Int; let top: Float }
    typealias Four = (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
    struct Uni { var vp: simd_float4x4; var cam, fire, shake, misc: SIMD4<Float>; var lp: Four; var lc: Four }
    struct Ins {
        var j: (simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4, simd_float4x4)
        var fx = SIMD4<Float>(0, 0, 1, 0), mood = SIMD4<Float>(0, 0, 0, 0)
        /// (mức tan, là nhân vật, tan thành lửa thay vì hồn xanh, cắt phần dưới mặt đất)
        var fy = SIMD4<Float>(0, 0, 0, 0)
    }

    let device: MTLDevice, queue: MTLCommandQueue
    var models: [String: Model] = [:]
    /// Cảnh phố đang mở (nếu có) thì vẽ thay cho sân đấu. Độ nét và chế độ nhớ phải hạ trong phố thì ra khỏi phố trả lại như cũ.
    var town: Town3D? {
        didSet {
            if town != nil, oldValue == nil { kept = (sharp, spill); late = 0 }
            if town == nil, let k = kept { sharp = k.0; spill = k.1; late = 0; flat = nil; kept = nil; view.superview?.setNeedsLayout() }
        }
    }
    private var kept: (CGFloat, Bool)?
    private var textures: [String: MTLTexture] = [:]
    private let loader: MTKTextureLoader
    let hatch: MTLTexture
    let paint, ink, shade, ground, picture, spark, bright, blur, post: MTLRenderPipelineState
    private let samples: Int
    /// Tranh trung gian: cảnh nhiều mẫu, cảnh đã gộp, hai cỡ quầng sáng.
    private var multi, depths, flat, mid1, mid2, far1, far2: MTLTexture?
    private static let hdr = MTLPixelFormat.rg11b10Float
    let solid, stay, once, veil, fall: MTLDepthStencilState
    let wrap, edge: MTLSamplerState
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
        let many = d.supportsTextureSampleCount(4) ? 4 : 1
        func pipe(_ v: String, _ f: String, blend: Int = 0, screen: MTLPixelFormat? = nil) -> MTLRenderPipelineState? {
            let p = MTLRenderPipelineDescriptor()
            p.vertexFunction = lib.makeFunction(name: v)
            p.fragmentFunction = lib.makeFunction(name: f)
            p.rasterSampleCount = screen == nil ? many : 1
            if screen == nil {
                p.depthAttachmentPixelFormat = .depth32Float_stencil8
                p.stencilAttachmentPixelFormat = .depth32Float_stencil8
            }
            guard let c = p.colorAttachments[0] else { return nil }
            c.pixelFormat = screen ?? Self.hdr
            if blend > 0 {
                c.isBlendingEnabled = true
                c.sourceRGBBlendFactor = blend == 2 ? .one : .sourceAlpha
                c.destinationRGBBlendFactor = .oneMinusSourceAlpha
                c.sourceAlphaBlendFactor = .zero
                c.destinationAlphaBlendFactor = .one
            }
            do { return try d.makeRenderPipelineState(descriptor: p) } catch { Self.fault = "\(v) \(f) \(error)"; return nil }
        }
        guard let a1 = pipe("paintV", "paintF"), let a2 = pipe("inkV", "inkF"), let a3 = pipe("shadeV", "shadeF", blend: 1), let a4 = pipe("quadV", "groundF"),
              let a5 = pipe("quadV", "pictureF", blend: 1), let a6 = pipe("sparkV", "sparkF", blend: 2), let a7 = pipe("postV", "brightF", screen: Self.hdr),
              let a8 = pipe("postV", "blurF", screen: Self.hdr), let a9 = pipe("postV", "postF", screen: .bgra8Unorm_srgb) else { return nil }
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
            s.maxAnisotropy = 4
            return d.makeSamplerState(descriptor: s)
        }
        guard let d1 = depth(write: true, test: true), let d2 = depth(write: false, test: false), let d3 = depth(write: false, test: false, stencil: true), let d4 = depth(write: false, test: true), let d5 = depth(write: false, test: true, stencil: true),
              let s1 = sampler(.repeat), let s2 = sampler(.clampToEdge) else { return nil }
        device = d; queue = q; loader = l; hatch = h
        paint = a1; ink = a2; shade = a3; ground = a4; picture = a5; spark = a6; bright = a7; blur = a8; post = a9; samples = many
        solid = d1; stay = d2; once = d3; veil = d4; fall = d5; wrap = s1; edge = s2
        view = MTKView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), device: d)
        super.init()
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.clearColor = MTLClearColor(red: 0.15, green: 0.18, blue: 0.1, alpha: 1)
        // CampScene gọi vẽ, để hai lớp cùng nhịp
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.isUserInteractionEnabled = false
        view.delegate = self
        guard read(data) else { Self.fault = "cast"; return nil }
    }

    /// Ống vẽ cho lớp khác dùng chung khung nhiều mẫu này, hàm lấy từ thư viện riêng của lớp đó.
    func pipe(_ shaders: MTLLibrary, _ v: String, _ f: String, blend: Int = 0) -> MTLRenderPipelineState? {
        let p = MTLRenderPipelineDescriptor()
        p.vertexFunction = shaders.makeFunction(name: v)
        p.fragmentFunction = shaders.makeFunction(name: f)
        p.rasterSampleCount = samples
        p.depthAttachmentPixelFormat = .depth32Float_stencil8
        p.stencilAttachmentPixelFormat = .depth32Float_stencil8
        guard let c = p.colorAttachments[0] else { return nil }
        c.pixelFormat = Self.hdr
        if blend > 0 {
            c.isBlendingEnabled = true
            c.sourceRGBBlendFactor = blend == 2 ? .one : .sourceAlpha
            c.destinationRGBBlendFactor = .oneMinusSourceAlpha
            c.sourceAlphaBlendFactor = .zero
            c.destinationAlphaBlendFactor = .one
        }
        do { return try device.makeRenderPipelineState(descriptor: p) } catch { Self.fault = "\(v) \(f) \(error)"; return nil }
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

    func reset() { scenery = []; sparks.clear(); things = []; cards = []; decals = []; actors = []; target = nil; night = 0; fire = 1; shake = SIMD4(1, 1, 0, 0) }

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

    /// Điểm trên màn hình nằm cao hơn mặt đất `up` điểm.
    func air(_ p: CGPoint, up: CGFloat) -> SIMD3<Float> {
        let g = land(CGPoint(x: p.x, y: p.y - up))
        return SIMD3(g.x, Float(up) / (unit * cos(Self.tilt)), g.y)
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
    static func pack(_ m: [simd_float4x4]) -> Ins {
        let i = matrix_identity_float4x4
        func g(_ k: Int) -> simd_float4x4 { k < m.count ? m[k] : i }
        return Ins(j: (g(0), g(1), g(2), g(3), g(4), g(5), g(6), g(7), g(8), g(9)))
    }

    private var lots: [String: [Ins]] = [:]

    func pose(_ b: Body3D, _ m: Model, rise: Float, lift: Float, squash s: Float) -> [simd_float4x4] {
        var out: [simd_float4x4] = []
        let k: Float = b.size, wide: Float = k / max(0.5, s).squareRoot()
        let lie: Float = b.kind == .boss ? 0.55 : 0.4
        let low: Float = b.down.map { min(1, $0 * 4) * lie * k } ?? 0
        for (i, j) in m.joints.enumerated() {
            if i == 0 {
                // Ngả người về phía máy quay một chút để luôn thấy mặt
                let r = Self.turn(SIMD3(-0.16, 0, 0)) * Self.turn(SIMD3(b.pitch, b.seen, b.roll)) * simd_float3x3(diagonal: SIMD3(wide, k * s, wide))
                out.append(Self.matrix(r, SIMD3(b.spot.x, low - rise + lift, b.spot.y)))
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
        sparks.step(dt)
        pacing()
        lots.removeAll(keepingCapacity: true)
        live.removeAll(keepingCapacity: true)
        under.removeAll(keepingCapacity: true)
        var stand = cards
        actors.removeAll { $0.root.parent == nil }
        let halo: Float = 0.06 + 0.2 * night
        for a in actors {
            guard let b = a.twin else { continue }
            let p = CGPoint(x: a.root.position.x + a.shove.dx, y: a.root.position.y + a.shove.dy * 0.25)
            let hidden: Float = 1 - Float(a.root.yScale)
            b.step(dt, at: land(p), clip: hidden > 0.02 ? "rise" : a.clip, phase: Float(a.pace) / 6 * 2 * .pi)
            guard a.root.alpha > 0.03, let m = models[b.model] else { continue }
            // Gục: bay lên một nhịp, rơi xuống, rồi tan dần thành hồn xanh
            let d: Float = b.down ?? 0
            let lift: Float = b.down == nil ? 0 : max(0, sin(min(1, d / 0.34) * .pi)) * 0.9 * b.size
            let gone: Float = b.down == nil ? 0 : max(0, min(1, (d - 0.5) / 0.8))
            let j = pose(b, m, rise: hidden * 2.4 * b.size, lift: lift, squash: 1 + Float(a.spring))
            var i = Self.pack(j)
            i.fx = SIMD4(b.going, min(0.7, b.flash), 1, 0)
            i.fy = SIMD4(gone, 1, a.tone == .burn ? 1 : 0, hidden > 0.02 ? 1 : 0)
            switch a.tone {
            case .none: break
            case .stun: i.mood = SIMD4(1, 0.7, 0.1, 0.35)
            case .burn: i.mood = SIMD4(1, 0.17, 0.02, 0.3)
            case .slow: i.mood = SIMD4(0.12, 0.4, 1, 0.32)
            }
            lots[b.model, default: []].append(i)
            func spot(_ k: Int, _ v: SIMD3<Float>) -> SIMD3<Float> { let q = j[k] * SIMD4(v, 1); return SIMD3(q.x, q.y, q.z) }
            guard j.count > 9 else { continue }
            if gone > 0.02, gone < 0.9, dt > 0 {
                let c = spot(2, .zero), warm = a.tone == .burn
                if !b.lit { b.lit = true; sparks.lamp(c + SIMD3(0, 0.6, 0.6), warm ? SIMD3(1.4, 0.6, 0.15) : SIMD3(0.12, 1.25, 0.9), 5, 0.75, 1) }
                b.ooze += dt * 30
                while b.ooze > 1 { b.ooze -= 1; sparks.wisps(c, 1, spread: 0.6 * b.size, tint: warm ? Spark3D.fire : Spark3D.jade) }
            }
            if b.kind == .hero {
                if b.model == "minhvip" {
                    let tip = spot(7, SIMD3(0, -0.25, 0.86))
                    live.append(Spark3D.Raw(a: SIMD4(tip + SIMD3(0, 0.3 * b.size, 0), 0.42 * b.size), b: SIMD4(0.8, 1.2, 1, Spark3D.Look.flame.rawValue), c: SIMD4(1, 1, 1, 1), d: SIMD4(0, 0, 0.7, 1)))
                    live.append(glow(tip + SIMD3(0, 0.25, 0), 1.5, SIMD4(1, 0.35, 0.07, halo + 0.06)))
                    live.append(glow(spot(2, SIMD3(0.34, -0.2, 0.36)), 0.8, SIMD4(1, 0.5, 0.1, halo)))
                }
            } else if b.kind == .rider {
                live.append(glow(spot(3, SIMD3(0, 0.1, 0.35)), b.size * 1.3, SIMD4(1, 0.8, 0.35, halo * 1.6)))
            } else if gone < 0.1, b.kind != .blanket {
                for k in [5, 7] { live.append(glow(spot(k, SIMD3(0, -0.2, 0)), b.size * 0.55, SIMD4(0.05, 0.75, 0.5, halo))) }
            }
        }
        for t in scenery + things where t.scale.y > 0.03 {
            let r = Self.turn(SIMD3(0, t.yaw, t.lean)) * simd_float3x3(diagonal: t.scale)
            var i = Self.pack([Self.matrix(r, SIMD3(t.at.x, t.lift, t.at.y))])
            i.fx = SIMD4(0, t.flash, 1, t.dim)
            lots[t.model, default: []].append(i)
            if t.model == "tower" {
                // Đèn trong chòi hắt ra
                live.append(glow(SIMD3(t.at.x, 2.35 * t.scale.y, t.at.y + 0.5), 1.5, SIMD4(1, 0.5, 0.12, 0.05 + 0.2 * night)))
            }
        }
        let hearth = land(fireAt)
        lots["fire", default: []].append(Self.pack([Self.matrix(simd_float3x3(diagonal: SIMD3(repeating: 0.92)), SIMD3(hearth.x, 0, hearth.y))]))
        let flick = 1 + 0.06 * sin(clock * 9) + 0.04 * sin(clock * 23 + 1)
        if fire > 0.01 {
            let s: Float = 0.55 + 0.45 * fire
            live.append(Spark3D.Raw(a: SIMD4(hearth.x, 0.28 + 1.3 * s, hearth.y - 0.25, 1.38 * s), b: SIMD4(1, 1.15 * (0.96 + 0.04 * flick), 1, Spark3D.Look.flame.rawValue), c: SIMD4(1, 1, 1, 1), d: SIMD4(0, 0, 0.3, 1)))
            live.append(glow(SIMD3(hearth.x, 1.4, hearth.y + 0.4), (3 + 4 * night) * s * flick, SIMD4(1, 0.36, 0.07, 0.05 + 0.09 * night)))
            if dt > 0 {
                spit += dt * 9 * fire
                while spit > 1 {
                    spit -= 1
                    let a = Float.random(in: 0...6.28), k = Float.random(in: 0...0.55)
                    sparks.add(Spark3D.Bit(look: .glow, p: SIMD3(hearth.x + cos(a) * k, 1.1, hearth.y + sin(a) * k), v: SIMD3(.random(in: -0.35...0.35), .random(in: 1.3...2.4), 0), size: .random(in: 0.06...0.13), tint: SIMD4(2.2, 0.85, 0.13, 1), life: .random(in: 1...2)))
                }
            }
        }
        // Sương thấp trôi chậm, chỉ rõ khi đêm xuống
        for i in 0..<6 {
            let k = Float(i), c = land(CGPoint(x: size.width * 0.5, y: size.height * (0.42 + 0.1 * CGFloat(i))))
            let x: Float = sin(clock * 0.07 + k * 2.1) * 5
            under.append(Spark3D.Raw(a: SIMD4(c.x + x, 0.04, c.y, 1), b: SIMD4(6, 1, 2.6, Spark3D.Look.disc.rawValue), c: SIMD4(0.35, 0.5, 0.75, 0.045 * night), d: SIMD4(0, 0, k * 0.17, 0)))
        }
        power = (fire > 0.01 ? 0.4 + 0.6 * fire : 0.04) * flick
        shown = stand
        for c in stand where c.shadow { under.append(disc(land(c.foot), Float(c.size.width) / unit * 0.34, 0.5, SIMD4(0.006, 0.008, 0.02, 0.5))) }
        if let t = target {
            let c = land(t.at), r = Float(t.size) / unit
            under.append(Spark3D.Raw(a: SIMD4(c.x, 0.03, c.y, 1), b: SIMD4(r * 1.3, 1, r * 1.3, Spark3D.Look.ring.rawValue), c: SIMD4(1.6, 1.2, 0.5, 1), d: SIMD4(0, 0.05, 0.2, 0.2)))
            under.append(Spark3D.Raw(a: SIMD4(c.x, 0.03, c.y, 1), b: SIMD4(r * 0.55, 1, r * 0.55, Spark3D.Look.disc.rawValue), c: SIMD4(1.5, 0.5, 0.1, 0.9), d: SIMD4(0, 0, 0, 0.3)))
        }
        view.draw()
    }
    private func glow(_ p: SIMD3<Float>, _ r: Float, _ c: SIMD4<Float>) -> Spark3D.Raw { Spark3D.Raw(a: SIMD4(p, r), b: SIMD4(1, 1, 1, 0), c: c, d: .zero) }
    private func disc(_ p: SIMD2<Float>, _ r: Float, _ z: Float, _ c: SIMD4<Float>) -> Spark3D.Raw { Spark3D.Raw(a: SIMD4(p.x, 0.02, p.y, 1), b: SIMD4(r, 1, r * z, Spark3D.Look.disc.rawValue), c: c, d: SIMD4(0, 0, 0, 1)) }
    /// Độ nét đang dùng; máy không kịp 50 khung mỗi giây thì hạ dần, không hạ dưới 1,5.
    private(set) var sharp: CGFloat = 2.5
    private var lastTick: CFTimeInterval = 0, late = 0.0
    func pacing() {
        let now = CACurrentMediaTime(), gap = now - lastTick
        lastTick = now
        guard gap > 0.001, gap < 0.2 else { return }
        if UserDefaults.standard.bool(forKey: "ink3DStat") {
            seenFrames += 1; seenTime += gap; worst = max(worst, gap)
            if seenTime > 3 {
                UserDefaults.standard.set(String(format: "nap %.2fs, %.0f hinh/giay, cham nhat %.0fms, net %.1f", loaded, Double(seenFrames) / seenTime, worst * 1000, Double(sharp)), forKey: "ink3DNote")
                seenFrames = 0; seenTime = 0; worst = 0
            }
        }
        late = max(0, late + (gap > 0.0205 ? gap : -gap * 1.5))
        // Chế độ tiết kiệm pin khoá 30 hình: hạ nét cũng không nhanh hơn
        guard late > 1.5, sharp > 1.5, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        late = 0
        sharp = max(1.5, min(sharp, view.contentScaleFactor) - 0.5)
        view.superview?.setNeedsLayout()
    }
    private var live: [Spark3D.Raw] = [], under: [Spark3D.Raw] = []
    private var spit: Float = 0
    private var power: Float = 1
    private var shown: [Card] = []

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    nonisolated func draw(in view: MTKView) { MainActor.assumeIsolated { paintAll() } }

    private var spill = false
    private func overflow() {
        guard !spill else { return }
        spill = true
        flat = nil
    }
    /// Dựng lại các tranh trung gian khi cỡ màn đổi.
    private func targets(_ w: Int, _ h: Int) -> Bool {
        if let f = flat, f.width == w, f.height == h, multi != nil, depths != nil, mid1 != nil, mid2 != nil, far1 != nil, far2 != nil { return true }
        func make(_ w: Int, _ h: Int, _ f: MTLPixelFormat, many: Bool = false, keep: Bool = true) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: max(1, w), height: max(1, h), mipmapped: false)
            d.usage = keep ? [.renderTarget, .shaderRead] : .renderTarget
            d.storageMode = .private
            #if !targetEnvironment(simulator)
            if !keep, !spill { d.storageMode = .memoryless }
            #endif
            if many, samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
            return device.makeTexture(descriptor: d)
        }
        multi = make(w, h, Self.hdr, many: true, keep: false)
        depths = make(w, h, .depth32Float_stencil8, many: true, keep: false)
        flat = make(w, h, Self.hdr)
        mid1 = make(w / 4, h / 4, Self.hdr); mid2 = make(w / 4, h / 4, Self.hdr)
        far1 = make(w / 16, h / 16, Self.hdr); far2 = make(w / 16, h / 16, Self.hdr)
        return flat != nil && multi != nil && depths != nil && mid1 != nil && mid2 != nil && far1 != nil && far2 != nil
    }

    /// Vùng nhớ tạm cho khung hình này.
    func scratch(_ bytes: Int, _ k: inout Int) -> MTLBuffer? {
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
        guard let out = view.currentRenderPassDescriptor, let target = view.currentDrawable, targets(target.texture.width, target.texture.height),
              let multi = multi, let depths = depths, let flat = flat, let mid1 = mid1, let mid2 = mid2, let far1 = far1, let far2 = far2,
              let cmd = queue.makeCommandBuffer() else { return }
        gate.wait()
        let g = gate
        cmd.addCompletedHandler { [weak self] c in
            g.signal()
            // Cảnh quá đông so với bộ nhớ tạm của GPU: chuyển sang bộ nhớ thường từ khung sau
            if c.error != nil { DispatchQueue.main.async { self?.overflow() } }
        }
        turn = (turn + 1) % 3
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = samples > 1 ? multi : flat
        pass.colorAttachments[0].loadAction = .clear
        let sky = town?.sky ?? SIMD3(0.02, 0.03, 0.05)
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(sky.x), green: Double(sky.y), blue: Double(sky.z), alpha: 1)
        if samples > 1 {
            pass.colorAttachments[0].resolveTexture = flat
            pass.colorAttachments[0].storeAction = .multisampleResolve
        } else { pass.colorAttachments[0].storeAction = .store }
        pass.depthAttachment.texture = depths
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        pass.stencilAttachment.texture = depths
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.storeAction = .dontCare
        guard let e = cmd.makeRenderCommandEncoder(descriptor: pass) else { cmd.commit(); return }
        if let t = town {
            t.paint(e, self)
            e.endEncoding()
            compose(cmd, out, target, flat, mid1, mid2, far1, far2)
            return
        }
        let h = land(fireAt)
        let zero = SIMD4<Float>.zero
        var u = Uni(vp: sight, cam: SIMD4(eye, night), fire: SIMD4(h.x, 1.3, h.y, power), shake: shake,
                    misc: SIMD4(clock, Float(size.width), Float(size.height), 0.048), lp: (zero, zero, zero, zero), lc: (zero, zero, zero, zero))
        let lights = sparks.lights()
        if lights.count > 0 { u.lp.0 = lights[0].0; u.lc.0 = lights[0].1 }
        if lights.count > 1 { u.lp.1 = lights[1].0; u.lc.1 = lights[1].1 }
        if lights.count > 2 { u.lp.2 = lights[2].0; u.lc.2 = lights[2].1 }
        if lights.count > 3 { u.lp.3 = lights[3].0; u.lc.3 = lights[3].1 }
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
            e.setDepthStencilState(stay)
            e.setCullMode(.none)
            e.setFragmentTexture(t, index: 0)
            quad(corners(CGPoint(x: -40, y: -40), CGPoint(x: size.width + 40, y: size.height + 40)), SIMD4(1.1, 1.1, 1.05, 1))
        }
        e.setDepthStencilState(stay)
        e.setRenderPipelineState(picture)
        for d in decals {
            guard let t = texture(d.image) else { continue }
            e.setFragmentTexture(t, index: 0)
            let a = CGPoint(x: d.center.x - d.size.width / 2, y: d.center.y - d.size.height / 2)
            quad(corners(a, CGPoint(x: a.x + d.size.width, y: a.y + d.size.height)), SIMD4(1, 1, 1, d.alpha))
        }
        var k = 0
        func scatter(_ l: [Spark3D.Raw]) {
            guard !l.isEmpty, let b = scratch(l.count * MemoryLayout<Spark3D.Raw>.stride, &k) else { return }
            l.withUnsafeBytes { if let p = $0.baseAddress { b.contents().copyMemory(from: p, byteCount: min($0.count, b.length)) } }
            e.setRenderPipelineState(spark)
            e.setVertexBuffer(b, offset: 0, index: 0)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: min(l.count, b.length / MemoryLayout<Spark3D.Raw>.stride))
        }
        scatter(under + sparks.raw(ground: true))

        // Khối
        var sets: [(Model, MTLBuffer, Int)] = []
        for name in lots.keys.sorted() {
            guard let list = lots[name], !list.isEmpty, let m = models[name], let b = scratch(list.count * MemoryLayout<Ins>.stride, &k) else { continue }
            list.withUnsafeBytes { if let p = $0.baseAddress { b.contents().copyMemory(from: p, byteCount: $0.count) } }
            sets.append((m, b, list.count))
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

        // Hạt và quầng sáng
        e.setDepthStencilState(veil)
        scatter(live + sparks.raw(ground: false))
        e.endEncoding()
        compose(cmd, out, target, flat, mid1, mid2, far1, far2)
    }

    private func compose(_ cmd: MTLCommandBuffer, _ out: MTLRenderPassDescriptor, _ target: CAMetalDrawable, _ flat: MTLTexture, _ mid1: MTLTexture, _ mid2: MTLTexture, _ far1: MTLTexture, _ far2: MTLTexture) {
        // Lọc chỗ sáng, làm nhoè hai cỡ, rồi ghép lại và chỉnh màu
        func wash(_ p: MTLRenderPipelineState, _ from: MTLTexture, _ to: MTLTexture, _ px: SIMD2<Float>) {
            let d = MTLRenderPassDescriptor()
            d.colorAttachments[0].texture = to
            d.colorAttachments[0].loadAction = .dontCare
            d.colorAttachments[0].storeAction = .store
            guard let e = cmd.makeRenderCommandEncoder(descriptor: d) else { return }
            var v = px
            e.setRenderPipelineState(p)
            e.setFragmentTexture(from, index: 0)
            e.setFragmentSamplerState(edge, index: 1)
            e.setFragmentBytes(&v, length: 8, index: 3)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding()
        }
        func step(_ t: MTLTexture, _ x: Float, _ y: Float) -> SIMD2<Float> { SIMD2(x / Float(t.width), y / Float(t.height)) }
        wash(bright, flat, mid1, step(flat, 1, 1))
        for _ in 0..<2 { wash(blur, mid1, mid2, step(mid1, 1, 0)); wash(blur, mid2, mid1, step(mid1, 0, 1)) }
        wash(blur, mid1, far1, step(mid1, 1, 0))
        for _ in 0..<2 { wash(blur, far1, far2, step(far1, 1, 0)); wash(blur, far2, far1, step(far1, 0, 1)) }
        out.colorAttachments[0].loadAction = .dontCare
        if let e = cmd.makeRenderCommandEncoder(descriptor: out) {
            var v = SIMD4<Float>(night, 0.35 + 0.65 * night, 0, 0)
            e.setRenderPipelineState(post)
            e.setFragmentTexture(flat, index: 0)
            e.setFragmentTexture(mid1, index: 1)
            e.setFragmentTexture(far1, index: 2)
            e.setFragmentSamplerState(edge, index: 1)
            e.setFragmentBytes(&v, length: 16, index: 3)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding()
        }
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
            v.contentScaleFactor = min(Ink3D.shared?.sharp ?? 2, window?.screen.scale ?? 2)
            v.frame = bounds
            v.autoResizeDrawable = false
            v.drawableSize = CGSize(width: bounds.width * v.contentScaleFactor, height: bounds.height * v.contentScaleFactor)
        }
        override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
    }
    func makeUIView(context: Context) -> Holder { let h = Holder(); h.isUserInteractionEnabled = false; return h }
    func updateUIView(_ v: Holder, context: Context) { v.setNeedsLayout() }
}
