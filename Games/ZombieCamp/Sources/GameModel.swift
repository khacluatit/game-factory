import SwiftUI

/// Cầu nối giữa luật chơi, cảnh SpriteKit và giao diện SwiftUI.
@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var phase: Phase = .prep
    @Published private(set) var wood = 0
    @Published private(set) var scrap = 0
    @Published private(set) var fireHP = 0
    @Published private(set) var left = 0
    @Published private(set) var buildings: [Building?] = [nil, nil, nil, nil]
    @Published private(set) var allCollected = false
    @Published private(set) var runnerTip = false
    @Published private(set) var fireTip = false
    @Published private(set) var fightTip = false
    @Published private(set) var lastReward: Balance.Reward?
    /// Bảng thua hiện sau khi lửa tắt hẳn một nhịp.
    @Published private(set) var showLost = false
    @Published var selectedSlot: Int?
    @Published var paused = false
    @Published var atHome = true
    /// Trận đột kích đang mở (bản thử của Thế giới).
    @Published private(set) var raid: RaidModel?

    private(set) var game: GameLogic
    private(set) var scene: CampScene
    private(set) var balance: Balance
    let camp: CampModel
    /// Ải đang đánh, từ 0.
    @Published private(set) var stage = 0
    /// Việc trên Bảng trinh sát đang làm; nil là đánh ải.
    @Published private(set) var errand: BoardTask?
    private(set) var errandOK = false
    /// Đang Gác đêm.
    @Published private(set) var night: NightRun?
    private(set) var nightGain = Camp.NightReport()
    /// Bảng tổng kết Gác đêm.
    @Published private(set) var nightOver = false
    /// Chiêu của đồng đội: 1 là sẵn sàng.
    @Published private(set) var skill = 1.0
    @Published private(set) var bossWarn = false
    private var bossWarnLeft = 0.0
    private(set) var errandGain = Camp.BoardReport()
    /// Chụp ảnh App Store / kiểm tra: mở app với -shot <tên>.
    let shot: String?
    /// Kết quả lượt vừa thắng.
    private(set) var stars = 0
    private(set) var win = Camp.WinReport()
    private var autopilot = false
    private var autoTimer = 0.0
    private var runnerTipLeft = 0.0
    private var fireTipLeft = 0.0
    private var fightTipLeft = 0.0
    private var lostDelay = 0.0
    /// Màn đen khi chuyển cảnh.
    @Published private(set) var curtain = 0.0
    /// Trận mở đầu "Đêm đầu tiên".
    @Published private(set) var prologue = false
    @Published private(set) var moved = false
    private var idle = 0.0
    /// Khựng lại khi trúng đòn, chậm lại khi hạ con cuối.
    private var freeze = 0.0, slow = 0.0

    init() {
        guard let url = Bundle.main.url(forResource: "balance", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let b = try? JSONDecoder().decode(Balance.self, from: data) else { fatalError("Thiếu balance.json") }
        balance = b
        camp = CampModel(balance: b)
        shot = UserDefaults.standard.string(forKey: "shot")
        game = GameLogic(balance: b, seed: UInt64.random(in: 1...UInt64.max / 2))
        scene = CampScene.make()
        scene.model = self
        sync()
        // Nạp khối 3D ngay lúc mở app để vào trận không khựng
        if Ink3D.on { _ = Ink3D.shared }
        if let s = shot { Sound.silence(); setShot(s) }
        camp.startPrologue = { [weak self] in self?.startPrologue() }
        camp.playNight = { [weak self] in self?.playNight() }
        camp.playTask = { [weak self] t in self?.play(task: t) }
        camp.playStage = { [weak self] n in self?.play(stage: n) }
    }

    /// Tối dần, đổi cảnh, sáng dần.
    private func cut(_ change: @escaping () -> Void) {
        guard shot == nil else { change(); return }
        withAnimation(.easeIn(duration: 0.35)) { curtain = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            change()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { withAnimation(.easeOut(duration: 0.55)) { self?.curtain = 0 } }
        }
    }

    private func startPrologue() {
        cut { [self] in
            begin(camp.camp.prologue(), losses: 0, prologue: true)
            game.startWave()
            flush()
        }
    }

    /// Xong đêm đầu: về trại xem bình minh.
    private func endPrologue() {
        cut { [self] in
            prologue = false
            camp.setFtu(.dawn)
            atHome = true
        }
    }

    func skipPrologue() {
        prologue = false
        camp.skipFtu()
        atHome = true
    }

    func play(task t: BoardTask) {
        errand = t
        night = nil
        newGame()
    }

    func play(stage n: Int) {
        errand = nil
        night = nil
        stage = n
        newGame()
    }

    /// Vào trận của ải hiện tại với sức mạnh của trại lúc này.
    func newGame() {
        if night != nil { playNight(); return }
        let go = { [self] in begin(errand.map { camp.camp.boardBattle($0) } ?? camp.camp.battle(stage), losses: errand == nil ? camp.camp.state.losses[stage] : 0, prologue: false) }
        if atHome { cut(go) } else { go() }
    }

    func playNight() {
        errand = nil
        let run = camp.camp.startNight(law: camp.law, seed: UInt64.random(in: 1...UInt64.max / 2))
        let go = { [self] in
            night = run
            begin(run.game.balance, losses: 0, prologue: false, ready: run.game)
        }
        if atHome { cut(go) } else { go() }
    }

    /// Nghỉ giữa chừng hoặc lửa tắt: tính Than hồng, hiện bảng tổng kết.
    func endNight() {
        guard let r = night, !nightOver else { return }
        nightGain = camp.finishNight(r)
        paused = false
        nightOver = true
        Sound.play(nightGain.record || !nightGain.rivals.isEmpty ? "unlock" : "reward")
        Sound.winHaptic()
        updateMusic()
    }

    func pick(_ c: NightCard) {
        guard let r = night else { return }
        r.pick(c)
        Sound.play(r.fresh == nil ? "card" : "unlock")
        Sound.midHaptic()
        flush()
        objectWillChange.send()
    }
    func reroll() { night?.reroll(); Sound.play("card"); objectWillChange.send() }

    func useSkill() {
        guard game.useSkill() else { return }
        Sound.play("skill")
        Sound.midHaptic()
        flush()
    }

    private func begin(_ b: Balance, losses: Int, prologue p: Bool, ready: GameLogic? = nil) {
        balance = b
        prologue = p
        moved = false
        idle = 0
        freeze = 0
        slow = 0
        if let r = ready { game = r } else {
            game = GameLogic(balance: b, seed: UInt64.random(in: 1...UInt64.max / 2), losses: shot != nil ? 0 : losses)
            // Cây Lửa và đồng đội cũng theo Minh ra ải
            if !p { game.apply(camp.camp.treeMods); game.setAlly(camp.camp.nightAlly.map { AllyBook.make($0.look, bond: camp.camp.bond($0)) }) }
        }
        nightOver = false
        bossWarn = false
        skill = 1
        scene = CampScene.make()
        scene.model = self
        selectedSlot = nil
        paused = false
        runnerTipLeft = 0
        fireTipLeft = 0
        runnerTip = false
        fireTip = false
        fightTip = false
        lastReward = nil
        showLost = false
        lostDelay = 0
        atHome = false
        errandOK = false
        if let t = errand, !p { BoardTask.setUp(game, t.kind); _ = game.drainEvents() }
        sync()
        updateMusic()
    }

    /// Dựng lại màn đánh sau khi đổi kiểu hình; trận vẫn tiếp tục từ chỗ cũ.
    func restyle() {
        guard !atHome else { return }
        objectWillChange.send()
        scene = CampScene.make()
        scene.model = self
    }

    func goHome() {
        cut { [self] in
            paused = false
            atHome = true
            camp.wake()
        }
    }

    func updateMusic() {
        guard shot == nil else { return }
        // Ở trại thì CampModel lo nhạc
        if atHome { if camp.atCamp, camp.ftu > .dawn { camp.mood() }; return }
        let dark = prologue || night != nil
        Sound.ambient(fire: 0.3, night: dark ? 0.35 : 0, woods: 0.6)
        if nightOver { Sound.music(.win, volume: 0.42, over: 0.3); return }
        switch game.phase {
        case .draft: Sound.music(.night, volume: 0.32)
        case .wave(let i): Sound.music(prologue && i == 0 ? .night : .battle, volume: prologue && i == 0 ? 0.45 : 0.42, over: 0.8)
        case .won: if !prologue { Sound.music(.win, volume: 0.5, over: 0.3) }
        case .lost: Sound.music(nil, over: 0.5)
        case .cleared, .rest, .cards: if dark { Sound.music(.night, volume: 0.4) } else { Sound.music(.battle, volume: 0.2) }
        case .prep: Sound.music(dark ? .night : .camp, volume: 0.24)
        }
    }

    private func recordWin() {
        if let t = errand {
            errandOK = BoardTask.ok(game, t.kind)
            if errandOK, let r = camp.finishErrand(t.id) { errandGain = r }
            return
        }
        stars = game.stars
        win = camp.won(stage, stars: stars)
    }

    /// Cảnh ngoài trại: 1 rừng chết, 2 ngoại ô, 3 khu công nghiệp, 4 vành đai lạnh. Gác đêm mỗi lượt một cảnh.
    var wild: Int {
        if prologue { return 1 }
        if night != nil { return camp.camp.night.runs % 4 + 1 }
        return min(3, (errand == nil ? stage : camp.camp.frontier) / 5) + 1
    }

    var nextStage: Int? {
        let n = stage + 1
        return n < camp.camp.config.stages.count && camp.camp.canPlay(n) ? n : nil
    }

    var fighting: Bool { if case .wave = phase { return true } else { return false } }
    func pauseIfFighting() { if fighting && !atHome && shot == nil { paused = true } }

    // MARK: - Vòng lặp (gọi từ CampScene.update)

    func tick(_ raw: Double) {
        let dt = raw * timeScale
        guard !paused, !atHome, raid == nil, siege == nil, shot != "clear" else { return }
        if CampModel.demo { demoStep(dt) }
        if autopilot, fighting {
            autoTimer -= dt
            if autoTimer <= 0 {
                autoTimer = 0.4
                if game.balance.loot == true, let q = game.pickups.first(where: { !$0.taken }), (game.mostDangerous?.pos.y ?? 0) < 430 { game.moveHero(to: q.pos) }
                else if let e = game.mostDangerous { game.moveHero(to: beside(e.pos)) }
            }
        }
        // Đêm đầu: đứng yên lâu thì nhân vật tự tới đánh, không ai bị kẹt
        if prologue, fighting {
            idle += dt
            if idle > 4, game.heroTarget == nil, let e = game.mostDangerous { game.moveHero(to: beside(e.pos)) }
        }
        freeze = max(0, freeze - raw)
        slow = max(0, slow - raw)
        // Bước cố định để kết quả giống phần kiểm thử, không phụ thuộc tốc độ khung hình.
        var remain = min(dt, 0.1) * (CampModel.stress ? 8 : 1)
        while remain > 0.0001 {
            let s = min(remain, 0.05)
            game.step(s)
            remain -= s
        }
        let events = game.drainEvents()
        for e in events { react(to: e) }
        scene.apply(events)
        if runnerTipLeft > 0 {
            runnerTipLeft -= dt
            if runnerTipLeft <= 0 { runnerTip = false }
        }
        if fireTipLeft > 0 {
            fireTipLeft -= dt
            if fireTipLeft <= 0 { fireTip = false }
        }
        if bossWarnLeft > 0 { bossWarnLeft -= dt; if bossWarnLeft <= 0 { bossWarn = false } }
        if fightTipLeft > 0 {
            fightTipLeft -= dt
            if fightTipLeft <= 0 { fightTip = false }
        }
        if lostDelay > 0 {
            lostDelay -= dt
            if lostDelay <= 0 { if night != nil { endNight() } else { showLost = true } }
        }
        sync()
    }

    private var demoWait = 0.0
    /// Tự chơi khi mở với -demo 1.
    private func demoStep(_ dt: Double) {
        autopilot = true
        demoWait -= dt
        guard demoWait <= 0 else { return }
        demoWait = CampModel.stress ? 0.3 : 1.6
        if nightOver { demoWait = 4; goHome(); return }
        if fighting { useSkill() }
        if CampModel.stress, errand != nil, fighting, Int.random(in: 0..<6) == 0 { goHome(); demoWait = 3; return }
        switch phase {
        case .prep:
            if !game.allCollected { game.collectAllNow(); flush() } else if game.standing == 0 { _ = game.build(.tower, at: 2); _ = game.build(.tower, at: 3); flush() } else { startWave() }
        case .rest where night != nil: for s in [2, 3, 0, 1] where game.canBuild(at: s) { _ = game.build(s > 1 ? .tower : .fence, at: s) }; flush(); startWave()
        case .rest: if prologue { if buildings[3] == nil { _ = game.build(.tower, at: 3); flush() } } else { startWave() }
        case .cards: choose(.tower)
        case .draft: if let r = night { if r.cleared >= 5 { endNight(); return }; if r.offer.isEmpty { r.deal() }; if let c = r.offer.randomElement() { pick(c) } }
        case .won: if !prologue { goHome() }
        case .lost: if night == nil { newGame() }
        default: break
        }
    }

    var timeScale: Double { freeze > 0 ? 0 : slow > 0 ? 0.3 : 1 }

    private func react(to e: GameEvent) {
        switch e {
        case .collected(_, let w, let s):
            if w > 0 { Sound.play("wood") }
            if s > 0 { Sound.play("iron") }
            Sound.tapHaptic()
        case .built:
            Sound.play("build")
            Sound.midHaptic()
            if case .built(let s) = e, let b = game.buildings[s], !prologue || b.kind == .tower { camp.noteBuilt(b.kind) }
            if prologue { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in if self?.prologue == true { self?.startWave() } } }
        case .repaired: Sound.play("mend"); Sound.tapHaptic()
        case .towerShot: Sound.play("shot", volume: 0.7)
        case .heroHit: Sound.play("hit"); Sound.midHaptic(); if !UIAccessibility.isReduceMotionEnabled { freeze = 0.05 }
        case .reward(let w, let s): lastReward = Balance.Reward(wood: w, scrap: s); Sound.play("reward")
        case .enemyDown: Sound.play("ko"); Sound.midHaptic(); if !UIAccessibility.isReduceMotionEnabled { freeze = 0.075; if game.enemiesLeft == 0 { slow = 0.45; scene.punch() } }
        case .spawned: Sound.play("rise", volume: 0.8); if game.enemies.count % 3 == 1 { Sound.play("zgroan", volume: 0.6) }
        case .upgraded: Sound.play("upgrade"); Sound.midHaptic()
        case .buildingHit: Sound.play("bhit", volume: 0.8)
        case .buildingDown: Sound.play("collapse"); Sound.hurtHaptic()
        case .fireHit:
            Sound.play("fire_hurt")
            Sound.hurtHaptic()
            fireTip = true
            fireTipLeft = 1.5
        case .phase(let p):
            updateMusic()
            if case .wave = p { Sound.play("wave"); Sound.play(Bool.random() ? "crow" : "rustle", volume: 0.8) }
            switch p {
            case .wave(0): fightTip = errand == nil && camp.camp.state.stars[0] == 0; fightTipLeft = 7
            case .wave(1): fightTip = false; if night == nil { runnerTip = true; runnerTipLeft = 5 }
            case .cleared: Sound.play("task")
            case .draft: night?.deal()
            case .won:
                if prologue { endPrologue() } else { recordWin(); Sound.winHaptic() }
            case .lost: if errand == nil, night == nil { camp.lost(stage) }; Sound.play("lose", volume: 1); lostDelay = 1.6; Sound.hurtHaptic()
            default: break
            }
        case .heroSwing: Sound.play("swing", volume: 0.8)
        case .enemyHit, .healed, .burning, .crit, .allyShot, .allySkill: break
        case .stripped: Sound.play("pop")
        case .sneeze: Sound.play("sneeze", volume: 0.8)
        case .drop: Sound.play("wood", volume: 0.5)
        case .bossWarn: Sound.play("bosswarn"); bossWarn = true; bossWarnLeft = 1.4
        case .bossSlam: Sound.play("bossslam"); Sound.hurtHaptic()
        case .bossCall: Sound.play("whistle")
        }
    }

    /// Chỉ gán khi đổi để SwiftUI không vẽ lại 60 lần mỗi giây.
    private func sync() {
        if phase != game.phase { phase = game.phase }
        if wood != game.wood { wood = game.wood }
        if scrap != game.scrap { scrap = game.scrap }
        let hp = Int(game.fireHP.rounded(.up))
        if fireHP != hp { fireHP = hp }
        if left != game.enemiesLeft { left = game.enemiesLeft }
        if let a = game.ally { let k = (20 * (1 - a.skillLeft / max(1, a.skillEvery * game.mods.allyCool))).rounded(.down) / 20; if k != skill { if k >= 1 { Sound.play("pop", volume: 0.6) }; skill = k } }
        if allCollected != game.allCollected { allCollected = game.allCollected }
        let changed = zip(buildings, game.buildings).contains { a, b in a?.hp != b?.hp || a?.maxHP != b?.maxHP || a?.kind != b?.kind || a?.level != b?.level }
        if changed { buildings = game.buildings }
    }

    /// Ô còn xây được mà đủ đồ.
    var canBuildMore: Bool {
        GameLogic.slots.indices.contains { game.canBuild(at: $0) } && (game.canAfford(.tower) || game.canAfford(.fence))
    }

    /// Công trình có thể sửa hoặc nâng cấp trong lúc nghỉ.
    func manageable(_ i: Int) -> Bool {
        guard case .rest = phase, let b = buildings[i], b.alive else { return false }
        return b.hp < b.maxHP || b.level == 1
    }

    private func flush() {
        let events = game.drainEvents()
        for e in events { react(to: e) }
        scene.apply(events)
        sync()
    }

    // MARK: - Thao tác

    func tapWorld(_ p: Vec) {
        guard !paused else { return }
        switch phase {
        case .rest where prologue:
            // Chạm đâu gần ô sau cũng dựng Tháp ngay, chưa mở bảng chọn
            if let s = [2, 3].min(by: { GameLogic.slots[$0].distance(to: p) < GameLogic.slots[$1].distance(to: p) }), GameLogic.slots[s].distance(to: p) < 100, game.build(.tower, at: s) { flush() }
        case .prep, .rest:
            if let s = GameLogic.slots.indices.first(where: { k in
                game.canBuild(at: k) && abs(GameLogic.slots[k].x - p.x) < 50 && abs(GameLogic.slots[k].y - p.y) < 36
            }) {
                Sound.play("ui_tap")
                selectedSlot = s
                return
            }
            if selectedSlot == nil, let s = GameLogic.slots.indices.first(where: { k in
                manageable(k) && abs(GameLogic.slots[k].x - p.x) < 46 && p.y < GameLogic.slots[k].y + 36 && p.y > GameLogic.slots[k].y - (buildings[k]?.kind == .tower ? 88 : 44)
            }) {
                Sound.play("ui_tap")
                selectedSlot = s
                return
            }
            if selectedSlot != nil { selectedSlot = nil; return }
            game.moveHero(to: p)
            scene.showTarget(p)
        case .wave, .cleared:
            moved = true
            idle = 0
            let q = beside(p)
            game.moveHero(to: q)
            scene.showTarget(q)
        default: break
        }
    }

    /// Chạm trúng zombie thì đứng cạnh nó trong tầm đánh, không giẫm lên.
    private func beside(_ p: Vec) -> Vec {
        guard let e = game.enemies.min(by: { $0.pos.distance(to: p) < $1.pos.distance(to: p) }), e.pos.distance(to: p) < 46 else { return p }
        let side: Double = game.heroPos.x < e.pos.x - 4 ? -1 : game.heroPos.x > e.pos.x + 4 ? 1 : (e.pos.x < 195 ? 1 : -1)
        return Vec(x: e.pos.x + side * 48, y: e.pos.y + 4)
    }

    func dragWorld(_ p: Vec) {
        guard !paused else { return }
        switch phase {
        case .prep, .wave, .rest, .cleared:
            game.moveHero(to: p)
            scene.showTarget(p)
        default: break
        }
    }

    func openBuild() {
        selectedSlot = [2, 3, 0, 1].first { game.canBuild(at: $0) }
    }

    func build(_ kind: BuildKind) {
        guard let s = selectedSlot, game.build(kind, at: s) else { return }
        selectedSlot = nil
        flush()
    }

    func repair(_ slot: Int) {
        if game.repair(slot) { flush() }
        if !manageable(slot) { selectedSlot = nil }
    }

    func upgrade(_ slot: Int) {
        if game.upgrade(slot) { flush(); selectedSlot = nil }
    }

    func startWave() {
        selectedSlot = nil
        game.startWave()
        flush()
    }

    func choose(_ c: Card) {
        Sound.play("card")
        game.choose(c)
        flush()
    }

    // MARK: - Dựng sẵn màn hình để chụp

    func openRaid(shot name: String? = nil) {
        camp.panel = nil
        raid = RaidModel(shot: name) { [weak self] in
            self?.raid = nil
            self?.camp.wake()
        }
        if name == nil { Sound.music(.night, volume: 0.3) }
    }

    /// Đánh căn cứ trên bản đồ, nhận thưởng, nâng quân.
    @Published private(set) var siege: SiegeModel?
    func openSiege(shot name: String? = nil) {
        camp.panel = nil
        siege = SiegeModel(shot: name) { [weak self] in
            self?.siege = nil
            self?.camp.wake()
        }
        if name == nil { Sound.music(.night, volume: 0.3) }
    }

    /// Dạo phố núi bằng 3D (ZC-29 đợt 0, bản thử).
    @Published private(set) var town: TownModel?
    func openTown(shot name: String? = nil) {
        camp.panel = nil
        town = TownModel(shot: name) { [weak self] in
            self?.town = nil
            self?.camp.wake()
        }
    }

    private func setShot(_ name: String) {
        if name.hasPrefix("town") { openTown(shot: name); return }
        if name.hasPrefix("siege") || name.hasPrefix("war_") { openSiege(shot: name); return }
        if name.hasPrefix("raid") { openRaid(shot: name); return }
        if ["home", "settings", "camp0", "camp", "place", "fire", "people", "daily", "map", "stage", "away", "scout", "back", "mystery", "camp_night", "board", "book", "chapter", "talk", "radio", "night", "tree", "cook", "album"].contains(name) || name.hasPrefix("ftu") { return }
        stage = name == "sizes" || name == "fx" || name == "loot" || name == "prep" ? 0 : 7
        balance = camp.camp.battle(stage)
        game = GameLogic(balance: balance, seed: 7)
        atHome = false
        if name.hasPrefix("night") {
            begin(camp.camp.prologue(), losses: 0, prologue: true)
            game.startWave()
            if name == "night_fight" { for _ in 0..<44 { game.step(0.05) }; finishStage(); return }
            for _ in 0..<4000 { if case .rest = game.phase { break }; if let e = game.mostDangerous { game.moveHero(to: beside(e.pos)) }; game.step(0.05) }
            if name == "night_shot" { _ = game.build(.tower, at: 3); game.startWave(); for _ in 0..<70 { game.step(0.05) } }
            finishStage()
            return
        }
        if ["draft", "watch", "boss", "endnight"].contains(name) { nightStage(name); return }
        if name == "errand" { errand = camp.camp.state.board?.first; game = GameLogic(balance: camp.camp.boardBattle(errand!), seed: 7); balance = game.balance; _ = game.build(.tower, at: 2); _ = game.build(.fence, at: 1); run { $0 == .won }; finishStage(); return }
        if name == "prep" { return }
        if name == "sizes" || name == "fx" { game.collectAllNow(); game.setAlly(AllyBook.make(3, bond: 1)); _ = game.build(.tower, at: 2); _ = game.build(.fence, at: 1); finishStage(); return }
        if name == "loot" {
            for i in 0..<4 { game.moveHero(to: game.pickups[i].pos); for _ in 0..<120 { game.step(0.05) } }
            _ = game.build(.tower, at: 2)
            finishStage()
            return
        }
        if name == "swap" { for i in 1...14 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) { [weak self] in Ink3D.on = i % 2 == 0; Ink3D.suit = true; self?.restyle() } } }
        if name == "fight" || name == "swap" { game.collectAllNow(); _ = game.build(.tower, at: 2); _ = game.build(.tower, at: 3); finishStage(); game.startWave(); autopilot = true; flush(); return }
        game.collectAllNow()
        if name == "build" || name == "front" { selectedSlot = name == "build" ? 2 : 0; sync(); return }
        if name == "ready" || name == "rest" || name == "manage" || name == "clear" || name == "cards" || name == "win" {
            _ = game.build(.tower, at: 2)
            _ = game.build(.tower, at: 3)
        } else if name == "wave" {
            _ = game.build(.fence, at: 0)
            _ = game.build(.fence, at: 1)
            _ = game.build(.tower, at: 2)
        }
        if name == "ready" { finishStage(); return }
        run { p in
            switch name {
            case "rest", "manage": if case .rest = p { return true } else { return false }
            case "wave", "pause": return p == .wave(1)
            case "clear": return p == .cleared(0)
            case "cards": return p == .cards
            case "win": return p == .won
            default: if case .lost = p { return true } else { return false }
            }
        }
        if name == "wave" { autopilot = true }
        if name == "pause" { paused = true }
        if name == "manage" { _ = game.upgrade(2); selectedSlot = 3 }
        if name == "clear" { lastReward = balance.rewards.first }
        finishStage()
    }

    private func nightStage(_ name: String) {
        let r = camp.camp.startNight(law: .warm, seed: 11)
        night = r
        begin(r.game.balance, losses: 0, prologue: false, ready: r.game)
        r.cheat([.heavy, .heavy, .quick, .tower, .tower, .fire, .wall])
        _ = game.build(.tower, at: 2)
        _ = game.build(.fence, at: 1)
        let until = name == "boss" ? 4 : name == "watch" ? 6 : name == "endnight" ? 8 : 2
        game.startWave()
        var t = 0.0
        for _ in 0..<60_000 {
            if case .wave(let i) = game.phase, i == until {
                if name == "boss", let b = game.enemies.first(where: { $0.kind.boss }), b.pos.y > 215 { break }
                if name != "boss", game.enemies.count > 4 { break }
            }
            switch game.phase {
            case .draft(let i): r.deal(); if name == "draft", i == until { finishStage(); return }; r.pick(r.offer[0])
            case .rest: for s in [2, 3, 0, 1] { _ = game.build(s > 1 ? .tower : .fence, at: s); _ = game.repair(s); _ = game.upgrade(s) }; game.startWave()
            case .lost: _ = game.drainEvents(); if name == "endnight" { endNight() }; sync(); return
            default:
                t -= 0.05
                if t <= 0 { t = 0.3; if let e = game.mostDangerous { game.moveHero(to: beside(e.pos)) }; _ = game.useSkill() }
                game.step(0.05)
            }
        }
        finishStage()
        if name == "endnight" { endNight() } else { autopilot = true }
    }

    /// Chạy nhanh luật chơi tới giai đoạn cần chụp.
    private func run(until done: (Phase) -> Bool) {
        game.startWave()
        var t = 0.0
        for _ in 0..<40_000 {
            if done(game.phase) { return }
            switch game.phase {
            case .rest: game.startWave()
            case .cards: game.choose(.tower)
            case .won, .lost: return
            default:
                t -= 0.05
                if t <= 0, shot != "lose" {
                    t = 0.3
                    if let e = game.mostDangerous { game.moveHero(to: e.pos) }
                }
                game.step(0.05)
            }
        }
    }

    private func finishStage() {
        _ = game.drainEvents()
        if case .lost = game.phase { showLost = true }
        if case .won = game.phase { recordWin() }
        sync()
    }
}
