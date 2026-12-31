import SwiftUI

/// Sổ tay của Minh, Bảng trinh sát, bong bóng chuyện, góc radio: phần nối luật với trại.
extension CampModel {
    // MARK: - Mỗi giây và mỗi lần đổi

    /// Bảng trinh sát dựng lên sau 10 phút đầu; trong 10 phút đầu thì Sổ tay tự ghi việc đã xong.
    func questBeat() {
        guard atCamp, !scene, panel == nil else { return }
        if ftu < .done {
            if ftu >= .stage1, camp.bookReady, toast == nil { claimBook() }
            return
        }
        if camp.state.board == nil, camp.state.stars[1] > 0 { raiseBoard() }
    }

    func refreshProps() {
        stage3D.show(.board, camp.state.board != nil)
        stage3D.show(.radio, camp.radioOpen && ftu == .done)
        for i in 0..<5 { stage3D.show(.lantern(i), i < camp.lanterns) }
        for i in 1..<Camp.decorCount { stage3D.show(.decor(i), ftu == .done && camp.hasDecor(i)) }
    }

    private func raiseBoard() {
        setScene(true)
        stage3D.shoot(x: -4, z: -1.4, k: 0.6, over: 1)
        after(0.9) { [self] in
            camp.openBoard(now: Date().timeIntervalSince1970)
            persist()
            refreshStage()
            stage3D.bounce(.board)
            let p = CampStage.propSpots[.board]!
            stage3D.burst(p.at, wide: p.width)
            Sound.play("build")
            Sound.midHaptic()
            say(T("Bảng trinh sát đã dựng!", "The scout board is up!"))
        }
        after(1.7) { Sound.play("unlock") }
        after(3) { [self] in stage3D.shoot(over: 1.2); setScene(false); objectWillChange.send() }
    }

    func noteBuilt(_ k: BuildKind) {
        if k == .tower, camp.state.builtTower != true { camp.edit { $0.builtTower = true }; persist() }
        if k == .fence, camp.state.builtFence != true { camp.edit { $0.builtFence = true }; persist() }
    }

    /// Đồ bay từ giữa màn hình về các ô đếm.
    func pour(_ g: Goods, from p: CGPoint? = nil) {
        let s = stage3D.size, o = p ?? CGPoint(x: s.width / 2, y: s.height * 0.62)
        for (icon, n) in [("log", g.wood), ("gear", g.iron), ("i_food", g.food)] where n > 0 {
            guard let to = stage3D.stocks[icon] else { continue }
            for i in 0..<min(5, 2 + n / 20) {
                stage3D.flies.append(CampStage.Fly(image: icon, from: CGPoint(x: o.x + CGFloat.random(in: -46...46), y: o.y + CGFloat.random(in: -22...22)), to: to, delay: Double(i) * 0.08))
            }
        }
    }

    // MARK: - Sổ tay

    func claimBook() {
        guard let t = camp.bookTask, let g = camp.claimBook() else { return }
        Sound.play(ftu < .done ? "task" : "reward")
        Sound.tapHaptic()
        if ftu < .done { say(T("Sổ tay: ", "Notebook: ") + bookName(t) + " ✓") } else { pour(g, from: CGPoint(x: stage3D.size.width / 2, y: stage3D.size.height * 0.8)) }
        persist()
        objectWillChange.send()
    }

    func openChapter() {
        page = camp.bookChapter
        guard let g = camp.openChapter() else { return }
        Sound.play("chest")
        Sound.winHaptic()
        chapterGain = g
        panel = .chapter
        persist()
        objectWillChange.send()
    }

    /// Đóng trang truyện: đồ bay về kho, camera nhìn cây đèn lồng mới, cả trại reo.
    func closeChapter() {
        panel = nil
        pour(chapterGain)
        let i = max(0, camp.lanterns - 1), spot = CampStage.propSpots[.lantern(i)]!
        setScene(true)
        stage3D.shoot(x: spot.at.x * 0.7, z: spot.at.y + 0.8, k: 0.6, over: 0.9)
        after(0.8) { [self] in
            refreshStage()
            stage3D.bounce(.lantern(i))
            stage3D.shine(spot.at, up: 1.6)
            stage3D.ring(spot.at, wide: 12)
            stage3D.cheer()
            Sound.play("unlock")
            after(0.4) { Sound.play("cheer", volume: 0.8) }
            say(T("Trại có đèn lồng Hội An!", "Hoi An lanterns for the camp!"))
        }
        after(3.2) { [self] in stage3D.shoot(over: 1.2); setScene(false) }
    }

    func bookName(_ t: BookTask) -> String {
        switch t {
        case .level(.fire, 1): return T("Thắp Lửa trại", "Light the Campfire")
        case .level(let p, 1): return T("Dựng \(p.name)", "Set up the \(p.name)")
        case .level(let p, let n): return T("Nâng \(p.name) lên cấp \(n)", "Get the \(p.name) to level \(n)")
        case .night: return T("Sống qua đêm đầu tiên", "Survive the first night")
        case .assign: return T("Giao một người vào làm", "Give someone a job")
        case .tower: return T("Dựng Tháp đầu tiên", "Build your first tower")
        case .fence: return T("Dựng một Hàng rào khi đi ải", "Build a fence in a stage")
        case .people(let n): return n == 3 ? T("Đón một người mới", "Welcome a new survivor") : T("Trại có \(n) người", "Have \(n) people in camp")
        case .scout: return T("Nhận tin trinh sát của Bác Anton", "Get Uncle Anton's scout report")
        case .stage(let n): return T("Vượt ải \(n)", "Beat stage \(n)")
        case .stars(let n): return T("Gom đủ \(n) sao", "Collect \(n) stars")
        case .board(let n): return T("Làm xong \(n) việc trinh sát", "Finish \(n) scout jobs")
        case .talk(let n): return T("Trò chuyện \(n) lần", "Have \(n) chats")
        case .watch(let n): return T("Gác đêm qua \(n) đợt", "Hold \(n) waves on night watch")
        case .tree(let n): return T("Mở \(n) nút Cây Lửa", "Unlock \(n) Fire Tree nodes")
        case .hero(let n): return T("Minh đạt cấp \(n)", "Get Minh to level \(n)")
        }
    }

    /// Chạm vào việc đang ghi trong sổ: đưa tới đúng chỗ làm.
    func followBook() {
        guard let t = camp.bookTask else { followGoal(); return }
        Sound.play("ui_open")
        switch t {
        case .level(let p, _):
            // Nơi khác không vượt được cấp Lửa trại: dẫn tới thứ phải nâng trước
            if p != .fire, case .locked = camp.block(p) { panel = .place(.fire) } else { panel = .place(p) }
        case .assign: panel = .people
        case .scout:
            if camp.canScout { panel = .scout } else { say(camp.scoutAway ? T("Bác Anton sắp về rồi", "Uncle Anton will be back soon") : T("Mai bác mới đi tiếp", "He goes again tomorrow")) }
        case .board: if camp.state.board == nil { map = true } else { panel = .board }
        case .talk: if camp.state.talk != nil { openTalk() } else { say(T("Chờ ai đó muốn trò chuyện nhé", "Someone will want to chat soon")) }
        case .stage, .night, .tower, .fence, .people: map = true; panel = .stage(camp.frontier)
        case .stars, .hero: map = true
        case .watch: panel = .night
        case .tree: panel = .tree
        }
    }

    // MARK: - Bảng trinh sát

    func finishErrand(_ id: Int) -> Camp.BoardReport? { defer { persist(); objectWillChange.send() }; return camp.finishBoard(id) }

    func start(_ t: BoardTask) {
        panel = nil
        playTask(t)
    }

    func tapProp(_ p: CampStage.Prop) {
        guard ftu == .done else { return }
        stage3D.bounce(p)
        switch p {
        case .board: Sound.play("ui_open"); panel = .board
        case .radio: Sound.play("ui_open"); openRadio()
        case .lantern: Sound.play("gem", volume: 0.6)
        case .decor(let i): Sound.play("pop"); say(decorName(i))
        }
    }

    // MARK: - Bong bóng chuyện

    func openTalk() {
        guard let t = camp.state.talk, camp.state.people.contains(where: { $0.id == t.person }) else { return }
        talking = t
        Sound.play("pop")
        if let w = stage3D.people[t.person] { stage3D.shoot(x: w.sprite.at.x * 0.85, z: w.sprite.at.y + 1.6, k: 0.6, over: 0.8) }
        panel = .talk
    }

    @discardableResult
    func answer() -> Goods {
        guard let g = camp.answerTalk() else { return Goods() }
        Sound.play("task")
        Sound.tapHaptic()
        persist()
        objectWillChange.send()
        return g
    }

    /// Khoảnh khắc đồng đội: tim bay lên, người đứng quanh cùng vui.
    func closeTalk(_ g: Goods) {
        panel = nil
        guard let t = talking else { return }
        talking = nil
        if !g.isEmpty {
            pour(g)
            if let w = stage3D.people[t.person] {
                for (i, x) in [-0.7, 0.1, 0.8].enumerated() { after(Double(i) * 0.14) { [self] in stage3D.show(effect: "heart", at: w.sprite.at + SIMD2(x, 0.2), size: 0.75, rise: 3.2, life: 1.3) } }
                stage3D.ring(w.sprite.at, wide: 7)
            }
            stage3D.cheer(1.2)
        }
        after(1.4) { [self] in if panel == nil, !scene { stage3D.shoot(over: 1.2) } }
    }

    // MARK: - Radio

    func openRadio() {
        panel = .radio
        page = min(camp.state.radioHeard ?? 0, max(0, camp.radioClipsOpen - 1))
        heard()
    }
    func heard() {
        Sound.play("radio")
        if page + 1 > (camp.state.radioHeard ?? 0) { camp.edit { $0.radioHeard = page + 1 }; persist(); objectWillChange.send() }
    }

    // MARK: - Tự chơi và chụp ảnh

    func demoQuest() {
        if Self.stress {
            demoTasks = 1
            if camp.state.board?.isEmpty == true { camp.edit { $0.board = nil; $0.hearts = nil }; refreshStage(); return }
            if camp.state.talk == nil, Bool.random() { camp.edit { $0.talkAt = 0 }; camp.tickTalk(camp.state.last) }
        }
        if panel == .chapter { closeChapter(); return }
        if camp.chapterReady { openChapter(); return }
        if camp.bookReady { claimBook(); return }
        for i in 1...24 where camp.treeState(i).open && !camp.treeState(i).own && camp.night.embers >= FireTree.cost[i] { buyNode(i); return }
        if camp.nightOpen, demoTasks > 0, camp.night.runs < demoTasks * 2 || Self.stress && Bool.random() { if camp.night.ally == nil { setAlly(camp.state.people.last?.id) }; startNight(); return }
        if camp.state.talk != nil, demoTasks > 0 { openTalk(); let g = answer(); after(1.5) { [self] in closeTalk(g) }; return }
        if let t = camp.state.board?.first, demoTasks < 3 { demoTasks += 1; start(t) }
    }

    func questShot(_ name: String) {
        camp.edit { s in
            s.board = []
            s.boardAt = now
            s.boardDone = 9
            s.boardNext = 0
            s.bookChapter = 1
            s.bookDone = 3
            s.talk = Talk(person: 3, n: 0)
            s.radioHeard = 1
        }
        camp.fillBoard(now + 6 * 3600 + 1)
        camp.edit { $0.boardAt = now - 2000 }
        switch name {
        case "board": panel = .board
        case "book": panel = .book
        case "chapter": page = 0; chapterGain = camp.chapterGoods; panel = .chapter
        case "talk": talking = camp.state.talk; panel = .talk
        case "radio": page = 0; panel = .radio
        default: break
        }
    }
}

extension BoardTask.Kind {
    var name: String {
        switch self {
        case .clear: return T("Dọn nhóm zombie", "Clear a pack")
        case .runners: return T("Chặn zombie chạy nhanh", "Stop the runners")
        case .guardTower: return T("Giữ Tháp nguyên vẹn", "Keep the tower standing")
        case .gather: return T("Thu gom giữa rừng", "Supply run")
        case .patrol: return T("Giữ công trình", "Hold the line")
        }
    }
    var goal: String {
        switch self {
        case .clear: return T("Hạ hết, giữ lửa còn cháy", "Beat them all, keep the fire lit")
        case .runners: return T("Lửa còn từ 70%", "Keep the fire above 70%")
        case .guardTower: return T("Không Tháp nào sập", "No tower may fall")
        case .gather: return T("Nhặt đủ đồ khi zombie đang tới", "Grab everything while zombies come")
        case .patrol: return T("Còn ít nhất một công trình", "At least one building survives")
        }
    }
    var image: String {
        switch self {
        case .clear: return "sham"
        case .runners: return "run"
        case .guardTower: return "tower"
        case .gather: return "log"
        case .patrol: return "fence"
        }
    }
}

// MARK: - Dải "việc đang làm" ở trại

struct BookStrip: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp
        HStack(spacing: 8) {
            Button { Sound.play("ui_open"); model.panel = .book } label: {
                Image("i_book").resizable().scaledToFit().frame(width: 46, height: 46).padding(.vertical, -6).frame(width: 48, height: 48).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(T("Sổ tay của Minh", "Minh's notebook"))
            if c.chapterReady {
                line(T("Xong chương \(c.bookChapter + 1)!", "Chapter \(c.bookChapter + 1) complete!"), nil)
                pill(T("Mở rương", "Open")) { model.openChapter() }
            } else if let t = c.bookTask {
                let p = c.progress(t)
                if c.bookReady {
                    line(model.bookName(t), nil)
                    pill(T("Nhận", "Claim")) { model.claimBook() }
                } else {
                    Button { model.followBook() } label: {
                        HStack(spacing: 6) {
                            line(model.bookName(t), p.1 > 1 ? p : nil)
                            Image(systemName: "chevron.right").font(.system(size: 14, weight: .heavy))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button { model.followGoal() } label: { line(model.goalText, nil).contentShape(Rectangle()) }.buttonStyle(.plain)
            }
        }
        .foregroundColor(Theme.ink)
        .padding(.leading, 6).padding(.trailing, 10).frame(height: 50).panel(c.bookReady || c.chapterReady ? Theme.grass : Theme.white, radius: 16)
    }

    private func line(_ s: String, _ p: (Int, Int)?) -> some View {
        HStack(spacing: 6) {
            Text(s).font(Theme.hand(20)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            if let p = p { Text("\(p.0)/\(p.1)").font(Theme.title(16)).monospacedDigit().fixedSize() }
        }
        .frame(height: 46)
    }
    private func pill(_ s: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Text(s).font(Theme.title(18)).lineLimit(1).fixedSize().padding(.horizontal, 14).frame(height: 38).panel(Theme.yellow, radius: 13).frame(height: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain).modifier(Bob(amount: 1.5))
    }
}

/// Nhãn bám trong cảnh trại: bảng trinh sát, radio, bong bóng chuyện.
struct PropLabels: View {
    @EnvironmentObject var model: CampModel
    @ObservedObject var stage: CampStage
    var body: some View {
        let c = model.camp
        ZStack(alignment: .topLeading) {
            if let s = stage.props[.board], let n = c.state.board?.count {
                Button { model.tapProp(.board) } label: {
                    tag(n > 0 ? T("Việc \(n)", "Jobs \(n)") : T("Hết việc", "All done"), n > 0)
                }
                .buttonStyle(.plain).position(at(stage.project(s.at), 14))
            }
            if let s = stage.props[.radio] {
                Button { model.tapProp(.radio) } label: { tag(c.radioNew ? T("Có sóng!", "Signal!") : "Radio", c.radioNew) }
                    .buttonStyle(.plain).position(at(stage.project(s.at), 14))
            }
            if let t = c.state.talk, let w = stage.people[t.person], !stage.isLeaving(t.person) {
                Button { model.openTalk() } label: {
                    Image("heart").resizable().scaledToFit().frame(width: 26, height: 26).padding(.horizontal, 9).frame(height: 36).panel(Theme.white, radius: 14)
                        .frame(width: 56, height: 50).contentShape(Rectangle())
                }
                .buttonStyle(.plain).modifier(Sway(amount: 3))
                .position(at(stage.top(w.sprite), -20))
                .accessibilityLabel(T("Có người muốn trò chuyện", "Someone wants to chat"))
            }
        }
    }
    private func at(_ p: CGPoint, _ y: CGFloat) -> CGPoint { CGPoint(x: p.x, y: p.y + y) }
    private func tag(_ s: String, _ on: Bool) -> some View {
        Text(s).font(Theme.title(14)).foregroundColor(Theme.ink).lineLimit(1).fixedSize().padding(.horizontal, 9).frame(height: 24)
            .panel(on ? Theme.yellow : Theme.white, radius: 10, line: 2).frame(minWidth: 60, minHeight: 40).contentShape(Rectangle())
    }
}

// MARK: - Các bảng

struct BookSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp, ch = min(c.bookChapter, Camp.book.count - 1), list = Camp.book[ch], done = c.bookChapter > ch ? list.count : c.bookDone
        Sheet(title: T("Sổ tay của Minh", "Minh's notebook"), close: { model.panel = nil }) {
            HStack {
                Text(T("Chương \(ch + 1): ", "Chapter \(ch + 1): ") + StageMap.chapters[ch]).font(Theme.title(19)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 8)
                Text("\(done)/\(list.count)").font(Theme.title(19)).monospacedDigit()
            }
            Bar(value: Double(done) / Double(list.count), color: Theme.grass).frame(height: 14)
            VStack(alignment: .leading, spacing: shortScreen ? 2 : 6) {
                ForEach(0..<min(done, list.count), id: \.self) { i in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark").font(.system(size: 15, weight: .black)).foregroundColor(Color(red: 0.25, green: 0.55, blue: 0.2)).frame(width: 22)
                        Text(model.bookName(list[i])).font(Theme.hand(19)).strikethrough().opacity(0.6).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let t = c.bookTask {
                let p = c.progress(t)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(model.bookName(t)).font(Theme.title(21)).lineLimit(2).minimumScaleFactor(0.7)
                        Spacer(minLength: 6)
                        Text("\(p.0)/\(p.1)").font(Theme.title(18)).monospacedDigit()
                    }
                    HStack { Text(T("Quà", "Reward")).font(Theme.hand(18)); GoodsRow(goods: c.bookGoods) }
                }
                .padding(.horizontal, 14).padding(.vertical, 10).panel(c.bookReady ? Theme.grass : Theme.white, radius: 17)
                if c.bookReady {
                    BigButton(title: T("Nhận quà", "Claim"), height: 56, size: 24) { model.panel = nil; model.claimBook() }
                } else {
                    BigButton(title: T("Đi làm ngay", "Let's go"), height: 56, size: 24) { model.panel = nil; model.followBook() }
                }
            } else if c.chapterReady {
                Image("chest_open").resizable().scaledToFit().frame(height: 96).modifier(Bob(amount: 3))
                BigButton(title: T("Mở rương lớn", "Open the big chest"), height: 58, size: 25) { model.openChapter() }
            } else {
                Text(T("Minh đã viết kín cuốn sổ. Truyện còn tiếp!", "Minh has filled the notebook. More to come!")).font(Theme.hand(21)).multilineTextAlignment(.center)
            }
            if c.bookDone < list.count, c.bookTask != nil {
                Text(T("Làm đủ \(list.count) việc: rương lớn, cây đèn lồng và một trang truyện.", "All \(list.count): a big chest, a lantern tree and a story page.")).font(Theme.hand(17)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ChapterSheet: View {
    @EnvironmentObject var model: CampModel
    @State private var open = false
    var body: some View {
        let p = Tales.page(model.page)
        Sheet(title: open ? p.title : T("Rương chương \(model.page + 1)", "Chapter \(model.page + 1) chest"), close: { model.closeChapter() }) {
            if open {
                HStack(alignment: .bottom, spacing: 10) {
                    Image("hero_idle1").resizable().scaledToFit().frame(height: 104)
                    Image("camp_fire7").resizable().scaledToFit().frame(height: 96)
                    Image(model.page == 0 ? "sham_walk1" : "tu_point").resizable().scaledToFit().frame(height: 104).scaleEffect(x: -1)
                }
                Text(p.text).font(Theme.hand(21)).lineSpacing(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).panel(Theme.paper, radius: 18)
                BigButton(title: T("Về trại", "Back to camp"), height: 58, size: 25) { model.closeChapter() }
            } else {
                ZStack {
                    Image("fx_shine").resizable().scaledToFit().frame(height: 190).modifier(Spin())
                    Image("chest_open").resizable().scaledToFit().frame(height: shortScreen ? 110 : 140).modifier(Bob(amount: 3))
                }
                .frame(height: shortScreen ? 130 : 170)
                GoodsRow(goods: model.chapterGain).padding(.horizontal, 18).frame(height: 54).panel(radius: 17)
                HStack(spacing: 10) {
                    Image("lantern").resizable().scaledToFit().frame(height: 64)
                    Text(T("Cây đèn lồng Hội An, treo ngay trong trại", "A Hoi An lantern tree for your camp")).font(Theme.hand(20)).fixedSize(horizontal: false, vertical: true)
                }
                BigButton(title: T("Đọc trang truyện", "Read the story page"), height: 58, size: 25) { withAnimation(.easeInOut(duration: 0.25)) { open = true }; Sound.play("card") }
            }
        }
    }
}

/// Quay chậm phía sau phần thưởng.
struct Spin: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { t in
            content.rotationEffect(.degrees(still ? 0 : t.date.timeIntervalSinceReferenceDate * 14))
        }
    }
}

struct BoardSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp, list = c.state.board ?? []
        Sheet(title: T("Bảng trinh sát", "Scout board"), close: { model.panel = nil }) {
            HStack(spacing: 10) {
                Text(T("Cấp \(c.boardLevel)", "Level \(c.boardLevel)")).font(Theme.title(18)).fixedSize()
                Bar(value: c.boardProgress.map { Double($0.0) / Double(max(1, $0.1)) } ?? 1, color: Theme.sky).frame(height: 14)
                if let p = c.boardProgress { Text("\(p.0)/\(p.1)").font(Theme.title(16)).monospacedDigit().fixedSize() }
            }
            if list.isEmpty {
                HStack(spacing: 10) {
                    Image("tu_wave").resizable().scaledToFit().frame(height: 110)
                    Text(T("Hết việc rồi. Nghỉ thôi cháu, lát nữa làm tiếp!", "That's all for now. Get some rest, more later!")).font(Theme.hand(22)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14).padding(.vertical, 8).panel(radius: 18)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 8) { ForEach(list) { row($0) } }.padding(.vertical, 3).padding(.horizontal, 2)
                }
                .frame(height: min(CGFloat(list.count) * 82 + 4, shortScreen ? 292 : 418))
            }
            if c.jobShare < 1 { Text(T("Hôm nay làm nhiều rồi, quà còn \(Int(c.jobShare * 100))%. Mai lại đủ!", "Busy day! Rewards are at \(Int(c.jobShare * 100))% until tomorrow.")).font(Theme.title(15)) }
            Text(c.boardRefill.map { T("Thêm 5 việc nữa sau \(span(max(60, $0 - model.now)))", "5 more jobs in \(span(max(60, $0 - model.now)))") } ?? T("Bảng đang đầy. Việc cũ không mất.", "The board is full. Nothing expires."))
                .font(Theme.hand(18)).multilineTextAlignment(.center)
        }
    }

    private func row(_ t: BoardTask) -> some View {
        HStack(spacing: 10) {
            Image(t.kind.image).resizable().scaledToFit().frame(width: 50, height: 54)
            VStack(alignment: .leading, spacing: 0) {
                Text(t.kind.name).font(Theme.title(18)).lineLimit(1).minimumScaleFactor(0.65)
                Text(t.kind.goal).font(Theme.hand(16)).lineLimit(1).minimumScaleFactor(0.65)
                GoodsRow(goods: model.camp.boardGoods(t.kind).times(model.camp.jobShare)).scaleEffect(0.72, anchor: .leading).frame(height: 20)
            }
            Spacer(minLength: 0)
            Button { Sound.play("ui_main"); model.start(t) } label: {
                Text(T("Đi", "Go")).font(Theme.title(20)).frame(width: 58, height: 44).panel(Theme.yellow, radius: 14).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(T("Làm việc: ", "Start: ") + t.kind.name)
        }
        .padding(.horizontal, 10).frame(height: 74).panel(radius: 17)
    }
}

struct TalkSheet: View {
    @EnvironmentObject var model: CampModel
    @State private var reply: String?
    @State private var gain = Goods()
    var body: some View {
        if let t = model.talking, let p = model.camp.state.people.first(where: { $0.id == t.person }) {
            let tale = Tales.tale(p.look, t.n)
            Sheet(title: p.name, close: { model.closeTalk(gain) }) {
                HStack(alignment: .bottom, spacing: 10) {
                    Image(p.id == 0 ? (reply == nil ? "tu_point" : "tu_wave") : "p_\(p.look)").resizable().scaledToFit().frame(height: shortScreen ? 112 : 142)
                        .modifier(Bob(amount: 2))
                    VStack(alignment: .leading, spacing: 8) {
                        Text(reply ?? tale.ask).font(Theme.hand(22)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14).panel(Theme.white, radius: 18)
                        HStack(spacing: 5) {
                            Text(p.home).font(Theme.hand(17))
                            Spacer(minLength: 0)
                            ForEach(0..<Camp.talksEach, id: \.self) { i in
                                Image("heart").resizable().scaledToFit().frame(width: 20, height: 20).saturation(i < model.camp.heart(p) ? 1 : 0).opacity(i < model.camp.heart(p) ? 1 : 0.35)
                            }
                        }
                    }
                }
                if reply == nil {
                    BigButton(title: tale.a, height: 54, size: 21) { pick(tale.replyA) }
                    BigButton(title: tale.b, fill: Theme.white, height: 54, size: 21) { pick(tale.replyB) }
                } else {
                    GoodsRow(goods: gain).padding(.horizontal, 18).frame(height: 48).panel(radius: 16)
                    BigButton(title: T("Vui quá!", "Lovely!"), height: 56, size: 24) { model.closeTalk(gain) }
                }
            }
        }
    }
    private func pick(_ r: String) {
        guard reply == nil else { return }
        gain = model.answer()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { reply = r }
    }
}

struct RadioSheet: View {
    @EnvironmentObject var model: CampModel
    var body: some View {
        let c = model.camp, all = Tales.radio, n = max(1, min(all.count, c.radioClipsOpen)), i = min(model.page, n - 1)
        Sheet(title: T("Góc radio", "Radio corner"), close: { model.panel = nil }) {
            HStack(alignment: .bottom, spacing: 12) {
                Image("radio").resizable().scaledToFit().frame(height: shortScreen ? 100 : 124).modifier(Sway(amount: 1.5))
                VStack(alignment: .leading, spacing: 4) {
                    Text(all[i].place).font(Theme.title(20)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(T("Đoạn \(i + 1)/\(n)", "Clip \(i + 1) of \(n)")).font(Theme.hand(18))
                }
                Spacer(minLength: 0)
            }
            Text(all[i].text).font(Theme.hand(21)).lineSpacing(3).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .padding(16).panel(Theme.paper, radius: 18).id(i).transition(.opacity)
            HStack(spacing: 12) {
                BigButton(title: T("Trước", "Back"), fill: i > 0 ? Theme.white : Color(white: 0.88), height: 52, size: 21) { model.page = i - 1; model.heard() }.disabled(i == 0)
                BigButton(title: T("Dò sóng", "Tune in"), fill: i < n - 1 ? Theme.yellow : Color(white: 0.88), height: 52, size: 21) { model.page = i + 1; model.heard() }.disabled(i >= n - 1)
            }
            if n < all.count { Text(T("Vượt thêm ải để bắt thêm sóng.", "Beat more stages to catch more signals.")).font(Theme.hand(17)) }
        }
        .animation(.easeOut(duration: 0.2), value: model.page)
    }
}

// MARK: - Kết quả một việc trinh sát

struct ErrandResult: View {
    @EnvironmentObject var model: GameModel
    let won: Bool
    var body: some View {
        let ok = won && model.errandOK, kind = model.errand?.kind ?? .clear, next = model.camp.camp.state.board?.first
        ZStack(alignment: .bottom) {
            Theme.ink.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 12) {
                    Image(ok ? "tu_wave" : "tu_point").resizable().scaledToFit().frame(height: shortScreen ? 100 : 126)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ok ? T("Xong việc!", "Job done!") : T("Chưa đạt", "Not quite")).font(Theme.title(34)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(ok ? kind.name : kind.goal).font(Theme.hand(20)).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                if ok {
                    GoodsRow(goods: model.errandGain.goods).padding(.horizontal, 18).frame(height: 54).panel(radius: 17)
                    if model.errandGain.levelUp {
                        Text(T("Bảng trinh sát lên cấp \(model.camp.camp.boardLevel)!", "Scout board level \(model.camp.camp.boardLevel)!")).font(Theme.title(20)).padding(.horizontal, 16).frame(height: 40).panel(Theme.yellow, radius: 14)
                    } else if model.errandGain.heroUp {
                        Text(T("Minh lên cấp \(model.camp.camp.heroLevel)!", "Minh reached level \(model.camp.camp.heroLevel)!")).font(Theme.title(20)).padding(.horizontal, 16).frame(height: 40).panel(Theme.yellow, radius: 14)
                    }
                } else {
                    Text(T("Việc vẫn còn trên bảng, không mất gì.", "The job stays on the board. Nothing lost.")).font(Theme.hand(20)).multilineTextAlignment(.center)
                }
                if ok, let t = next {
                    BigButton(title: T("Việc kế: ", "Next: ") + t.kind.name, height: 60, size: 22) { model.play(task: t) }
                } else if !ok {
                    BigButton(title: T("Thử lại", "Try again"), height: 60, size: 25) { model.newGame() }
                }
                if ok, next == nil {
                    BigButton(title: T("Về trại nghỉ", "Back to camp"), height: 60, size: 25) { model.goHome() }
                } else {
                    Button { Sound.play("ui_close"); model.goHome() } label: { Text(T("Về trại", "Back to camp")).font(Theme.title(20)).underline().frame(minWidth: 140, minHeight: 44) }
                }
            }
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 22).padding(.top, 18).padding(.bottom, shortScreen ? 18 : 36)
            .background(ZStack {
                SketchRect(radius: 28).fill(Theme.sand)
                PencilHatch(strength: 0.4).clipShape(SketchRect(radius: 28))
                SketchRect(radius: 28).stroke(Theme.ink, lineWidth: 4)
            }.padding(.horizontal, -4).padding(.bottom, -40))
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear { if ok { Sound.play("reward"); Sound.winHaptic() } }
    }
}
