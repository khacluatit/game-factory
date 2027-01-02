import SwiftUI

// Nhà của vòng lõi: chọn trại để đánh và nâng tướng, lính, xe. Luật nằm ở WarLogic.swift.

/// Bản lưu của vòng lõi: khóa riêng, không đụng bản lưu của trại.
enum WarStore {
    private static let key = "war.v1"
    static func load() -> WarSave {
        guard let d = UserDefaults.standard.data(forKey: key) else { return WarSave() }
        if let s = try? JSONDecoder().decode(WarSave.self, from: d) { return s }
        // Bản lưu không đọc được thì giữ lại một bản sao, không ghi đè mất
        UserDefaults.standard.set(d, forKey: key + ".broken")
        return WarSave()
    }
    static func save(_ s: WarSave) { if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: key) } }
}

extension WarSave {
    /// Bản lưu giữa chừng để chụp màn hình; 0 là người mới.
    static func sample(_ beaten: Int) -> WarSave {
        var s = WarSave()
        guard beaten > 0 else { return s }
        s.beaten = beaten; s.fights = beaten + 3
        s.supply = 64; s.scrap = 58
        s.heroes = [0: Fighter(look: 0, level: 6, star: 1), 1: Fighter(look: 1, level: 5), 2: Fighter(look: 2, level: 4)]
        s.badges = [0: 3, 1: 13, 2: 7]
        s.tiers = [3, 2, 2]; s.car = 5; s.parts = [2, 1, 0]
        s.laid = [34, 18, 0]; s.cracks = 2; s.clock = Date().timeIntervalSince1970
        return s
    }
    /// Bản lưu nếu nâng món này, chỉ để hiện số trước và sau.
    func after(_ i: WarItem) -> WarSave {
        var s = self
        s.supply = 1 << 40; s.scrap = 1 << 40
        for l in leads { s.badges[l] = 1 << 40 }
        if case .part = i { s.car = WarTune.carMax }
        s.upgrade(i)
        return s
    }
    func might(_ look: Int) -> Int { Int((100 * WorldRule.might(hero(look))).rounded()) }
    /// Sức đánh và máu của một người lính, 100 là lúc mới bắt đầu.
    func blow(_ a: Arm) -> Int { Int((100 * SiegeRule.attack(tier: tiers[a.rawValue], car: car)).rounded()) }
    func health(_ a: Arm) -> Int { Int((10 * SiegeRule.health(tier: tiers[a.rawValue], car: car)).rounded()) }
    /// Ba món của xe, tính theo phần trăm thêm được.
    func gain(_ p: CarPart) -> Int { Int((((p == .pot ? pot : p == .engine ? pace : 1) - 1) * 100).rounded()) }
    /// Giây còn lại tới lúc cả Cấp Cứu dậy.
    var bedtime: Double { (laid.max() ?? 0) / WarTune.gravePerMinute * 60 }
    /// Đồ đang có để trả cho món này.
    func purse(_ i: WarItem) -> Int {
        switch i {
        case .level, .tier: return supply
        case .star(let l): return badges[l] ?? 0
        case .car, .part: return scrap
        }
    }
}

// MARK: - Mảnh dùng chung

/// Con số chạy dần tới giá trị mới. Chỉ con số chạy, chỗ đứng đổi ngay theo màn hình.
private struct Count: View {
    let value: Int
    @State private var shown: Double?
    var body: some View {
        Rolling(value: shown ?? Double(value)).onAppear { shown = Double(value) }.onChange(of: value) { v in withAnimation(.easeOut(duration: 0.6)) { shown = Double(v) } }
    }
    private struct Rolling: View, Animatable {
        var value: Double
        var animatableData: Double { get { value } set { value = newValue } }
        var body: some View { Text("\(Int(value.rounded()))").monospacedDigit() }
    }
}

private struct Stocks: View {
    let save: WarSave
    private func one(_ icon: String, _ name: String, _ n: Int) -> some View {
        HStack(spacing: 6) {
            Image(icon).resizable().scaledToFit().frame(width: 28, height: 28)
            Text(name).font(Theme.hand(18)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            Count(value: n).font(Theme.title(20)).lineLimit(1).fixedSize()
        }.padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 42).panel(radius: 14, line: 2.5).accessibilityElement(children: .ignore).accessibilityLabel("\(name) \(n)")
    }
    var body: some View {
        HStack(spacing: 8) { one("k_bag", T("Tiếp Tế", "Supplies"), save.supply); one("gear", T("Phế Liệu", "Scrap"), save.scrap) }
    }
}

private struct TopButton: View {
    let title: String
    var width: CGFloat?
    let go: () -> Void
    var body: some View {
        Button(action: go) { Text(title).font(Theme.title(19)).padding(.horizontal, width == nil ? 14 : 0).frame(width: width, height: 44).panel(radius: 15).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
}

/// Lún nhẹ khi nhấn.
private struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.95 : 1).animation(.easeOut(duration: 0.08), value: c.isPressed) }
}

// MARK: - Nhà của vòng lõi

struct WarHome: View {
    @ObservedObject var siege: SiegeModel
    @State private var guide = false
    @State private var asked = false
    private let beat = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        let s = siege.save
        return VStack(spacing: shortScreen ? 8 : 12) {
            HStack(spacing: 8) {
                Text(T("Đánh căn cứ", "Base attack")).font(Theme.title(25)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                TopButton(title: "?", width: 44) { Sound.play("ui_open"); guide = true }.accessibilityLabel(T("Cách chơi", "How to play"))
                TopButton(title: T("Về trại", "Camp")) { Sound.play("ui_close"); siege.quit() }
            }
            Stocks(save: s)
            CampCard(siege: siege)
            if s.mendCost > 0 { ward(s) }
            army(s)
            BigButton(title: T("Đánh trại \(siege.camp + 1)", "Attack camp \(siege.camp + 1)"), height: shortScreen ? 54 : 64) { siege.start() }.padding(.bottom, 10)
        }
        .padding(.horizontal, 16).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
        .overlay { if guide { WarGuide { guide = false }.transition(.opacity) } }
        .animation(.easeInOut(duration: 0.2), value: guide)
        .onReceive(beat) { _ in siege.breathe() }
        // Người mới: cách chơi tự mở một lần trước trận đầu
        .onAppear { if s.fights == 0, !asked { asked = true; guide = true } }
    }

    private func ward(_ s: WarSave) -> some View {
        let n = Int(s.laid.reduce(0, +).rounded(.up)), lack = s.mendCost - s.supply
        return HStack(spacing: 8) {
            Image("heart").resizable().scaledToFit().frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: -2) {
                Text(T("\(n) người nằm Cấp Cứu", "\(n) in the ward")).font(Theme.title(16))
                Text(s.bedtime < 60 ? T("Sắp dậy hết rồi", "Up again very soon") : T("Tự khỏe sau \(Int((s.bedtime / 60).rounded(.up))) phút", "Up again in \(Int((s.bedtime / 60).rounded(.up))) min")).font(Theme.hand(16))
            }.lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            Button { siege.mend() } label: {
                VStack(spacing: -4) {
                    Text(T("Chữa ngay", "Heal now")).font(Theme.title(15))
                    HStack(spacing: 3) { Image(decorative: "k_bag").resizable().scaledToFit().frame(width: 18, height: 18); Text(lack > 0 ? T("\(s.mendCost), thiếu \(lack)", "\(s.mendCost), need \(lack)") : "\(s.mendCost)").font(Theme.title(14)).foregroundColor(lack > 0 ? Theme.danger : Theme.ink) }
                }.lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 46).panel(lack > 0 ? Color(white: 0.88) : Theme.grass, radius: 13, line: lack > 0 ? 2 : 3).contentShape(Rectangle())
            }.buttonStyle(Press())
        }.padding(.horizontal, 10).padding(.vertical, 5).panel(Theme.paper, radius: 16, line: 2.5)
    }

    private func army(_ s: WarSave) -> some View {
        let n = siege.ready
        return Button { Sound.play("ui_open"); siege.army() } label: {
            HStack(spacing: 8) {
                HStack(spacing: -8) { ForEach(s.leads, id: \.self) { Image(RaidArt.person($0)).resizable().scaledToFit().frame(width: 40, height: 48) } }
                VStack(alignment: .leading, spacing: -3) {
                    Text(T("Đội quân", "Your army")).font(Theme.title(20))
                    Text(T("Tướng, lính, xe", "Leaders, squads, truck")).font(Theme.hand(16))
                }.lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                if n > 0 { Text(T("Nâng được \(n)", "\(n) ready")).font(Theme.title(15)).foregroundColor(Theme.white).lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 30).background(SketchRect(radius: 12).fill(Theme.danger)) }
                else { Text(T("Chưa đủ đồ", "Need more loot")).font(Theme.hand(16)).opacity(0.75).fixedSize() }
            }.padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: shortScreen ? 62 : 72).panel(n > 0 ? Theme.white : Theme.paper, radius: 18).contentShape(Rectangle())
        }.buttonStyle(Press())
    }
}

/// Trại sắp đánh: tên, ba đội giữ theo thứ tự ra trận, sức hai bên.
private struct CampCard: View {
    @ObservedObject var siege: SiegeModel
    private func arrow(_ by: Int, _ on: Bool) -> some View {
        Button { siege.choose(by) } label: { Text(by < 0 ? "‹" : "›").font(Theme.title(30)).offset(y: -2).frame(width: 46, height: 46).panel(radius: 14, line: 2.5).contentShape(Rectangle()) }
            .buttonStyle(Press()).disabled(!on).opacity(on ? 1 : 0.25).accessibilityLabel(by < 0 ? T("Trại trước", "Previous camp") : T("Trại sau", "Next camp"))
    }
    /// Lời nói thường về chênh lệch sức. Mốc theo ba mức Dễ, Vừa, Khó đã đo ở bản thử đầu.
    private var odds: (String, Color) {
        if siege.save.finished { return (T("Hết bản thử: đã hạ cả \(WarTune.camps) trại!", "End of the test: all \(WarTune.camps) camps beaten!"), Theme.grass) }
        let r = Double(siege.need) / Double(max(1, siege.save.strength))
        if r <= 0.95 { return (T("Mình mạnh hơn họ", "You are stronger"), Theme.grass) }
        if r <= 1.02 { return (T("Ngang sức, đánh khéo là thắng", "Even match, play well to win"), Theme.grass) }
        if r <= 1.2 { return (T("Họ hơn một chút, đánh khéo là thắng", "A bit tougher, play well to win"), Theme.yellow) }
        if r <= 1.55 { return (T("Trận khó: rút và bắn nồi đúng lúc", "Hard: time your pull-outs and shots"), Theme.yellow) }
        return (T("Quá sức: nâng quân trước đã", "Too strong: upgrade first"), Color(red: 1, green: 0.75, blue: 0.68))
    }
    private func side(_ t: String, _ n: Int, _ c: Color) -> some View {
        VStack(spacing: -6) { Text(t).font(Theme.hand(16)); Count(value: n).font(Theme.title(27)).foregroundColor(c) }.lineLimit(1).fixedSize().accessibilityElement(children: .combine)
    }
    var body: some View {
        let old = siege.camp < siege.save.beaten, v = odds, guards = WarSave.guards(siege.camp), gift = siege.save.prize(siege.camp), crack = Int((siege.save.crack(siege.camp) * 100).rounded())
        return VStack(spacing: shortScreen ? 6 : 10) {
            HStack {
                arrow(-1, siege.camp > 0)
                VStack(spacing: -4) {
                    Text(T("Trại \(siege.camp + 1): \(siege.name)", "Camp \(siege.camp + 1): \(siege.name)")).font(Theme.title(20))
                    HStack(spacing: 4) {
                        Text(old ? T("Máy · đã hạ, còn \(Int((WarTune.again * 100).rounded()))%:", "Computer · \(Int((WarTune.again * 100).rounded()))%:") : T("Máy giữ · thưởng", "Computer · loot")).font(Theme.hand(16))
                        Image(decorative: "k_bag").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.supply)").font(Theme.title(15))
                        Image(decorative: "gear").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.scrap)").font(Theme.title(15))
                        if gift.badge > 0 { Image(decorative: "badge2").resizable().scaledToFit().frame(width: 18, height: 18); Text("\(gift.badge)").font(Theme.title(15)) }
                    }
                }.lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity)
                arrow(1, siege.camp < siege.save.front)
            }
            GeometryReader { g in
                let u = min(g.size.width / 5, g.size.height * 0.44)
                ZStack {
                    Image("ground_\(WarSave.temper(siege.camp).ground)").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    HStack(alignment: .bottom, spacing: 0) {
                        Image("tower").resizable().scaledToFit().frame(width: u * 1.1, height: u)
                        Image("c_iron").resizable().scaledToFit().frame(width: u * 1.9, height: u * 1.25)
                        Image("tower").resizable().scaledToFit().frame(width: u * 1.1, height: u)
                    }.frame(maxHeight: .infinity, alignment: .top).padding(.top, 4)
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(guards.enumerated()), id: \.offset) { i, a in
                            VStack(spacing: -2) {
                                ArmIcon(arm: a, foe: true, size: u)
                                Text("\(i + 1). \(a.name)").font(Theme.title(13)).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal, 6).frame(height: 21).background(SketchRect(radius: 8).fill(Theme.white.opacity(0.92)))
                            }.frame(maxWidth: .infinity)
                        }
                    }.frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 5)
                }
            }
            .overlay(alignment: .topLeading) {
                if crack > 0 { Text(T("Vết nứt: họ yếu đi \(crack)%", "Cracked: \(crack)% weaker")).font(Theme.title(14)).padding(.horizontal, 8).frame(height: 24).background(SketchRect(radius: 8).fill(Theme.yellow)).padding(6) }
            }
            .frame(minHeight: 110, maxHeight: .infinity).clipShape(SketchRect(radius: 14)).overlay(SketchRect(radius: 14).stroke(Theme.ink, lineWidth: 2))
            .accessibilityElement(children: .ignore).accessibilityLabel(T("Ba đội giữ trại, lần lượt: ", "Three defending squads in order: ") + guards.map { $0.name }.joined(separator: ", "))
            HStack(spacing: 8) {
                side(T("Sức mình", "You"), siege.save.strength, Theme.ink)
                Text("/").font(Theme.title(24)).opacity(0.4)
                side(T("Trại cần", "Camp"), siege.need, siege.need > siege.save.strength ? Theme.danger : Theme.ink)
                Text(v.0).font(Theme.title(15)).lineSpacing(-4).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85).padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 48).panel(v.1, radius: 12, line: 2)
            }
        }.padding(.horizontal, 12).padding(.vertical, 10).panel(radius: 20)
    }
}

/// Cách chơi: tự mở trước trận đầu, sau đó nằm trong nút dấu hỏi.
private struct WarGuide: View {
    let close: () -> Void
    private func row(_ n: String, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 9) { Text(n).font(Theme.title(16)).frame(width: 25, height: 25).panel(Theme.yellow, radius: 8, line: 2); Text(t).font(Theme.hand(shortScreen ? 18 : 20)).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }
    }
    var body: some View {
        Sheet(title: T("Cách chơi", "How to play"), close: close) {
            row("1", T("Gửi ba đội xe ra vào liên tục. Hạ hết ba đội giữ trại trong 3 phút rưỡi là thắng.", "Keep three truck squads cycling. Beat all three defending squads within 3½ minutes."))
            row("2", T("Nồi thắng Cơ Động, Cơ Động thắng Ná, Ná thắng Nồi. Nhìn đội đang giữ trại mà chọn.", "Pots beat Riders, Riders beat Slings, Slings beat Pots. Pick against the defenders."))
            row("3", T("Nhịp 11 mình bùng lửa: bắn nồi áp suất ngay. Đất đỏ lên thì rút, kẻo nhiều người thương nặng.", "On beat 11 you flare up: fire the pressure pot. Pull out on red ground or take heavy wounds."))
            row("4", T("Chạm đất trống để dời trại tới gần địch, đường đi ngắn lại.", "Tap open ground to move camp closer and shorten the trip."))
            row("5", T("Xong trận thì lấy đồ nhặt được nâng tướng, lính, xe, rồi đánh trại khó hơn.", "After each battle, spend the loot on leaders, squads and the truck, then take on a harder camp."))
            BigButton(title: T("Hiểu rồi", "Got it"), height: 54, size: 23, action: close).padding(.top, 2)
        }
    }
}

// MARK: - Đội quân

struct WarArmy: View {
    @ObservedObject var siege: SiegeModel
    private let beat = Timer.publish(every: 3, on: .main, in: .common).autoconnect()
    private func count(_ t: Int) -> Int {
        siege.save.items.filter { i in
            switch i { case .level, .star: return t == 0 && siege.save.block(i) == nil; case .tier: return t == 1 && siege.save.block(i) == nil; case .car, .part: return t == 2 && siege.save.block(i) == nil }
        }.count
    }
    var body: some View {
        VStack(spacing: shortScreen ? 7 : 12) {
            HStack {
                Text(T("Đội quân", "Your army")).font(Theme.title(25))
                Spacer()
                TopButton(title: T("Chọn trại", "Camps")) { Sound.play("ui_close"); siege.back() }
            }
            Stocks(save: siege.save)
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    let n = count(i)
                    Button { Sound.play("ui_tap"); siege.tab = i } label: {
                        HStack(spacing: 6) {
                            Text([T("Tướng", "Leaders"), T("Lính", "Squads"), T("Xe", "Truck")][i]).font(Theme.title(19)).lineLimit(1).minimumScaleFactor(0.8)
                            if n > 0 { Text("\(n)").font(Theme.title(14)).foregroundColor(Theme.white).frame(width: 23, height: 23).background(Circle().fill(Theme.danger)) }
                        }.frame(maxWidth: .infinity).frame(height: 46).panel(siege.tab == i ? Theme.yellow : Theme.white, radius: 14, line: siege.tab == i ? 4 : 2.5).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(siege.tab == i ? .isSelected : [])
                }
            }
            ScrollView(showsIndicators: false) {
                VStack(spacing: shortScreen ? 7 : 12) {
                    switch siege.tab {
                    case 0: ForEach(Arm.allCases, id: \.self) { HeroCard(siege: siege, arm: $0) }
                    case 1: ForEach(Arm.allCases, id: \.self) { ArmCard(siege: siege, arm: $0) }
                    default: CarCard(siege: siege); ForEach(CarPart.allCases, id: \.self) { PartCard(siege: siege, part: $0) }
                    }
                }.padding(3)
            }.padding(-3)
            foot
        }
        .padding(.horizontal, 16).padding(.top, 8).background(Theme.sand.ignoresSafeArea())
        .onReceive(beat) { _ in siege.breathe() }
    }
    /// Sức tăng ngay trước mắt, và đường đi đánh luôn.
    private var foot: some View {
        let s = siege.save.strength
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: -6) {
                HStack(spacing: 5) { Text(T("Sức mình", "Strength")).font(Theme.hand(17)); Count(value: s).font(Theme.title(27)) }
                Text(T("Trại \(siege.camp + 1) cần \(siege.need.formatted())", "Camp \(siege.camp + 1) has \(siege.need)")).font(Theme.hand(17)).foregroundColor(siege.need > s ? Theme.danger : Theme.ink)
            }.lineLimit(1).fixedSize()
            BigButton(title: T("Đánh trại \(siege.camp + 1)", "Attack camp \(siege.camp + 1)"), height: 54, size: 20) { siege.start() }
        }.padding(.bottom, 10)
    }
}

/// Nút nâng: tên việc, số trước và sau, giá; chưa nâng được thì nói rõ thiếu gì.
private struct UpButton: View {
    @ObservedObject var siege: SiegeModel
    let item: WarItem
    let title: String
    let effect: String
    /// Nút dài một hàng ngang, dùng khi thẻ chỉ có một việc để nâng.
    var wide = false
    private var icon: String { switch item { case .level, .tier: return "k_bag"; case .star: return "badge2"; case .car, .part: return "gear" } }
    private var price: some View {
        let s = siege.save, c = s.cost(item), b = s.block(item)
        return HStack(spacing: 4) {
            if case .needCar(let n)? = b { Text(T("Cần xe cấp \(n)", "Needs truck lv \(n)")).foregroundColor(Theme.danger) }
            else if b != .full {
                Image(decorative: icon).resizable().scaledToFit().frame(width: 19, height: 19)
                Text("\(c)")
                if b == .short { Text(T("thiếu \(c - s.purse(item))", "need \(c - s.purse(item))")).foregroundColor(Theme.danger) }
            }
        }.font(Theme.title(15)).lineLimit(1).minimumScaleFactor(0.8).frame(height: 20)
    }
    var body: some View {
        let b = siege.save.block(item)
        return Button { siege.buy(item) } label: {
            Group {
                if b == .full { Text(T("Tối đa", "Maxed out")).font(Theme.title(17)) }
                else if wide {
                    HStack {
                        VStack(alignment: .leading, spacing: -3) { Text(title).font(Theme.title(17)); Text(effect).font(Theme.hand(16)) }.lineLimit(1).minimumScaleFactor(0.85)
                        Spacer(minLength: 4)
                        price.fixedSize()
                    }.padding(.horizontal, 12)
                } else {
                    VStack(spacing: -2) { Text(title).font(Theme.title(16)).lineLimit(1).minimumScaleFactor(0.8); Text(effect).font(Theme.hand(16)).lineLimit(1).minimumScaleFactor(0.85); price }.padding(.horizontal, 6)
                }
            }
            .frame(maxWidth: .infinity).frame(height: (wide ? 50 : 66) + (shortScreen ? 0 : 10))
            .panel(b == nil ? Theme.yellow : b == .full ? Theme.grass : Color(white: 0.9), radius: 14, line: b == nil ? 3.5 : 2).contentShape(Rectangle())
        }.buttonStyle(Press()).disabled(b == .full)
    }
}

/// Vừa nâng xong: thẻ nảy lên, viền lửa, hiện mức mới.
private struct Pop: ViewModifier {
    let value: Int
    let text: String
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    @State private var turn = 0
    func body(content: Content) -> some View {
        content
            .overlay { if on { SketchRect(radius: 18).stroke(Theme.flame, lineWidth: 6).allowsHitTesting(false) } }
            .overlay(alignment: .topTrailing) {
                if on { Text(text).font(Theme.title(20)).foregroundColor(Theme.white).padding(.horizontal, 12).frame(height: 34).background(SketchRect(radius: 12).fill(Theme.flame)).padding(8).transition(.scale.combined(with: .opacity)).allowsHitTesting(false) }
            }
            .scaleEffect(on && !still ? 1.02 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: on)
            .onChange(of: value) { _ in
                on = true
                turn += 1
                let t = turn
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if t == turn { on = false } }
            }
    }
}

private struct HeroCard: View {
    @ObservedObject var siege: SiegeModel
    let arm: Arm
    var body: some View {
        let s = siege.save, f = s.lead(arm), l = f.look, now = s.might(l)
        return VStack(spacing: 5) {
            HStack(spacing: 10) {
                Image(RaidArt.person(l)).resizable().scaledToFit().frame(width: shortScreen ? 50 : 66, height: shortScreen ? 48 : 80)
                VStack(alignment: .leading, spacing: -3) {
                    Text(RaidText.name(l)).font(Theme.title(18))
                    Text(T("Cấp \(f.level) · dẫn \(arm.name)", "Level \(f.level) · leads \(arm.name)")).font(Theme.hand(16))
                }.lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                VStack(alignment: .trailing, spacing: 0) {
                    HStack(spacing: 1) { ForEach(0..<5, id: \.self) { Image($0 < f.star ? "star_on" : "star_off").resizable().scaledToFit().frame(width: 17, height: 17) } }.accessibilityElement(children: .ignore).accessibilityLabel(T("\(f.star) sao", "\(f.star) stars"))
                    HStack(spacing: 3) { Image(decorative: "badge2").resizable().scaledToFit().frame(width: 19, height: 19); Text(T("có \(s.badges[l] ?? 0)", "have \(s.badges[l] ?? 0)")).font(Theme.title(15)) }.fixedSize()
                }
            }
            HStack(spacing: 8) {
                UpButton(siege: siege, item: .level(l), title: T("Lên cấp \(f.level + 1)", "To level \(f.level + 1)"), effect: T("Sức \(now) → \(s.after(.level(l)).might(l))", "Power \(now) → \(s.after(.level(l)).might(l))"))
                UpButton(siege: siege, item: .star(l), title: T("Lên \(f.star + 1) sao", "To star \(f.star + 1)"), effect: T("Sức \(now) → \(s.after(.star(l)).might(l))", "Power \(now) → \(s.after(.star(l)).might(l))"))
            }
        }.padding(.horizontal, 10).padding(.vertical, shortScreen ? 6 : 10).panel(radius: 18).modifier(Pop(value: f.level * 10 + f.star, text: T("Sức \(now)!", "Power \(now)!")))
    }
}

private struct ArmCard: View {
    @ObservedObject var siege: SiegeModel
    let arm: Arm
    var body: some View {
        let s = siege.save, n = s.tiers[arm.rawValue], k = s.kit(arm), a = s.after(.tier(arm))
        let more = Int(((SiegeRule.attack(tier: n + 1, car: 1) / SiegeRule.attack(tier: n, car: 1) - 1) * 100).rounded())
        return VStack(spacing: 5) {
            HStack(spacing: 10) {
                ArmIcon(arm: arm, size: shortScreen ? 50 : 80)
                VStack(alignment: .leading, spacing: -2) {
                    HStack(spacing: 6) { Text(arm.name).font(Theme.title(18)); Text(T("bậc \(n)/\(WarTune.tierMax)", "tier \(n)/\(WarTune.tierMax)")).font(Theme.title(15)).opacity(0.75) }
                    Text(T("Khắc chế \(arm.prey.name)", "Beats \(arm.prey.name)")).font(Theme.hand(16))
                    HStack(spacing: 3) { ForEach(1...WarTune.tierMax, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill(i <= n ? arm.color : Color(white: 0.84)).frame(height: 7) } }.padding(.top, 4).accessibilityHidden(true)
                }.lineLimit(1).minimumScaleFactor(0.8)
                VStack(spacing: -4) { Text("\(Int(k.ready))").font(Theme.title(18)).monospacedDigit(); Text(T("lính khỏe", "fit")).font(Theme.hand(15)) }.fixedSize()
            }
            UpButton(siege: siege, item: .tier(arm), title: T("Lên bậc \(n + 1): mạnh thêm \(more)%", "To tier \(n + 1): \(more)% stronger"), effect: T("Đánh \(s.blow(arm)) → \(a.blow(arm)), máu \(s.health(arm)) → \(a.health(arm))", "Hit \(s.blow(arm)) → \(a.blow(arm)), health \(s.health(arm)) → \(a.health(arm))"), wide: true)
        }.padding(.horizontal, 10).padding(.vertical, shortScreen ? 6 : 10).panel(radius: 18).modifier(Pop(value: n, text: T("Bậc \(n)!", "Tier \(n)!")))
    }
}

private struct CarCard: View {
    @ObservedObject var siege: SiegeModel
    private static let image = UIImage(cgImage: SiegeArt.truck(.pot).cgImage())
    var body: some View {
        let s = siege.save, a = s.after(.car)
        // Số của lính bậc 1 để chỉ thấy phần xe góp vào
        let hit = { (c: Int) in Int((100 * SiegeRule.attack(tier: 1, car: c)).rounded()) }, hp = { (c: Int) in Int((10 * SiegeRule.health(tier: 1, car: c)).rounded()) }
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                Image(uiImage: Self.image).resizable().scaledToFit().frame(height: 72).rotationEffect(.degrees(90)).frame(width: 76, height: 48)
                VStack(alignment: .leading, spacing: -3) {
                    Text(T("Xe Lửa cấp \(s.car)/\(WarTune.carMax)", "Fire Truck level \(s.car)/\(WarTune.carMax)")).font(Theme.title(18))
                    Text(T("Xe lên cấp thì cả ba đội mạnh lên", "Each level boosts all three squads")).font(Theme.hand(16))
                }.lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
            }
            UpButton(siege: siege, item: .car, title: T("Lên cấp \(s.car + 1)", "To level \(s.car + 1)"), effect: T("Đánh \(hit(s.car)) → \(hit(a.car)), máu \(hp(s.car)) → \(hp(a.car))", "Hit \(hit(s.car)) → \(hit(a.car)), health \(hp(s.car)) → \(hp(a.car))"), wide: true)
        }.padding(.horizontal, 10).padding(.vertical, shortScreen ? 5 : 10).panel(radius: 18).modifier(Pop(value: s.car, text: T("Cấp \(s.car)!", "Level \(s.car)!")))
    }
}

private struct PartCard: View {
    @ObservedObject var siege: SiegeModel
    let part: CarPart
    var body: some View {
        let s = siege.save, n = s.parts[part.rawValue], a = s.after(.part(part))
        let name = [T("Nồi áp suất", "Pressure pot"), T("Đầu máy", "Engine"), T("Thùng xe", "Truck bed")][part.rawValue]
        let does = [T("Bắn đau hơn", "Shots hurt more"), T("Đi nhanh, chữa nhanh", "Faster trips, healing"), T("Chở thêm lính", "Carries more")][part.rawValue]
        let turn = part == .bed ? T("\(Int(s.men.rounded())) → \(Int(a.men.rounded())) lính", "\(Int(s.men.rounded())) → \(Int(a.men.rounded())) men") : "+\(s.gain(part))% → +\(a.gain(part))%"
        return HStack(spacing: 8) {
            if part == .bed { ArmIcon(arm: .pot, size: 40) } else { Image(part == .pot ? "k_fire" : "gear").resizable().scaledToFit().frame(width: 40, height: 40) }
            VStack(alignment: .leading, spacing: -3) {
                Text(name).font(Theme.title(17))
                Text(does).font(Theme.hand(16))
                Text(T("nấc \(n)/\(WarTune.partMax)", "step \(n)/\(WarTune.partMax)")).font(Theme.title(14)).opacity(0.75)
            }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
            UpButton(siege: siege, item: .part(part), title: T("Lên nấc \(n + 1)", "To step \(n + 1)"), effect: turn).frame(width: 150)
        }.padding(.horizontal, 10).padding(.vertical, shortScreen ? 5 : 9).panel(radius: 18).modifier(Pop(value: n, text: T("Nấc \(n)!", "Step \(n)!")))
    }
}
