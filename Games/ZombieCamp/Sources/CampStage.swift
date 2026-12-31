import MetalKit
import SceneKit
import SwiftUI

/// Trại 3D: mặt đất, camera, ngày đêm là thật; nhà, cây, người là tranh dựng đứng như sách nổi.
/// Chỉ lo hình ảnh. Luật nằm trong Camp, thao tác nằm trong CampModel.
@MainActor
final class CampStage: NSObject, ObservableObject {
    struct Look: Equatable { var x = 0.0, z = 0.4, k = 1.0 }
    struct Fly: Identifiable { let id = UUID(); let image: String; let from: CGPoint; let to: CGPoint; let delay: Double }

    /// Camera hiện tại; lớp nhãn SwiftUI bám theo giá trị này.
    @Published private(set) var look = Look()
    @Published private(set) var size = CGSize(width: 390, height: 844)
    @Published var flies: [Fly] = []
    /// Vị trí thanh tài nguyên trên màn hình, để đồ bay tới đúng chỗ.
    var stocks: [String: CGPoint] = [:]

    let scene = SCNScene()
    let camera = SCNNode()
    private let ambient = SCNLight(), sun = SCNLight(), lamp = SCNLight()
    private let still = UIAccessibility.isReduceMotionEnabled
    private var link: CADisplayLink?
    private var last = 0.0
    private(set) var clock = 0.0

    // MARK: - Vị trí

    /// Từ hệ 390 × 844 của bản 2D sang mặt đất.
    static func ground(_ x: Double, _ y: Double) -> SIMD2<Double> { SIMD2((x - 195) / 27, (y - 490) / 23) }
    static let spots: [Place: (at: SIMD2<Double>, width: Double)] = [
        .wood: (ground(98, 318), 5.1), .iron: (ground(292, 318), 5.1), .fire: (ground(195, 452), 4.7),
        .kitchen: (ground(88, 580), 4.8), .shop: (ground(302, 580), 4.8), .tent: (ground(195, 672), 5),
    ]
    static let fire = ground(195, 452)
    static let gate = SIMD2(0.0, 15.5)
    private static let way: [SIMD2<Double>] = [SIMD2(-4.6, -5.9), SIMD2(-1.3, -6.2), SIMD2(1.5, -6.2), SIMD2(4.8, -5.9), SIMD2(5.6, -0.4), SIMD2(1.9, 0.6), SIMD2(3.3, 5.4), SIMD2(0.2, 4.8), SIMD2(-3.3, 5.4), SIMD2(-5.2, -0.6)]

    private static func edge(_ x: Double, _ z: Double) -> Double { ((x / 9.6) * (x / 9.6) + (z / 11.8) * (z / 11.8)).squareRoot() }
    /// Trại phẳng ở giữa, đồi thoải bao quanh, lối vào phía trước thấp.
    static func height(_ x: Double, _ z: Double) -> Double {
        let e = min(max(edge(x, z) - 1, 0) / 1.1, 1), s = e * e * (3 - 2 * e)
        let road = z > 0 ? min(1, max(0, (abs(x) - 2) / 3)) : 1
        return s * road * (1.5 + 0.9 * sin(x * 0.33 + 1) * cos(z * 0.27) + 0.02 * max(0, -z))
    }

    // MARK: - Tranh dựng đứng

    @MainActor final class Sprite {
        let root = SCNNode(), card = SCNNode()
        let mat = SCNMaterial()
        var width: Double, height: Double
        var day: SCNNode?, night: SCNNode?
        var at = SIMD2<Double>(0, 0)
        var lift = 0.0
        var tint = SIMD3<Double>(1, 1, 1)
        var dim = 1.0
        /// Nảy sau khi chạm hoặc vừa dựng xong: 1 → 0.
        var bounce = 0.0
        var grow = 1.0
        var flip = 1.0
        var lit = false
        private var shown: UIImage?

        init(_ image: UIImage, width w: Double, shadow: Bool = true) {
            width = w
            height = w * Double(image.size.height / max(1, image.size.width))
            let g = SCNPlane(width: CGFloat(width), height: CGFloat(height))
            mat.lightingModel = .constant
            mat.isDoubleSided = true
            mat.writesToDepthBuffer = false
            mat.readsFromDepthBuffer = false
            mat.diffuse.mipFilter = .linear
            g.materials = [mat]
            card.geometry = g
            card.position = SCNVector3(0, height * 0.48, 0)
            root.addChildNode(card)
            show(image)
            if shadow { makeShadow(image) }
        }

        func show(_ i: UIImage) { if shown !== i { shown = i; mat.diffuse.contents = CampStage.texture(i) } }

        /// Bóng là chính tranh đó, đổ rạp trên mặt đất: ban ngày xiên theo nắng, ban đêm tỏa ra từ lửa.
        private func makeShadow(_ image: UIImage) {
            func node(_ dx: Double, _ dz: Double) -> SCNNode {
                let w = Float(width / 2), h = Float(height * 0.92), x = Float(dx) * h, z = Float(dz) * h
                let v = [SCNVector3(-w, 0, 0), SCNVector3(w, 0, 0), SCNVector3(w + x, 0, z), SCNVector3(-w + x, 0, z)]
                let t = [CGPoint(x: 0, y: 0.98), CGPoint(x: 1, y: 0.98), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)]
                let g = SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(textureCoordinates: t)],
                                    elements: [SCNGeometryElement(indices: [Int32(0), 1, 2, 0, 2, 3], primitiveType: .triangles)])
                let m = SCNMaterial()
                m.lightingModel = .constant
                m.diffuse.contents = UIColor(red: 0.1, green: 0.12, blue: 0.16, alpha: 1)
                m.transparent.contents = CampStage.texture(image)
                m.transparent.mipFilter = .linear
                m.isDoubleSided = true
                m.writesToDepthBuffer = false
                m.readsFromDepthBuffer = false
                g.materials = [m]
                let n = SCNNode(geometry: g)
                n.renderingOrder = 4
                return n
            }
            day = node(0.42, 0.2)
            night = node(0, 0.7)
        }
    }

    private static var pictures: [String: UIImage] = [:]
    static func picture(_ name: String) -> UIImage {
        if let i = pictures[name] { return i }
        let i = UIImage(named: name) ?? UIImage()
        pictures[name] = i
        return i
    }

    /// Tranh đã nằm sẵn trên chip đồ họa: đổi khung hoạt ảnh không phải nạp lại từ đầu.
    private static let loader = MTLCreateSystemDefaultDevice().map { MTKTextureLoader(device: $0) }
    private static var textures: [ObjectIdentifier: MTLTexture] = [:]
    static func texture(_ i: UIImage) -> Any {
        let k = ObjectIdentifier(i)
        if let t = textures[k] { return t }
        guard let c = i.cgImage, let t = try? loader?.newTexture(cgImage: c, options: [
            .generateMipmaps: true, .SRGB: true, .textureUsage: MTLTextureUsage.shaderRead.rawValue, .textureStorageMode: MTLStorageMode.private.rawValue]) else { return i }
        textures[k] = t
        return t
    }

    private var sprites: [Sprite] = []
    private(set) var places: [Place: Sprite] = [:]
    private var icons: [Sprite] = []

    @discardableResult
    private func add(_ name: String, _ p: SIMD2<Double>, _ width: Double, shadow: Bool = true) -> Sprite {
        let s = Sprite(Self.picture(name), width: width, shadow: shadow)
        scene.rootNode.addChildNode(s.root)
        if let d = s.day, let n = s.night { scene.rootNode.addChildNode(d); scene.rootNode.addChildNode(n) }
        sprites.append(s)
        s.root.eulerAngles.x = Float(-tilt(look.k))
        move(s, to: p)
        return s
    }

    private func remove(_ s: Sprite) {
        s.root.removeFromParentNode()
        s.day?.removeFromParentNode()
        s.night?.removeFromParentNode()
        sprites.removeAll { $0 === s }
    }

    private func move(_ s: Sprite, to p: SIMD2<Double>) {
        s.at = p
        let y = Self.height(p.x, p.y)
        s.root.position = SCNVector3(p.x, y + s.lift, p.y)
        // Ở gần camera thì vẽ đè lên
        s.root.enumerateHierarchy { n, _ in n.renderingOrder = 1000 + Int((p.y + 60) * 20) }
        s.day?.position = SCNVector3(p.x, y + 0.02, p.y)
        s.night?.position = SCNVector3(p.x, y + 0.02, p.y)
        s.night?.eulerAngles.y = Float(atan2(p.x - Self.fire.x, p.y - Self.fire.y))
    }

    // MARK: - Dựng cảnh

    override init() {
        super.init()
        buildGround()
        buildLights()
        buildWoods()
        for p in Place.allCases {
            guard let s = Self.spots[p] else { continue }
            places[p] = add(p == .fire ? "camp_fire7" : p.image, s.at, s.width, shadow: p != .fire)
        }
        for _ in 0..<14 { sparks.append(makeGlow()) }
        glow = makeGlow()
        camera.camera = SCNCamera()
        camera.camera?.projectionDirection = .vertical
        camera.camera?.fieldOfView = 46
        camera.camera?.zNear = 1
        camera.camera?.zFar = 160
        scene.rootNode.addChildNode(camera)
        setNight(0, over: 0)
        frame(0)
    }

    private func buildGround() {
        let n = 72, span = 116.0
        var tone: [Float] = [], v: [SCNVector3] = [], t: [CGPoint] = [], normal: [SCNVector3] = [], idx: [Int32] = []
        for j in 0...n {
            for i in 0...n {
                let x = (Double(i) / Double(n) - 0.5) * span, z = (Double(j) / Double(n) - 0.5) * span - 8, e = 0.4
                v.append(SCNVector3(x, Self.height(x, z), z))
                t.append(CGPoint(x: x / 8.4, y: z / 8.4))
                // Trong trại cỏ tươi; qua hàng rào thì héo dần thành đất chết
                let q = min(1, max(0, (Self.edge(x, z) - 0.98) / 0.42)), dead = SIMD3(0.6, 0.55, 0.62)
                let c = SIMD3(1.0, 1, 1) + (dead - SIMD3(1, 1, 1)) * (q * q * (3 - 2 * q))
                tone += [Float(c.x), Float(c.y), Float(c.z)]
                let dx = (Self.height(x + e, z) - Self.height(x - e, z)) / (2 * e), dz = (Self.height(x, z + e) - Self.height(x, z - e)) / (2 * e)
                let l = (dx * dx + dz * dz + 1).squareRoot()
                normal.append(SCNVector3(-dx / l, 1 / l, -dz / l))
                if i < n, j < n {
                    let a = Int32(j * (n + 1) + i), b = a + 1, c = a + Int32(n + 1), d = c + 1
                    idx += [a, c, b, b, c, d]
                }
            }
        }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: normal), SCNGeometrySource(textureCoordinates: t),
                                      SCNGeometrySource(data: tone.withUnsafeBufferPointer { Data(buffer: $0) }, semantic: .color, vectorCount: v.count, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)],
                            elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = Self.picture("g_grass")
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.mipFilter = .linear
        m.diffuse.maxAnisotropy = 8
        g.materials = [m]
        let node = SCNNode(geometry: g)
        node.renderingOrder = 0
        scene.rootNode.addChildNode(node)

        // Bãi đất giữa trại và lối vào, viền bút chì
        let w = 20.0, d = 44.0
        let plane = SCNPlane(width: CGFloat(w), height: CGFloat(d))
        let s = SCNMaterial()
        s.lightingModel = .lambert
        s.diffuse.contents = Self.clearing(w, d)
        s.diffuse.mipFilter = .linear
        s.diffuse.maxAnisotropy = 8
        s.writesToDepthBuffer = false
        s.readsFromDepthBuffer = false
        plane.materials = [s]
        let sand = SCNNode(geometry: plane)
        sand.eulerAngles.x = -.pi / 2
        sand.position = SCNVector3(0, 0.01, 0)
        sand.renderingOrder = 1
        scene.rootNode.addChildNode(sand)
        scene.fogDensityExponent = 1.4
    }

    private static func clearing(_ w: Double, _ d: Double) -> UIImage {
        let k = 56.0
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: w * k, height: d * k), format: f).image { c in
            func pt(_ x: Double, _ z: Double) -> CGPoint { CGPoint(x: (x + w / 2) * k, y: (z + d / 2) * k) }
            let yard = UIBezierPath(), road = UIBezierPath()
            for i in 0...140 {
                let a = Double(i) / 140 * 2 * Double.pi
                let r = 1 + 0.035 * sin(a * 5 + 1) + 0.02 * sin(a * 11) + 0.01 * sin(a * 37)
                let q = pt(cos(a) * 7.5 * r, sin(a) * 9.3 * r)
                if i == 0 { yard.move(to: q) } else { yard.addLine(to: q) }
            }
            for i in 0...60 {
                let left = i <= 30, u = Double(left ? i : 60 - i), z = 8 + u * 0.46, side = left ? -1.0 : 1.0
                let q = pt(side * (1.35 + 0.08 * sin(z * 3 + side)), z)
                if i == 0 { road.move(to: q) } else { road.addLine(to: q) }
            }
            UIColor(red: 0.43, green: 0.35, blue: 0.22, alpha: 1).setStroke()
            for p in [yard, road] { p.lineWidth = 9; p.lineJoinStyle = .round; p.stroke() }
            let g = c.cgContext
            for p in [yard, road] {
                g.saveGState()
                p.addClip()
                if let i = picture("g_sand").cgImage {
                    let t = 470.0
                    for y in 0...Int(d * k / t) { for x in 0...Int(w * k / t) { UIImage(cgImage: i).draw(in: CGRect(x: Double(x) * t, y: Double(y) * t, width: t, height: t)) } }
                }
                g.restoreGState()
            }
            var seed = SeededRandom(seed: 12)
            for _ in 0..<44 {
                let a = Double.random(in: 0...6.28, using: &seed), r = Double.random(in: 0...1, using: &seed).squareRoot() * 0.88, q = Double.random(in: 3.5...9, using: &seed)
                let o = pt(cos(a) * 7.2 * r, sin(a) * 8.8 * r), p = UIBezierPath(ovalIn: CGRect(x: o.x - q * 1.4, y: o.y - q, width: q * 2.8, height: q * 2))
                UIColor(red: 0.79, green: 0.74, blue: 0.63, alpha: 1).setFill()
                UIColor(red: 0.36, green: 0.33, blue: 0.27, alpha: 1).setStroke()
                p.lineWidth = 2
                p.fill()
                p.stroke()
            }
        }
    }

    private func buildLights() {
        ambient.type = .ambient
        sun.type = .directional
        lamp.type = .omni
        lamp.attenuationStartDistance = 0.8
        lamp.attenuationEndDistance = 19
        lamp.attenuationFalloffExponent = 2.4
        for l in [ambient, sun, lamp] {
            let n = SCNNode()
            n.light = l
            scene.rootNode.addChildNode(n)
            if l === sun { n.eulerAngles = SCNVector3(-1.0, -0.65, 0) }
            if l === lamp { n.position = SCNVector3(Self.fire.x, 2.6, Self.fire.y) }
        }
    }

    private func buildWoods() {
        for x in [-7.9, 7.9] { add("tower", SIMD2(x, -8.3), 3.1) }
        for i in -3...3 { add("fence", SIMD2(Double(i) * 2.35, -10.3 + Double(abs(i)) * 0.22), 2.5) }
        for x in [-6.6, -4.4, 4.4, 6.6] { add("fence", SIMD2(x, 10.2 - abs(x) * 0.13), 2.4) }
        // Xác xe, nhà hoang, rào gai, mắt rình: đặt trước, cây mọc quanh
        for (name, x, z, w) in [("w_bus", -5.2, -13.3, 4.4), ("w_house", 5.4, -14.2, 4.6), ("w_car", 0.6, -12.7, 3.1), ("w_eyes", -9.6, -10.4, 2.3), ("w_eyes", 9.5, -11.2, 2.1), ("w_crows", 2.9, -12.1, 1.7), ("w_sign", -2.2, -12, 1.5),
                                ("w_thorn", -9.3, -5.6, 2.3), ("w_face", 10.3, -6.4, 3.4), ("w_claw", -10.6, -1.8, 3.6), ("w_eyes", 9.9, 1.6, 2.1), ("w_stump", -9.9, 3.2, 2), ("w_barb", 9.4, 6, 2.6), ("w_claw", 10.8, 9.2, 3.4), ("w_eyes", -9.4, 7.6, 2.1),
                                ("w_sign", 3.6, 12.6, 1.6), ("w_barb", -4.4, 12.4, 2.6), ("w_tent", 7.4, 12.6, 2.9), ("w_tires", -7.8, 13, 2.1), ("w_lamp", -2.6, 14.6, 2), ("w_log", 5.2, 15, 2.4)] {
            let s = add(name, SIMD2(x, z), w)
            s.dim = name == "w_eyes" ? 1 : 0.86
            if name == "w_eyes" { s.lit = true; watchers.append(s) }
        }
        var seed = SeededRandom(seed: 21), n = 0
        for _ in 0..<900 where n < 76 {
            let x = Double.random(in: -24...24, using: &seed), z = Double.random(in: -34...14.5, using: &seed), e = Self.edge(x, z)
            if e < 1.13 || (abs(x) < 3 && z > 8) { continue }
            if sprites.contains(where: { abs($0.at.x - x) < 1.9 && abs($0.at.y - z) < 1.6 }) { continue }
            let big = Double.random(in: 2.6...4.1, using: &seed), roll = Int.random(in: 0..<10, using: &seed)
            // Càng xa càng nhiều cây sống; sát hàng rào là rừng chết
            let name = e > 2 && roll < 6 ? "tree" : roll < 5 ? "w_claw" : roll < 7 ? "w_face" : roll < 8 ? "w_thorn" : "tree"
            let s = add(name, SIMD2(x, z), name == "w_thorn" ? 2.4 : name == "tree" ? big : big * 1.12, shadow: e < 2.2)
            s.dim = name == "tree" ? 0.6 : 0.82
            if n % 2 == 1 { s.flip = -1; s.root.scale.x = -1 }
            n += 1
        }
        buildMist()
        buildLurkers()
    }

    // MARK: - Ngoài hàng rào

    private var mists: [(node: SCNNode, x: Double, z: Double, phase: Double)] = []
    private static let mistImage: UIImage = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 96), format: f).image { c in c.cgContext.draw(Art.mist.cgImage(), in: CGRect(x: 0, y: 0, width: 256, height: 96)) }
    }()
    private func buildMist() {
        for (i, p) in [(-9.0, -13.2, 13.0), (6, -14.6, 15), (-2, -17.5, 18), (-13, -3, 11), (13, 0, 11), (-10, 12.6, 10), (10.5, 13.4, 10)].enumerated() {
            let g = SCNPlane(width: CGFloat(p.2), height: CGFloat(p.2 * 0.32)), m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = Self.mistImage
            m.writesToDepthBuffer = false
            m.readsFromDepthBuffer = false
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.eulerAngles.x = Float(-0.93)
            n.renderingOrder = 1000 + Int((p.1 + 60) * 20) + 30
            scene.rootNode.addChildNode(n)
            mists.append((n, p.0, p.1, Double(i) * 1.7))
        }
    }

    /// Bóng zombie lảng vảng sau hàng rào, không bao giờ vào trại.
    private struct Lurker { let s: Sprite; let from, to: Double; let speed: Double; var dir: Double; var wait = 0.0 }
    private var lurkers: [Lurker] = []
    private func buildLurkers() {
        for (i, p) in [(-9.0, 1.0, -13.4), (2, 10, -14.4), (-5, 6, -16.6), (-15, -11, -5.5), (11, 15, -3)].enumerated() {
            let s = add("sham_walk1", SIMD2(i % 2 == 0 ? p.0 : p.1, p.2), 2.7, shadow: false)
            s.dim = 0.4
            lurkers.append(Lurker(s: s, from: p.0, to: p.1, speed: 0.32 + 0.07 * Double(i), dir: i % 2 == 0 ? 1 : -1))
        }
    }

    /// Bụi mắt vàng sát hàng rào rung lên khi có tiếng động.
    func stir() { for s in watchers { s.bounce = 1 } }
    private var watchers: [Sprite] = []

    private func wild(_ dt: Double) {
        for m in mists {
            let q = still ? 0 : sin(clock * 0.16 + m.phase) * 2.6
            m.node.position = SCNVector3(m.x + q, Self.height(m.x, m.z) + 1.1, m.z)
            m.node.opacity = CGFloat(0.62 - 0.26 * night)
        }
        guard !still else { return }
        for i in lurkers.indices {
            let s = lurkers[i].s
            if lurkers[i].wait > 0 { lurkers[i].wait -= dt; continue }
            let x = s.at.x + lurkers[i].dir * lurkers[i].speed * dt
            if x < lurkers[i].from || x > lurkers[i].to { lurkers[i].dir *= -1; lurkers[i].wait = Double.random(in: 1.5...5) }
            move(s, to: SIMD2(min(max(x, lurkers[i].from), lurkers[i].to), s.at.y))
            s.show(Self.picture("sham_walk\(Int(clock * 3.2 + Double(i) * 2) % 6 + 1)"))
            s.root.scale.x = Float(lurkers[i].dir)
        }
        for s in watchers {
            s.bounce = max(0, s.bounce - dt * 1.4)
            s.root.scale = SCNVector3(s.flip * (1 - sin((1 - s.bounce) * 22) * s.bounce * 0.09), 1 + sin((1 - s.bounce) * 22) * s.bounce * 0.07, 1)
        }
    }

    // MARK: - Lửa

    private var glow: SCNNode?
    private var sparks: [SCNNode] = []
    /// 1 than hồng … 7, 8 cháy lớn.
    private(set) var flame = 7
    /// Bùng sáng nhất thời.
    private var flare = 0.0

    private static let dot: UIImage = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in
            let k = [UIColor(red: 1, green: 0.8, blue: 0.45, alpha: 1), UIColor(red: 0.8, green: 0.4, blue: 0.12, alpha: 0.4), UIColor(red: 0.3, green: 0.1, blue: 0, alpha: 0)].map { $0.cgColor }
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k as CFArray, locations: [0, 0.35, 1]) {
                c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 64, y: 64), startRadius: 0, endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: [])
            }
        }
    }()

    private func makeGlow() -> SCNNode {
        let g = SCNPlane(width: 1, height: 1), m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = Self.dot
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = false
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.renderingOrder = 1000 + Int((Self.fire.y + 60) * 20) + 1
        scene.rootNode.addChildNode(n)
        return n
    }

    func setFlame(_ n: Int, flare f: Double = 0) {
        flame = max(1, min(8, n))
        flare = max(flare, f)
        places[.fire]?.bounce = f > 0 ? 1 : 0.5
    }

    // MARK: - Ngày và đêm

    private(set) var night = 0.0
    private var nightGoal = 0.0, nightRate = 1.0

    func setNight(_ v: Double, over seconds: Double) {
        nightGoal = v
        nightRate = seconds > 0 ? 1 / seconds : 1e9
        if seconds <= 0 { night = v; lit = -1 }
    }

    private var lit = -1.0
    private func color(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> UIColor {
        let c = a + (b - a) * t
        return UIColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1)
    }

    private func light() {
        let n = night, t = clock
        let flick = still ? 1 : 1 + 0.08 * sin(t * 9) + 0.05 * sin(t * 23 + 1)
        // Lửa nhỏ thì chỉ sáng quanh bếp
        let power = [0.10, 0.22, 0.34, 0.5, 0.72, 1.15, 1, 1][flame - 1] * flick + flare * 0.9
        lamp.intensity = CGFloat(2300 * n * power)
        lamp.attenuationEndDistance = CGFloat(8 + 11 * min(1.3, power))
        lamp.color = UIColor(red: 1, green: 0.62, blue: 0.3, alpha: 1)
        if abs(lit - n) > 0.001 {
            ambient.color = color(SIMD3(1, 0.97, 0.91), SIMD3(0.36, 0.46, 0.75), n)
            ambient.intensity = CGFloat(640 * (1 - n) + 250 * n)
            sun.color = color(SIMD3(1, 0.93, 0.78), SIMD3(0.56, 0.68, 1), n)
            sun.intensity = CGFloat(470 * (1 - n) + 90 * n)
            let sky = color(SIMD3(0.6, 0.62, 0.6), SIMD3(0.05, 0.07, 0.13), n)
            scene.background.contents = sky
            scene.fogColor = sky
            for s in sprites {
                s.day?.opacity = CGFloat(0.27 * (1 - n))
                s.day?.isHidden = n > 0.98 || s.root.isHidden
            }
        }
        let far = abs(lit - n) > 0.001
        lit = n
        for s in sprites {
            let dx = s.at.x - Self.fire.x, dz = s.at.y - Self.fire.y, d = (dx * dx + dz * dz).squareRoot()
            // Cây ở xa không cần đổi màu theo từng nhịp lửa
            guard far || d < 13 || s.lit else { continue }
            let reach = 6 + 9 * min(1.4, power), f = max(0, 1 - d / reach), warm = s.lit ? 1 : min(1, power) * f * f * 1.05
            var c = SIMD3(1.0, 1, 1) + (SIMD3(0.2, 0.27, 0.5) - SIMD3(1, 1, 1)) * n
            c += SIMD3(1.05, 0.72, 0.4) * (warm * n)
            if s === places[.fire] { c = SIMD3(1, 1, 1) * (1 - 0.35 * n * (1 - min(1, power * 1.3))) }
            c = c * s.dim * s.tint
            s.mat.multiply.contents = UIColor(red: CGFloat(min(1, c.x)), green: CGFloat(min(1, c.y)), blue: CGFloat(min(1, c.z)), alpha: 1)
            s.night?.opacity = CGFloat(min(0.6, 0.75 * f * min(1, power)) * n)
            s.night?.isHidden = n < 0.02 || s.root.isHidden || d < 1
        }
        let g = CGFloat((3 + 3.6 * n) * (0.35 + 0.65 * min(1.3, power)) * flick * (1 + flare))
        glow?.scale = SCNVector3(g, g, 1)
        glow?.position = SCNVector3(Self.fire.x, 1.5, Self.fire.y + 0.3)
        glow?.opacity = CGFloat(min(1, 0.25 + 0.4 * n + flare * 0.4))
        for (i, s) in sparks.enumerated() {
            let p = still ? Double(i) / 14 : (Double(i) / 14 + t * 0.36).truncatingRemainder(dividingBy: 1), a = Double(i) * 2.4
            let r = 0.45 * (1 + flare * 3) * (0.4 + p)
            s.position = SCNVector3(Self.fire.x + sin(a + p * 5) * r, 1.0 + p * (2.6 + flare * 3), Self.fire.y + 0.3)
            let q = CGFloat(0.34 * (1 - p) + 0.05) * CGFloat(min(1, 0.3 + power))
            s.scale = SCNVector3(q, q, 1)
            s.opacity = CGFloat((1 - p) * (0.45 + 0.55 * n)) * (flame > 2 ? 1 : 0)
        }
    }

    // MARK: - Người

    final class Walker {
        let id: Int, look: Int
        let sprite: Sprite
        var path: [SIMD2<Double>] = []
        var speed = 1.0
        var rest = 0.0
        var walking = 0.0
        var stop = Int.random(in: 0..<10)
        var pose: String?
        var poseLeft = 0.0
        var work: Place?
        var done: (() -> Void)?
        var phase = Double.random(in: 0...6)
        init(id: Int, look: Int, sprite: Sprite) { self.id = id; self.look = look; self.sprite = sprite }
        /// Bác Anton có khung hình riêng.
        var isTu: Bool { id == 0 }
        /// Minh, nhân vật chính: đi nhặt củi rồi ôm về bên lửa.
        var isMinh: Bool { id == CampStage.minh }
        var carrying = false
        var picking = false
    }
    private(set) var people: [Int: Walker] = [:]

    static let minh = -1

    @discardableResult
    private func makeWalker(_ id: Int, _ look: Int, at p: SIMD2<Double>) -> Walker {
        let tu = id == 0
        // Mọi người cắt cùng một tỉ lệ nên cao thấp đúng như tranh
        let name = tu ? "tu_walk2" : id == Self.minh ? "hero_idle1" : "p_\(look)"
        let pic = Self.picture(name)
        let s = add(name, p, tu ? 2.55 : Double(pic.size.width * pic.scale) * 0.0071)
        let w = Walker(id: id, look: look, sprite: s)
        w.speed = 0.9 + 0.12 * Double(id % 4)
        w.rest = Double.random(in: 0.2...2)
        people[id] = w
        lit = -1
        return w
    }

    /// Người đang có trong trại và việc của họ. Người mới thì chạy từ cổng vào nếu `arrive`.
    func sync(_ list: [Person], arrive: Bool) {
        let ids = Set(list.map { $0.id })
        for (id, w) in people where id != Self.minh && !ids.contains(id) && !leaving.contains(id) { remove(w.sprite); people[id] = nil }
        if people[Self.minh] == nil { makeWalker(Self.minh, 0, at: Self.fire + SIMD2(-3, 1.2)) }
        for (i, p) in list.enumerated() {
            if let w = people[p.id] {
                if w.work != p.job { w.work = p.job; w.path = []; w.rest = 0 }
                continue
            }
            leaving.remove(p.id)
            let w = makeWalker(p.id, p.look, at: arrive ? Self.gate : p.job.flatMap { Self.spots[$0]?.at }.map { $0 + SIMD2(1.2, 1.3) } ?? Self.way[(i * 3 + 5) % 10])
            w.work = p.job
            if arrive { runIn(w, delay: Double(i) * 0.5) }
        }
    }

    private var leaving = Set<Int>()
    func isLeaving(_ id: Int) -> Bool { leaving.contains(id) }

    private func runIn(_ w: Walker, delay: Double = 0) {
        move(w.sprite, to: Self.gate + SIMD2(0, delay * 2))
        let speed = w.speed
        w.speed = 4.2
        w.path = [SIMD2(0, 10.6), SIMD2(w.id == 0 ? 1.9 : -1.7 + Double(w.id % 3) * 0.6, 1.2)]
        w.done = { [weak w] in
            w?.speed = speed
            w?.pose = "tu_wave"
            w?.poseLeft = 2.6
            w?.rest = 3
            w?.sprite.bounce = 1
        }
    }

    func arrive(_ id: Int) { if let w = people[id] { runIn(w, delay: Double(id % 3) * 1.1) } }

    /// Bác Anton ra cổng rồi đi khuất.
    func leave(_ id: Int, then: @escaping () -> Void) {
        guard let w = people[id] else { then(); return }
        leaving.insert(id)
        w.speed = 2.2
        w.rest = 0
        w.poseLeft = 0
        w.path = [SIMD2(1.2, 5.4), SIMD2(2.6, 9), SIMD2(0, 11), SIMD2(0, 21)]
        w.done = { [weak self] in
            if let s = self?.people[id]?.sprite { self?.remove(s) }
            self?.people[id] = nil
            self?.leaving.remove(id)
            then()
        }
    }

    func pose(_ id: Int, _ name: String, _ seconds: Double) {
        guard let w = people[id], w.done == nil else { return }
        w.pose = name
        w.poseLeft = seconds
        w.rest = max(w.rest, seconds)
        w.path = []
    }

    /// Chỉ dùng khi chụp: đặt sẵn một người ở một chỗ.
    func put(_ id: Int, _ p: SIMD2<Double>) { if let w = people[id] { move(w.sprite, to: p); w.path = []; w.rest = 99; w.done = nil } }

    func free(_ id: Int) { people[id]?.rest = 1 }

    private func walk(_ w: Walker, _ dt: Double) {
        if w.poseLeft > 0 { w.poseLeft -= dt; if w.poseLeft <= 0 { w.pose = nil } }
        var going = false
        if let to = w.path.first {
            let d = to - w.sprite.at, l = (d.x * d.x + d.y * d.y).squareRoot(), step = w.speed * dt
            if l <= step {
                move(w.sprite, to: to)
                w.path.removeFirst()
                if w.path.isEmpty {
                    let f = w.done
                    w.done = nil
                    if let f = f { f() } else { w.rest = w.work == nil ? Double.random(in: 1.2...4) : Double.random(in: 4...8) }
                }
            } else {
                going = true
                move(w.sprite, to: w.sprite.at + d / l * step)
                if abs(d.x) > 0.08 * l { w.sprite.flip = d.x < 0 ? -1 : 1 }
            }
        } else if w.rest > 0 {
            w.rest -= dt
        } else if !still {
            if let p = w.work, let s = Self.spots[p] {
                // Làm một lúc rồi ra lửa sưởi, rồi quay lại
                let spot = s.at + SIMD2(1.1 - Double(w.id % 2) * 2.3, 0.95 + Double(w.id % 3) * 0.15)
                let d = w.sprite.at - spot
                w.path = d.x * d.x + d.y * d.y < 0.3 ? [Self.fire + SIMD2(Double(w.id % 3) * 1.9 - 1.9, 3.3)] : [spot]
            } else if w.isMinh && w.picking {
                // Nhặt xong thì ôm củi về lửa
                w.picking = false
                w.carrying = true
                w.path = [Self.fire + SIMD2(-3, 1.2)]
            } else if w.isMinh && w.carrying {
                w.carrying = false
                w.rest = Double.random(in: 2...4)
            } else {
                w.picking = w.isMinh
                w.stop = (w.stop + [1, 9, 1, 2][Int.random(in: 0..<4)]) % 10
                w.path = [Self.way[w.stop]]
            }
        }
        w.walking += ((going ? 1 : 0) - w.walking) * min(1, dt * 12)
        let t = clock * (w.speed > 2 ? 15 : 9) + w.phase
        if w.isTu {
            let name = w.pose.map { $0.hasPrefix("tu_") ? $0 : "tu_wave" } ?? (going ? "tu_walk\(Int(clock * (w.speed > 2 ? 11 : 6.5)) % 4 + 1)" : "tu_walk2")
            w.sprite.show(Self.picture(name))
        }
        if w.isMinh {
            let step = Int(clock * 9) % 6 + 1
            w.sprite.show(Self.picture(w.carrying ? "hero_carry" : going ? "hero_walk\(step)"
                : w.picking && w.rest > 0 ? "hero_pick" : "hero_idle\(Int(clock * 1.6) % 2 + 1)"))
        }
        let drawn = w.isTu || (w.isMinh && !w.carrying)
        // Đang làm việc thì cúi gõ theo nhịp
        let near = w.work.flatMap { Self.spots[$0]?.at }.map { let d = $0 - w.sprite.at; return d.x * d.x + d.y * d.y < 5 } ?? false
        let busy = near && !going && w.pose == nil && w.rest > 0 && !still
        let tilt = busy ? 0.16 * max(0, sin(t * 0.62)) : (drawn ? 0 : sin(t) * 0.07 * w.walking) + (w.pose != nil && !drawn ? sin(clock * 12) * 0.12 : 0)
        w.sprite.root.eulerAngles.z = Float(-tilt * w.sprite.flip)
        w.sprite.lift = (drawn ? 0.05 : 0.13) * abs(sin(t)) * w.walking
        w.sprite.root.position.y = Float(Self.height(w.sprite.at.x, w.sprite.at.y) + w.sprite.lift)
    }

    // MARK: - Bảng trinh sát, radio, đèn lồng

    enum Prop: Hashable { case board, radio, lantern(Int), decor(Int) }
    /// Chỗ đặt 15 món trang trí (món 0 là đèn lồng).
    private static let decorSpots: [(Double, Double, Double)] = [(0, 0, 0), (-2.3, 1.5, 1.7), (2.4, 1.5, 2), (6.7, 4.5, 1.6), (-2.7, 10.6, 1.8), (2.8, 10.3, 1.7), (-6.7, 4.6, 1.1), (0, 11.4, 3.3), (-1.5, -5.6, 0.9), (4.3, 8.9, 1.1), (7, -3.7, 1.2), (-6.6, 6.6, 1.5), (-4, 8.2, 2.2), (7, -6.3, 1.1), (-7, -4.6, 1.7), (1.6, -5.5, 1.5)]
    static func spot(_ p: Prop) -> (at: SIMD2<Double>, width: Double)? {
        if case .decor(let i) = p, decorSpots.indices.contains(i), i > 0 { let d = decorSpots[i]; return (SIMD2(d.0, d.1), d.2) }
        return propSpots[p]
    }
    static let propSpots: [Prop: (at: SIMD2<Double>, width: Double)] = [
        .board: (SIMD2(-5.7, -2), 2.7), .radio: (SIMD2(5.8, -2), 2.1),
        .lantern(0): (SIMD2(-3, -4.3), 2), .lantern(1): (SIMD2(3, -4.3), 2), .lantern(2): (SIMD2(-6.7, 0.9), 1.9), .lantern(3): (SIMD2(6.7, 0.9), 1.9), .lantern(4): (SIMD2(0, -9.4), 2.1),
    ]
    private(set) var props: [Prop: Sprite] = [:]
    func show(_ p: Prop, _ on: Bool) {
        if on, props[p] == nil, let s = Self.spot(p) {
            let name: String = { switch p { case .board: return "board"; case .radio: return "radio"; case .lantern: return "lantern"; case .decor(let i): return "o_\(i)" } }()
            let n = add(name, s.at, s.width)
            if p == .decor(8) || p == .decor(15) { n.lit = true }
            if case .lantern(let i) = p { n.flip = i % 2 == 0 ? 1 : -1; n.lit = true }
            props[p] = n
            lit = -1
        } else if !on, let s = props[p] {
            remove(s)
            props[p] = nil
        }
    }
    func bounce(_ p: Prop) { props[p]?.bounce = 1 }

    /// Vòng sáng ấm lan trên mặt đất, khi lửa lên cấp hoặc có chuyện vui.
    private struct Ring { let n: SCNNode; let wide: Double; var age = 0.0 }
    private var rings: [Ring] = []
    private static let ringImage: UIImage = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256), format: f).image { c in
            let k = [UIColor(red: 1, green: 0.8, blue: 0.4, alpha: 0), UIColor(red: 1, green: 0.75, blue: 0.35, alpha: 0.12), UIColor(red: 1, green: 0.86, blue: 0.5, alpha: 0.85), UIColor(red: 1, green: 0.7, blue: 0.3, alpha: 0)].map { $0.cgColor }
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: k as CFArray, locations: [0.35, 0.7, 0.88, 1]) {
                c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 128, y: 128), startRadius: 0, endCenter: CGPoint(x: 128, y: 128), endRadius: 128, options: [])
            }
        }
    }()
    func ring(_ at: SIMD2<Double>, wide: Double, delay: Double = 0) {
        let g = SCNPlane(width: 1, height: 1), m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = Self.ringImage
        m.writesToDepthBuffer = false
        m.readsFromDepthBuffer = false
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.eulerAngles.x = -.pi / 2
        n.position = SCNVector3(at.x, 0.05, at.y)
        n.renderingOrder = 5
        n.opacity = 0
        scene.rootNode.addChildNode(n)
        rings.append(Ring(n: n, wide: wide, age: -delay))
    }

    /// Cả trại reo mừng.
    func cheer(_ seconds: Double = 1.6) {
        for (id, w) in people where w.done == nil && id != Self.minh {
            w.sprite.bounce = 1
            pose(id, id == 0 ? "tu_wow" : "wave", seconds + Double(abs(id) % 3) * 0.2)
        }
        people[Self.minh]?.sprite.bounce = 1
    }

    /// Một lần bật tranh hiệu ứng trong trại (tim, đốm sáng...).
    func show(effect name: String, at p: SIMD2<Double>, size: Double, rise: Double, life: Double) { effect(name, p, size: size, grow: 1.5, rise: rise, life: life, bright: true) }

    // MARK: - Công trình

    /// Hiện hoặc ẩn; nơi chưa mở thì xám.
    func show(_ p: Place, visible: Bool, level: Int) {
        guard let s = places[p] else { return }
        s.root.isHidden = !visible
        s.day?.isHidden = !visible || night > 0.98
        s.night?.isHidden = !visible || night < 0.02
        let locked = level == 0
        s.tint = locked ? SIMD3(0.8, 0.84, 0.92) : SIMD3(1, 1, 1)
        s.root.opacity = locked ? 0.72 : 1
        if p == .fire { s.grow = 1 + 0.035 * Double(level - 1) }
        lit = -1
    }

    func bounce(_ p: Place) { places[p]?.bounce = 1 }

    /// Dựng xong: bật lên từ mặt đất, bụi và gỗ bay, tia sáng.
    func pop(_ p: Place) {
        guard let s = places[p] else { return }
        s.root.isHidden = false
        s.root.opacity = 1
        s.tint = SIMD3(1, 1, 1)
        born[p] = 0
        s.bounce = 1
        lit = -1
        burst(s.at, wide: s.width)
    }
    private var born: [Place: Double] = [:]

    func burst(_ at: SIMD2<Double>, wide: Double) {
        for i in 0..<4 {
            let x = (Double(i) - 1.5) * wide * 0.27
            effect("fx_dust", at + SIMD2(x, 0.3), size: 1.5, grow: 2, rise: 0.5, drift: x * 0.4, life: 0.7)
        }
        effect("fx_smoke", at + SIMD2(0, 0.25), size: wide * 0.5, grow: 2, rise: 0.4, life: 0.9)
        effect("fx_wood", at + SIMD2(0, 0.2), size: 1.6, grow: 2.2, rise: 1.6, life: 0.55)
        effect("fx_shine", at + SIMD2(0, 0.1), size: 2.4, grow: 2.2, rise: 1.4, life: 0.8, bright: true)
    }

    func dust(_ at: SIMD2<Double>) { effect("fx_dust", at + SIMD2(0, 0.2), size: 0.8, grow: 1.8, rise: 0.3, life: 0.5) }
    func shine(_ at: SIMD2<Double>, up: Double = 1.4) { effect("fx_shine", at, size: 1.8, grow: 2, rise: up, life: 0.7, bright: true) }

    private struct Effect { let s: Sprite; let from: SIMD2<Double>; let grow, rise, drift, life: Double; var age = 0.0 }
    private var effects: [Effect] = []
    private func effect(_ name: String, _ p: SIMD2<Double>, size: Double, grow: Double, rise: Double, drift: Double = 0, life: Double, bright: Bool = false) {
        let s = add(name, p, size, shadow: false)
        s.lit = bright
        effects.append(Effect(s: s, from: p, grow: grow, rise: rise, drift: drift, life: life))
        lit = -1
    }

    // MARK: - Khúc củi bay vào lửa

    private struct Toss { let s: Sprite; let from: SIMD2<Double>; var age = 0.0; let done: () -> Void }
    private var tosses: [Toss] = []
    func toss(from x: Double, done: @escaping () -> Void) {
        let p = Self.fire + SIMD2(x, 4.6)
        let s = add("log", p, 1.25, shadow: false)
        s.lit = true
        lit = -1
        tosses.append(Toss(s: s, from: p, done: done))
    }

    // MARK: - Zombie ở bìa rừng (chỉ trong đoạn mở màn)

    private var shades: [Sprite] = []
    func showZombies(_ on: Bool) {
        for s in shades { remove(s) }
        shades = []
        guard on else { return }
        for (x, z) in [(-3.6, -11.6), (0.4, -13), (4, -11.2)] { shades.append(add("sham_walk1", SIMD2(x, z), 3.7)) }
        for s in shades where s.at.x > 1 { s.flip = -1 }
        lit = -1
    }

    // MARK: - Camera

    private var goal = Look(), from = Look()
    private var shotAge = 1.0, shotTime = 0.0
    private var shake = 0.0
    private static let half = tan(23 * Double.pi / 180)
    private var base = 31.0

    func resize(_ s: CGSize) {
        guard s.width > 10, s != size || base == 31 else { return }
        size = s
        base = max(7.3 / (Self.half * Double(s.width / s.height)), 10.6 / Self.half)
        place()
    }

    /// Lướt tới một góc nhìn trong `seconds` giây.
    func shoot(x: Double = 0, z: Double = 0.4, k: Double = 1, over seconds: Double) {
        goal = Look(x: x, z: z, k: k)
        from = look
        shotAge = 0
        shotTime = still ? 0 : seconds
        if shotTime <= 0 { shotAge = 1; look = goal; place() }
    }
    func focus(_ p: Place, k: Double = 0.62, over seconds: Double = 1.1) {
        guard let s = Self.spots[p] else { return }
        shoot(x: s.at.x * 0.8, z: s.at.y + 0.6, k: k, over: seconds)
    }
    func rumble(_ power: Double) { if !still { shake = max(shake, power) } }

    private func clamp(_ l: Look) -> Look { Look(x: min(6, max(-6, l.x)), z: min(8, max(-8, l.z)), k: min(1.08, max(0.34, l.k))) }

    func pan(_ d: CGSize) {
        shotTime = 0
        shotAge = 1
        let s = 2 * base * look.k * Self.half / Double(size.height)
        goal = clamp(Look(x: goal.x - Double(d.width) * s, z: goal.z - Double(d.height) * s * 1.3, k: goal.k))
    }
    func zoom(to k: Double) {
        shotTime = 0
        shotAge = 1
        goal = clamp(Look(x: goal.x, z: goal.z, k: k))
    }
    var zoomGoal: Double { goal.k }

    private func tilt(_ k: Double) -> Double { 0.93 - 0.3 * max(0, (1 - k) / 0.62) }
    private func place() {
        let a = tilt(look.k), d = base * look.k
        let j = shake > 0.01 ? (Double.random(in: -1...1) * shake, Double.random(in: -1...1) * shake) : (0, 0)
        camera.position = SCNVector3(look.x + j.0, sin(a) * d + 0.6 + j.1, look.z + cos(a) * d)
        camera.eulerAngles = SCNVector3(-a, 0, 0)
        // Tranh luôn song song với mặt kính máy quay: đúng tỉ lệ gốc ở mọi chỗ, mọi mức zoom
        for s in sprites { s.root.eulerAngles.x = Float(-a) }
        scene.fogStartDistance = CGFloat(d + 7)
        scene.fogEndDistance = CGFloat(d + 36)
    }

    /// Điểm trên màn hình của một vị trí trong trại, tính bằng đúng phép chiếu của camera.
    func project(_ p: SIMD2<Double>, up: Double = 0) -> CGPoint {
        let a = tilt(look.k), d = base * look.k
        let v = SIMD3(p.x - look.x, Self.height(p.x, p.y) + up - (sin(a) * d + 0.6), p.y - (look.z + cos(a) * d))
        let depth = max(0.5, -v.y * sin(a) - v.z * cos(a)), y = v.y * cos(a) - v.z * sin(a)
        let k = Double(size.height) / 2 / Self.half / depth
        return CGPoint(x: Double(size.width) / 2 + v.x * k, y: Double(size.height) / 2 - y * k)
    }
    /// Đỉnh của một tranh trên màn hình.
    func top(_ s: Sprite) -> CGPoint { let o = project(s.at); return CGPoint(x: o.x, y: o.y - s.height * scale(at: s.at)) }
    /// Một đơn vị trong trại dài bao nhiêu điểm trên màn hình, ở vị trí `p`.
    func scale(at p: SIMD2<Double>) -> Double { Double(project(p + SIMD2(1, 0)).x - project(p).x) }

    enum Hit { case place(Place), person(Int), prop(Prop) }
    func hit(_ q: CGPoint) -> Hit? {
        var best: (Double, Hit)?
        func test(_ s: Sprite, _ h: Hit, pad: Double) {
            guard !s.root.isHidden else { return }
            let o = project(s.at), k = scale(at: s.at), w = s.width * k / 2 + pad, t = s.height * k * 0.95 + pad
            if abs(Double(q.x - o.x)) < w, Double(o.y - q.y) < t, Double(q.y - o.y) < 26, s.at.y > (best?.0 ?? -99) { best = (s.at.y, h) }
        }
        for (p, s) in places { test(s, .place(p), pad: 4) }
        for (i, w) in people { test(w.sprite, .person(i), pad: 6) }
        for (p, s) in props { test(s, .prop(p), pad: 8) }
        return best?.1
    }

    // MARK: - Mỗi khung hình

    func start() {
        guard link == nil else { return }
        last = 0
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }
    func stop() { link?.invalidate(); link = nil }

    @objc private func tick(_ l: CADisplayLink) {
        let dt = last == 0 ? 0 : min(0.05, l.timestamp - last)
        last = l.timestamp
        frame(dt)
    }

    /// Chạy nhanh cảnh khi chụp ảnh kiểm tra.
    func skip(_ seconds: Double) { for _ in 0..<Int(seconds / 0.04) { frame(0.04) } }

    private func frame(_ dt: Double) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        clock += dt
        if night != nightGoal { night += max(-dt * nightRate, min(dt * nightRate, nightGoal - night)); if abs(night - nightGoal) < 0.002 { night = nightGoal } }
        flare = max(0, flare - dt * 0.8)
        shake = max(0, shake - dt * 0.6)
        // Camera
        var next = look
        if shotTime > 0, shotAge < 1 {
            shotAge = min(1, shotAge + dt / shotTime)
            let e = shotAge * shotAge * (3 - 2 * shotAge)
            next = Look(x: from.x + (goal.x - from.x) * e, z: from.z + (goal.z - from.z) * e, k: from.k + (goal.k - from.k) * e)
        } else {
            let e = 1 - exp(-dt * 13)
            next = Look(x: look.x + (goal.x - look.x) * e, z: look.z + (goal.z - look.z) * e, k: look.k + (goal.k - look.k) * e)
            if abs(next.x - goal.x) + abs(next.z - goal.z) + abs(next.k - goal.k) < 0.002 { next = goal }
        }
        if next != look { look = next; place() } else if shake > 0 { place() }

        for w in Array(people.values) { walk(w, dt) }
        // Lửa cháy đổi khung
        if let f = places[.fire] { f.show(Self.picture("camp_fire\(flame >= 7 && !still ? 7 + Int(clock * 5) % 2 : flame)")) }
        for (i, s) in shades.enumerated() {
            s.show(Self.picture("sham_walk\(Int(clock * 5 + Double(i) * 2) % 6 + 1)"))
            move(s, to: s.at + SIMD2(0, dt * 0.55))
        }
        for i in tosses.indices.reversed() {
            tosses[i].age += dt / 0.5
            let t = min(1, tosses[i].age), o = tosses[i]
            let p = o.from + (Self.fire + SIMD2(0, 0.3) - o.from) * t
            o.s.lift = 0.7 + 4 * t * (1 - t) * 2.6
            move(o.s, to: p)
            o.s.root.eulerAngles.z = Float(t * 7)
            if t >= 1 { remove(o.s); tosses.remove(at: i); o.done() }
        }
        for i in effects.indices.reversed() {
            effects[i].age += dt / effects[i].life
            let e = effects[i], t = min(1, e.age), q = 1 - (1 - t) * (1 - t)
            e.s.lift = e.rise * q
            move(e.s, to: e.from + SIMD2(e.drift * q, 0))
            let g = Float(1 + (e.grow - 1) * q)
            e.s.root.scale = SCNVector3(g, g, 1)
            e.s.root.opacity = CGFloat(1 - t * t)
            if t >= 1 { remove(e.s); effects.remove(at: i) }
        }
        for i in rings.indices.reversed() {
            rings[i].age += dt / 1.1
            let r = rings[i]
            guard r.age > 0 else { continue }
            let t = min(1, r.age), q = 1 - (1 - t) * (1 - t), w = Float(1 + (r.wide - 1) * q)
            r.n.scale = SCNVector3(w, w, 1)
            r.n.opacity = CGFloat(1 - t * t)
            if t >= 1 { r.n.removeFromParentNode(); rings.remove(at: i) }
        }
        for s in props.values {
            s.bounce = max(0, s.bounce - dt * 1.9)
            let q = sin((1 - s.bounce) * 13) * s.bounce * 0.12
            s.root.scale = SCNVector3(s.flip * (1 - q), 1 + q, 1)
        }
        for p in Array(born.keys) {
            born[p]! += dt / 0.42
            if born[p]! >= 1 { born[p] = nil }
        }
        // Co giãn: nảy, mọc lên, thở nhẹ
        for (p, s) in places {
            s.bounce = max(0, s.bounce - dt * 1.9)
            let b = s.bounce, q = sin((1 - b) * 13) * b * 0.12
            var up = 1.0
            if let t = born[p] { up = 0.05 + 0.95 * t * (1 + 0.5 * (1 - t) * 1.6) }
            let br = p == .fire && !still ? 0.018 * sin(clock * 7) : 0
            s.root.scale = SCNVector3((1 - q) * s.grow, (1 + q + br) * s.grow * up, 1)
        }
        for w in people.values {
            let s = w.sprite
            s.bounce = max(0, s.bounce - dt * 1.9)
            let q = sin((1 - s.bounce) * 13) * s.bounce * 0.14, br = still ? 0 : 0.012 * sin(clock * 3 + w.phase)
            s.root.scale = SCNVector3(s.flip * (1 - q), 1 + q + br, 1)
        }
        for s in shades { s.root.scale = SCNVector3(s.flip, 1, 1) }
        wild(dt)
        light()
    }

    // MARK: - Đồ bay về kho

    func fly(_ image: String, from p: SIMD2<Double>, up: Double = 2.4, count: Int) {
        let a = project(p, up: up), b = stocks[image] ?? CGPoint(x: 60, y: 70)
        for i in 0..<min(7, max(1, count)) {
            flies.append(Fly(image: image, from: CGPoint(x: a.x + CGFloat.random(in: -26...26), y: a.y + CGFloat.random(in: -14...20)), to: b, delay: Double(i) * 0.07))
        }
    }
}

// MARK: - Khung nhìn

struct StageView: UIViewRepresentable {
    let stage: CampStage

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero)
        v.scene = stage.scene
        v.pointOfView = stage.camera
        v.antialiasingMode = .multisampling2X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isPlaying = true
        v.isUserInteractionEnabled = false
        v.backgroundColor = .black
        stage.start()
        return v
    }
    func updateUIView(_ v: SCNView, context: Context) {}
    static func dismantleUIView(_ v: SCNView, coordinator: ()) { v.isPlaying = false; v.scene = nil }
}

/// Một món đồ bay theo đường cong về thanh tài nguyên.
struct FlyView: View {
    let fly: CampStage.Fly
    let landed: () -> Void
    @State private var t: CGFloat = 0
    var body: some View {
        Image(fly.image).resizable().scaledToFit().frame(width: 34, height: 30)
            .modifier(Arc(t: t, from: fly.from, to: fly.to))
            .onAppear {
                withAnimation(.easeIn(duration: 0.55).delay(fly.delay)) { t = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55 + fly.delay) { landed() }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
    struct Arc: GeometryEffect {
        var t: CGFloat
        let from: CGPoint, to: CGPoint
        var animatableData: CGFloat { get { t } set { t = newValue } }
        func effectValue(size: CGSize) -> ProjectionTransform {
            let c = CGPoint(x: (from.x + to.x) / 2 + (from.x < 195 ? 70 : -70), y: from.y + 24), u = 1 - t
            let x = u * u * from.x + 2 * u * t * c.x + t * t * to.x, y = u * u * from.y + 2 * u * t * c.y + t * t * to.y
            let s = 1.15 - 0.35 * t
            return ProjectionTransform(CGAffineTransform(translationX: x - size.width / 2 * s, y: y - size.height / 2 * s).scaledBy(x: s, y: s))
        }
    }
}
