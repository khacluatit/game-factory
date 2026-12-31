import Foundation

// Những việc để người chơi luôn có thứ muốn làm: Sổ tay của Minh, Bảng trinh sát, bong bóng chuyện.
// Nguyên tắc: không hạn chót, không mất chuỗi ngày, việc cũ không biến mất. Thuần Swift như CampLogic.

/// Một việc trong Sổ tay. Xét theo trạng thái trại nên làm trước cũng được tính.
enum BookTask: Equatable {
    case level(Place, Int), night, assign, tower, fence, people(Int), scout(Int), stage(Int), stars(Int), board(Int), talk(Int), hero(Int), watch(Int), tree(Int)
}

/// Một việc ngắn trên Bảng trinh sát.
struct BoardTask: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable { case clear, gather, patrol, runners, guardTower }
    var id: Int
    var kind: Kind

    /// Dựng sẵn cho việc thu gom, vì việc này vào trận ngay.
    static func setUp(_ g: GameLogic, _ kind: Kind) {
        guard kind == .gather else { return }
        g.build(.tower, at: 2)
        g.build(.fence, at: 1)
        g.startWave()
    }
    /// Thắng rồi thì có đạt điều riêng của việc không.
    static func ok(_ g: GameLogic, _ kind: Kind) -> Bool {
        switch kind {
        case .clear: return true
        case .gather: return g.allCollected
        case .patrol: return g.standing > 0
        case .runners: return g.fireHP >= g.balance.fireHP * 0.7
        case .guardTower: return !g.towerSlots.isEmpty && g.count(.tower) == g.towerSlots.count
        }
    }
}

struct Talk: Codable, Equatable { var person: Int; var n: Int }

extension Camp {
    // MARK: - Sổ tay của Minh

    static let book: [[BookTask]] = [
        [.level(.fire, 1), .night, .assign, .tower, .level(.fire, 2), .level(.iron, 1), .fence, .people(3), .watch(3), .tree(3), .scout(1), .stage(5)],
        [.level(.fire, 3), .level(.kitchen, 1), .stage(6), .board(5), .watch(8), .talk(2), .stage(8), .level(.shop, 1), .stars(16), .stage(10)],
        [.level(.fire, 6), .stage(11), .level(.iron, 5), .board(15), .hero(5), .people(6), .tree(15), .stage(13), .talk(6), .stars(28), .stage(15)],
        [.level(.fire, 8), .stage(16), .board(30), .watch(15), .level(.shop, 6), .hero(7), .stage(18), .talk(10), .level(.kitchen, 6), .stars(42), .stage(20)],
    ]
    var bookChapter: Int { state.bookChapter ?? 0 }
    var bookDone: Int { state.bookDone ?? 0 }
    var bookTask: BookTask? {
        guard Self.book.indices.contains(bookChapter), Self.book[bookChapter].indices.contains(bookDone) else { return nil }
        return Self.book[bookChapter][bookDone]
    }
    var stagesWon: Int { state.stars.filter { $0 > 0 }.count }
    var talksDone: Int { (state.hearts ?? [:]).values.reduce(0, +) }

    /// (đã có, cần)
    func progress(_ t: BookTask) -> (Int, Int) {
        switch t {
        case .level(let p, let n): return (min(n, level(p)), n)
        case .night: return (state.stars[0] > 0 || state.builtTower == true ? 1 : 0, 1)
        case .assign: return (state.people.contains { $0.job != nil } ? 1 : 0, 1)
        // Trại cũ từ bản 0.6 chưa ghi lại đã từng xây gì
        case .tower: return (state.builtTower == true || stagesWon > 0 ? 1 : 0, 1)
        case .fence: return (state.builtFence == true || stagesWon >= 5 ? 1 : 0, 1)
        case .people(let n): return (min(n, state.people.count + state.waiting), n)
        case .scout(let n): return (min(n, state.scouts ?? 0), n)
        case .stage(let n): return (min(n, stagesWon), n)
        case .stars(let n): return (min(n, state.stars.reduce(0, +)), n)
        case .board(let n): return (min(n, state.boardDone ?? 0), n)
        case .talk(let n): return (min(n, talksDone), n)
        case .hero(let n): return (min(n, heroLevel), n)
        case .watch(let n): return (min(n, night.best), n)
        case .tree(let n): return (min(n, night.tree.count), n)
        }
    }
    var bookReady: Bool { bookTask.map { let p = progress($0); return p.0 >= p.1 } ?? false }
    var bookGoods: Goods { Goods(wood: 16, iron: 8, food: 6).times(1 + 0.8 * Double(bookChapter)) }

    @discardableResult
    func claimBook() -> Goods? {
        guard bookReady else { return nil }
        let g = bookGoods
        state.goods = state.goods + g
        state.bookDone = bookDone + 1
        return g
    }

    /// Xong đủ việc của chương thì mở rương lớn.
    var chapterReady: Bool { Self.book.indices.contains(bookChapter) && bookDone >= Self.book[bookChapter].count }
    var chapterGoods: Goods { Goods(wood: 120, iron: 60, food: 50).times(1 + 0.9 * Double(bookChapter)) }
    @discardableResult
    func openChapter() -> Goods? {
        guard chapterReady else { return nil }
        let g = chapterGoods
        state.goods = state.goods + g
        state.bookChapter = bookChapter + 1
        state.bookDone = 0
        return g
    }

    // MARK: - Đồ trang trí, có theo việc đã làm

    /// Số cây đèn lồng Hội An: mỗi chương sổ tay một cây, Bảng trinh sát cấp 4 thêm một cây.
    var lanterns: Int { min(5, bookChapter + (boardLevel >= 4 ? 1 : 0)) }

    // MARK: - Bảng trinh sát

    static let boardHours = 6.0, boardBatch = 5, boardMax = 15
    /// Số việc đã làm để lên cấp 2, 3, 4...
    static let boardSteps = [6, 15, 30, 50, 80]
    var boardLevel: Int { 1 + Self.boardSteps.filter { (state.boardDone ?? 0) >= $0 }.count }
    /// (đã làm, cần) trong cấp này; nil khi đã cao nhất.
    var boardProgress: (Int, Int)? {
        let l = boardLevel, n = state.boardDone ?? 0
        guard l <= Self.boardSteps.count else { return nil }
        let from = l == 1 ? 0 : Self.boardSteps[l - 2]
        return (n - from, Self.boardSteps[l - 1] - from)
    }
    /// Loại việc mở theo cấp bảng.
    var boardKinds: [BoardTask.Kind] { Array(BoardTask.Kind.allCases.prefix(min(5, 2 + boardLevel))) }
    /// Lúc có thêm việc mới; nil khi bảng đang đầy.
    var boardRefill: Double? {
        guard let b = state.board, let at = state.boardAt, b.count < Self.boardMax else { return nil }
        return at + Self.boardHours * 3600
    }

    func openBoard(now: Double) {
        guard state.board == nil else { return }
        state.board = []
        state.boardAt = now
        // Vài phút sau mới có người nhờ chuyện đầu tiên
        state.talkAt = now + 100
        addBoard(Self.boardBatch)
    }

    func addBoard(_ n: Int) {
        var b = state.board ?? []
        let kinds = boardKinds
        for _ in 0..<n where b.count < Self.boardMax {
            let id = (state.boardNext ?? 0) + 1
            state.boardNext = id
            // Xoay vòng cho các việc khác nhau
            b.append(BoardTask(id: id, kind: kinds[(id - 1) % kinds.count]))
        }
        state.board = b
    }

    func fillBoard(_ now: Double) {
        guard state.board != nil, var at = state.boardAt else { return }
        let step = Self.boardHours * 3600
        while now - at >= step {
            at += step
            addBoard(Self.boardBatch)
            if (state.board?.count ?? 0) >= Self.boardMax { at = now }
        }
        state.boardAt = at
    }

    /// Trận ngắn một đợt. Zombie yếu hơn hẳn ải đang tới: làm việc là để thấy mình mạnh lên.
    func boardBattle(_ t: BoardTask) -> Balance {
        let f = min(frontier, config.stages.count - 1)
        var b = battle(f)
        let easy = battle(f / 3)
        b.shambler = easy.shambler
        b.runner = easy.runner
        let more = min(2, stagesWon / 7), rich = stagesWon >= 5
        b.pickups = []
        b.rewards = []
        b.clearPause = 1
        // Đủ dựng một Tháp một Hàng rào; qua chương 1 thì hai Tháp hai Hàng rào
        b.startWood = (b.tower.wood + b.fence.wood) * (rich ? 2 : 1)
        b.startScrap = (b.tower.scrap + b.fence.scrap) * (rich ? 2 : 1)
        switch t.kind {
        case .clear: b.waves = [Balance.Wave(shambler: (rich ? 9 : 6) + more, runner: 0, gap: 1.5)]
        case .runners: b.waves = [Balance.Wave(shambler: 0, runner: (rich ? 9 : 6) + more, gap: 1.6)]
        case .patrol: b.waves = [Balance.Wave(shambler: (rich ? 7 : 4) + more, runner: 2, gap: 1.6)]
        case .guardTower: b.waves = [Balance.Wave(shambler: rich ? 6 : 4, runner: 2 + more, gap: 1.7)]
        case .gather:
            b.loot = true
            b.pickups = base.pickups.map { var p = $0; p.wood = min(p.wood, 10); p.scrap = min(p.scrap, 10); return p }
            b.waves = [Balance.Wave(shambler: 4 + more / 2, runner: 1, gap: 2.4)]
        }
        return b
    }

    func boardGoods(_ k: BoardTask.Kind) -> Goods {
        let g: Goods
        switch k {
        case .clear: g = Goods(wood: 18, iron: 8, food: 5)
        case .gather: g = Goods(wood: 26, iron: 12, food: 0)
        case .patrol: g = Goods(wood: 14, iron: 6, food: 12)
        case .runners: g = Goods(wood: 12, iron: 14, food: 6)
        case .guardTower: g = Goods(wood: 16, iron: 12, food: 8)
        }
        return g.times((1 + 0.1 * Double(boardLevel - 1)) * (1 + 0.05 * Double(stagesWon)))
    }

    struct BoardReport: Equatable { var goods = Goods(); var levelUp = false; var heroUp = false; var xp = 0 }
    @discardableResult
    func finishBoard(_ id: Int) -> BoardReport? {
        guard let i = state.board?.firstIndex(where: { $0.id == id }), let t = state.board?[i] else { return nil }
        let l = boardLevel, h = heroLevel
        var r = BoardReport(goods: boardGoods(t.kind).times(jobShare), xp: 3)
        countJob()
        // Đang đầy mà vừa bớt một việc: đếm 6 giờ từ lúc này
        if state.board!.count >= Self.boardMax { state.boardAt = state.last }
        state.board!.remove(at: i)
        state.boardDone = (state.boardDone ?? 0) + 1
        // Bảng không bao giờ cạn: bớt một việc thì có việc mới ngay
        if state.board!.count < Self.boardBatch { addBoard(1) }
        state.goods = state.goods + r.goods
        state.xp += r.xp
        r.levelUp = boardLevel > l
        r.heroUp = heroLevel > h
        return r
    }

    // MARK: - Bong bóng chuyện

    /// Mỗi người có chừng này câu chuyện.
    static let talksEach = 3
    static let talkHours = 3.0
    func heart(_ p: Person) -> Int { state.hearts?["\(p.look)"] ?? 0 }

    func tickTalk(_ now: Double) {
        guard state.board != nil, state.talk == nil, now >= (state.talkAt ?? 0) else { return }
        // Người ít chuyện nhất trước, Bác Anton đang đi vắng thì thôi
        let who = state.people.filter { !($0.id == 0 && scoutAway) && heart($0) < Self.talksEach }.min { (heart($0), $0.id) < (heart($1), $1.id) }
        if let p = who { state.talk = Talk(person: p.id, n: heart(p)) }
    }

    var talkGoods: Goods { Goods(wood: 10, iron: 5, food: 5).times(1 + 0.4 * Double(level(.fire) - 1)) }
    @discardableResult
    func answerTalk() -> Goods? {
        guard let t = state.talk, let p = state.people.first(where: { $0.id == t.person }) else { state.talk = nil; return nil }
        var h = state.hearts ?? [:]
        h["\(p.look)", default: 0] += 1
        state.hearts = h
        state.talk = nil
        state.talkAt = state.last + Self.talkHours * 3600
        let g = talkGoods
        state.goods = state.goods + g
        return g
    }

    // MARK: - Góc radio

    static let radioClips = 10
    var radioOpen: Bool { stagesWon >= 5 }
    /// Số đoạn phát thanh đã bắt được sóng: mở dần theo ải.
    var radioClipsOpen: Int { radioOpen ? min(Self.radioClips, stagesWon - 2) : 0 }
    var radioNew: Bool { (state.radioHeard ?? 0) < radioClipsOpen }
}
