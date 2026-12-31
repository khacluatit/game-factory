import SwiftUI

// Gác đêm: tên gọi, sảnh chuẩn bị, chọn thẻ, tổng kết, Cây Lửa, nấu ăn, sưu tập.

extension EnemyKind {
    var name: String {
        switch self {
        case .shambler: return T("Lừ Đừ", "Shambler")
        case .runner: return T("Hớt Hải", "Runner")
        case .blanket: return T("Mền Bông", "Snuggler")
        case .sneezer: return T("Hắt Xì", "Sneezer")
        case .stilts: return T("Cà Kheo", "Stilts")
        case .rider: return T("Xe Ôm", "Zoomer")
        case .gate: return T("Ông Gác Cổng", "Gatekeeper")
        case .market: return T("Bà Chợ Nổi", "Market Queen")
        }
    }
    var about: String {
        switch self {
        case .shambler: return T("chậm mà lì", "slow but steady")
        case .runner: return T("chạy rất nhanh", "very fast")
        case .blanket: return T("còn mền thì đạn chỉ ăn nửa, gõ gậy cho tuột", "shots do half until you whack the blanket off")
        case .sneezer: return T("đứng xa hắt hơi, chạy ra gõ", "sneezes from afar, go get him")
        case .stilts: return T("bước qua Hàng rào, sợ gậy", "steps over fences, hates the bat")
        case .rider: return T("húc cú đầu rất đau rồi choáng", "one huge ram, then dizzy")
        case .gate: return T("giơ gậy thì tránh, thở dốc thì đánh", "dodge the wind-up, hit him when tired")
        case .market: return T("càng đau càng nhanh, hay gọi thêm bạn", "gets faster and calls friends")
        }
    }
    var picture: String { self == .shambler ? "sham" : self == .runner ? "run" : rawValue + "_walk1" }
}

extension NightCard {
    var name: String {
        let vi = ["Gậy nặng", "Vung nhanh", "Đòn xuyên", "Chí mạng", "Quét rộng", "Đòn dội", "Tháp mạnh", "Nạp nhanh", "Đạn xuyên", "Tầm xa", "Đạn lửa", "Tháp đôi", "Tường chắc", "Thợ sửa", "Lửa bảo vệ", "Bẫy gỗ", "Hồi sức", "Sát cánh", "Kèn hiệu", "Chạy nhanh", "Túi rộng", "May mắn", "Gom góp", "Tiếp tế"]
        let en = ["Heavy Stick", "Quick Swing", "Piercing Hit", "Critical Hit", "Wide Swing", "Echo Strike", "Strong Tower", "Fast Reload", "Piercing Shot", "Long Range", "Fire Shot", "Twin Shot", "Strong Wall", "Handyman", "Fire Guard", "Wooden Trap", "Second Wind", "Side by Side", "War Horn", "Swift Feet", "Big Bag", "Lucky Find", "Scavenger", "Supply Drop"]
        let i = Self.allCases.firstIndex(of: self)!
        return T(vi[i], en[i])
    }
    func about(_ l: Int) -> String {
        let i = min(max(l, 1), 3) - 1
        func p(_ a: [Int]) -> String { "\(a[i])%" }
        switch self {
        case .heavy: return T("Minh đánh mạnh thêm ", "Minh hits harder by ") + p([25, 50, 85])
        case .quick: return T("Minh vung nhanh thêm ", "Minh swings faster by ") + p([20, 40, 65])
        case .pierce: return T("Mỗi cú gậy trúng thêm \(i + 1) con", "Each swing hits \(i + 1) more")
        case .crit: return p([15, 28, 40]) + T(" cơ hội đánh đau gấp đôi", " chance to hit twice as hard")
        case .wide: return T("Tầm gậy thêm \([20, 35, 50][i])%, đau thêm \([10, 20, 30][i])%", "Reach +\([20, 35, 50][i])%, damage +\([10, 20, 30][i])%")
        case .echo: return p([20, 35, 50]) + T(" cơ hội đánh thêm một cú", " chance of an extra hit")
        case .tower: return T("Tháp bắn đau thêm ", "Towers hit harder by ") + p([25, 45, 70])
        case .reload: return T("Tháp bắn nhanh thêm ", "Towers fire faster by ") + p([18, 36, 55])
        case .shot: return T("Đạn Tháp xuyên thêm \(i + 1) con", "Tower shots pierce \(i + 1) more")
        case .range: return T("Tháp bắn xa thêm ", "Tower range +") + p([15, 30, 45])
        case .fire: return p([25, 40, 60]) + T(" cơ hội đốt cháy zombie", " chance to set zombies alight")
        case .twin: return p([20, 35, 50]) + T(" cơ hội bắn thêm viên nữa", " chance to fire twice")
        case .wall: return T("Hàng rào thêm máu ", "Fence health +") + p([35, 70, 110])
        case .mend: return T("Sửa khỏe hơn \([50, 100, 160][i])%, đỡ đau \([5, 10, 15][i])%", "Repairs +\([50, 100, 160][i])%, damage taken -\([5, 10, 15][i])%")
        case .guardFire: return T("Lửa trại đỡ đau \([20, 35, 50][i])%, hồi sau mỗi đợt", "Campfire takes -\([20, 35, 50][i])% and heals each wave")
        case .trap: return T("Zombie gần công trình chậm ", "Zombies near buildings slow ") + p([18, 28, 38])
        case .heart: return T("Mỗi đợt hồi công trình yếu nhất ", "Heal the weakest building each wave ") + p([25, 40, 60])
        case .bond: return T("Đồng đội đánh mạnh thêm ", "Your buddy hits harder by ") + p([40, 80, 130])
        case .horn: return T("Chiêu đồng đội hồi nhanh hơn ", "Buddy skill cools faster by ") + p([20, 35, 50])
        case .swift: return T("Minh chạy nhanh thêm \([20, 35, 50][i])%, vung nhanh hơn", "Minh runs +\([20, 35, 50][i])% and swings faster")
        case .bag: return p([25, 40, 60]) + T(" zombie rơi thêm đồ", " of zombies drop supplies")
        case .luck: return T("Than hồng cuối lượt thêm ", "Embers at the end +") + p([15, 30, 50])
        case .scrap: return T("Đồ nhận sau mỗi đợt thêm ", "Supplies after each wave +") + p([25, 50, 80])
        case .start: return T("Tặng ngay một công trình", "Get a building right now")
        }
    }
    var color: Color {
        switch self {
        case .heavy, .quick, .pierce, .crit, .wide, .echo, .swift: return Theme.yellow
        case .tower, .reload, .shot, .range, .fire, .twin: return Theme.sky
        case .wall, .mend, .guardFire, .trap, .heart: return Theme.grass
        default: return Color(red: 1, green: 0.8, blue: 0.76)
        }
    }
    var image: String { "k_" + rawValue }
}

extension Combo {
    var name: String {
        switch self {
        case .flame: return T("Tháp Hỏa", "Flame Tower")
        case .whirl: return T("Bão Gậy", "Whirlwind")
        case .star: return T("Đạn Sao", "Star Shot")
        case .thorn: return T("Rào Gai", "Thorn Wall")
        case .rain: return T("Mưa Đạn", "Bullet Rain")
        case .spin: return T("Lốc Gậy", "Whirling Run")
        case .undying: return T("Lửa Bất Khuất", "Undying Flame")
        case .hoard: return T("Kho Báu", "Treasure Hoard")
        }
    }
    var about: String {
        switch self {
        case .flame: return T("Lửa lan sang zombie đứng gần", "Fire spreads to nearby zombies")
        case .whirl: return T("Mỗi cú gậy quét trúng cả bầy", "Every swing hits the whole pack")
        case .star: return T("Đạn xuyên cả hàng, càng xa càng đau", "Shots pierce the whole line")
        case .thorn: return T("Zombie đánh rào thì tự đau", "Zombies hurt themselves on fences")
        case .rain: return T("Tháp luôn bắn hai viên", "Towers always fire twice")
        case .spin: return T("Vừa chạy vừa quét gậy quanh mình", "Minh swings while running")
        case .undying: return T("Lửa trại hồi 8% sau mỗi đợt", "The fire heals 8% every wave")
        case .hoard: return T("Nhiều đồ và Than hồng hơn", "More supplies and embers")
        }
    }
}

extension NightLaw {
    var name: String { [T("Đêm Sương Mù", "Foggy Night"), T("Đêm Chạy Nhanh", "Rush Night"), T("Đêm Đồ Sộ", "Giant Night"), T("Đêm Nhiều Gỗ", "Timber Night"), T("Đêm Sắt Vụn", "Scrap Night"), T("Đêm Lửa Ấm", "Warm Night"), T("Đêm Cuồng Nộ", "Raging Night")][rawValue] }
    var about: String { [T("Tháp nhìn gần hơn 12%", "Tower range -12%"), T("Zombie nhanh hơn mà yếu hơn", "Zombies are faster but weaker"), T("Zombie khỏe hơn mà chậm hơn", "Zombies are tougher but slower"), T("Nhiều Gỗ, ít Sắt", "More wood, less scrap"), T("Nhiều Sắt, ít Gỗ", "More scrap, less wood"), T("Lửa trại hồi sau mỗi đợt", "The fire heals each wave"), T("Zombie đánh đau, Than hồng thêm 20%", "Zombies hit harder, embers +20%")][rawValue] }
}

extension AllyBook {
    static func skillName(_ look: Int) -> String {
        [T("Rìu quét!", "Axe sweep!"), T("Tăng tốc máy!", "Overdrive!"), T("Ăn no đánh khỏe!", "Full bellies!"), T("Hai muỗng!", "Double spoon!"), T("Phát thanh!", "On air!"), T("Xung điện!", "Shockwave!"), T("Lên tàu nào!", "All aboard!"), T("Bẫy dây!", "Rope trap!"), T("Lò bánh!", "Hot oven!"), T("Gia cố!", "Reinforce!"), T("Nồi súp!", "Soup's on!"), T("Báo động!", "Alarm!")][look % 12]
    }
    static func about(_ look: Int) -> String {
        [T("Rìu quét cả nhóm", "Hits a whole group"), T("Tháp bắn gần gấp đôi trong 7 giây", "Towers fire almost twice as fast for 7s"), T("Cả đội đánh mạnh thêm 40%", "Everyone hits 40% harder"), T("Đánh hai con nguy hiểm nhất", "Hits the two most dangerous"), T("Làm chậm tất cả zombie", "Slows every zombie"), T("Làm choáng một vùng", "Stuns an area"), T("Minh chạy và đánh nhanh hơn", "Minh runs and hits faster"), T("Giữ chân cả nhóm 3 giây", "Holds a group for 3s"), T("Vùng lửa đốt zombie", "A burning zone"), T("Sửa và bọc thêm mọi công trình", "Repairs and armors all buildings"), T("Hồi công trình yếu nhất và lửa trại", "Heals the weakest building and the fire"), T("Tháp bắn xa và đau hơn", "Towers shoot farther and harder")][look % 12]
    }
}

extension Dish {
    var name: String { [T("Cơm tấm", "Broken rice"), T("Phở bò", "Beef pho"), T("Bánh mì", "Banh mi"), T("Plov", "Plov"), T("Trà mate", "Mate tea"), T("Súp rau", "Veggie soup"), T("Cơm nắm", "Rice ball"), T("Bánh chuối", "Banana cake"), T("Bánh lò Morocco", "Moroccan khobz"), T("Xôi xoài", "Mango sticky rice"), T("Cà ri", "Curry"), T("Bánh ngô", "Corn bread")][rawValue] }
    var about: String { [T("Minh đánh mạnh thêm 12%", "Minh hits 12% harder"), T("Mỗi đợt hồi công trình yếu nhất", "Heals the weakest building each wave"), T("Zombie rơi thêm đồ", "Zombies drop more"), T("Đồng đội mạnh thêm 25%", "Buddy +25%"), T("Chiêu hồi nhanh hơn 12%", "Skill cools 12% faster"), T("Công trình thêm 12% máu", "Buildings +12% health"), T("Minh chạy nhanh thêm 15%", "Minh runs 15% faster"), T("Tháp bắn nhanh thêm 10%", "Towers fire 10% faster"), T("Thêm 12% chí mạng", "+12% critical"), T("Hàng rào thêm 25% máu", "Fences +25% health"), T("Minh vung nhanh thêm 10%", "Minh swings 10% faster"), T("Qua đợt 5 thêm 2 Than hồng", "+2 embers past wave 5")][rawValue] }
}

enum TreeText {
    static let icon = ["", "k_heavy", "k_quick", "k_tower", "k_guardFire", "k_bag", "k_swift", "k_wall", "k_bond", "k_mend", "tower", "k_fire", "card_more", "k_crit", "k_luck", "log", "gear", "k_horn", "k_heart", "card_more", "tower", "k_pierce", "k_trap", "ember", "firetree"]
    static func name(_ i: Int) -> String {
        [T("", ""), T("Gậy Cứng", "Hard Stick"), T("Tay Nhanh", "Quick Hands"), T("Tháp Vững", "Steady Tower"), T("Lửa Bền", "Lasting Fire"), T("Túi Nhỏ", "Small Bag"), T("Bước Chân", "Light Feet"), T("Hàng Rào Chắc", "Firm Fence"), T("Người Đồng Hành", "Companion"), T("Tay Sửa Chữa", "Fixer"), T("Tháp Khởi Đầu", "Starting Tower"), T("Lửa Đầu Nòng", "Muzzle Fire"), T("Chọn Lại", "Redraw"), T("Mắt Tinh", "Keen Eye"), T("Kho Than", "Ember Store"), T("Gỗ Dự Trữ", "Spare Wood"), T("Sắt Dự Trữ", "Spare Scrap"), T("Đồng Đội Nhanh", "Quick Buddy"), T("Lửa Hồi Sinh", "Reviving Fire"), T("Thẻ Dự Phòng", "Extra Card"), T("Tháp Thứ Hai", "Second Tower"), T("Gậy Xuyên", "Piercing Stick"), T("Trại Bền Bỉ", "Tough Camp"), T("Kho Báu Lớn", "Big Treasure"), T("Ngọn Lửa Bất Diệt", "Eternal Flame")][i]
    }
    static func about(_ i: Int) -> String {
        ["", T("Minh đánh mạnh thêm 8%", "Minh hits 8% harder"), T("Minh vung nhanh thêm 8%", "Minh swings 8% faster"), T("Tháp mạnh thêm 8%", "Towers +8%"), T("Lửa trại thêm 10% máu khi Gác đêm", "Campfire +10% health on night watch"), T("Thêm 5% zombie rơi đồ khi Gác đêm", "5% more drops on night watch"), T("Minh chạy nhanh thêm 8%", "Minh runs 8% faster"), T("Hàng rào thêm 15% máu", "Fences +15% health"), T("Đồng đội mạnh thêm 15%", "Buddy +15%"), T("Sửa công trình khỏe hơn 25%", "Repairs +25%"), T("Gác đêm có sẵn một Tháp", "Start night watch with a tower"), T("Tháp có 8% cơ hội đốt cháy", "Towers have 8% burn chance"), T("Mỗi lượt được đổi thẻ một lần", "Redraw cards once per run"), T("Minh có 8% chí mạng", "Minh has 8% critical"), T("Than hồng nhận thêm 10%", "Embers +10%"), T("Bắt đầu Gác đêm thêm 40 Gỗ", "Start night watch with +40 wood"), T("Bắt đầu Gác đêm thêm 30 Sắt", "Start night watch with +30 scrap"), T("Chiêu đồng đội hồi nhanh hơn 10%", "Buddy skill 10% faster"), T("Lửa hồi 2% sau mỗi đợt", "Fire heals 2% each wave"), T("Sau đợt 5 được chọn 1 trong 4 thẻ", "Pick from 4 cards after wave 5"), T("Gác đêm có sẵn hai Tháp", "Start night watch with two towers"), T("Mỗi cú gậy trúng thêm 1 con", "Each swing hits 1 more"), T("Công trình đỡ đau 10%", "Buildings take 10% less"), T("Qua đợt 10 thêm 8 Than hồng", "+8 embers past wave 10"), T("Lửa trại cháy rực rỡ, thêm cây đèn trung tâm", "A brilliant campfire and a grand lamp")][i]
    }
    static let branch = [T("Minh", "Minh"), T("Tháp", "Tower"), T("Trại", "Camp"), T("Bạn", "Buddy"), T("Gom", "Loot")]
}

private let decorNames: [(String, String)] = [("Đèn lồng Hội An", "Hoi An lanterns"), ("Ghế gỗ", "Wooden bench"), ("Bàn ăn dài", "Long table"), ("Giá dụng cụ", "Tool rack"), ("Biển tên trại", "Camp sign"), ("Cờ trại", "Camp flag"), ("Chậu cây", "Potted plant"), ("Giàn hoa", "Flower arch"), ("Đèn dầu", "Oil lamp"), ("Thùng thư", "Mailbox"), ("Kệ radio", "Radio shelf"), ("Bếp ngoài trời", "Outdoor stove"), ("Thảm ngồi", "Picnic mat"), ("Chuông gió", "Wind chime"), ("Bảng ảnh", "Photo board"), ("Cây đèn lớn", "Grand lamp")]
private let decorHow: [(String, String)] = [("Xong chương 1 Sổ tay", "Finish notebook chapter 1"), ("Làm 3 việc trinh sát", "Do 3 scout jobs"), ("Nấu 3 món", "Cook 3 dishes"), ("Thân với Nina cấp 2", "Bond 2 with Nina"), ("Vượt 5 ải", "Beat 5 stages"), ("Vượt kỷ lục đầu tiên", "Beat your first rival"), ("Gác đêm một lần", "One night watch"), ("Làm 12 việc trinh sát", "Do 12 scout jobs"), ("Vượt 10 ải", "Beat 10 stages"), ("Trò chuyện 5 lần", "Have 5 chats"), ("Nghe 3 đoạn radio", "Hear 3 radio clips"), ("Nấu 6 món", "Cook 6 dishes"), ("Gác đêm 10 lần", "10 night watches"), ("Tìm 4 thẻ kết hợp", "Find 4 combos"), ("Trại có 8 người", "Have 8 people"), ("Mở hết Cây Lửa", "Complete the Fire Tree")]

func decorName(_ i: Int) -> String { T(decorNames[i].0, decorNames[i].1) }

extension CampModel {
    var law: NightLaw { camp.law(Int((now + Double(TimeZone.current.secondsFromGMT())) / 86400)) }

    func setAlly(_ id: Int?) { var n = camp.night; n.ally = n.ally == id ? nil : id; camp.edit { $0.night = n }; Sound.play("ui_tap"); persist(); objectWillChange.send() }
    func setTier(_ d: Int) { var n = camp.night; n.pick = min(max(1, n.pick + d), n.tier); camp.edit { $0.night = n }; Sound.play("ui_tap"); persist(); objectWillChange.send() }
    func startNight() { panel = nil; playNight() }
    func finishNight(_ r: NightRun) -> Camp.NightReport { defer { persist(); refreshStage(); objectWillChange.send() }; return camp.finishNight(r) }
    func buyNode(_ i: Int) { if camp.buyNode(i) { Sound.play(i == 24 ? "unlock" : "ember"); Sound.midHaptic(); if i == 24 { Sound.winHaptic() }; persist(); refreshStage(); objectWillChange.send() } else { Sound.play("ui_no") } }
    func feedFlame() { if camp.feedFlame() { Sound.play("ember"); Sound.tapHaptic(); persist(); objectWillChange.send() } else { Sound.play("ui_no") } }
    func cook(_ d: Dish) { if camp.cook(d) { Sound.play("food"); Sound.midHaptic(); persist(); refreshStage(); objectWillChange.send() } else { Sound.play("ui_no") } }
    func claimAlbum(_ a: Camp.Album) { if camp.claimAlbum(a) != nil { Sound.play("reward"); Sound.tapHaptic(); persist(); objectWillChange.send() } }
    var nightDot: Bool { camp.treeDot || Camp.Album.allCases.contains { camp.albumGift($0) != nil } }

    func nightShot(_ name: String) {
        camp.edit { s in
            var n = NightSave()
            n.embers = 46; n.best = 7; n.runs = 9; n.tier = 3; n.pick = 2; n.bests = [12, 7, 0]; n.ally = 1
            n.tree = [1, 2, 3, 4, 5, 7, 8, 14]; n.beaten = [3, 10, 11]; n.combos = ["whirl", "flame", "star"]; n.cooked = [0, 1, 3]; n.dish = 1
            n.foes = ["shambler": 240, "runner": 120, "blanket": 31, "sneezer": 18, "stilts": 9, "gate": 2]; n.nights = ["1": 6]; n.finds = 4; n.runs = 10
            s.night = n
        }
        switch name {
        case "night": panel = .night
        case "tree": panel = .tree
        case "cook": camp.edit { $0.night?.dish = nil }; panel = .cook
        case "album": panel = .album
        default: break
        }
    }
}

struct Ember: View {
    let n: Int
    var size: CGFloat = 20
    var body: some View {
        HStack(spacing: 4) {
            Image("ember").resizable().scaledToFit().frame(width: size * 1.3, height: size * 1.3)
            Text("\(n)").font(Theme.title(size)).monospacedDigit().lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(T("\(n) Than hồng", "\(n) embers"))
    }
}

private let dusk = Color(red: 0.42, green: 0.47, blue: 0.75)

/// Nút Gác đêm ở trại: luôn sẵn sàng, không cần chờ gì.
struct NightButton: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        Button { Sound.play("ui_open"); model.panel = .night } label: {
            VStack(spacing: -4) {
                Text(T("Gác đêm", "Night")).font(Theme.title(22))
                Text(model.camp.night.best > 0 ? T("Kỷ lục \(model.camp.night.best)", "Best \(model.camp.night.best)") : T("Chơi ngay", "Play now")).font(Theme.hand(16))
            }
            .foregroundColor(Theme.white).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 7)
            .frame(maxWidth: .infinity).frame(height: 64).contentShape(Rectangle())
        }
        .buttonStyle(ChunkyStyle(fill: dusk))
        .overlay(alignment: .topTrailing) { if model.nightDot { Dot().offset(x: 5, y: -5) } }
        .overlay(alignment: .bottomTrailing) { if model.camp.night.runs == 0, model.panel == nil, !model.scene, !model.camp.bookReady { Hand().offset(x: 4, y: 30) } }
    }
}

private func portrait(_ look: Int) -> String { look == 0 ? "tu_walk2" : "p_\(look)" }

/// Chọn một người trong trại đi cùng: dùng chung cho Gác đêm và đi ải.
struct BuddyPicker: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp, n = c.night
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(T("Ai đi cùng?", "Who's coming?")).font(Theme.title(17))
                Spacer()
                if let a = c.nightAlly { Text(AllyBook.about(a.look)).font(Theme.hand(16)).lineLimit(1).minimumScaleFactor(0.6) } else { Text(T("Chạm để rủ một người", "Tap someone to invite")).font(Theme.hand(16)).foregroundColor(Theme.danger) }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(c.state.people.filter { !($0.id == 0 && c.scoutAway) }, id: \.id) { p in
                        Button { model.setAlly(p.id) } label: {
                            VStack(spacing: -2) {
                                Image(portrait(p.look)).resizable().scaledToFit().frame(width: 52, height: 54)
                                HStack(spacing: 1) {
                                    Image("heart").resizable().scaledToFit().frame(width: 14)
                                    Text("\(c.bond(p))").font(Theme.title(13))
                                }
                            }
                            .frame(width: 64, height: 80).panel(n.ally == p.id ? Theme.yellow : Theme.white, radius: 14, line: n.ally == p.id ? 4 : 2).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel(p.name)
                    }
                }
                .padding(4)
            }
        }
    }
}

struct NightSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp, n = c.night
        Sheet(title: T("Gác đêm", "Night watch"), close: { model.panel = nil }) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.law.name).font(Theme.title(19))
                    Text(model.law.about).font(Theme.hand(17)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Ember(n: n.embers, size: 22)
            }
            .padding(.horizontal, 14).padding(.vertical, 8).panel(Theme.sky, radius: 16)
            if let r = c.nextRival {
                HStack(spacing: 10) {
                    Image(portrait(r.look)).resizable().scaledToFit().frame(width: 50, height: 58)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(T("\(Person(id: r.look).name) từng giữ được \(r.wave) đợt", "\(Person(id: r.look).name) once held \(r.wave) waves")).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(T("Bạn: \(n.best) đợt. Vượt qua nhé!", "You: \(n.best) waves. Beat it!")).font(Theme.hand(17))
                    }
                    Spacer(minLength: 0)
                    Ember(n: r.ember, size: 17)
                }
                .padding(.horizontal, 12).frame(height: 68).panel(radius: 16)
            }
            BuddyPicker()
            HStack(spacing: 8) {
                chip(n.dish.flatMap { Dish(rawValue: $0) }.map { "d_\($0.rawValue)" } ?? "i_food", n.dish.flatMap { Dish(rawValue: $0)?.name } ?? T("Nấu món", "Cook"), false) { model.panel = .cook }
                chip("firetree", T("Cây Lửa", "Fire Tree"), c.treeDot) { model.panel = .tree }
                chip("i_book", T("Sưu tập", "Album"), Camp.Album.allCases.contains { c.albumGift($0) != nil }) { model.panel = .album }
            }
            HStack(spacing: 10) {
                if n.tier > 1 {
                    HStack(spacing: 2) {
                        arrow("minus", n.pick > 1) { model.setTier(-1) }
                        VStack(spacing: -4) { Text(T("Bậc", "Tier")).font(Theme.hand(15)); Text("\(n.pick)").font(Theme.title(24)) }.frame(width: 38)
                        arrow("plus", n.pick < n.tier) { model.setTier(1) }
                    }
                    .frame(height: 60).panel(radius: 18)
                }
                BigButton(title: T("Bắt đầu", "Start"), height: 60, size: 28) { model.startNight() }
            }
            Text(n.tier > 1 ? T("Bậc cao: zombie khỏe hơn, Than hồng nhiều hơn. Qua 10 đợt mở bậc kế.", "Higher tiers: tougher zombies, more embers. Hold 10 waves to open the next.") : T("Chơi bao nhiêu lượt cũng được. Thua vẫn giữ Than hồng.", "Play as often as you like. You keep your embers even if you lose."))
                .font(Theme.hand(16)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func chip(_ image: String, _ name: String, _ dot: Bool, _ f: @escaping () -> Void) -> some View {
        Button { Sound.play("ui_open"); f() } label: {
            HStack(spacing: 5) {
                Image(image).resizable().scaledToFit().frame(width: 30, height: 32)
                Text(name).font(Theme.title(15)).lineLimit(1).minimumScaleFactor(0.55)
            }
            .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 48).panel(radius: 15).contentShape(Rectangle())
        }
        .buttonStyle(.plain).overlay(alignment: .topTrailing) { if dot { Dot().offset(x: 3, y: -4) } }
    }
    private func arrow(_ s: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Image(systemName: s).font(.system(size: 17, weight: .black)).foregroundColor(Theme.ink.opacity(on ? 1 : 0.25)).frame(width: 40, height: 58).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(!on)
    }
}

/// Sau mỗi đợt: chọn 1 trong 3 thẻ.
struct DraftView: View {
    @EnvironmentObject var model: GameModel
    var body: some View {
        if let r = model.night {
            ZStack {
                Theme.ink.opacity(0.72).ignoresSafeArea()
                VStack(spacing: shortScreen ? 9 : 14) {
                    Spacer(minLength: 0)
                    Text(T("Giữ được \(r.cleared) đợt!", "\(r.cleared) waves held!")).font(Theme.title(34)).foregroundColor(Theme.yellow)
                    Text(T("Chọn một thẻ", "Pick a card")).font(Theme.hand(22)).foregroundColor(Theme.white)
                    ForEach(Array(r.offer.enumerated()), id: \.element) { i, c in CardRow(card: c, run: r, delay: Double(i) * 0.08) }
                    if !r.combos.isEmpty || !r.cards.isEmpty { Owned(run: r) }
                    HStack(spacing: 12) {
                        if r.rerolls > 0 { BigButton(title: T("Đổi thẻ", "Redraw"), fill: Theme.white, height: 50, size: 20) { model.reroll() } }
                        BigButton(title: T("Nghỉ, mang về \(r.embers) Than", "Stop with \(r.embers) embers"), fill: Theme.white, height: 50, size: 19) { model.endNight() }
                    }
                    .padding(.top, 2)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22)
            }
        }
    }
}

private struct CardRow: View {
    @EnvironmentObject var model: GameModel
    let card: NightCard
    let run: NightRun
    let delay: Double
    @State private var on = false
    var body: some View {
        let l = (run.cards[card] ?? 0) + 1, k = run.hint(card)
        Button { model.pick(card) } label: {
            HStack(spacing: 12) {
                Image(card.image).resizable().scaledToFit().frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(card.name).font(Theme.title(22)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        HStack(spacing: 3) { ForEach(0..<3, id: \.self) { i in Circle().fill(i < l ? Theme.flame : Theme.white).overlay(Circle().stroke(Theme.ink, lineWidth: 2)).frame(width: 13, height: 13) } }
                    }
                    Text(card.about(l)).font(Theme.hand(18)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if let k = k {
                        Text(T("Ghép ra: ", "Combines into: ") + (model.camp.camp.knows(k) || run.combos.contains(k) ? k.name : "???")).font(Theme.title(14)).foregroundColor(Theme.danger)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 6).frame(maxWidth: .infinity).frame(minHeight: shortScreen ? 84 : 94)
        }
        .buttonStyle(ChunkyStyle(fill: card.color, radius: 22))
        .scaleEffect(on ? 1 : 0.7).opacity(on ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.32, dampingFraction: 0.65).delay(delay)) { on = true } }
    }
}

private struct Owned: View {
    let run: NightRun
    var body: some View {
        VStack(spacing: 6) {
            if let f = run.combos.last { Text(f.name + ": " + f.about).font(Theme.title(15)).foregroundColor(Theme.yellow).lineLimit(1).minimumScaleFactor(0.6) }
            HStack(spacing: 5) {
                ForEach(NightCard.allCases.filter { run.cards[$0] != nil }.prefix(10), id: \.self) { c in
                    Image(c.image).resizable().scaledToFit().padding(3).frame(width: 30, height: 30).background(Circle().fill(c.color)).overlay(Circle().stroke(Theme.ink, lineWidth: 1.5))
                        .overlay(alignment: .bottomTrailing) { if run.cards[c]! > 1 { Text("\(run.cards[c]!)").font(Theme.title(12)).foregroundColor(Theme.white).padding(.horizontal, 3).background(Capsule().fill(Theme.ink)).offset(x: 4, y: 4) } }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct SkillButton: View {
    @EnvironmentObject var model: GameModel
    var body: some View {
        let look = model.game.ally?.look ?? 0, on = model.skill >= 1
        Button { model.useSkill() } label: {
            ZStack {
                Circle().fill(on ? Theme.yellow : Theme.white)
                Image(portrait(look)).resizable().scaledToFit().padding(9).opacity(on ? 1 : 0.55)
                Circle().stroke(Theme.ink, lineWidth: 4)
                Circle().trim(from: 0, to: model.skill).stroke(Theme.flame, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(4)
            }
            .frame(width: 74, height: 74).contentShape(Circle())
        }
        .buttonStyle(.plain).disabled(!on)
        .modifier(Bob(amount: on ? 2.5 : 0))
        .accessibilityLabel(T("Chiêu của đồng đội: ", "Buddy skill: ") + AllyBook.about(look))
    }
}

/// Báo trước đợt kế có những con nào.
struct NextWave: View {
    @EnvironmentObject var model: GameModel
    let wave: Int
    var body: some View {
        if model.balance.waves.indices.contains(wave) {
            let w = model.balance.waves[wave]
            HStack(spacing: 8) {
                Text(T("Đợt kế", "Next")).font(Theme.title(15))
                item(.shambler, w.shambler); item(.runner, w.runner)
                ForEach(EnemyKind.allCases.filter { (w.extra?[$0.rawValue] ?? 0) > 0 }, id: \.self) { item($0, w.extra?[$0.rawValue] ?? 0) }
            }
            .foregroundColor(Theme.ink).padding(.horizontal, 12).frame(height: 46).panel(w.extra?.keys.contains { EnemyKind(rawValue: $0)?.boss == true } == true ? Color(red: 1, green: 0.78, blue: 0.7) : Theme.white, radius: 15)
        }
    }
    @ViewBuilder private func item(_ k: EnemyKind, _ n: Int) -> some View {
        if n > 0 { HStack(spacing: 1) { Image(k.picture).resizable().scaledToFit().frame(width: 34, height: 34); Text("\(n)").font(Theme.title(16)) }.accessibilityLabel("\(n) \(k.name)") }
    }
}

struct NightResult: View {
    @EnvironmentObject var model: GameModel
    @State private var shown = 0
    var body: some View {
        let g = model.nightGain, c = model.camp.camp
        ZStack(alignment: .bottom) {
            Theme.ink.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 11) {
                Text(g.wave == 0 ? T("Lửa tắt sớm quá!", "Out too soon!") : T("Giữ được \(g.wave) đợt!", "You held \(g.wave) waves!")).font(Theme.title(34)).lineLimit(1).minimumScaleFactor(0.6)
                if g.record { tag(T("Kỷ lục mới!", "New record!"), Theme.yellow) }
                HStack(spacing: 14) {
                    ZStack {
                        Image("fx_shine").resizable().scaledToFit().frame(height: 92).modifier(Spin())
                        Image("ember").resizable().scaledToFit().frame(height: 62).modifier(Bob(amount: 2))
                    }
                    .frame(width: 96, height: 84)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("+\(shown)").font(Theme.title(40)).monospacedDigit().contentTransition(.numericText()).lineLimit(1).fixedSize()
                        Text(T("Than hồng", "embers")).font(Theme.hand(20)).lineLimit(1).fixedSize()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).panel(radius: 18)
                if !g.goods.isEmpty { GoodsRow(goods: g.goods).padding(.horizontal, 16).frame(height: 42).panel(radius: 14) }
                if let f = g.find { FindRow(find: f) }
                ForEach(g.rivals.suffix(g.find == nil && !shortScreen ? 2 : 1), id: \.self) { l in
                    HStack(spacing: 10) {
                        Image(portrait(l)).resizable().scaledToFit().frame(width: 44, height: 50)
                        Text(rivalLine(l)).font(Theme.hand(18)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 5).panel(Theme.grass, radius: 16)
                }
                if let k = g.newCombos.first.flatMap({ Combo(rawValue: $0) }) { tag(T("Thẻ kết hợp mới: ", "New combo: ") + k.name, Theme.sky) }
                if g.tierUp { tag(T("Mở bậc đêm \(c.night.tier)!", "Night tier \(c.night.tier) unlocked!"), Theme.yellow) }
                if g.bondUp, let a = c.nightAlly { tag(T("\(a.name) thân với bạn hơn", "\(a.name) grew closer to you"), Color(red: 1, green: 0.8, blue: 0.76)) }
                if let r = c.nextRival { Text(T("Kế tiếp: \(Person(id: r.look).name), \(r.wave) đợt", "Next: \(Person(id: r.look).name), \(r.wave) waves")).font(Theme.hand(19)) }
                BigButton(title: T("Gác lượt nữa", "Go again"), height: 60, size: 27) { model.playNight() }
                HStack(spacing: 12) {
                    BigButton(title: T("Cây Lửa", "Fire Tree"), fill: c.treeDot ? Theme.grass : Theme.white, height: 50, size: 20) { model.camp.panel = .tree; model.goHome() }
                    BigButton(title: T("Về trại", "Camp"), fill: Theme.white, height: 50, size: 20) { model.goHome() }
                }
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 22).padding(.top, 16).padding(.bottom, shortScreen ? 18 : 36)
            .background(ZStack {
                SketchRect(radius: 28).fill(Theme.sand)
                PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
                SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
            }.padding(.horizontal, -4).padding(.bottom, -40))
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.25)) { shown = g.embers } }
    }
    private func tag(_ s: String, _ c: Color) -> some View { Text(s).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 14).frame(height: 36).panel(c, radius: 13) }
    private func rivalLine(_ l: Int) -> String {
        [T("Bác Anton: Ừm. Giỏi hơn bác hồi trẻ rồi.", "Anton: Hm. Better than I ever was."), T("Nina: Khoan, em có gian lận không đó?", "Nina: Wait, did you cheat?"), T("Chú Karim: Phải ăn mừng! Chú nấu thêm nồi nữa!", "Karim: We celebrate! One more pot!"), T("Theo: Trời ơi, dạy em với!", "Theo: Whoa, teach me!"), T("Cô Sina: Cô sẽ phát tin này khắp thế giới!", "Sina: The whole world will hear about this!"), T("Ama: Kỷ lục của chị! Được, chị phục.", "Ama: My record! Fine, respect."), T("Bà Asha: Kính thưa quý khách, có người vượt mặt bà!", "Asha: Attention, someone passed me!"), T("Arun: Ngày mai anh gỡ lại nhé.", "Arun: I'll win it back tomorrow."), T("Idris: Phần thưởng là ổ bánh to nhất.", "Idris: You earned the biggest loaf."), T("Cô Ewa: Ghi nhận. Giờ thì đi nghỉ.", "Ewa: Noted. Now go rest."), T("Bà Rosa: Giỏi quá! Lại đây ăn thêm.", "Rosa: So good! Come eat."), T("Mila: Chị phải bấm chuông mừng mới được!", "Mila: This deserves a bell!")][l % 12]
    }
}

/// Thứ nhặt được sau đêm gác: công thức thẻ hoặc vật kể chuyện.
private struct FindRow: View {
    let find: Int
    var body: some View {
        let c = Camp.recipe(find), n = Tales.notes[(find / 2) % Tales.notes.count]
        HStack(spacing: 10) {
            Image(c.map { "x_" + $0.rawValue } ?? "i_book").resizable().scaledToFit().frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 0) {
                Text(c.map { T("Công thức mới: ", "New recipe: ") + $0.name } ?? T("Nhặt được: ", "Found: ") + n.name).font(Theme.title(17)).lineLimit(1).minimumScaleFactor(0.6)
                Text(c.map { $0.parts.0.name + " + " + $0.parts.1.name + ". " + $0.about } ?? n.text).font(Theme.hand(17)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 7).panel(Theme.paper, radius: 16)
    }
}

struct TreeSheet: View {
    @EnvironmentObject var model: CampModel
    @State private var pick = 1
    var body: some View {
        let c = model.camp, st = c.treeState(pick)
        Sheet(title: T("Cây Lửa", "Fire Tree"), close: { model.panel = nil }) {
            HStack { Text(T("Mạnh lên mãi mãi, cả khi đi ải.", "Permanent power, in stages too.")).font(Theme.hand(18)); Spacer(); Ember(n: c.night.embers, size: 22) }
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<5, id: \.self) { b in
                    VStack(spacing: shortScreen ? 4 : 7) {
                        if b == 4 { node(24) }
                        ForEach(FireTree.branches[b].reversed(), id: \.self) { node($0) }
                        Text(TreeText.branch[b]).font(Theme.title(14))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 10) {
                Image(TreeText.icon[pick]).resizable().scaledToFit().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 0) {
                    Text(TreeText.name(pick)).font(Theme.title(19))
                    Text(TreeText.about(pick)).font(Theme.hand(17)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if st.own { Text(T("Đã thắp", "Lit")).font(Theme.title(17)) } else {
                    Button { model.buyNode(pick) } label: { Ember(n: FireTree.cost[pick], size: 19).padding(.horizontal, 12).frame(height: 46).panel(st.open && c.night.embers >= FireTree.cost[pick] ? Theme.yellow : Color(white: 0.88), radius: 14).contentShape(Rectangle()) }.buttonStyle(.plain)
                }
            }
            .foregroundColor(Theme.ink).padding(.horizontal, 12).padding(.vertical, 8).frame(minHeight: 72).panel(radius: 17)
            Button { pick = 24; if c.night.tree.contains(24) || c.night.tree.count >= 12 { model.feedFlame() } } label: {
                HStack(spacing: 8) {
                    Image("firetree").resizable().scaledToFit().frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: -2) {
                        Text(T("Ngọn lửa cấp \(c.flame)", "Flame level \(c.flame)")).font(Theme.title(18))
                        Text(c.night.tree.count >= 12 ? T("Mỗi cấp cả đội mạnh thêm 2%, không giới hạn", "+2% power per level, no limit") : T("Thắp 12 nút để mở", "Light 12 nodes to open")).font(Theme.hand(16))
                    }
                    Spacer(minLength: 0)
                    if c.night.tree.count >= 12 { Ember(n: c.flameCost, size: 18) }
                }
                .foregroundColor(Theme.ink).padding(.horizontal, 12).frame(height: 56).panel(c.night.tree.count >= 12 && c.night.embers >= c.flameCost ? Theme.yellow : Theme.white, radius: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
    private func node(_ i: Int) -> some View {
        let s = model.camp.treeState(i), can = s.open && !s.own && model.camp.night.embers >= FireTree.cost[i], w: CGFloat = shortScreen ? 46 : 54
        return Button { if pick == i, can { model.buyNode(i) } else { Sound.play("ui_tap"); pick = i } } label: {
            Image(TreeText.icon[i]).resizable().scaledToFit().padding(7).frame(width: w, height: w)
                .saturation(s.own || s.open ? 1 : 0).opacity(s.own ? 1 : s.open ? 0.85 : 0.3)
                .background(Circle().fill(s.own ? Theme.flame.opacity(0.55) : can ? Theme.yellow : Theme.white))
                .overlay(Circle().stroke(pick == i ? Theme.danger : Theme.ink, lineWidth: pick == i ? 4 : 2.5)).contentShape(Circle())
        }
        .buttonStyle(.plain).accessibilityLabel(TreeText.name(i))
    }
}

struct CookSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        Sheet(title: T("Bếp quê", "Home cooking"), close: { model.panel = .night }) {
            Text(c.level(.kitchen) == 0 ? T("Dựng Bếp (Lửa trại cấp 3) để nấu.", "Set up the Kitchen (Campfire 3) to cook.") : c.night.dish.flatMap { Dish(rawValue: $0) }.map { T("Món tối nay: ", "Tonight: ") + $0.name + ". " + $0.about } ?? T("Nấu một món cho lượt Gác đêm kế, tốn \(c.dishFood) Đồ ăn.", "Cook one dish for your next night watch, \(c.dishFood) food."))
                .font(Theme.hand(19)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Dish.allCases, id: \.rawValue) { d in
                    let ok = c.canCook(d), can = ok && c.night.dish == nil && c.state.goods.food >= c.dishFood
                    Button { model.cook(d) } label: {
                        VStack(spacing: 0) {
                            Image("d_\(d.rawValue)").resizable().scaledToFit().frame(height: shortScreen ? 38 : 50).saturation(ok ? 1 : 0).opacity(ok ? 1 : 0.35)
                            Text(d.name).font(Theme.title(14)).lineLimit(1).minimumScaleFactor(0.6)
                            Text(ok || c.level(.kitchen) == 0 ? d.about : T("Cần ", "Needs ") + Person(id: d.cook ?? 0).name).font(Theme.hand(13)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7).frame(height: 30)
                        }
                        .foregroundColor(Theme.ink).padding(5).frame(maxWidth: .infinity).panel(c.night.dish == d.rawValue ? Theme.grass : can ? Theme.white : Color(white: 0.9), radius: 14, line: 2).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).disabled(!can)
                }
            }
        }
    }
}

struct AlbumSheet: View {
    @EnvironmentObject var model: CampModel
    @State private var tab = Camp.Album.foes
    private func title(_ a: Camp.Album) -> String { a == .foes ? "Zombie" : a == .combos ? T("Thẻ ghép", "Combos") : a == .dishes ? T("Món quê", "Dishes") : T("Trang trí", "Decor") }
    var body: some View {
        let c = model.camp, n = c.albumCount(tab)
        Sheet(title: T("Sổ sưu tập", "Album"), close: { model.panel = nil }) {
            HStack(spacing: 6) {
                ForEach(Camp.Album.allCases, id: \.self) { a in
                    Button { Sound.play("ui_tap"); tab = a } label: { Text(title(a)).font(Theme.title(15)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity).frame(height: 40).panel(tab == a ? Theme.yellow : Theme.white, radius: 13, line: 2).contentShape(Rectangle()) }
                        .buttonStyle(.plain).overlay(alignment: .topTrailing) { if c.albumGift(a) != nil { Dot().offset(x: 2, y: -5) } }
                }
            }
            HStack(spacing: 10) {
                Bar(value: Double(n.0) / Double(n.1), color: Theme.grass).frame(height: 14)
                Text("\(n.0)/\(n.1)").font(Theme.title(17)).monospacedDigit()
            }
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: tab == .combos ? 2 : 3), spacing: 8) { cells }.padding(3)
            }
            .frame(height: shortScreen ? 290 : 380)
            if let g = c.albumGift(tab) { BigButton(title: T("Nhận \(g.ember) Than hồng", "Claim \(g.ember) embers"), height: 54, size: 22) { model.claimAlbum(tab) } }
            else { Text(T("Được nửa bộ: 15 Than hồng. Đủ bộ: 40.", "Half a set: 15 embers. Full set: 40.")).font(Theme.hand(17)) }
        }
    }
    @ViewBuilder private var cells: some View {
        let c = model.camp
        switch tab {
        case .foes: ForEach(EnemyKind.allCases, id: \.self) { k in cell(k.picture, c.night.foes[k.rawValue] != nil, k.name, c.night.foes[k.rawValue].map { T("Đã đánh thức \($0)", "Woken: \($0)") } ?? T("Chưa gặp", "Not met yet")) }
        case .combos: ForEach(Combo.allCases, id: \.self) { k in
            let on = c.night.combos.contains(k.rawValue), know = c.knows(k)
            cell("x_" + k.rawValue, on, know ? k.name : "???", know ? k.parts.0.name + " + " + k.parts.1.name : k.about)
        }
        case .dishes: ForEach(Dish.allCases, id: \.rawValue) { d in cell("d_\(d.rawValue)", c.night.cooked.contains(d.rawValue), d.name, c.night.cooked.contains(d.rawValue) ? T("Đã nấu", "Cooked") : d.cook.map { T("Học từ ", "From ") + Person(id: $0).name } ?? T("Món của Minh", "Minh's own")) }
        case .decor: ForEach(0..<Camp.decorCount, id: \.self) { i in cell(i == 0 ? "lantern" : "o_\(i)", c.hasDecor(i), T(decorNames[i].0, decorNames[i].1), T(decorHow[i].0, decorHow[i].1)) }
        }
    }
    private func cell(_ image: String, _ on: Bool, _ name: String, _ sub: String) -> some View {
        VStack(spacing: 0) {
            Image(image).resizable().scaledToFit().frame(height: 58).saturation(on ? 1 : 0).opacity(on ? 1 : 0.28)
            Text(name).font(Theme.title(14)).lineLimit(1).minimumScaleFactor(0.6)
            Text(sub).font(Theme.hand(13)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7).frame(height: 30)
        }
        .foregroundColor(Theme.ink).padding(6).frame(maxWidth: .infinity).panel(on ? Theme.white : Color(white: 0.92), radius: 14, line: 2)
    }
}
