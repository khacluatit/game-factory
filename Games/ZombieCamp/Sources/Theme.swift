import SwiftUI

enum Theme {
    static let ink = Color(red: 0.169, green: 0.204, blue: 0.259)
    static let paper = Color(red: 0.984, green: 0.976, blue: 0.941)
    static let white = Color(red: 1, green: 0.992, blue: 0.961)
    static let yellow = Color(red: 1, green: 0.824, blue: 0.369)
    static let sand = Color(red: 1, green: 0.914, blue: 0.69)
    static let sky = Color(red: 0.663, green: 0.831, blue: 0.961)
    static let grass = Color(red: 0.812, green: 0.89, blue: 0.651)
    static let flame = Color(red: 0.961, green: 0.514, blue: 0.165)
    static let danger = Color(red: 0.839, green: 0.231, blue: 0.204)

    static func title(_ s: CGFloat) -> Font { .custom("Baloo2-ExtraBold", fixedSize: s) }
    static func hand(_ s: CGFloat) -> Font { .custom("PatrickHand-Regular", fixedSize: s) }
}

/// Máy thấp như iPhone SE.
@MainActor let shortScreen = UIScreen.main.bounds.height < 700

/// Tiếng Việt khi máy dùng tiếng Việt, còn lại tiếng Anh; người chơi đổi được trong Cài đặt của game.
enum Lang {
    static let key = "lang"
    private(set) static var vi = (UserDefaults.standard.string(forKey: key) ?? Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("vi")
    static func flip() { vi.toggle(); UserDefaults.standard.set(vi ? "vi" : "en", forKey: key) }
}
func T(_ vi: String, _ en: String) -> String { Lang.vi ? vi : en }

/// Khung chữ nhật bo góc với nét hơi run như vẽ tay.
struct SketchRect: Shape {
    var radius: CGFloat
    var seed: Double = 0
    var wobble: CGFloat = 1.3
    func path(in r: CGRect) -> Path {
        let c = min(radius, min(r.width, r.height) / 2)
        let sx = max(0, r.width - 2 * c), sy = max(0, r.height - 2 * c), arc = c * .pi / 2
        let total = 2 * (sx + sy) + 4 * arc
        guard total > 1 else { return Path(r) }
        // Điểm trên viền theo chiều kim đồng hồ, kèm hướng pháp tuyến ra ngoài
        func at(_ d: CGFloat) -> CGPoint {
            var t = d
            let k = CGFloat(sin(Double(d) * 0.061 + seed) + 0.6 * sin(Double(d) * 0.137 + seed * 2.3)) * wobble
            func corner(_ cx: CGFloat, _ cy: CGFloat, _ start: CGFloat) -> CGPoint {
                let a = start + (c > 0 ? t / c : 0)
                return CGPoint(x: cx + cos(a) * (c + k), y: cy + sin(a) * (c + k))
            }
            if t < sx { return CGPoint(x: r.minX + c + t, y: r.minY - k) }; t -= sx
            if t < arc { return corner(r.maxX - c, r.minY + c, -.pi / 2) }; t -= arc
            if t < sy { return CGPoint(x: r.maxX + k, y: r.minY + c + t) }; t -= sy
            if t < arc { return corner(r.maxX - c, r.maxY - c, 0) }; t -= arc
            if t < sx { return CGPoint(x: r.maxX - c - t, y: r.maxY + k) }; t -= sx
            if t < arc { return corner(r.minX + c, r.maxY - c, .pi / 2) }; t -= arc
            if t < sy { return CGPoint(x: r.minX - k, y: r.maxY - c - t) }; t -= sy
            return corner(r.minX + c, r.minY + c, .pi)
        }
        let n = max(12, Int(total / 6))
        var p = Path()
        for i in 0..<n {
            let q = at(total * CGFloat(i) / CGFloat(n))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

/// Vệt bút chì gạch chéo phủ nhẹ lên mảng màu.
struct PencilHatch: View {
    var strength: Double = 0.3
    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = -size.height
            var i = 0
            while x < size.width {
                let j = CGFloat((i * 37) % 11) - 5
                var p = Path()
                p.move(to: CGPoint(x: x + j, y: size.height + 2))
                p.addQuadCurve(to: CGPoint(x: x + size.height * 0.9 + j, y: -2),
                               control: CGPoint(x: x + size.height * 0.45 + j * 1.6, y: size.height * 0.5))
                ctx.stroke(p, with: .color(.white.opacity(i % 3 == 0 ? strength : strength * 0.55)), lineWidth: i % 2 == 0 ? 1.6 : 1)
                x += 5
                i += 1
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct Panel: ViewModifier {
    var fill: Color = Theme.white
    var radius: CGFloat = 18
    var line: CGFloat = 3
    func body(content: Content) -> some View {
        let shape = SketchRect(radius: radius)
        content
            .background(ZStack { shape.fill(fill); PencilHatch().clipShape(shape) })
            .overlay(ZStack {
                shape.stroke(Theme.ink, style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                SketchRect(radius: radius, seed: 2.1, wobble: 1.9).stroke(Theme.ink.opacity(0.35), lineWidth: 1)
            })
    }
}

extension View {
    func panel(_ fill: Color = Theme.white, radius: CGFloat = 18, line: CGFloat = 3) -> some View {
        modifier(Panel(fill: fill, radius: radius, line: line))
    }
}

/// Nút có bóng dày, lún xuống khi nhấn.
struct ChunkyStyle: ButtonStyle {
    var fill: Color = Theme.yellow
    var radius: CGFloat = 22
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        return configuration.label
            .foregroundColor(Theme.ink)
            .panel(fill, radius: radius, line: 4)
            .background(SketchRect(radius: radius).fill(Theme.ink).offset(y: down ? 1 : 6))
            .offset(y: down ? 5 : 0)
            .animation(.easeOut(duration: 0.08), value: down)
    }
}

struct BigButton: View {
    let title: String
    var fill: Color = Theme.yellow
    var height: CGFloat = 70
    var size: CGFloat = 27
    let action: () -> Void
    var body: some View {
        Button {
            Sound.play("ui_main")
            action()
        } label: {
            Text(title).font(Theme.title(size)).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity).frame(height: height)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChunkyStyle(fill: fill))
    }
}
