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
    let balance: Balance
    /// Chụp ảnh App Store / kiểm tra: mở app với -shot <tên>.
    let shot: String?
    /// Chế độ Khó mở khi bản thường đạt 3 sao; kỷ lục sao của mỗi chế độ lưu riêng trên máy.
    @Published private(set) var hard = false
    @Published private(set) var best = [0, 0]
    /// Sao của lượt vừa thắng, và lượt này có phá kỷ lục / mở chế độ Khó không.
    private(set) var stars = 0
    private(set) var newBest = false
    private(set) var openedHard = false
    var hardOpen: Bool { best[0] >= 3 }
    private var autopilot = false
    private var autoTimer = 0.0
    private var runnerTipLeft = 0.0
    private var fireTipLeft = 0.0
    private var fightTipLeft = 0.0
    private var lostDelay = 0.0

    init() {
        guard let url = Bundle.main.url(forResource: "balance", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let b = try? JSONDecoder().decode(Balance.self, from: data) else { fatalError("Thiếu balance.json") }
        balance = b
        best = ["bestNormal", "bestHard"].map { min(3, max(0, UserDefaults.standard.integer(forKey: $0))) }
        shot = UserDefaults.standard.string(forKey: "shot")
        game = GameLogic(balance: b, seed: UInt64.random(in: 1...UInt64.max / 2))
        scene = CampScene.make()
        scene.model = self
        sync()
        if let s = shot { stage(s) }
    }

    func newGame(hard on: Bool? = nil) {
        if let on = on { hard = on && hardOpen }
        game = GameLogic(balance: balance, seed: UInt64.random(in: 1...UInt64.max / 2), hard: hard, losses: hard || shot != nil ? 0 : UserDefaults.standard.integer(forKey: "lossesInRow"))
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
        sync()
        updateMusic()
    }

    func goHome() {
        paused = false
        atHome = true
        updateMusic()
    }

    func updateMusic() {
        guard shot == nil else { return }
        if atHome { Sound.setMusic(0.22); return }
        switch game.phase {
        case .wave: Sound.setMusic(0.42)
        case .won, .lost: Sound.setMusic(0)
        default: Sound.setMusic(0.28)
        }
    }

    /// Thua liền ở bản thường thì lượt sau được trợ giúp; thắng thì về bình thường.
    private func countLoss(_ lost: Bool) {
        guard !hard, shot == nil else { return }
        UserDefaults.standard.set(lost ? UserDefaults.standard.integer(forKey: "lossesInRow") + 1 : 0, forKey: "lossesInRow")
    }

    private func recordWin() {
        stars = game.stars
        let i = hard ? 1 : 0
        newBest = stars > best[i]
        openedHard = !hard && best[0] < 3 && stars == 3
        guard newBest else { return }
        best[i] = stars
        if shot == nil { UserDefaults.standard.set(stars, forKey: hard ? "bestHard" : "bestNormal") }
    }

    var fighting: Bool { if case .wave = phase { return true } else { return false } }
    func pauseIfFighting() { if fighting && !atHome && shot == nil { paused = true } }

    // MARK: - Vòng lặp (gọi từ CampScene.update)

    func tick(_ dt: Double) {
        guard !paused, !atHome, shot != "clear" else { return }
        if autopilot, fighting {
            autoTimer -= dt
            if autoTimer <= 0 {
                autoTimer = 0.4
                if let e = game.mostDangerous { game.moveHero(to: beside(e.pos)) }
            }
        }
        // Bước cố định để kết quả giống phần kiểm thử, không phụ thuộc tốc độ khung hình.
        var remain = min(dt, 0.1)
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

    private func react(to e: GameEvent) {
        switch e {
        case .collected: Sound.play("collect"); Sound.tapHaptic()
        case .built, .repaired: Sound.play("build"); Sound.tapHaptic()
        case .towerShot: Sound.play("shot", volume: 0.45)
        case .heroHit: Sound.play("hit", volume: 0.7); Sound.tapHaptic()
        case .reward(let w, let s): lastReward = Balance.Reward(wood: w, scrap: s); Sound.play("collect")
        case .enemyDown: Sound.play("defeat", volume: 0.6)
        case .spawned: Sound.play("groan", volume: 0.35)
        case .upgraded: Sound.play("upgrade"); Sound.tapHaptic()
        case .buildingHit: Sound.play("thud", volume: 0.5)
        case .buildingDown: Sound.play("crash", volume: 1); Sound.hurtHaptic()
        case .fireHit:
            Sound.play("fire_hurt")
            Sound.hurtHaptic()
            fireTip = true
            fireTipLeft = 1.5
        case .phase(let p):
            updateMusic()
            switch p {
            case .wave(0): fightTip = best[0] == 0; fightTipLeft = 7
            case .wave(1): fightTip = false; runnerTip = true; runnerTipLeft = 5
            case .cleared: Sound.play("wave")
            case .won: countLoss(false); recordWin(); Sound.play("win")
            case .lost: countLoss(true); Sound.play("lose", volume: 1); lostDelay = 1.6; Sound.hurtHaptic()
            default: break
            }
        case .enemyHit, .heroSwing: break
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
        case .prep, .rest:
            if let s = GameLogic.slots.indices.first(where: { k in
                game.canBuild(at: k) && abs(GameLogic.slots[k].x - p.x) < 50 && abs(GameLogic.slots[k].y - p.y) < 36
            }) {
                Sound.play("tap")
                selectedSlot = s
                return
            }
            if selectedSlot == nil, let s = GameLogic.slots.indices.first(where: { k in
                manageable(k) && abs(GameLogic.slots[k].x - p.x) < 46 && p.y < GameLogic.slots[k].y + 36 && p.y > GameLogic.slots[k].y - (buildings[k]?.kind == .tower ? 88 : 44)
            }) {
                Sound.play("tap")
                selectedSlot = s
                return
            }
            if selectedSlot != nil { selectedSlot = nil; return }
            game.moveHero(to: p)
            scene.showTarget(p)
        case .wave, .cleared:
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

    private func stage(_ name: String) {
        if name == "home" || name == "home3" { best = name == "home" ? [0, 0] : [3, 1]; return }
        atHome = false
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
