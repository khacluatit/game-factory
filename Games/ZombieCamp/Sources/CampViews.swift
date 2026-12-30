import SwiftUI

// MARK: - Trại

struct CampView: View {
    @EnvironmentObject var model: CampModel

    /// Vị trí chân từng công trình trong hệ 390 × 844 và bề ngang.
    static let spots: [(Place, CGFloat, CGFloat, CGFloat)] = [
        (.wood, 98, 318, 138), (.iron, 292, 318, 138), (.fire, 195, 452, 158),
        (.kitchen, 88, 580, 130), (.shop, 302, 580, 130), (.tent, 195, 668, 136),
    ]

    var body: some View {
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            let kx = full.width / 390, ky = full.height / 844, k = min(kx, ky)
                VStack(spacing: 8) {
                    CampHUD().padding(.horizontal, 12).padding(.top, geo.safeAreaInsets.top > 30 ? 2 : 8)
                    if let t = model.toast {
                        Text(t.text).font(Theme.title(20)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
                            .padding(.horizontal, 16).frame(height: 40).panel(Theme.yellow, radius: 15)
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                    }
                    Spacer()
                    bottom.padding(.horizontal, 14).padding(.bottom, geo.safeAreaInsets.bottom > 0 ? 4 : 14)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .background(alignment: .top) {
                    // Cảnh trại tính theo cả màn hình, kể cả vùng tai thỏ, và không ảnh hưởng bố cục nút
                    ZStack {
                        Backdrop(name: "camp_bg")
                        ForEach(Self.spots, id: \.0) { p, x, y, w in
                            PlaceNode(place: p, width: w * k)
                                .position(x: x * kx, y: (y - 50) * ky)
                                .zIndex(Double(y))
                        }
                        ForEach(Array(model.camp.idle.prefix(3).enumerated()), id: \.element.id) { i, m in
                            PersonNode(person: m, size: 46 * k)
                                .position(x: [66, 108, 306][i] * kx, y: [420, 430, 424][i] * ky).zIndex(425)
                        }
                    }
                    .frame(width: full.width, height: full.height)
                    .offset(y: -geo.safeAreaInsets.top)
                }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: model.toast)
    }

    private var bottom: some View {
        VStack(spacing: 12) {
            Button { model.followGoal() } label: {
                HStack(spacing: 8) {
                    Text(T("Tiếp theo", "Next")).font(Theme.title(15)).foregroundColor(Theme.ink)
                        .padding(.horizontal, 8).frame(height: 26).panel(Theme.yellow, radius: 10, line: 2)
                    Text(model.goalText).font(Theme.hand(20)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .heavy)).foregroundColor(Theme.ink)
                }
                .padding(.horizontal, 12).frame(height: 46).panel(radius: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 12) {
                side("i_gift", T("Hằng ngày", "Daily"), dot: model.dailyDot) { model.panel = .daily }
                BigButton(title: T("Đi ải \(model.camp.frontier + 1)", "Stage \(model.camp.frontier + 1)"), height: 64, size: 27) { model.map = true }
                side("p_0", T("Người", "People"), dot: model.peopleDot) { model.panel = .people }
            }
        }
    }

    private func side(_ image: String, _ name: String, dot: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Sound.play("tap"); action() } label: {
            VStack(spacing: -1) {
                Image(image).resizable().scaledToFit().frame(height: 36)
                Text(name).font(Theme.title(14)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: 78, height: 64).contentShape(Rectangle())
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 18))
        .overlay(alignment: .topTrailing) { if dot { Dot().offset(x: 5, y: -5) } }
        .accessibilityLabel(name)
    }
}

struct Dot: View {
    var body: some View {
        Circle().fill(Theme.danger).frame(width: 18, height: 18).overlay(Circle().stroke(Theme.ink, lineWidth: 2.5))
            .accessibilityHidden(true)
    }
}

struct CampHUD: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Stock(icon: "log", value: c.state.goods.wood, name: woodName)
                Stock(icon: "gear", value: c.state.goods.iron, name: scrapName)
                Stock(icon: "i_food", value: c.state.goods.food, name: foodName)
                Spacer(minLength: 0)
                Button { Sound.play("tap"); model.panel = .settings } label: {
                    Image(systemName: "gearshape.fill").font(.system(size: 20, weight: .bold)).foregroundColor(Theme.ink)
                        .frame(width: 44, height: 42).panel(radius: 15)
                }
                .accessibilityLabel(T("Cài đặt", "Settings"))
            }
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image("hero").resizable().scaledToFit().frame(width: 28, height: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("Nhân vật cấp \(c.heroLevel)", "Hero level \(c.heroLevel)")).font(Theme.title(14))
                        Bar(value: c.heroProgress.map { Double($0.0) / Double(max(1, $0.1)) } ?? 1, color: Theme.sky).frame(width: 96, height: 8)
                    }
                }
                .foregroundColor(Theme.ink).padding(.horizontal, 9).frame(height: 40).panel(radius: 14)
                if c.level(.kitchen) > 0 {
                    HStack(spacing: 5) {
                        Text(c.state.mood >= 70 ? T("Vui", "Happy") : c.state.mood >= 30 ? T("Hơi đói", "Hungry") : T("Đói lả", "Starving")).font(Theme.title(14))
                        Text("\(Int(c.state.mood))").font(Theme.title(14)).monospacedDigit()
                    }
                    .foregroundColor(Theme.ink).padding(.horizontal, 10).frame(height: 40)
                    .panel(c.state.mood >= 70 ? Theme.grass : c.state.mood >= 30 ? Theme.sand : Color(red: 1, green: 0.76, blue: 0.7), radius: 14)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(T("Tinh thần \(Int(c.state.mood)) trên 100", "Mood \(Int(c.state.mood)) of 100"))
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct Bar: View {
    let value: Double
    var color: Color = Theme.flame
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(red: 0.9, green: 0.89, blue: 0.84))
                Capsule().fill(color).frame(width: g.size.width * CGFloat(min(1, max(0, value))))
                Capsule().strokeBorder(Theme.ink, lineWidth: 1.8)
            }
            .clipShape(Capsule())
        }
    }
}

/// Một công trình trên nền trại.
struct PlaceNode: View {
    @EnvironmentObject var model: CampModel
    let place: Place
    let width: CGFloat
    @State private var pop = false

    var body: some View {
        let c = model.camp, l = c.level(place), block = c.block(place)
        let up = c.state.upgrading?.place == place ? c.state.upgrading : nil
        let have = c.stored(place)
        ZStack {
            Button {
                Sound.play("tap")
                model.panel = .place(place)
            } label: {
                VStack(spacing: -3) {
                    Image(place.image).resizable().scaledToFit().frame(width: width)
                        .saturation(l == 0 ? 0.15 : 1).opacity(l == 0 ? 0.6 : 1)
                        .scaleEffect(pop ? 1.07 : 1, anchor: .bottom)
                    tag(l, block, up)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ForEach(Array(c.crew(place).prefix(3).enumerated()), id: \.element.id) { i, m in
                PersonNode(person: m, size: width * 0.31)
                    .offset(x: width * (-0.45 + 0.25 * CGFloat(i)), y: width * 0.13)
                    .allowsHitTesting(false)
            }
            if have >= 1, up == nil || have >= 5 {
                Button {
                    model.harvest(place)
                    withAnimation(.easeOut(duration: 0.1)) { pop = true }
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.4).delay(0.1)) { pop = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(place.icon).resizable().scaledToFit().frame(width: 28, height: 22)
                        Text("\(have)").font(Theme.title(18)).foregroundColor(Theme.ink).monospacedDigit()
                    }
                    .padding(.horizontal, 9).frame(height: 34)
                    .panel(Double(have) >= c.storeCap(place) * 0.98 ? Theme.yellow : Theme.white, radius: 14)
                    .frame(minWidth: 60, minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .modifier(Bob(amount: 3))
                .offset(y: -width * 0.5)
                .accessibilityLabel(T("Gom \(have) \(place.goodsName)", "Collect \(have) \(place.goodsName)"))
            }
            if l > 0, block == .none {
                Image("badge2").resizable().scaledToFit().frame(width: 30, height: 30)
                    .modifier(Bob(amount: 2))
                    .offset(x: width * 0.42, y: width * 0.1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func tag(_ l: Int, _ block: Camp.Block, _ up: Upgrading?) -> some View {
        if let u = up {
            VStack(spacing: 1) {
                Text(span(u.end - model.now)).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.6)
                Bar(value: (model.now - u.start) / max(1, u.end - u.start), color: Theme.grass).frame(height: 8)
            }
            .foregroundColor(Theme.ink).padding(.horizontal, 8).padding(.bottom, 5).padding(.top, 1)
            .frame(width: 112).panel(Theme.white, radius: 11, line: 2)
        } else {
            let text: String = {
                if case .locked(let n) = block { return T("Cần Lửa trại \(n)", "Campfire \(n)") }
                if l == 0 { return T("Dựng ngay!", "Set up!") }
                return T("\(place.name) \(l)", "\(place.name) \(l)")
            }()
            Text(text).font(Theme.title(14)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 9).frame(height: 24)
                .panel(l == 0 && block == .none ? Theme.yellow : Theme.white, radius: 10, line: 2)
        }
    }
}

struct PersonNode: View {
    let person: Person
    let size: CGFloat
    var body: some View {
        Image("p_\(person.look)").resizable().scaledToFit().frame(height: size)
            .modifier(Bob(amount: 1.6, seed: Double(person.id)))
            .accessibilityHidden(true)
    }
}

/// Nhún nhẹ liên tục.
struct Bob: ViewModifier {
    var amount: CGFloat = 2
    var seed = 0.0
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var up = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(x: 1, y: up ? 1.012 : 0.99, anchor: .bottom)
            .offset(y: up ? -amount : amount)
            .animation(still || amount == 0 ? nil : .easeInOut(duration: 0.95 + 0.07 * seed.truncatingRemainder(dividingBy: 4)).repeatForever(autoreverses: true), value: up)
            .onAppear { if !still, amount > 0 { up = true } }
    }
}

// MARK: - Bảng trượt lên

struct Sheet<Content: View>: View {
    let title: String
    let close: () -> Void
    @ViewBuilder let content: () -> Content
    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.ink.opacity(0.45).ignoresSafeArea().onTapGesture { close() }.accessibilityHidden(true)
            VStack(spacing: 12) {
                HStack {
                    Text(title).font(Theme.title(26)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    Button { Sound.play("tap"); close() } label: {
                        Text(T("Đóng", "Close")).font(Theme.hand(21)).underline().frame(minWidth: 52, minHeight: 44)
                    }
                }
                content()
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 20).padding(.top, shortScreen ? 6 : 12).padding(.bottom, shortScreen ? 22 : 38)
            .background(ZStack {
                SketchRect(radius: 28).fill(Theme.sand)
                PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
                SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
            }.padding(.horizontal, -4).padding(.bottom, -40))
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

struct CampPanels: View {
    @EnvironmentObject var model: CampModel
    @EnvironmentObject var game: GameModel
    var body: some View {
        ZStack {
            switch model.panel {
            case .place(let p): PlaceSheet(place: p).transition(.move(edge: .bottom))
            case .people: PeopleSheet().transition(.move(edge: .bottom))
            case .daily: DailySheet().transition(.move(edge: .bottom))
            case .stage(let s): StageSheet(stage: s).transition(.move(edge: .bottom))
            case .away: AwaySheet().transition(.move(edge: .bottom))
            case .settings: SettingsSheet().transition(.move(edge: .bottom))
            case nil: EmptyView()
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.panel)
    }
}

struct GoodsRow: View {
    let goods: Goods
    var lack = Goods()
    var body: some View {
        HStack(spacing: 10) {
            item("log", goods.wood, lack.wood, woodName)
            item("gear", goods.iron, lack.iron, scrapName)
            item("i_food", goods.food, lack.food, foodName)
        }
    }
    @ViewBuilder private func item(_ icon: String, _ n: Int, _ missing: Int, _ name: String) -> some View {
        if n > 0 {
            HStack(spacing: 5) {
                Image(icon).resizable().scaledToFit().frame(width: 28, height: 24)
                Text("\(n)").font(Theme.title(20)).foregroundColor(missing > 0 ? Theme.danger : Theme.ink).lineLimit(1).fixedSize()
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(n) \(name)")
        }
    }
}

struct PlaceSheet: View {
    @EnvironmentObject var model: CampModel
    let place: Place

    private func number(_ x: Double) -> String { x < 10 ? String(format: "%.1f", x) : "\(Int(x.rounded()))" }

    /// (nhãn, hiện tại, cấp sau)
    private var effect: (String, String, String?) {
        let c = model.camp, l = c.level(place), top = l >= c.config.maxLevel
        switch place {
        case .fire:
            let f = { (n: Int) in "+\(Int((c.config.fireStep * Double(n - 1) * 100).rounded()))%" }
            return (T("Máu lửa trại khi đi ải", "Campfire health in stages"), f(max(1, l)), top ? nil : f(l + 1))
        case .tent: return (T("Chỗ ở", "Beds"), "\(c.beds)", top ? nil : "\(c.config.beds[l])")
        case .shop:
            let f = { (n: Int) in "+\(Int((c.config.shopBonus[n - 1] * 100).rounded()))%" }
            return (T("Sức Tháp và Hàng rào", "Tower and fence power"), f(max(1, l)), top ? nil : f(l + 1))
        default:
            return (T("\(place.goodsName) mỗi giờ", "\(place.goodsName) per hour"), number(c.rate(place)), top ? nil : number(c.rate(place, level: l + 1)))
        }
    }

    private var about: String {
        switch place {
        case .fire: return T("Trái tim của trại. Nơi khác không được vượt cấp Lửa trại.", "The heart of the camp. Nothing else can pass its level.")
        case .wood: return T("Làm ra Gỗ, cả khi bạn tắt máy (tối đa 8 giờ).", "Makes Wood, even while you're away (up to 8 hours).")
        case .iron: return T("Làm ra Sắt, cả khi bạn tắt máy (tối đa 8 giờ).", "Makes Scrap, even while you're away (up to 8 hours).")
        case .kitchen: return T("Nấu Đồ ăn. Trại đói thì mọi người làm chậm lại.", "Cooks Food. A hungry camp works slower.")
        case .tent: return T("Thêm chỗ ở để đón người mới.", "More beds for new survivors.")
        case .shop: return T("Tháp bắn mạnh hơn, Hàng rào bền hơn khi đi ải.", "Stronger towers and fences in stages.")
        }
    }

    var body: some View {
        let c = model.camp, l = c.level(place), block = c.block(place), e = effect
        Sheet(title: l > 0 ? T("\(place.name) · cấp \(l)", "\(place.name) · level \(l)") : place.name, close: { model.panel = nil }) {
            HStack(spacing: 14) {
                Image(place.image).resizable().scaledToFit().frame(width: shortScreen ? 92 : 122)
                VStack(alignment: .leading, spacing: 5) {
                    Text(about).font(Theme.hand(19)).fixedSize(horizontal: false, vertical: true)
                    if l > 0 {
                        Text(e.0).font(Theme.hand(17)).foregroundColor(Theme.ink.opacity(0.8))
                        HStack(spacing: 7) {
                            Text(e.1).font(Theme.title(22))
                            if let n = e.2 {
                                Image(systemName: "arrow.right").font(.system(size: 14, weight: .heavy))
                                Text(n).font(Theme.title(22)).foregroundColor(Color(red: 0.16, green: 0.42, blue: 0.13))
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            if Place.work.contains(place), l > 0 { crewRow }
            action(block, l)
        }
    }

    private var crewRow: some View {
        let c = model.camp, men = c.crew(place), cap = c.crewMax(place)
        return HStack(spacing: 8) {
            ForEach(0..<cap, id: \.self) { i in
                Button {
                    if i < men.count { model.assign(men[i].id, nil) } else if let f = c.idle.first(where: { $0.skill == place }) ?? c.idle.first { model.assign(f.id, place) }
                } label: {
                    ZStack {
                        if i < men.count {
                            Image("p_\(men[i].look)").resizable().scaledToFit().frame(height: 46)
                            if men[i].skill == place { Image("star_on").resizable().scaledToFit().frame(width: 18).offset(x: 17, y: -18) }
                        } else {
                            Image(systemName: "plus").font(.system(size: 18, weight: .heavy))
                        }
                    }
                    .frame(width: 56, height: 56).panel(i < men.count ? Theme.white : Color(white: 0.9), radius: 14)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(i < men.count ? T("\(men[i].name), chạm để cho nghỉ", "\(men[i].name), tap to free") : T("Thêm người", "Add someone"))
            }
            Text(men.count < cap && c.idle.isEmpty ? T("Chưa có ai rảnh", "Nobody is free") : T("Người làm \(men.count)/\(cap)", "Workers \(men.count)/\(cap)"))
                .font(Theme.hand(19)).lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func action(_ block: Camp.Block, _ l: Int) -> some View {
        let c = model.camp
        switch block {
        case .locked(let n):
            note(T("Mở khi Lửa trại đạt cấp \(n)", "Opens at Campfire level \(n)"))
        case .max:
            note(T("Đã đạt cấp cao nhất", "Fully upgraded"))
        case .needFire(let n):
            cost(Goods())
            note(T("Cần Lửa trại cấp \(n) trước", "Needs Campfire level \(n) first"))
        case .busy:
            if let u = c.state.upgrading {
                cost(Goods())
                note(u.place == place ? T("Đang nâng, còn \(span(u.end - model.now))", "Upgrading, \(span(u.end - model.now)) left")
                                      : T("Đang nâng \(u.place.name), còn \(span(u.end - model.now))", "Busy with the \(u.place.name), \(span(u.end - model.now)) left"))
            }
        case .poor(let g):
            cost(g)
            note(T("Còn thiếu ", "Still need ") + g.text + T(". Đi ải để kiếm thêm.", ". Play stages for more."))
        case .none:
            if l > 0 { cost(Goods()) }
            BigButton(title: l == 0 ? T("Dựng miễn phí", "Set up for free") : T("Nâng lên cấp \(l + 1)", "Upgrade to level \(l + 1)"), height: 60, size: 25) { model.upgrade(place) }
                .padding(.bottom, 4)
        }
    }

    private func cost(_ lack: Goods) -> some View {
        HStack(spacing: 14) {
            GoodsRow(goods: model.camp.cost(place), lack: lack)
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                Image("i_time").resizable().scaledToFit().frame(width: 20, height: 26)
                Text(span(model.camp.seconds(place))).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 14).frame(height: 48).panel(radius: 16)
    }

    private func note(_ t: String) -> some View {
        Text(t).font(Theme.hand(21)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity).padding(.vertical, 6)
    }
}

struct PeopleSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        Sheet(title: T("Người trong trại \(c.state.people.count)/\(c.beds)", "Survivors \(c.state.people.count)/\(c.beds)"), close: { model.panel = nil }) {
            if c.state.waiting > 0 {
                Text(T("\(c.state.waiting) người đang chờ ngoài cổng. Nâng Lều để đón họ.", "\(c.state.waiting) waiting at the gate. Upgrade the Tents to let them in."))
                    .font(Theme.hand(19)).foregroundColor(Theme.danger).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                VStack(spacing: 9) { ForEach(c.state.people, id: \.id) { row($0) } }.padding(3)
            }
            .frame(height: min(CGFloat(c.state.people.count) * 73 + 6, shortScreen ? 250 : 380))
            Text(T("Dấu sao: hợp việc, làm nhanh hơn 15%.", "Star: right for the job, 15% faster.")).font(Theme.hand(18))
        }
    }

    private func row(_ m: Person) -> some View {
        let c = model.camp
        return HStack(spacing: 9) {
            Image("p_\(m.look)").resizable().scaledToFit().frame(width: 44, height: 50)
            VStack(alignment: .leading, spacing: -2) {
                Text(m.name).font(Theme.title(19)).lineLimit(1).minimumScaleFactor(0.7)
                Text(m.job?.name ?? T("Đang rảnh", "Idle")).font(Theme.hand(17)).foregroundColor(m.job == nil ? Theme.danger : Theme.ink)
            }
            Spacer(minLength: 0)
            ForEach(Place.work, id: \.self) { p in
                let on = m.job == p, open = c.crew(p).count < c.crewMax(p)
                Button { model.assign(m.id, on ? nil : p) } label: {
                    Image(p.icon).resizable().scaledToFit().frame(width: 32, height: 28)
                        .opacity(on || open ? 1 : 0.3)
                        .frame(width: 48, height: 46)
                        .panel(on ? Theme.yellow : Theme.white, radius: 13, line: on ? 3 : 2)
                        .overlay(alignment: .topTrailing) { if m.skill == p { Image("star_on").resizable().scaledToFit().frame(width: 17).offset(x: 4, y: -5) } }
                }
                .buttonStyle(.plain)
                .disabled(!on && !open)
                .accessibilityLabel(p.name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10).frame(height: 64).panel(radius: 17)
    }
}

struct DailySheet: View {
    @EnvironmentObject var model: CampModel

    private func name(_ t: DailyTask) -> String {
        switch t {
        case .harvest: return T("Gom đồ trong trại", "Collect from the camp")
        case .win: return T("Thắng một ải", "Win a stage")
        case .upgrade: return T("Nâng một công trình", "Upgrade a building")
        }
    }

    var body: some View {
        let c = model.camp
        Sheet(title: T("Hằng ngày", "Daily"), close: { model.panel = nil }) {
            HStack(spacing: 5) {
                ForEach(0..<7, id: \.self) { i in giftBox(i) }
            }
            if c.giftReady {
                let g = c.gift(c.giftIndex, week: c.state.gifts / 7)
                BigButton(title: T("Nhận quà: ", "Claim: ") + (g.people > 0 ? T("một người mới", "a new survivor") : g.goods.text), height: 52, size: 21) { model.claimGift() }
            } else {
                Text(T("Mai quay lại nhận quà tiếp. Nghỉ vài ngày cũng không mất lượt.", "Come back tomorrow for the next gift. Skipping days is fine.")).font(Theme.hand(18)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 8) {
                ForEach(DailyTask.allCases, id: \.self) { t in
                    HStack(spacing: 10) {
                        Image(systemName: c.isDone(t) ? "checkmark.square.fill" : "square").font(.system(size: 22, weight: .bold))
                            .foregroundColor(c.isDone(t) ? Color(red: 0.25, green: 0.55, blue: 0.2) : Theme.ink)
                        VStack(alignment: .leading, spacing: -2) {
                            Text(name(t)).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(c.dailyGoods.text).font(Theme.hand(16))
                        }
                        Spacer(minLength: 0)
                        if c.isClaimed(t) {
                            Text(T("Đã nhận", "Claimed")).font(Theme.hand(18))
                        } else {
                            Button { model.claim(t) } label: {
                                Text(T("Nhận", "Claim")).font(Theme.title(18)).foregroundColor(Theme.ink).frame(width: 74, height: 40)
                                    .panel(c.isDone(t) ? Theme.yellow : Color(white: 0.88), radius: 13)
                            }
                            .buttonStyle(.plain).disabled(!c.isDone(t))
                        }
                    }
                    .padding(.horizontal, 12).frame(height: 56).panel(radius: 16)
                }
            }
            if c.state.bonusClaimed {
                Text(T("Xong hết việc hôm nay!", "All done for today!")).font(Theme.title(20))
            } else {
                BigButton(title: T("Làm đủ 3 việc: ", "All 3 done: ") + c.bonusGoods.text, fill: c.bonusReady ? Theme.yellow : Color(white: 0.88), height: 50, size: 19) { model.claimBonus() }
                    .disabled(!c.bonusReady)
            }
        }
    }

    private func giftBox(_ i: Int) -> some View {
        let c = model.camp, week = c.state.gifts / 7
        // Nhận xong ngày 7 thì vẫn cho thấy cả hàng đã nhận tới hôm sau
        let full = !c.giftReady && c.giftIndex == 0 && c.state.gifts > 0
        let got = full || i < c.giftIndex, next = !full && i == c.giftIndex && c.giftReady
        let g = c.gift(i, week: full ? week - 1 : week)
        return VStack(spacing: 1) {
            Text("\(i + 1)").font(Theme.title(13))
            Image(g.people > 0 ? "p_\(i == 6 ? 1 : 3)" : g.goods.food > 0 && g.goods.wood == 0 ? "i_food" : g.goods.iron > 0 && g.goods.wood == 0 ? "gear" : g.goods.iron > 0 ? "i_gift" : "log")
                .resizable().scaledToFit().frame(height: 30)
        }
        .frame(maxWidth: .infinity).frame(height: 58)
        .opacity(got ? 0.35 : 1)
        .panel(next ? Theme.yellow : Theme.white, radius: 12, line: next ? 3 : 2)
        .overlay { if got { Image(systemName: "checkmark").font(.system(size: 20, weight: .black)).foregroundColor(Color(red: 0.25, green: 0.55, blue: 0.2)) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T("Quà ngày \(i + 1)", "Day \(i + 1) gift") + (got ? T(", đã nhận", ", claimed") : ""))
    }
}

struct AwaySheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let r = model.away
        Sheet(title: T("Mừng bạn trở lại!", "Welcome back!"), close: { model.panel = nil }) {
            Text(T("Bạn đi vắng \(span(r.hours * 3600)). Mọi người đã làm được:", "You were away \(span(r.hours * 3600)). The camp made:"))
                .font(Theme.hand(21)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if !r.made.isEmpty { GoodsRow(goods: r.made).padding(.horizontal, 18).frame(height: 54).panel(radius: 17) }
            if let p = r.finished {
                HStack(spacing: 10) {
                    Image(p.image).resizable().scaledToFit().frame(height: 54)
                    Text(T("\(p.name) đã lên cấp \(r.level)", "\(p.name) reached level \(r.level)")).font(Theme.title(20))
                }
            }
            if r.hours > model.camp.config.offlineHours {
                Text(T("Kho chỉ chứa đủ 8 giờ làm.", "Storage only holds 8 hours of work.")).font(Theme.hand(18))
            }
            BigButton(title: T("Gom hết", "Collect all"), height: 60, size: 26) {
                for p in Place.work { model.harvest(p) }
                model.panel = nil
            }
        }
    }
}

struct SettingsSheet: View {
    @EnvironmentObject var model: CampModel
    @EnvironmentObject var game: GameModel
    @State private var musicOff = Sound.musicOff
    var body: some View {
        Sheet(title: T("Cài đặt", "Settings"), close: { model.panel = nil }) {
            BigButton(title: musicOff ? T("Nhạc: Tắt", "Music: Off") : T("Nhạc: Bật", "Music: On"), fill: Theme.white, height: 54, size: 21) {
                musicOff.toggle()
                Sound.musicOff = musicOff
                game.updateMusic()
            }
            Text(T("Trại được lưu trên máy này. Xóa app là mất trại.", "Your camp is saved on this phone. Deleting the app deletes it."))
                .font(Theme.hand(19)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Bản đồ ải

struct StageMap: View {
    @EnvironmentObject var model: CampModel

    static var chapters: [String] {
        [T("Đường đến căn cứ", "Road to the base"), T("Vùng ngoại ô", "The suburbs"), T("Khu công nghiệp", "Industrial zone"), T("Vành đai cuối", "The last ring")]
    }
    /// Vị trí 5 ải trong một chương, theo phần trăm khung.
    private static let nodes: [CGPoint] = [CGPoint(x: 0.24, y: 0.86), CGPoint(x: 0.66, y: 0.73), CGPoint(x: 0.3, y: 0.55), CGPoint(x: 0.72, y: 0.39), CGPoint(x: 0.42, y: 0.22)]

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { g in
                let w = g.size.width, h = w * 1.28
                ScrollViewReader { sv in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            // Đi từ dưới lên: chương cuối nằm trên cùng
                            ForEach((0..<4).reversed(), id: \.self) { c in chapter(c, w, h).id(c).zIndex(Double(c)) }
                        }
                        .padding(.top, 70).padding(.bottom, 20)
                    }
                    .onAppear { sv.scrollTo(model.camp.frontier / 5, anchor: .bottom) }
                }
            }
            .background(Backdrop(name: "camp_bg").blur(radius: 2).overlay(Theme.paper.opacity(0.25)).ignoresSafeArea())
            HStack {
                Button { Sound.play("tap"); model.map = false } label: {
                    Text(T("Về trại", "Camp")).font(Theme.title(20)).foregroundColor(Theme.ink).padding(.horizontal, 16).frame(height: 46).panel(radius: 16)
                }
                .buttonStyle(.plain)
                Spacer()
                HStack(spacing: 6) {
                    Image("star_on").resizable().scaledToFit().frame(width: 26)
                    Text("\(model.camp.state.stars.reduce(0, +))/60").font(Theme.title(20)).foregroundColor(Theme.ink)
                }
                .padding(.horizontal, 14).frame(height: 46).panel(radius: 16)
            }
            .padding(.horizontal, 14).padding(.top, 8)
        }
    }

    private func chapter(_ c: Int, _ w: CGFloat, _ h: CGFloat) -> some View {
        let camp = model.camp, need = camp.config.chapterFire[c], open = camp.level(.fire) >= need
        return ZStack {
            Path { p in
                for (i, n) in Self.nodes.enumerated() {
                    let q = CGPoint(x: n.x * w, y: n.y * h)
                    if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
                }
                if c < 3 { p.addLine(to: CGPoint(x: Self.nodes[0].x * w, y: Self.nodes[0].y * h - h)) }
            }
            .stroke(Theme.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round, dash: [3, 13]))
            VStack(spacing: 0) {
                Text(T("Chương \(c + 1): ", "Chapter \(c + 1): ") + Self.chapters[c]).font(Theme.title(20)).lineLimit(1).minimumScaleFactor(0.7)
                if !open { Text(T("Mở khi Lửa trại đạt cấp \(need)", "Opens at Campfire level \(need)")).font(Theme.hand(18)).foregroundColor(Theme.danger) }
            }
            .foregroundColor(Theme.ink).padding(.horizontal, 16).padding(.vertical, 6).panel(open ? Theme.grass : Color(white: 0.9), radius: 15)
            .position(x: w / 2, y: h * 0.07)
            ForEach(0..<5, id: \.self) { i in
                node(c * 5 + i).position(x: Self.nodes[i].x * w, y: Self.nodes[i].y * h)
            }
        }
        .frame(width: w, height: h)
    }

    private func node(_ s: Int) -> some View {
        let camp = model.camp, stars = camp.state.stars[s], can = camp.canPlay(s), here = s == camp.frontier && can && stars == 0
        return Button { Sound.play("tap"); model.panel = .stage(s) } label: {
            VStack(spacing: -4) {
                Text("\(s + 1)").font(Theme.title(here ? 32 : 26)).foregroundColor(Theme.ink)
                    .frame(width: here ? 78 : 62, height: here ? 70 : 56)
                    .panel(stars > 0 ? Theme.grass : here ? Theme.yellow : can ? Theme.white : Color(white: 0.82), radius: 20, line: here ? 5 : 3)
                if stars > 0 { StarRow(count: stars, size: 22) } else if (s + 1) % 5 == 0 { Image("i_gift").resizable().scaledToFit().frame(height: 26) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(Bob(amount: here ? 4 : 0))
        .accessibilityLabel(T("Ải \(s + 1), \(stars) sao", "Stage \(s + 1), \(stars) stars"))
    }
}

struct StageSheet: View {
    @EnvironmentObject var model: CampModel
    @EnvironmentObject var game: GameModel
    let stage: Int

    var body: some View {
        let c = model.camp, stars = c.state.stars[stage], w = c.config.stages[stage].waves
        let slow = w.map { $0.shambler }.reduce(0, +), fast = w.map { $0.runner }.reduce(0, +)
        Sheet(title: T("Ải \(stage + 1)", "Stage \(stage + 1)"), close: { model.panel = nil }) {
            HStack(spacing: 18) {
                count("sham", slow, T("thường", "slow"))
                count("run", fast, T("chạy nhanh", "fast"))
                Spacer(minLength: 0)
                StarRow(count: stars, size: 30)
            }
            HStack(spacing: 10) {
                Text(stars == 0 ? T("Thưởng", "Reward") : T("Đánh lại", "Replay")).font(Theme.hand(20))
                Spacer(minLength: 0)
                GoodsRow(goods: c.reward(stage).times(stars == 0 ? 1 : c.config.replayShare))
            }
            .padding(.horizontal, 14).frame(height: 50).panel(radius: 16)
            if stars == 0, c.config.peopleStages.contains(stage + 1) {
                Text(T("Thắng là có thêm một người vào trại!", "Win and a new survivor joins you!")).font(Theme.title(18))
            } else if stars > 0, stars < 3 {
                Text(T("Đủ 3 sao được thêm ", "3 stars gives ") + c.reward(stage).times(c.config.threeStarShare).text).font(Theme.hand(19)).multilineTextAlignment(.center)
            }
            if c.canPlay(stage) {
                Text(T("Đồ nhặt trong ải chỉ dùng trong ải đó.", "Loot found in a stage stays in that stage.")).font(Theme.hand(17))
                BigButton(title: stars == 0 ? T("Vào trận", "Fight") : T("Đánh lại", "Play again"), height: 62, size: 27) {
                    model.panel = nil
                    game.play(stage: stage)
                }
            } else {
                Text(stage > c.frontier ? T("Vượt ải \(c.frontier + 1) trước đã.", "Beat stage \(c.frontier + 1) first.") : T("Cần Lửa trại cấp \(c.fireNeeded(stage)).", "Needs Campfire level \(c.fireNeeded(stage))."))
                    .font(Theme.hand(22)).padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder private func count(_ image: String, _ n: Int, _ name: String) -> some View {
        if n > 0 {
            HStack(spacing: 5) {
                Image(image).resizable().scaledToFit().frame(width: 44, height: 50)
                VStack(alignment: .leading, spacing: -4) {
                    Text("\(n)").font(Theme.title(22))
                    Text(name).font(Theme.hand(16)).lineLimit(1)
                }
            }
        }
    }
}
