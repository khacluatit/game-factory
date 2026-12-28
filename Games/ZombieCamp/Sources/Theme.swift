import SwiftUI

enum Theme {
    static let ink = Color(red: 0.133, green: 0.196, blue: 0.431)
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

/// Tiếng Việt khi máy dùng tiếng Việt, còn lại tiếng Anh.
func T(_ vi: String, _ en: String) -> String {
    (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("vi") ? vi : en
}

struct Panel: ViewModifier {
    var fill: Color = Theme.white
    var radius: CGFloat = 18
    var line: CGFloat = 3
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.ink, lineWidth: line))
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
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.ink).offset(y: down ? 1 : 6))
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
            Sound.play("tap")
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
