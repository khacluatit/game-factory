import SpriteKit
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var model: CampModel

    var body: some View {
        ZStack {
            Backdrop(name: "home_bg", alignment: .bottom, shift: 44, lift: shortScreen ? 0.16 : 0)
            VStack(spacing: 0) {
                Spacer().frame(height: 26)
                VStack(spacing: -54) {
                    LogoLine(text: "Zombie", color: Color(red: 0.984, green: 0.976, blue: 0.941))
                    LogoLine(text: "Camp", color: Color(red: 1, green: 0.824, blue: 0.369))
                    LogoLine(text: "Builder", color: Color(red: 0.984, green: 0.976, blue: 0.941))
                }
                .scaleEffect(shortScreen ? 0.8 : 1, anchor: .top)
                .rotationEffect(.degrees(-3))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Zombie Camp Builder")
                Spacer()
                VStack(spacing: 14) {
                    Tip(text: T("Dựng trại, đón người sống sót, giữ lửa qua 20 ải.", "Build a camp, take in survivors, keep the fire alive for 20 stages."))
                    BigButton(title: T("Dựng trại", "Start your camp"), height: 76, size: 32) { }
                }
                .frame(maxWidth: 320)
                .padding(.bottom, 34)
            }
            .padding(.horizontal, 24)
        }
    }
}

struct StarRow: View {
    let count: Int
    let size: CGFloat
    var body: some View {
        HStack(spacing: size * 0.08) {
            ForEach(0..<3, id: \.self) { i in
                Image(i < count ? "star_on" : "star_off").resizable().scaledToFit().frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T("\(count) trên 3 sao", "\(count) of 3 stars"))
    }
}

/// Chữ có viền dày: vẽ chữ nhiều lần lệch quanh rồi đè chữ màu lên trên.
struct LogoLine: View {
    let text: String
    let color: Color
    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                let a = Double(i) / 16 * 2 * Double.pi
                Text(text).foregroundColor(Theme.ink).offset(x: cos(a) * 6, y: sin(a) * 6)
            }
            Text(text).foregroundColor(color)
        }
        .font(Theme.title(74))
        .lineLimit(1)
        .fixedSize()
    }
}

struct Backdrop: View {
    let name: String
    var alignment: Alignment = .center
    /// Dời tranh sang phải (điểm) để nhân vật bên trái không bị cắt trên máy dài.
    var shift: CGFloat = 0
    /// Phóng nhẹ rồi kéo tranh lên, để nhân vật không bị bảng kết quả che trên máy thấp.
    var lift: CGFloat = 0
    var body: some View {
        GeometryReader { g in
            // Tranh 2:3; chỉ dời trong phần thừa hai bên để không hở nền
            let spare = max(0, g.size.height * 2 / 3 * 1.02 - g.size.width) / 2
            Image(name).resizable().scaledToFill()
                .offset(x: min(shift, spare))
                .frame(width: g.size.width, height: g.size.height, alignment: alignment)
                .scaleEffect(1 + lift, anchor: .bottom)
                .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Màn chơi

struct PlayView: View {
    @EnvironmentObject var model: GameModel

    var body: some View {
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            ZStack {
                if model.scene.is3D { Ink3DView().ignoresSafeArea() }
                SpriteView(scene: model.scene, options: model.scene.is3D ? [.ignoresSiblingOrder, .allowsTransparency] : [.ignoresSiblingOrder])
                    .id(ObjectIdentifier(model.scene))
                    .ignoresSafeArea()
                if model.prologue { PrologueLayer(full: full, top: geo.safeAreaInsets.top) }
                repairButtons(full: full, top: geo.safeAreaInsets.top)
                VStack(spacing: 0) {
                    if !model.prologue { HUD().padding(.horizontal, 14).padding(.top, geo.safeAreaInsets.top > 30 ? 2 : 10) }
                    Spacer()
                    Group { if !model.prologue { bottom } }.padding(.horizontal, 24).padding(.bottom, geo.safeAreaInsets.bottom > 0 ? 8 : 18)
                }
                if model.fighting, model.game.ally != nil { SkillButton().padding(.trailing, 14).padding(.bottom, geo.safeAreaInsets.bottom > 0 ? 84 : 96).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing) }
                if model.scene.is3D, !CampModel.demo, model.shot == nil { FrameMeter(low: true).opacity(0.75) }
                overlay
                if Ink3D.on, Ink3D.shared == nil { Text("3D: " + Ink3D.fault).font(.system(size: 10)).padding(6).background(Color.white).allowsHitTesting(false) }
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.nightOver)
        .animation(.easeOut(duration: 0.2), value: model.selectedSlot)
        .animation(.easeOut(duration: 0.2), value: model.paused)
        .animation(.easeInOut(duration: 0.25), value: model.phase)
        .animation(.easeInOut(duration: 0.35), value: model.showLost)
        .stayAwake(playing)
    }

    private var playing: Bool {
        guard !model.paused, !model.showLost, !model.nightOver else { return false }
        // Lúc gom đồ, chọn thẻ thì máy được tắt màn như thường, kẻo bỏ quên là sáng mãi
        switch model.phase { case .wave, .cleared: return true; default: return false }
    }
    private var guiding: Ftu? { model.camp.ftu == .stage1 || model.camp.ftu == .stage2 ? model.camp.ftu : nil }
    private var hasBuilding: Bool { model.buildings.contains { $0 != nil } }
    @ViewBuilder private var bottom: some View {
        switch model.phase {
        case .prep:
            if model.selectedSlot == nil {
                VStack(spacing: 14) {
                    if hasBuilding && !model.allCollected {
                        Tip(text: guiding != nil ? T("Đừng bỏ quên chiến lợi phẩm!", "Don't leave the loot behind!") : T("Còn đồ chưa gom! Đi theo mũi tên.", "There is loot left! Follow the arrow."))
                    } else if let k = model.errand?.kind {
                        Tip(text: k.goal)
                    } else if hasBuilding {
                        Tip(text: T("Zombie sẽ đến từ hai lối này", "Zombies come down both paths"))
                    } else if model.allCollected {
                        Tip(text: guiding == .stage2 ? T("Dựng hàng rào chặn zombie!", "Use fences to stop zombies!") : T("Chạm ô trống để xây", "Tap an empty spot to build"))
                    } else {
                        Tip(text: T("Chạm để đi. Đến gần là tự gom.", "Tap to walk. Get close to collect."))
                    }
                    HStack(spacing: 14) {
                        if model.canBuildMore {
                            BigButton(title: T("Xây", "Build"), fill: hasBuilding ? Theme.white : Theme.yellow, height: 66) { model.openBuild() }
                                .frame(maxWidth: hasBuilding ? 112 : 220)
                        }
                        if hasBuilding || (model.allCollected && !model.canBuildMore) {
                            BigButton(title: T("Bắt đầu đợt 1", "Start wave 1"), fill: model.allCollected ? Theme.yellow : Theme.white, height: 66, size: 25) { model.startWave() }
                        }
                    }
                }
            }
        case .rest(let n):
            if model.selectedSlot == nil {
                VStack(spacing: 14) {
                    if model.canBuildMore {
                        Tip(text: T("Chạm ô trống để xây thêm", "Tap an empty spot to build more"))
                    } else if (0..<4).contains(where: { model.game.canUpgrade($0) }) {
                        Tip(text: T("Chạm công trình để nâng cấp", "Tap a building to upgrade it"))
                    }
                    NextWave(wave: n)
                    HStack(spacing: 14) {
                        if model.canBuildMore {
                            BigButton(title: T("Xây", "Build"), fill: Theme.white, height: 66) { model.openBuild() }.frame(maxWidth: 112)
                        }
                        BigButton(title: T("Bắt đầu đợt \(n + 1)", "Start wave \(n + 1)"), height: 66, size: 25) { model.startWave() }
                    }
                }
            }
        case .wave:
            if model.bossWarn {
                Tip(text: T("Trùm sắp ra đòn, tránh ra!", "The boss is about to strike, step back!"))
            } else if model.errand?.kind == .gather, !model.fireTip {
                Tip(text: T("Nhặt đủ đồ: \(model.game.pickups.filter { $0.taken }.count)/\(model.game.pickups.count)", "Grab it all: \(model.game.pickups.filter { $0.taken }.count)/\(model.game.pickups.count)"))
            } else if model.fireTip {
                Tip(text: T("Lửa trại đang bị đánh!", "The campfire is under attack!"))
            } else if model.runnerTip {
                Tip(text: T("Coi chừng zombie chạy nhanh!", "Watch out for fast runners!"))
            } else if model.fightTip {
                Tip(text: T("Chạm gần zombie để nhân vật tự động tấn công.", "Tap near a zombie and you attack on your own."))
            }
        default: EmptyView()
        }
    }

    @ViewBuilder private func repairButtons(full: CGSize, top: CGFloat) -> some View {
        if case .rest = model.phase, model.selectedSlot == nil {
            ForEach(0..<4, id: \.self) { i in
                if model.manageable(i), let b = model.buildings[i] {
                    let p = GameLogic.slots[i]
                    let hurt = b.hp < b.maxHP
                    let ok = (hurt && model.wood >= model.balance.repairWood) || model.game.canUpgrade(i)
                    Button { Sound.play("ui_tap"); model.selectedSlot = i } label: {
                        Text(hurt && b.level == 1 ? T("Sửa · Nâng cấp", "Fix · Upgrade") : hurt ? T("Sửa", "Fix") : T("Nâng cấp", "Upgrade"))
                            .font(Theme.title(16)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                            .padding(.horizontal, 8)
                            .frame(width: 124, height: 36)
                            .panel(ok ? Theme.yellow : Color(white: 0.88), radius: 14)
                            .frame(height: 44).contentShape(Rectangle())
                    }
                    .position(x: full.width * p.x / 390, y: full.height * (p.y + (shortScreen ? 73 : 64)) / 844 - top)
                }
            }
        }
    }

    @ViewBuilder private var sheet: some View {
        if let s = model.selectedSlot, let b = model.buildings[s], b.alive { ManageSheet(slot: s, b: b) } else { BuildSheet() }
    }

    @ViewBuilder private var overlay: some View {
        if model.selectedSlot != nil {
            VStack { Spacer(); sheet }.ignoresSafeArea(edges: .bottom).transition(.move(edge: .bottom))
        }
        if model.phase == .cards { CardsView().transition(.opacity) }
        if case .draft = model.phase, !model.nightOver { DraftView().transition(.opacity) }
        if model.nightOver { NightResult().transition(.move(edge: .bottom)) }
        if model.phase == .won, !model.prologue { if model.errand != nil { ErrandResult(won: true).transition(.move(edge: .bottom)) } else { ResultView(won: true).transition(.opacity) } }
        if case .cleared(let i) = model.phase { ClearBanner(wave: i).transition(.scale(scale: 0.6).combined(with: .opacity)) }
        if model.showLost { if model.errand != nil { ErrandResult(won: false).transition(.move(edge: .bottom)) } else { ResultView(won: false).transition(.opacity) } }
        if model.paused { PauseView().transition(.opacity) }
    }
}

/// Đêm đầu tiên: chỉ có lời nhắc, tay chỉ và nút bỏ qua.
struct PrologueLayer: View {
    @EnvironmentObject var model: GameModel
    let full: CGSize
    let top: CGFloat
    var body: some View {
        let resting: Bool = { if case .rest = model.phase { return true } else { return false } }()
        let built = model.buildings.contains { $0 != nil }
        VStack {
            SkipButton { model.skipPrologue() }.padding(.horizontal, 14).padding(.top, 8)
            Spacer()
            if model.phase == .wave(0), !model.moved {
                Guide(text: T("Chạm đất để di chuyển!", "Tap the ground to move!"), face: false).padding(.bottom, 40)
            } else if resting, !built {
                Guide(text: T("Dựng Tháp bảo vệ trại!", "Build a tower to guard the camp!"), face: false).padding(.bottom, 40)
            }
        }
        .animation(.easeOut(duration: 0.25), value: model.phase)
        if model.phase == .wave(0), !model.moved { hand(Vec(x: 175, y: 520)) } else if resting, !built { hand(GameLogic.slots[3]) }
    }
    private func hand(_ v: Vec) -> some View {
        Hand().position(x: v.x * full.width / 390 + 20, y: v.y * full.height / 844 - top + 34)
    }
}

/// Nhịp nghỉ sau mỗi đợt: báo xong đợt và phần thưởng.
struct ClearBanner: View {
    @EnvironmentObject var model: GameModel
    let wave: Int
    @State private var shown = false
    var body: some View {
        VStack(spacing: 8) {
            Text(wave == model.balance.waves.count - 1 ? T("Giữ được trại rồi!", "The camp holds!") : T("Xong đợt \(wave + 1)!", "Wave \(wave + 1) clear!"))
                .font(Theme.title(38)).lineLimit(1).minimumScaleFactor(0.6)
            if wave < 2 || model.night != nil, let r = model.lastReward {
                HStack(spacing: 18) {
                    gain("log", r.wood)
                    gain("gear", r.scrap)
                }
                .scaleEffect(shown ? 1 : 0.3)
                .opacity(shown ? 1 : 0)
            }
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 28).padding(.vertical, 16)
        .panel(Theme.yellow, radius: 26, line: 4)
        .offset(y: -70)
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.55).delay(0.35)) { shown = true } }
        .allowsHitTesting(false)
    }
    private func gain(_ icon: String, _ n: Int) -> some View {
        HStack(spacing: 6) {
            Image(icon).resizable().scaledToFit().frame(width: 44, height: 36)
            Text("+\(n)").font(Theme.title(28))
        }
    }
}

var woodName: String { T("Gỗ", "Wood") }
var scrapName: String { T("Sắt", "Scrap") }

struct Tip: View {
    let text: String
    var body: some View {
        Text(text).font(Theme.hand(21)).foregroundColor(Theme.ink)
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .panel(radius: 17)
            .allowsHitTesting(false)
    }
}

struct HUD: View {
    @EnvironmentObject var model: GameModel

    private var label: String {
        switch model.phase {
        case .prep:
            if model.selectedSlot != nil { return T("Chọn ô xây", "Pick a spot") }
            let n = model.buildings.compactMap { $0 }.count
            return n == 0 ? T("Chuẩn bị", "Get ready") : T("Đã xây \(n)", "Built \(n)")
        case .wave(let i): return T("Đợt \(i + 1) · còn \(model.left)", "Wave \(i + 1) · \(model.left) left")
        case .cleared(let i): return T("Xong đợt \(i + 1)", "Wave \(i + 1) clear")
        case .rest(let i):
            if let s = model.selectedSlot { return model.buildings[s]?.alive == true ? T("Công trình", "Building") : T("Chọn ô xây", "Pick a spot") }
            return T("Chuẩn bị đợt \(i + 1)", "Before wave \(i + 1)")
        default: return ""
        }
    }

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image("fire").resizable().scaledToFit().frame(width: 36, height: 36)
                        .modifier(LowPulse(on: model.fighting && model.fireHP * 100 < Int(model.balance.fireHP) * 35))
                    GeometryReader { g in
                        let r = CGFloat(model.fireHP) / CGFloat(max(1, model.balance.fireHP))
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(red: 0.9, green: 0.89, blue: 0.84))
                            Capsule().fill(r > 0.35 ? Theme.flame : Theme.danger).frame(width: max(0, g.size.width * r))
                            Capsule().strokeBorder(Theme.ink, lineWidth: 3)
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 20)
                    Text("\(model.fireHP)").font(Theme.title(19)).foregroundColor(Theme.ink).monospacedDigit()
                }
                .padding(.leading, 7).padding(.trailing, 13)
                .frame(height: 50)
                .panel()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(T("Máu lửa trại \(model.fireHP)", "Campfire health \(model.fireHP)"))
                Button { Sound.play("ui_open"); model.paused = true } label: {
                    HStack(spacing: 6) {
                        Capsule().frame(width: 6, height: 20)
                        Capsule().frame(width: 6, height: 20)
                    }
                    .foregroundColor(Theme.ink).frame(width: 50, height: 50).panel(radius: 16)
                }
                .accessibilityLabel(T("Tạm dừng", "Pause"))
            }
            if case .wave(let i) = model.phase {
                // Đang đánh: chỉ để số đợt ở giữa hai lối cho thoáng chỗ zombie xuất hiện
                VStack(spacing: -5) {
                    Text(T("Đợt \(i + 1)", "Wave \(i + 1)") + (model.night == nil ? "/\(model.balance.waves.count)" : "")).font(Theme.title(17))
                    Text(T("còn \(model.left)", "\(model.left) left")).font(Theme.title(17))
                }
                .foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 10).frame(height: 46).panel(Theme.yellow, radius: 15)
            } else {
            HStack(spacing: 8) {
                if !label.isEmpty {
                    Text(label).font(Theme.title(19)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 12).frame(height: 42).panel(Theme.yellow, radius: 15)
                }
                Spacer(minLength: 0)
                Stock(icon: "log", value: model.wood, name: woodName)
                Stock(icon: "gear", value: model.scrap, name: scrapName)
            }
            }
        }
    }
}

/// Nhấp nháy cảnh báo khi lửa trại yếu.
struct LowPulse: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !on)) { t in
            let k = on ? 0.5 + 0.5 * sin(t.date.timeIntervalSinceReferenceDate * 9) : 0
            content.scaleEffect(1 + 0.18 * k).colorMultiply(Color(red: 1, green: 1 - 0.55 * k, blue: 1 - 0.55 * k))
        }
    }
}

/// 12345 → "12,3k" cho vừa ô đếm.
func brief(_ n: Int) -> String {
    if n < 10_000 { return "\(n)" }
    if n < 1_000_000 { return String(format: n < 100_000 ? "%.1fk" : "%.0fk", Double(n) / 1000).replacingOccurrences(of: ".", with: T(",", ".")) }
    return String(format: "%.1fM", Double(n) / 1_000_000)
}

struct Stock: View {
    let icon: String
    let value: Int
    let name: String
    @State private var pop = false
    var body: some View {
        HStack(spacing: 6) {
            Image(icon).resizable().scaledToFit().frame(width: icon == "log" ? 36 : 28, height: 30)
            Text(brief(value)).font(Theme.title(value > 999 ? 17 : 20)).foregroundColor(Theme.ink).monospacedDigit()
                .lineLimit(1).fixedSize()
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.35), value: value)
        }
        .padding(.leading, 6).padding(.trailing, 10)
        .frame(height: 42).panel(pop ? Theme.yellow : Theme.white, radius: 15)
        .scaleEffect(pop ? 1.14 : 1)
        .onChange(of: value) { _ in
            withAnimation(.easeOut(duration: 0.1)) { pop = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { pop = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) \(value)")
    }
}

struct BuildSheet: View {
    @EnvironmentObject var model: GameModel

    /// Ô 0 và 1 nằm phía trước, zombie tới trước.
    private var front: Bool { (model.selectedSlot ?? 2) < 2 }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(T("Xây gì ở ô này?", "Build what here?")).font(Theme.title(24))
                Spacer()
                Button { Sound.play("ui_tap"); model.selectedSlot = nil } label: {
                    Text(T("Đóng", "Close")).font(Theme.hand(21)).underline().frame(minWidth: 52, minHeight: 44)
                }
            }
            HStack(spacing: 14) {
                option(.tower, "tower", T("Tháp", "Tower"), T("Bắn từ xa", "Shoots far"), front ? (T("Dễ bị đánh sập ở đây", "Falls easily here"), false) : (T("Phù hợp với ô này", "Good for this spot"), true))
                option(.fence, "fence", T("Hàng rào", "Fence"), T("Chặn đường, rất bền", "Blocks the path"), front ? (T("Phù hợp với ô này", "Good for this spot"), true) : (T("Nên đặt ở ô trước", "Better up front"), false))
            }
            if !shortScreen {
                Text(model.phase == .prep
                     ? T("Đồ ban đầu không đủ xây kín 4 ô. Xong mỗi đợt được thưởng thêm.", "You can't fill all 4 spots yet. Each wave you clear gives more.")
                     : T("Công trình đã sập có thể xây lại với giá như mới.", "Collapsed buildings can be rebuilt at full price."))
                    .font(Theme.hand(18)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 20).padding(.top, shortScreen ? 6 : 14).padding(.bottom, shortScreen ? 22 : 36)
        .background(ZStack {
            SketchRect(radius: 28).fill(Theme.sand)
            PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
            SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
        }.padding(.horizontal, -4).padding(.bottom, -40))
    }

    private func option(_ kind: BuildKind, _ image: String, _ name: String, _ info: String, _ note: (String, Bool)) -> some View {
        let s = model.game.spec(kind)
        let lackW = max(0, s.wood - model.wood), lackS = max(0, s.scrap - model.scrap)
        let ok = lackW == 0 && lackS == 0
        var lack: [String] = []
        if lackW > 0 { lack.append("\(lackW) \(woodName)") }
        if lackS > 0 { lack.append("\(lackS) \(scrapName)") }
        return Button { model.build(kind) } label: {
            VStack(spacing: 2) {
                Image(image).resizable().scaledToFit().frame(height: shortScreen ? 50 : 92)
                Text(name).font(Theme.title(23))
                VStack(spacing: 0) {
                    Text(info).font(Theme.hand(17))
                    Text(note.0).font(Theme.title(14)).foregroundColor(note.1 ? Color(red: 0.16, green: 0.42, blue: 0.13) : Theme.danger)
                }
                .lineLimit(1).minimumScaleFactor(0.7).frame(height: 42)
                Text(ok ? "\(s.wood) \(woodName) · \(s.scrap) \(scrapName)" : T("Thiếu ", "Need ") + lack.joined(separator: ", "))
                    .font(Theme.title(16)).foregroundColor(ok ? Theme.ink : Theme.danger).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 8).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyStyle(fill: ok ? Theme.white : Color(red: 0.93, green: 0.91, blue: 0.84), radius: 20))
        .disabled(!ok)
    }
}

/// Sửa hoặc nâng cấp một công trình trong lúc nghỉ.
struct ManageSheet: View {
    @EnvironmentObject var model: GameModel
    let slot: Int
    let b: Building

    var body: some View {
        let up = model.game.upgradeCost(b.kind)
        let full = b.hp >= b.maxHP
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Text((b.kind == .tower ? T("Tháp", "Tower") : T("Hàng rào", "Fence")) + T(" · cấp \(b.level)", " · level \(b.level)")).font(Theme.title(24))
                Text(T("Máu \(Int(b.hp.rounded(.up)))/\(Int(b.maxHP))", "Health \(Int(b.hp.rounded(.up)))/\(Int(b.maxHP))")).font(Theme.hand(20))
                Spacer(minLength: 0)
                Button { Sound.play("ui_tap"); model.selectedSlot = nil } label: {
                    Text(T("Đóng", "Close")).font(Theme.hand(21)).underline().frame(minWidth: 52, minHeight: 44)
                }
            }
            HStack(spacing: 14) {
                option("log", T("Sửa", "Repair"), T("Máu +\(Int(model.balance.repairHP))", "Health +\(Int(model.balance.repairHP))"),
                       wood: model.balance.repairWood, scrap: 0, done: full ? T("Máu đã đầy", "Full health") : nil) { model.repair(slot) }
                option("badge2", T("Lên cấp 2", "To level 2"),
                       b.kind == .tower ? T("Sát thương \(Int(model.balance.tower.damage)) → \(Int(model.balance.tower.damage * up.power))", "Damage \(Int(model.balance.tower.damage)) → \(Int(model.balance.tower.damage * up.power))")
                                        : T("Máu tối đa +\(Int(up.power))", "Max health +\(Int(up.power))"),
                       wood: up.wood, scrap: up.scrap, done: b.level > 1 ? T("Đã cấp 2", "Level 2") : nil) { model.upgrade(slot) }
            }
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 20).padding(.top, shortScreen ? 6 : 14).padding(.bottom, shortScreen ? 22 : 36)
        .background(ZStack {
            SketchRect(radius: 28).fill(Theme.sand)
            PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
            SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
        }.padding(.horizontal, -4).padding(.bottom, -40))
    }

    private func option(_ image: String, _ name: String, _ info: String, wood: Int, scrap: Int, done: String?, _ action: @escaping () -> Void) -> some View {
        var lack: [String] = []
        if model.wood < wood { lack.append("\(wood - model.wood) \(woodName)") }
        if model.scrap < scrap { lack.append("\(scrap - model.scrap) \(scrapName)") }
        let ok = done == nil && lack.isEmpty
        let price = scrap > 0 ? "\(wood) \(woodName) · \(scrap) \(scrapName)" : "\(wood) \(woodName)"
        return Button(action: action) {
            VStack(spacing: 3) {
                Image(image).resizable().scaledToFit().frame(height: shortScreen ? 38 : 54)
                Text(name).font(Theme.title(22)).lineLimit(1).minimumScaleFactor(0.7)
                Text(info).font(Theme.hand(18)).lineLimit(1).minimumScaleFactor(0.7)
                Text(done ?? (lack.isEmpty ? price : T("Thiếu ", "Need ") + lack.joined(separator: ", ")))
                    .font(Theme.title(16)).foregroundColor(done == nil && !lack.isEmpty ? Theme.danger : Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 8).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyStyle(fill: ok ? Theme.white : Color(red: 0.93, green: 0.91, blue: 0.84), radius: 20))
        .disabled(!ok)
    }
}

struct CardsView: View {
    @EnvironmentObject var model: GameModel

    var body: some View {
        ZStack {
            Backdrop(name: "paper")
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                VStack(spacing: 2) {
                    Text(model.camp.ftu == .stage2 ? T("Chọn một thẻ hỗ trợ!", "Pick a support card!") : T("Chọn 1 thẻ cho đợt cuối", "Pick 1 card for the last wave")).font(Theme.title(33)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(T("Miễn phí. Chọn rồi không đổi được.", "Free. You can't change it later.")).font(Theme.hand(20))
                }
                card(.tower, "tower", Theme.sky, T("Tháp bắn nhanh", "Rapid fire"), T("Tháp bắn nhanh hơn 40%", "Towers shoot 40% faster"))
                card(.fence, "fence", Theme.grass, T("Hàng rào bền", "Tough fence"), T("Hàng rào có thêm 50% máu", "Fences get 50% more health"))
                card(.hero, "hero", Theme.yellow, T("Đòn mạnh", "Heavy swing"), T("Minh đánh mạnh hơn 50%", "Minh hits 50% harder"))
                let w = model.balance.waves[model.balance.waves.count - 1]
                Text(T("Trại của bạn: \(model.game.count(.tower)) Tháp, \(model.game.count(.fence)) Hàng rào\nĐợt cuối: \(w.shambler) zombie thường, \(w.runner) chạy nhanh",
                       "Your camp: \(model.game.count(.tower)) towers, \(model.game.count(.fence)) fences\nLast wave: \(w.shambler) Shamblers, \(w.runner) Runners"))
                    .font(Theme.hand(19)).multilineTextAlignment(.center).padding(.top, 4)
                Spacer(minLength: 0)
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 24)
        }
    }

    private func card(_ c: Card, _ image: String, _ fill: Color, _ name: String, _ info: String) -> some View {
        Button { model.choose(c) } label: {
            HStack(spacing: 12) {
                Image(image).resizable().scaledToFit().frame(width: 108, height: 108)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Theme.title(24)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(info).font(Theme.hand(20)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity).frame(minHeight: 112, maxHeight: 150)
        }
        .buttonStyle(ChunkyStyle(fill: fill, radius: 24))
    }
}

struct ResultView: View {
    @EnvironmentObject var model: GameModel
    @State private var got = false
    let won: Bool

    private var winLine: String {
        if model.win.heroUp { return T("Minh lên cấp \(model.camp.camp.heroLevel)!", "Minh reached level \(model.camp.camp.heroLevel)!") }
        if model.win.person { return T("Một người sống sót xin vào trại!", "A survivor wants to join you!") }
        return T("Đã vượt ải \(model.stage + 1)", "Stage \(model.stage + 1) cleared")
    }

    /// Gợi ý dựa trên trại vừa thua.
    private var hint: String {
        let g = model.game
        let left = g.buildings[0] != nil || g.buildings[2] != nil
        let right = g.buildings[1] != nil || g.buildings[3] != nil
        if model.stage >= 6, model.camp.camp.night.tree.count < 8 { return T("Gác đêm lấy Than hồng, thắp Cây Lửa", "Earn embers on night watch, grow the Fire Tree") }
        if !g.allCollected { return T("Gom hết đồ rồi hãy đánh", "Collect everything first") }
        if !left || !right { return T("Che cả hai lối", "Cover both paths") }
        if g.buildings.compactMap({ $0 }).allSatisfy({ $0.kind == .fence }) { return T("Thêm một Tháp", "Add a tower") }
        if g.buildings[0]?.kind == .tower || g.buildings[1]?.kind == .tower { return T("Đặt Tháp ở ô sau", "Put towers in back") }
        return model.stage > 2 ? T("Về trại nâng Xưởng", "Upgrade the Workshop") : T("Nâng cấp giữa các đợt", "Upgrade between waves")
    }

    var body: some View {
        ZStack {
            Backdrop(name: won ? "win_bg" : "lose_bg", alignment: .bottom, shift: won ? 34 : 0, lift: shortScreen ? 0.22 : 0)
            if won { SunSweep() }
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    Text(won ? T("Giữ được trại!", "Camp saved!") : T("Lửa trại đã tắt!", "The fire went out!")).font(Theme.title(42)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(won ? winLine : T("Thử một cách bố trí khác xem sao.", "Try a different layout."))
                        .font(Theme.hand(22)).multilineTextAlignment(.center)
                }
                .foregroundColor(won ? Theme.ink : Theme.white)
                .shadow(color: won ? .clear : Theme.ink.opacity(0.75), radius: 2, x: 0, y: 1)
                .padding(.top, 22)
                if won { WinStars(count: model.stars).padding(.top, 10) }
                Spacer()
                VStack(spacing: 5) {
                    if won {
                        row(T("Máu lửa trại", "Campfire"), "\(model.fireHP) / \(Int(model.balance.fireHP))")
                        HStack {
                            Text(T("Nhận được", "You got")).font(Theme.hand(21))
                            Spacer(minLength: 8)
                            GoodsRow(goods: model.win.goods).scaleEffect(got ? 1 : 0.2, anchor: .trailing).opacity(got ? 1 : 0)
                        }
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 + 0.35 * Double(model.stars)) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { got = true }
                                Sound.play("reward")
                            }
                        }
                        row(T("Kinh nghiệm", "Experience"), "+\(model.win.xp)")
                        if model.stars < 3 {
                            row(T("Để đạt \(model.stars + 1) sao", "For \(model.stars + 1) stars"), model.stars == 1 ? T("Lửa còn từ \(Int(model.balance.starHP))", "Fire at \(Int(model.balance.starHP))+") : T("Dùng tối đa \(model.balance.starTowers) Tháp", "Use \(model.balance.starTowers) tower at most"))
                        }
                    } else {
                        if case .lost(let i) = model.phase { row(T("Trụ được đến", "Reached"), T("Đợt \(i + 1)", "Wave \(i + 1)")) }
                        row(T("Zombie còn lại", "Zombies left"), "\(model.left)")
                        row(T("Gợi ý", "Hint"), hint)
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 13)
                .panel(radius: 22, line: 4)
                .padding(.bottom, 24)
                if won, model.camp.ftu == .done, let n = model.nextStage {
                    BigButton(title: T("Ải tiếp theo", "Next stage")) { model.play(stage: n) }.frame(maxWidth: 320)
                } else if won {
                    BigButton(title: T("Về trại", "Back to camp")) { model.goHome() }.frame(maxWidth: 320)
                } else {
                    BigButton(title: T("Thử lại", "Try again")) { model.newGame() }.frame(maxWidth: 320)
                }
                if !won || model.camp.ftu == .done { Button { Sound.play("ui_tap"); if won, model.nextStage == nil { model.newGame() } else { model.goHome() } } label: {
                    Text(won && model.nextStage == nil ? T("Đánh lại", "Play again") : won ? T("Về trại", "Back to camp") : T("Về trại nâng cấp", "Back to camp to upgrade")).font(Theme.title(20)).underline().frame(minWidth: 120, minHeight: 44)
                }
                .foregroundColor(won ? Theme.ink : Theme.white)
                .shadow(color: won ? Theme.white : Theme.ink.opacity(0.75), radius: 2)
                .padding(.top, 8).padding(.bottom, 10) } else { Spacer().frame(height: 40) }
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 32)
        }
    }

    private func row(_ a: String, _ b: String) -> some View {
        HStack {
            Text(a).font(Theme.hand(21))
            Spacer(minLength: 8)
            Text(b).font(Theme.title(20)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

/// Nắng quét ngang màn thắng một lần.
struct SunSweep: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    var body: some View {
        GeometryReader { g in
            LinearGradient(colors: [.clear, Theme.yellow.opacity(0.55), .white.opacity(0.7), Theme.yellow.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: g.size.width * 0.9, height: g.size.height * 1.5).rotationEffect(.degrees(18))
                .position(x: on ? g.size.width * 1.9 : -g.size.width * 0.9, y: g.size.height / 2)
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { if !still { withAnimation(.easeInOut(duration: 1.3)) { on = true } } }
    }
}

/// Ba sao lần lượt bật ra.
struct WinStars: View {
    let count: Int
    @State private var shown = 0
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                ZStack {
                    Image("star_off").resizable().scaledToFit()
                    // Tia sáng bật ra lúc sao đóng xuống
                    Image("fx_shine").resizable().scaledToFit().scaleEffect(i < shown ? 1.9 : 0.4).opacity(i < shown ? 0 : 0.95)
                        .opacity(i <= shown ? 1 : 0).animation(.easeOut(duration: 0.5), value: shown)
                    Image("star_on").resizable().scaledToFit()
                        .scaleEffect(i < shown ? 1 : 2.4)
                        .opacity(i < shown ? 1 : 0)
                }
                .frame(width: i == 1 ? 92 : 74, height: i == 1 ? 92 : 74)
                .offset(y: i == 1 ? -8 : 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T("\(count) trên 3 sao", "\(count) of 3 stars"))
        .onAppear {
            for i in 0..<max(0, count) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + Double(i) * 0.35) {
                    withAnimation(.easeIn(duration: 0.14)) { shown = i + 1 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { Sound.play("star\(i + 1)"); Sound.midHaptic() }
                }
            }
        }
    }
}

/// Đổi hình trận đánh giữa tranh 2D và khối 3D; luật và tiến trình không đổi.
struct InkButton: View {
    var then: () -> Void = {}
    @State private var on = Ink3D.on
    var body: some View {
        BigButton(title: on ? T("Hình trận đánh: 3D (thử)", "Battle look: 3D (test)") : T("Hình trận đánh: 2D", "Battle look: 2D"), fill: on ? Theme.yellow : Theme.white, height: 54, size: 20) {
            on.toggle()
            Ink3D.on = on
            then()
        }
    }
}

struct PauseView: View {
    @EnvironmentObject var model: GameModel
    @State private var musicOff = Sound.musicOff
    @State private var sfxOff = Sound.sfxOff
    var body: some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 20) {
                Text(T("Tạm dừng", "Paused")).font(Theme.title(35)).foregroundColor(Theme.ink)
                BigButton(title: T("Tiếp tục", "Resume"), height: 66) { model.paused = false }
                BigButton(title: T("Chơi lại", "Restart"), fill: Theme.white, height: 60, size: 23) { model.newGame() }
                BigButton(title: musicOff ? T("Nhạc: Tắt", "Music: Off") : T("Nhạc: Bật", "Music: On"), fill: Theme.white, height: 54, size: 20) {
                    musicOff.toggle()
                    Sound.musicOff = musicOff
                    model.updateMusic()
                }
                BigButton(title: sfxOff ? T("Tiếng động: Tắt", "Sounds: Off") : T("Tiếng động: Bật", "Sounds: On"), fill: Theme.white, height: 54, size: 20) {
                    sfxOff.toggle()
                    Sound.sfxOff = sfxOff
                }
                InkButton { model.restyle() }
                BigButton(title: model.night == nil ? T("Về trại", "Back to camp") : T("Nghỉ, nhận Than hồng", "Stop and keep embers"), fill: Theme.white, height: 54, size: 20) { if model.night == nil { model.goHome() } else { model.endNight() } }
            }
            .padding(.horizontal, 30).padding(.top, 20).padding(.bottom, 32)
            .panel(Theme.paper, radius: 28, line: 4)
            .padding(.horizontal, 40)
        }
    }
}
