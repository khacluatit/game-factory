import SwiftUI

// MARK: - Trại

struct CampView: View {
    @EnvironmentObject var model: CampModel
    @State private var dragged = CGSize.zero
    @State private var pinch = 1.0

    var body: some View {
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            VStack(spacing: 8) {
                if !model.scene, model.showsGoods {
                    CampHUD().padding(.horizontal, 12).padding(.top, geo.safeAreaInsets.top > 30 ? 2 : 8).transition(.move(edge: .top).combined(with: .opacity))
                } else if !model.showsGoods {
                    SkipButton { model.skipFtu() }.padding(.horizontal, 14).padding(.top, 8)
                }
                if model.logo { Logo().transition(.scale(scale: 0.8).combined(with: .opacity)) }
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
                // Cảnh 3D phủ cả màn hình, kể cả vùng tai thỏ
                ZStack(alignment: .topLeading) {
                    StageView(stage: model.stage3D)
                    Color.clear.contentShape(Rectangle())
                        .gesture(move.simultaneously(with: magnify))
                        .simultaneousGesture(SpatialTapGesture().onEnded { model.tap($0.location) })
                        .accessibilityHidden(true)
                    CampLabels(stage: model.stage3D)
                    if model.ftu == .done, !model.scene { PropLabels(stage: model.stage3D) }
                }
                .frame(width: full.width, height: full.height)
                .offset(y: -geo.safeAreaInsets.top)
            }
            .onAppear {
                model.stage3D.resize(full)
                model.poseShot()
                model.visible = true
                if model.shot != nil { model.stage3D.skip(0.5) }
            }
            .onChange(of: full) { model.stage3D.resize($0) }
        }
        .onDisappear { model.visible = false }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: model.toast)
        .animation(.easeInOut(duration: 0.35), value: model.scene)
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: model.ftu)
    }

    private var free: Bool { !model.scene && model.ftu >= .gather }
    private var move: some Gesture {
        DragGesture(minimumDistance: 9)
            .onChanged { v in
                guard free else { return }
                model.stage3D.pan(CGSize(width: v.translation.width - dragged.width, height: v.translation.height - dragged.height))
                dragged = v.translation
            }
            .onEnded { _ in dragged = .zero }
    }
    private var magnify: some Gesture {
        MagnificationGesture()
            .onChanged { v in
                guard free else { return }
                model.stage3D.zoom(to: model.stage3D.zoomGoal * pinch / Double(v))
                pinch = Double(v)
            }
            .onEnded { _ in pinch = 1 }
    }

    @ViewBuilder private var bottom: some View {
        if model.ftu == .done { normal } else if !model.scene {
            VStack(spacing: 12) {
                if let t = model.prompt { Guide(text: t, face: model.ftu >= .gather).transition(.scale(scale: 0.8).combined(with: .opacity)) }
                switch model.ftu {
                case .stage1, .stage2:
                    let n = model.ftu == .stage1 ? 0 : 1
                    BigButton(title: T("Đi ải \(n + 1)", "Stage \(n + 1)"), height: 68, size: 30) { model.playStage(n) }
                        .frame(maxWidth: 270).overlay(alignment: .bottomTrailing) { Hand().offset(x: 6, y: 34) }
                case .gift:
                    side("i_gift", T("Nhận quà", "Gift"), dot: true) { model.panel = .daily }
                        .overlay(alignment: .bottomTrailing) { Hand().offset(x: 44, y: 34) }
                case .map:
                    BigButton(title: T("Mở bản đồ", "Open the map"), height: 68, size: 28) { model.beatN = 1; model.map = true }
                        .frame(maxWidth: 270).overlay(alignment: .bottomTrailing) { Hand().offset(x: 6, y: 34) }
                case .scout:
                    BigButton(title: T("Tiễn Bác Anton", "See him off"), height: 68, size: 28) { model.panel = .scout }
                        .frame(maxWidth: 270).overlay(alignment: .bottomTrailing) { Hand().offset(x: 6, y: 34) }
                case .assign:
                    // Không bắt buộc: Sổ tay sẽ nhắc lại
                    Button { Sound.play("ui_tap"); model.step(.stage1) } label: {
                        Text(T("Để sau", "Later")).font(Theme.title(18)).foregroundColor(Theme.ink).padding(.horizontal, 18).frame(height: 40).panel(radius: 14).frame(height: 46).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                default: EmptyView()
                }
            }
            .padding(.bottom, 26)
        }
    }

    private var normal: some View {
        VStack(spacing: 12) {
            BookStrip()
            HStack(spacing: 9) {
                side("i_gift", T("Hằng ngày", "Daily"), dot: model.dailyDot) { model.panel = .daily }
                if model.camp.nightOpen { NightButton() }
                BigButton(title: T("Đi ải \(model.camp.frontier + 1)", "Stage \(model.camp.frontier + 1)"), height: 64, size: model.camp.nightOpen ? 23 : 27) { Sound.play("map"); model.map = true }
                side("p_1", T("Người", "People"), dot: model.peopleDot) { model.panel = .people }
            }
        }
    }

    private func side(_ image: String, _ name: String, dot: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Sound.play("ui_open"); action() } label: {
            VStack(spacing: -1) {
                Image(image).resizable().scaledToFit().frame(height: 36)
                Text(name).font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 7)
            }
            .frame(width: 70, height: 64).contentShape(Rectangle())
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 18))
        .overlay(alignment: .topTrailing) { if dot { Dot().offset(x: 5, y: -5) } }
        .accessibilityLabel(name)
    }
}

struct SkipButton: View {
    let action: () -> Void
    var body: some View {
        HStack {
            Spacer()
            Button { Sound.play("ui_tap"); action() } label: {
                Text(T("Bỏ qua", "Skip")).font(Theme.hand(21)).foregroundColor(Theme.white).underline().frame(minWidth: 64, minHeight: 44)
                    .shadow(color: .black.opacity(0.7), radius: 2)
            }
        }
    }
}

struct Logo: View {
    var body: some View {
        VStack(spacing: -54) {
            LogoLine(text: "Zombie", color: Theme.white)
            LogoLine(text: "Camp", color: Theme.yellow)
            LogoLine(text: "Builder", color: Theme.white)
        }
        .scaleEffect(shortScreen ? 0.72 : 0.9, anchor: .top)
        .rotationEffect(.degrees(-3))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zombie Camp Builder")
    }
}

/// Lời nhắc ngắn, có Bác Anton chỉ tay.
struct Guide: View {
    let text: String
    var face = true
    var body: some View {
        HStack(spacing: 4) {
            if face { Image("tu_point").resizable().scaledToFit().frame(height: 66).offset(y: -8).padding(.vertical, -10) }
            Text(text).font(Theme.title(21)).foregroundColor(Theme.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
        }
        .padding(.leading, face ? 8 : 18).padding(.trailing, 18).frame(minHeight: 50).panel(Theme.white, radius: 18)
        .accessibilityElement(children: .combine)
    }
}

/// Bàn tay gõ nhịp vào chỗ cần chạm.
struct Hand: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        // Chạy theo đồng hồ chứ không dùng repeatForever: tay còn phải bám theo camera
        TimelineView(.animation(minimumInterval: 1 / 40, paused: still)) { t in
            let k = still ? 0 : 0.5 - 0.5 * cos(t.date.timeIntervalSinceReferenceDate * 7.4)
            Image("hand").resizable().scaledToFit().frame(width: 62)
                .scaleEffect(1.04 - 0.18 * k, anchor: .bottom)
                .offset(x: 3 - 8 * k, y: 5 - 14 * k)
        }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Nhãn, bóng đồ, tay chỉ và đồ bay: bám theo camera của cảnh 3D.
struct CampLabels: View {
    @EnvironmentObject var model: CampModel
    @ObservedObject var stage: CampStage

    var body: some View {
        let on = !model.scene && model.ftu >= .gather
        ZStack(alignment: .topLeading) {
            if on {
                ForEach(Place.allCases.filter { model.shows($0) }, id: \.self) { p in
                    let s = CampStage.spots[p]!, k = min(1.15, max(0.82, stage.scale(at: s.at) / 27))
                    PlaceTag(place: p).scaleEffect(k).position(shift(stage.project(s.at), 15))
                    if stock(p) >= 1 {
                        HarvestBubble(place: p, have: stock(p)).scaleEffect(k)
                            .position(clear(shift(stage.places[p].map { stage.top($0) } ?? stage.project(s.at, up: 3), -14)))
                    }
                }
            }
            if let g = model.gained, let s = CampStage.spots[g.place] {
                Rise(text: "+\(g.amount)").id(g.id).position(shift(stage.project(s.at, up: 3.4), -24))
            }
            if let t = model.target, let s = CampStage.spots[t] {
                Hand().position(shift(stage.project(s.at, up: t == .fire ? 2.9 : model.ftu == .gather ? 3.6 : 2.5), 34, 26))
            }
            ForEach(stage.flies) { f in
                FlyView(fly: f) {
                    stage.flies.removeAll { $0.id == f.id }
                    model.landed(f.image)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Máy thấp: bóng đồ không chui xuống dưới hai hàng số liệu ở trên cùng.
    private func clear(_ p: CGPoint) -> CGPoint {
        let line: CGFloat = 138
        return shortScreen && model.ftu == .done && p.y < line && p.y > line - 60 ? CGPoint(x: p.x, y: line) : p
    }

    private func stock(_ p: Place) -> Int {
        let c = model.camp, have = c.stored(p)
        return c.state.upgrading?.place == p && have < 5 ? 0 : have
    }
    private func shift(_ p: CGPoint, _ y: CGFloat, _ x: CGFloat = 0) -> CGPoint { CGPoint(x: p.x + x, y: p.y + y) }
}

/// Số vừa gom bay lên rồi mờ đi.
struct Rise: View {
    let text: String
    @State private var up = false
    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let a = Double(i) / 8 * 2 * Double.pi
                Text(text).foregroundColor(Theme.ink).offset(x: cos(a) * 2.6, y: sin(a) * 2.6)
            }
            Text(text).foregroundColor(Theme.yellow)
        }
        .font(Theme.title(32))
        .offset(y: up ? -46 : 0).opacity(up ? 0 : 1).scaleEffect(up ? 1 : 1.2)
        .onAppear { withAnimation(.easeOut(duration: 1)) { up = true } }
        .allowsHitTesting(false).accessibilityHidden(true)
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
            HStack(spacing: 6) {
                CampStock(icon: "log", value: c.state.goods.wood, name: woodName)
                if model.showsAllGoods {
                    CampStock(icon: "gear", value: c.state.goods.iron, name: scrapName)
                    CampStock(icon: "i_food", value: c.state.goods.food, name: foodName)
                }
                Spacer(minLength: 0)
                Button { Sound.play("ui_open"); model.panel = .settings } label: {
                    Image(systemName: "gearshape.fill").font(.system(size: 20, weight: .bold)).foregroundColor(Theme.ink)
                        .frame(width: 44, height: 42).panel(radius: 15)
                }
                .accessibilityLabel(T("Cài đặt", "Settings"))
            }
            if model.ftu == .done { HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image("hero").resizable().scaledToFit().frame(width: 28, height: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("Minh \(c.heroLevel)", "Minh \(c.heroLevel)")).font(Theme.title(14))
                        Bar(value: c.heroProgress.map { Double($0.0) / Double(max(1, $0.1)) } ?? 1, color: Theme.sky).frame(width: 74, height: 8)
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
                ScoutChip()
            } }
        }
    }
}

/// Bác Anton: rủ đi trinh sát, hoặc còn bao lâu thì về.
struct ScoutChip: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        if c.canScout || c.scoutAway {
            Button { Sound.play("ui_tap"); if c.canScout { model.panel = .scout } } label: {
                HStack(spacing: 5) {
                    Image(c.canScout ? "fx_map" : "i_time").resizable().scaledToFit().frame(width: 26, height: 26)
                    Text(c.canScout ? T("Trinh sát", "Scout") : clock((c.state.scoutEnd ?? 0) - model.now)).font(Theme.title(14)).monospacedDigit().lineLimit(1).fixedSize()
                }
                .foregroundColor(Theme.ink).padding(.horizontal, 9).frame(height: 40).panel(c.canScout ? Theme.yellow : Theme.white, radius: 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(Bob(amount: c.canScout ? 2 : 0))
            .accessibilityLabel(c.canScout ? T("Tiễn Bác Anton đi trinh sát", "Send Uncle Anton scouting") : T("Bác Anton đang đi trinh sát", "Uncle Anton is out scouting"))
        }
    }
}

/// Ô tài nguyên ở trại: báo vị trí cho đồ bay tới, nảy khi đồ về, số chạy.
struct CampStock: View {
    @EnvironmentObject var model: CampModel
    let icon: String
    let value: Int
    let name: String
    var body: some View {
        Stock(icon: icon, value: value, name: name)
            .contentTransition(.numericText())
            .animation(.easeOut(duration: 0.45).delay(0.35), value: value)
            .scaleEffect(model.bump == icon ? 1.14 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.5), value: model.bump)
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { model.stage3D.stocks[icon] = CGPoint(x: g.frame(in: .global).minX + 22, y: g.frame(in: .global).midY) }
                    .onChange(of: g.frame(in: .global)) { model.stage3D.stocks[icon] = CGPoint(x: $0.minX + 22, y: $0.midY) }
            })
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

/// Bóng "có đồ để gom" trên nóc nhà.
struct HarvestBubble: View {
    @EnvironmentObject var model: CampModel
    let place: Place
    let have: Int
    var body: some View {
        Button { if model.ftu == .gather { model.beatN = 1 }; model.harvest(place) } label: {
            HStack(spacing: 4) {
                Image(place.icon).resizable().scaledToFit().frame(width: 28, height: 22)
                Text("\(have)").font(Theme.title(18)).foregroundColor(Theme.ink).monospacedDigit()
            }
            .padding(.horizontal, 9).frame(height: 34)
            .panel(Double(have) >= model.camp.storeCap(place) * 0.98 ? Theme.yellow : Theme.white, radius: 14)
            .frame(minWidth: 60, minHeight: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(Sway(amount: 3))
        .accessibilityLabel(T("Gom \(have) \(place.goodsName)", "Collect \(have) \(place.goodsName)"))
    }
}

/// Tên, cấp hoặc tiến độ dưới chân công trình.
struct PlaceTag: View {
    @EnvironmentObject var model: CampModel
    let place: Place

    var body: some View {
        let c = model.camp, l = c.level(place), block = c.block(place)
        let up = c.state.upgrading?.place == place ? c.state.upgrading : nil
        tag(l, block, up)
            .overlay(alignment: .trailing) {
                if l > 0, block == .none, model.ftu == .done {
                    Image("badge2").resizable().scaledToFit().frame(width: 28, height: 28).modifier(Sway(amount: 2)).offset(x: 24)
                }
            }
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.tap(place) }
    }

    @ViewBuilder private func tag(_ l: Int, _ block: Camp.Block, _ up: Upgrading?) -> some View {
        if let u = up {
            VStack(spacing: 1) {
                Text(clock(u.end - model.now)).font(Theme.title(14)).monospacedDigit().lineLimit(1)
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

/// Nhún theo đồng hồ, dùng cho nhãn đang bám theo camera.
struct Sway: ViewModifier {
    var amount: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { t in
            content.offset(y: still ? 0 : amount * CGFloat(sin(t.date.timeIntervalSinceReferenceDate * 3.2)))
        }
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
            .onChange(of: amount) { a in up = !still && a > 0 }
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
                    Button { Sound.play("ui_close"); close() } label: {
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
            case .scout: ScoutSheet().transition(.move(edge: .bottom))
            case .scoutBack: ScoutBackSheet().transition(.move(edge: .bottom))
            case .notify: NotifySheet().transition(.move(edge: .bottom))
            case .chest: ChestSheet().transition(.move(edge: .bottom))
            case .board: BoardSheet().transition(.move(edge: .bottom))
            case .book: BookSheet().transition(.move(edge: .bottom))
            case .chapter: ChapterSheet().transition(.move(edge: .bottom))
            case .talk: TalkSheet().transition(.move(edge: .bottom))
            case .radio: RadioSheet().transition(.move(edge: .bottom))
            case .night: NightSheet().transition(.move(edge: .bottom))
            case .tree: TreeSheet().transition(.move(edge: .bottom))
            case .cook: CookSheet().transition(.move(edge: .bottom))
            case .album: AlbumSheet().transition(.move(edge: .bottom))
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
                Text(clock(model.camp.seconds(place))).font(Theme.title(18)).lineLimit(1).fixedSize()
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
                Text(m.name).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.7)
                Text(m.job == nil ? m.home + T(" · đang rảnh", " · idle") : m.home).font(Theme.hand(17)).foregroundColor(Theme.ink.opacity(0.8)).lineLimit(1)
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

struct ScoutSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        Sheet(title: T("Bác Anton đi trinh sát", "Uncle Anton goes scouting"), close: { model.panel = nil }) {
            HStack(spacing: 14) {
                Image("tu_point").resizable().scaledToFit().frame(height: shortScreen ? 96 : 122)
                VStack(alignment: .leading, spacing: 6) {
                    Text(T("Bác đi 8 giờ, mang về đồ và manh mối.", "He's gone for 8 hours and brings back supplies and a clue.")).font(Theme.hand(21)).fixedSize(horizontal: false, vertical: true)
                    Text(T("Về trễ cũng không mất gì.", "Come back late and you lose nothing.")).font(Theme.hand(18)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            BigButton(title: T("Tiễn bác lên đường", "See him off"), height: 60, size: 25) { model.sendScout() }
        }
    }
}

struct ScoutBackSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let r = model.report
        Sheet(title: T("Bác Anton đã về!", "Uncle Anton is back!"), close: { model.panel = nil }) {
            HStack(spacing: 8) {
                Image("tu_wave").resizable().scaledToFit().frame(height: shortScreen ? 100 : 128)
                if r.clue { Image("fx_map").resizable().scaledToFit().frame(height: shortScreen ? 80 : 100).rotationEffect(.degrees(6)).modifier(Bob(amount: 3)) }
            }
            GoodsRow(goods: r.goods).padding(.horizontal, 18).frame(height: 54).panel(radius: 17)
            if r.clue, let m = model.camp.state.mystery {
                Text(T("Mảnh bản đồ này có dấu chân lạ, dẫn về phía ải \(m + 1).", "This map piece shows strange footprints near stage \(m + 1)."))
                    .font(Theme.hand(21)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                BigButton(title: T("Xem bản đồ", "See the map"), height: 60, size: 25) { model.panel = nil; Sound.play("map"); model.map = true }
            } else {
                BigButton(title: T("Cảm ơn bác!", "Thanks!"), height: 60, size: 25) { model.panel = nil }
            }
        }
    }
}

struct NotifySheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        Sheet(title: T("Báo khi Bác Anton về?", "Tell you when he's back?"), close: { model.answerNotify(false) }) {
            Text(T("Chỉ báo đúng việc này, không nhắc chơi, không quảng cáo.", "Only this one thing. No reminders to play, no ads."))
                .font(Theme.hand(21)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            BigButton(title: T("Báo cho tôi", "Tell me"), height: 58, size: 25) { model.answerNotify(true) }
            Button { Sound.play("ui_tap"); model.answerNotify(false) } label: { Text(T("Không cần", "No thanks")).font(Theme.title(20)).underline().frame(minWidth: 120, minHeight: 44) }
        }
    }
}

struct ChestSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        Sheet(title: T("Dấu chân lạ", "Strange footprints"), close: { model.panel = nil }) {
            Image(c.chestReady ? "fx_chest" : "fx_steps").resizable().scaledToFit().frame(height: shortScreen ? 90 : 116).modifier(Bob(amount: 3))
            if c.chestReady {
                Text(T("Dấu chân dẫn tới một rương giấu kín!", "They lead to a hidden chest!")).font(Theme.hand(22)).multilineTextAlignment(.center)
                GoodsRow(goods: c.chestGoods).padding(.horizontal, 18).frame(height: 54).panel(radius: 17)
                BigButton(title: T("Mở rương", "Open it"), height: 60, size: 26) { model.openChest() }
            } else {
                Text(T("Vượt ải \((c.state.mystery ?? 0) + 1) để lần theo dấu chân.", "Beat stage \((c.state.mystery ?? 0) + 1) to follow them.")).font(Theme.hand(22)).multilineTextAlignment(.center).padding(.bottom, 8)
            }
        }
    }
}

struct SettingsSheet: View {
    @EnvironmentObject var model: CampModel
    @EnvironmentObject var game: GameModel
    @State private var musicOff = Sound.musicOff
    @State private var sfxOff = Sound.sfxOff
    @State private var suit = Ink3D.suit
    var body: some View {
        Sheet(title: T("Cài đặt", "Settings"), close: { model.panel = nil }) {
            BigButton(title: T("Tiếng Việt · Switch to English", "English · Đổi sang tiếng Việt"), fill: Theme.sky, height: 54, size: 20) { Lang.flip() }
            BigButton(title: musicOff ? T("Nhạc: Tắt", "Music: Off") : T("Nhạc: Bật", "Music: On"), fill: Theme.white, height: 54, size: 21) {
                musicOff.toggle()
                Sound.musicOff = musicOff
            }
            BigButton(title: sfxOff ? T("Tiếng động: Tắt", "Sounds: Off") : T("Tiếng động: Bật", "Sounds: On"), fill: Theme.white, height: 54, size: 21) {
                sfxOff.toggle()
                Sound.sfxOff = sfxOff
            }
            HStack(spacing: 10) {
                BigButton(title: T("Thử đánh căn cứ", "Try base attack"), fill: Theme.yellow, height: 54, size: 18) { game.openSiege() }
                BigButton(title: T("Thử đột kích", "Try a raid"), fill: Theme.grass, height: 54, size: 18) { game.openRaid() }
            }
            BigButton(title: T("Dạo phố núi 3D (thử)", "Stroll the 3D hill town (test)"), fill: Theme.sky, height: 54, size: 20) { game.openTown() }
            InkButton()
            BigButton(title: suit ? T("Áo Minh khi 3D: Người Giữ Lửa", "Minh's 3D outfit: Fire Keeper") : T("Áo Minh khi 3D: Thường", "Minh's 3D outfit: Normal"), fill: Theme.white, height: 54, size: 20) {
                suit.toggle()
                Ink3D.suit = suit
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
                Button { Sound.play("ui_tap"); model.map = false } label: {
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
            if let m = camp.state.mystery, m / 5 == c {
                let n = Self.nodes[m % 5]
                Button { Sound.play(camp.chestReady ? "reward" : "ui_tap"); model.panel = .chest } label: {
                    Image(camp.chestReady ? "fx_chest" : "fx_steps").resizable().scaledToFit().frame(width: 58, height: 52).frame(width: 70, height: 64).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .modifier(Bob(amount: 4))
                .position(x: (n.x > 0.5 ? n.x - 0.24 : n.x + 0.24) * w, y: n.y * h - 6)
                .accessibilityLabel(T("Dấu chân lạ", "Strange footprints"))
            }
        }
        .frame(width: w, height: h)
    }

    private func node(_ s: Int) -> some View {
        let camp = model.camp, stars = camp.state.stars[s], can = camp.canPlay(s), here = s == camp.frontier && can && stars == 0
        return Button { Sound.play("ui_open"); model.panel = .stage(s) } label: {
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

/// Hình zombie cùng một cỡ: khung hoạt ảnh có lề trống hai bên nên phải cắt vào giữa.
struct FoeIcon: View {
    let image: String
    let size: CGFloat
    var body: some View {
        if image.hasSuffix("_walk1") {
            Image(image).resizable().scaledToFill().frame(width: size, height: size).clipped()
        } else {
            Image(image).resizable().scaledToFit().frame(width: size, height: size)
        }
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
            let more = EnemyKind.allCases.compactMap { k -> (EnemyKind, Int)? in
                let n = w.map { $0.extra?[k.rawValue] ?? 0 }.reduce(0, +)
                return n > 0 ? (k, n) : nil
            }
            // Ít loại thì có chữ, nhiều loại thì chỉ hình và số, đông quá thì sao xuống dòng
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    count("sham", slow, T("chậm", "slow"))
                    count("run", fast, T("nhanh", "fast"))
                    ForEach(more, id: \.0) { foe($0.0.picture, $0.1, 44).accessibilityLabel("\($0.1) \($0.0.name)") }
                    Spacer(minLength: 0)
                    StarRow(count: stars, size: 24)
                }
                HStack(spacing: 8) {
                    foes(slow, fast, more, 38)
                    Spacer(minLength: 0)
                    StarRow(count: stars, size: 20)
                }
                VStack(spacing: 6) {
                    HStack(spacing: 8) { foes(slow, fast, more, 38) }
                    StarRow(count: stars, size: 24)
                }
            }
            if let t = trait(w) { Text(t).font(Theme.title(18)).foregroundColor(Theme.danger).lineLimit(1).minimumScaleFactor(0.7) }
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
                if c.nightOpen { BuddyPicker() }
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

    /// Điều riêng của ải, báo trước để người chơi chuẩn bị.
    private func trait(_ w: [Balance.Wave]) -> String? {
        if let b = EnemyKind.allCases.first(where: { k in k.boss && w.contains { ($0.extra?[k.rawValue] ?? 0) > 0 } }) { return T("Trùm: ", "Boss: ") + b.name + "!" }
        if let k = EnemyKind.allCases.first(where: { k in stage < 9 && w.contains { ($0.extra?[k.rawValue] ?? 0) > 0 } }) { return k.name + ": " + k.about }
        if w.contains(where: { $0.pair == true }) { return T("Zombie ra cùng lúc cả hai đường!", "They come down both paths at once!") }
        if w.contains(where: { $0.shambler == 0 && $0.runner > 0 }) { return T("Có một đợt toàn zombie chạy nhanh!", "One wave is all runners!") }
        if w.contains(where: { $0.group != nil }) { return T("Đợt cuối đông, chia làm hai nhóm!", "A big last wave, in two packs!") }
        return nil
    }

    @ViewBuilder private func foes(_ slow: Int, _ fast: Int, _ more: [(EnemyKind, Int)], _ size: CGFloat) -> some View {
        if slow > 0 { foe("sham", slow, size) }
        if fast > 0 { foe("run", fast, size) }
        ForEach(more, id: \.0) { foe($0.0.picture, $0.1, size) }
    }
    private func foe(_ image: String, _ n: Int, _ size: CGFloat) -> some View {
        HStack(spacing: 3) {
            FoeIcon(image: image, size: size)
            Text("\(n)").font(Theme.title(19)).lineLimit(1).fixedSize()
        }
    }

    @ViewBuilder private func count(_ image: String, _ n: Int, _ name: String) -> some View {
        if n > 0 {
            HStack(spacing: 5) {
                Image(image).resizable().scaledToFit().frame(width: 44, height: 50)
                VStack(alignment: .leading, spacing: -4) {
                    Text("\(n)").font(Theme.title(22)).lineLimit(1).fixedSize()
                    Text(name).font(Theme.hand(16)).lineLimit(1).fixedSize()
                }
            }
        }
    }
}
