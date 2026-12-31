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

    private(set) var game: GameLogic
    private(set) var scene: CampScene
    private(set) var balance: Balance
    let camp: CampModel
    /// Ải đang đánh, từ 0.
    @Published private(set) var stage = 0
    /// Việc trên Bảng trinh sát đang làm; nil là đánh ải.
    @Published private(set) var errand: BoardTask?
    private(set) var errandOK = false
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
        if let s = shot { Sound.silence(); setShot(s) }
        camp.startPrologue = { [weak self] in self?.startPrologue() }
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
        newGame()
    }

    func play(stage n: Int) {
        errand = nil
        stage = n
        newGame()
    }

    /// Vào trận của ải hiện tại với sức mạnh của trại lúc này.
    func newGame() {
        let go = { [self] in begin(errand.map { camp.camp.boardBattle($0) } ?? camp.camp.battle(stage), losses: errand == nil ? camp.camp.state.losses[stage] : 0, prologue: false) }
        if atHome { cut(go) } else { go() }
    }

    private func begin(_ b: Balance, losses: Int, prologue p: Bool) {
        balance = b
        prologue = p
        moved = false
        idle = 0
        freeze = 0
        slow = 0
        game = GameLogic(balance: b, seed: UInt64.random(in: 1...UInt64.max / 2), losses: shot != nil ? 0 : losses)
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
        Sound.ambient(fire: 0.3, night: prologue ? 0.4 : 0, day: prologue ? 0 : 0.25)
        switch game.phase {
        case .wave(let i): Sound.music(prologue && i == 0 ? .night : .battle, volume: prologue && i == 0 ? 0.45 : 0.42, over: 0.8)
        case .won: if !prologue { Sound.music(.win, volume: 0.5, over: 0.3) }
        case .lost: Sound.music(nil, over: 0.5)
        case .cleared, .rest, .cards: if prologue { Sound.music(.night, volume: 0.4) } else { Sound.music(.battle, volume: 0.2) }
        case .prep: Sound.music(.camp, volume: 0.22)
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

    var nextStage: Int? {
        let n = stage + 1
        return n < camp.camp.config.stages.count && camp.camp.canPlay(n) ? n : nil
    }

    var fighting: Bool { if case .wave = phase { return true } else { return false } }
    func pauseIfFighting() { if fighting && !atHome && shot == nil { paused = true } }

    // MARK: - Vòng lặp (gọi từ CampScene.update)

    func tick(_ raw: Double) {
        let dt = raw * timeScale
        guard !paused, !atHome, shot != "clear" else { return }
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
        if fightTipLeft > 0 {
            fightTipLeft -= dt
            if fightTipLeft <= 0 { fightTip = false }
        }
        if lostDelay > 0 {
            lostDelay -= dt
            if lostDelay <= 0 { showLost = true }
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
        if CampModel.stress, errand != nil, fighting, Int.random(in: 0..<6) == 0 { goHome(); demoWait = 3; return }
        switch phase {
        case .prep:
            if !game.allCollected { game.collectAllNow(); flush() } else if game.standing == 0 { _ = game.build(.tower, at: 2); _ = game.build(.tower, at: 3); flush() } else { startWave() }
        case .rest: if prologue { if buildings[3] == nil { _ = game.build(.tower, at: 3); flush() } } else { startWave() }
        case .cards: choose(.tower)
        case .won: if !prologue { goHome() }
        case .lost: newGame()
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
            if case .wave = p { Sound.play("wave") }
            switch p {
            case .wave(0): fightTip = errand == nil && camp.camp.state.stars[0] == 0; fightTipLeft = 7
            case .wave(1): fightTip = false; runnerTip = true; runnerTipLeft = 5
            case .cleared: Sound.play("task")
            case .won:
                if prologue { endPrologue() } else { recordWin(); Sound.winHaptic() }
            case .lost: if errand == nil { camp.lost(stage) }; Sound.play("lose", volume: 1); lostDelay = 1.6; Sound.hurtHaptic()
            default: break
            }
        case .heroSwing: Sound.play("swing", volume: 0.8)
        case .enemyHit: break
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

    private func setShot(_ name: String) {
        if ["home", "camp0", "camp", "place", "fire", "people", "daily", "map", "stage", "away", "scout", "back", "mystery", "camp_night", "board", "book", "chapter", "talk", "radio"].contains(name) || name.hasPrefix("ftu") { return }
        stage = name == "loot" || name == "prep" ? 0 : 7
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
        if name == "errand" { errand = camp.camp.state.board?.first; game = GameLogic(balance: camp.camp.boardBattle(errand!), seed: 7); balance = game.balance; _ = game.build(.tower, at: 2); _ = game.build(.fence, at: 1); run { $0 == .won }; finishStage(); return }
        if name == "prep" { return }
        if name == "loot" {
            for i in 0..<4 { game.moveHero(to: game.pickups[i].pos); for _ in 0..<120 { game.step(0.05) } }
            _ = game.build(.tower, at: 2)
            finishStage()
            return
        }
        if name == "fight" { game.collectAllNow(); _ = game.build(.tower, at: 2); _ = game.build(.tower, at: 3); finishStage(); game.startWave(); autopilot = true; flush(); return }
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
            case "wave": return p == .wave(1)
            case "clear": return p == .cleared(0)
            case "cards": return p == .cards
            case "win": return p == .won
            default: if case .lost = p { return true } else { return false }
            }
        }
        if name == "wave" { autopilot = true }
        if name == "manage" { _ = game.upgrade(2); selectedSlot = 3 }
        if name == "clear" { lastReward = balance.rewards.first }
        finishStage()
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
