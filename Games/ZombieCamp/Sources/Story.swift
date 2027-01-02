import SwiftUI
import UserNotifications

/// Kịch bản 10 phút đầu, cảnh trại sống động và chuyến trinh sát của Bác Anton.
extension CampModel {
    static let ftuKey = "ftu"
    struct Gain: Equatable { var place: Place; var amount: Int; var id = UUID() }

    /// Đang đứng ở trại (không phải bản đồ hay trong trận).
    var atCamp: Bool { visible && !map }

    func after(_ s: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { f() } }

    // MARK: - Hiện dần

    func shows(_ p: Place) -> Bool {
        if ftu >= .done { return true }
        switch p {
        case .fire: return true
        case .wood: return ftu >= .dawn
        case .iron: return ftu > .iron || camp.level(.iron) > 0 || (ftu == .iron && beatN > 0)
        case .tent: return ftu >= .newcomer
        default: return false
        }
    }
    var showsGoods: Bool { ftu >= .gather }
    var showsAllGoods: Bool { ftu >= .upgrade }

    /// Lời nhắc của Bác Anton, tối đa 8 từ.
    var prompt: String? {
        guard !scene, panel == nil else { return nil }
        switch ftu {
        case .fire: return beatN < 3 ? T("Chạm để thêm củi!", "Tap to add wood!") : nil
        case .gather: return T("Chạm để thu hoạch gỗ!", "Tap to collect the wood!")
        case .assign: return T("Giao người vào làm!", "Put someone to work!")
        case .stage1: return T("Zombie còn ngoài kia. Đi thôi!", "Zombies are still out there. Go!")
        case .upgrade: return camp.level(.fire) > 1 ? nil : camp.state.upgrading == nil ? T("Nâng cấp để mở rộng trại!", "Upgrade to grow your camp!") : T("Sắp xong rồi!", "Almost there!")
        case .iron: return T("Dựng Bãi sắt nào!", "Set up the Scrapyard!")
        case .stage2: return T("Dựng hàng rào chặn zombie!", "Use fences to stop zombies!")
        case .gift: return T("Có quà ngày đầu!", "Your first gift is here!")
        case .map: return T("Hành trình mới bắt đầu!", "A new journey begins!")
        case .scout: return T("Tiễn Bác Anton đi trinh sát!", "Send Uncle Anton scouting!")
        default: return nil
        }
    }

    /// Chỗ bàn tay chỉ trong cảnh trại.
    var target: Place? {
        guard !scene, panel == nil else { return nil }
        switch ftu {
        case .fire: return beatN < 3 ? .fire : nil
        case .gather, .assign: return .wood
        case .upgrade: return camp.state.upgrading == nil && camp.level(.fire) < 2 ? .fire : nil
        case .iron: return .iron
        default: return nil
        }
    }

    func step(_ s: Ftu) {
        guard s != ftu else { return }
        setFtu(s)
        beatN = 0
        refreshStage()
        play(s)
    }

    /// Điều kiện đủ thì sang bước kế. Gọi sau mỗi thay đổi và khi về trại, nên thoát giữa chừng vẫn nối đúng chỗ.
    func check() {
        guard shot == nil, visible, !scene else { return }
        switch ftu {
        case .gather where camp.stored(.wood) == 0 && beatN > 0: after(0.9) { [self] in if ftu == .gather { step(.assign) } }
        case .assign where !camp.crew(.wood).isEmpty: after(1.6) { [self] in if ftu == .assign { step(.stage1) } }
        case .stage1 where camp.state.stars[0] > 0: step(.upgrade)
        case .upgrade where camp.level(.fire) > 1: step(.iron)
        case .iron where camp.level(.iron) > 0: after(2.4) { [self] in if ftu == .iron { step(.stage2) } }
        case .stage2 where camp.state.stars[1] > 0: step(.newcomer)
        case .gift where !camp.giftReady: after(0.5) { [self] in if ftu == .gift, panel == nil || panel == .daily { panel = nil; step(.map) } }
        case .map where beatN > 0 && !map: step(.scout)
        case .scout where camp.scoutAway || !camp.canScout: if beatN == 0 { finishFtu() }
        default: break
        }
    }

    func finishFtu() {
        setFtu(.done)
        refreshStage()
    }

    /// Bỏ qua phần mở đầu: vào trại ngay, có đủ nút.
    func skipFtu() {
        setScene(false)
        setLogo(false)
        stage3D.showZombies(false)
        setFtu(.done)
        refreshStage()
        enter()
    }

    // MARK: - Từng cảnh

    /// Mỗi lần màn trại hiện ra: đặt ánh sáng, nhạc, rồi chạy tiếp bước đang dở.
    func enter() {
        guard shot == nil, !scene else { return }
        if ftu > .dawn { mood() }
        let s = ftu
        check()
        if s == ftu { play(s) }
        // Người mới từ ải về
        for id in fresh { stage3D.arrive(id) }
        if !fresh.isEmpty, ftu == .done {
            Sound.play("run_steps", volume: 0.5)
            after(1.8) { Sound.play("reward") }
        }
        clearFresh()
    }

    /// Tối ở máy thì trại cũng tối. Trong 10 phút đầu luôn là ban ngày.
    var isNight: Bool {
        guard ftu == .done else { return false }
        let h = Calendar.current.component(.hour, from: Date())
        return h >= 19 || h < 5
    }

    func mood() {
        let n = isNight
        stage3D.setNight(n ? 1 : 0, over: 0)
        Sound.music(.camp, volume: n ? 0.24 : 0.34)
        Sound.ambient(fire: n ? 0.6 : 0.22, night: n ? 0.6 : 0, day: n ? 0 : 0.45, woods: n ? 0.35 : 0.2)
    }

    private func play(_ s: Ftu) {
        guard shot == nil, visible else { return }
        switch s {
        case .fire:
            guard beatN == 0 else { return }
            stage3D.setFlame(1)
            stage3D.setNight(1, over: 0)
            stage3D.shoot(x: 0, z: -1.2, k: 0.4, over: 0)
            stage3D.shoot(x: 0, z: -1.2, k: 0.34, over: 9)
            Sound.music(nil)
            Sound.ambient(fire: 0.35, night: 0.8)
        case .dawn: dawn()
        case .gather:
            stage3D.setFlame(7)
            if camp.stored(.wood) == 0, camp.crew(.wood).isEmpty { camp.edit { $0.store["wood"] = 12 }; persist() }
            stage3D.focus(.wood, k: 0.66)
            tu("tu_point", 2.5, "tu_point")
        case .assign:
            stage3D.focus(.wood, k: 0.72)
            tu("tu_point", 2, "tu_point")
        case .stage1:
            stage3D.shoot(over: 1.2)
            tu("tu_wow", 2, "tu_wow")
        case .upgrade:
            stage3D.focus(.fire, k: 0.7)
            tu("tu_wave", 2, "tu_happy")
        case .iron: reveal()
        case .stage2:
            stage3D.shoot(over: 1.2)
            tu("tu_point", 2, "tu_point")
        case .newcomer: newcomer()
        case .gift:
            stage3D.shoot(over: 1)
            if !camp.giftReady { check() }
        case .map: break
        case .scout:
            stage3D.shoot(x: 0.6, z: 2.6, k: 0.7, over: 1)
            stage3D.pose(0, "tu_wave", 3)
            Sound.play("tu_hello")
        case .fight, .done: break
        }
    }

    private func tu(_ pose: String, _ s: Double, _ sound: String) {
        stage3D.pose(0, pose, s)
        after(0.5) { Sound.play(sound, volume: 0.8) }
    }

    /// Chạm lửa: ném củi. Khúc thứ ba thì lửa bùng, lộ zombie.
    private func feed() {
        guard ftu == .fire, beatN < 3 else { return }
        beatN += 1
        let n = beatN
        stage3D.toss(from: [-2.2, 2, -0.6][n - 1]) { [self] in
            Sound.play("log_throw", volume: 0.9, shift: Float(n) * 0.05)
            Sound.midHaptic()
            guard n == 3 else { stage3D.setFlame(n + 1, flare: 0.25); return }
            setScene(true)
            stage3D.showZombies(true)
            stage3D.setFlame(6, flare: 1)
            stage3D.rumble(0.22)
            stage3D.shoot(x: 0, z: -4.6, k: 0.74, over: 1.5)
            Sound.play("fire_burst", volume: 1)
            Sound.hurtHaptic()
            Sound.music(.night, volume: 0.42, over: 2.5)
            Sound.ambient(fire: 0.6, night: 0.7)
            after(0.7) { Sound.play("groan_far", volume: 1) }
            after(1.2) { [self] in stage3D.setFlame(7) }
            after(1.7) { Sound.play("zgroan") }
            after(3.1) { [self] in
                guard ftu == .fire else { return }
                setFtu(.fight)
                startPrologue()
            }
            after(4) { [self] in stage3D.showZombies(false); setScene(false) }
        }
    }

    /// Bình minh 5 giây; chạm là bỏ qua.
    private func dawn() {
        setScene(true)
        refreshStage()
        for p in camp.state.people { stage3D.put(p.id, SIMD2(0, 30)) }
        stage3D.setFlame(7)
        stage3D.setNight(1, over: 0)
        stage3D.shoot(x: 0, z: -1.4, k: 0.46, over: 0)
        Sound.ambient(fire: 0.4, night: 0.4)
        after(0.3) { [self] in
            guard ftu == .dawn else { return }
            stage3D.setNight(0, over: 2)
            stage3D.shoot(over: 2.6)
            stage3D.ring(CampStage.fire, wide: 30, delay: 0.3)
            Sound.play("dawn", volume: 0.9)
            Sound.music(.win, volume: 0.5, over: 0.6)
            Sound.ambient(fire: 0.22, day: 0.6, over: 3)
        }
        after(0.9) { [self] in if ftu == .dawn { setLogo(true) } }
        after(1.3) { [self] in
            guard ftu == .dawn else { return }
            for p in camp.state.people { stage3D.arrive(p.id) }
            Sound.play("run_steps", volume: 0.6)
        }
        after(3.7) { [self] in
            guard ftu == .dawn else { return }
            Sound.play("tu_hello", volume: 1)
            setLogo(false)
            say(T("Chúng ta sống sót rồi!", "We made it!"))
        }
        after(5) { [self] in endDawn() }
    }

    func endDawn() {
        guard ftu == .dawn, scene else { return }
        setLogo(false)
        stage3D.setNight(0, over: 0.4)
        for p in camp.state.people { stage3D.put(p.id, SIMD2(1.9, 1.2)); stage3D.free(p.id) }
        setScene(false)
        Sound.music(.camp, volume: 0.34, over: 3)
        step(.gather)
    }

    /// Lửa lên cấp 2: vòng sáng lan, Bãi sắt hiện ra.
    private func reveal() {
        panel = nil
        guard camp.level(.iron) == 0, beatN == 0 else { check(); return }
        setScene(true)
        stage3D.shoot(over: 1.4)
        after(1) { [self] in
            stage3D.focus(.iron, k: 0.62)
            beatN = 1
            refreshStage()
            stage3D.shine(CampStage.spots[.iron]!.at + SIMD2(0, 0.4))
            Sound.play("unlock", volume: 1)
            Sound.winHaptic()
        }
        after(2.6) { [self] in setScene(false); tu("tu_point", 2, "tu_point") }
    }

    private func newcomer() {
        guard beatN == 0 else { return }
        beatN = 1
        setScene(true)
        stage3D.shoot(x: 0, z: 4.6, k: 0.72, over: 1.1)
        let id = camp.state.people.map { $0.id }.max() ?? 0
        clearFresh()
        stage3D.arrive(id)
        Sound.play("run_steps", volume: 0.6)
        after(2.4) { [self] in
            Sound.play("unlock")
            Sound.winHaptic()
            stage3D.pose(0, "tu_wave", 2)
            say(T("\(camp.state.people.last?.name ?? "") đã vào trại!", "\(camp.state.people.last?.name ?? "") joined you!"))
        }
        after(4.6) { [self] in setScene(false); step(.gift) }
    }

    /// Một công trình vừa nâng xong.
    func finished(_ p: Place, _ level: Int) {
        Sound.winHaptic()
        if atCamp {
            let s = CampStage.spots[p]!
            refreshStage()
            stage3D.bounce(p)
            stage3D.burst(s.at, wide: s.width)
            // Vòng sáng lan trên đất, người trong trại reo
            stage3D.ring(s.at, wide: p == .fire ? 26 : 11)
            if p == .fire { stage3D.setFlame(7, flare: 1); stage3D.ring(s.at, wide: 18, delay: 0.25); stage3D.rumble(0.12); Sound.play("fire_burst", volume: 0.9) }
            stage3D.cheer()
            after(0.45) { Sound.play("cheer", volume: 0.8) }
        }
        Sound.play("upgrade", volume: 1)
        say(T("\(p.name) lên cấp \(level)!", "\(p.name) is now level \(level)!"))
        after(ftu == .done ? 0 : 1.4) { [self] in check() }
    }

    // MARK: - Chạm trong trại

    func tap(_ q: CGPoint) {
        if scene, ftu == .dawn { endDawn(); return }
        guard !scene else { return }
        if ftu == .fire { feed(); return }
        switch stage3D.hit(q) {
        case .place(let p): tap(p)
        case .person(let i): tapPerson(i)
        case .prop(let p): tapProp(p)
        case nil: break
        }
    }

    func tap(_ p: Place) {
        guard !scene, shows(p) else { return }
        switch ftu {
        case .fire: feed()
        case .gather:
            guard p == .wood else { wrong(); return }
            beatN = 1
            harvest(.wood)
        case .assign:
            guard p == .wood else { wrong(); return }
            let free = camp.idle.first { $0.skill == .wood } ?? camp.idle.first
            if let f = free, camp.assign(f.id, to: .wood) {
                Sound.play("tu_happy")
                Sound.tapHaptic()
                stage3D.bounce(.wood)
                persist()
                refreshStage()
                objectWillChange.send()
                check()
            }
        case .iron:
            guard p == .iron else { wrong(); return }
            upgrade(.iron)
        case .upgrade where p != .fire: wrong()
        // Lửa vừa lên cấp, đang chờ sang bước kế: không mở bảng nữa kẻo che mất lời nhắc
        case .upgrade where camp.level(.fire) > 1: stage3D.bounce(p)
        default:
            Sound.play("ui_tap")
            stage3D.bounce(p)
            panel = .place(p)
        }
    }

    private func tapPerson(_ i: Int) {
        guard let p = camp.state.people.first(where: { $0.id == i }) else { stage3D.people[i]?.sprite.bounce = 1; Sound.play("ui_tap"); return }
        stage3D.people[i]?.sprite.bounce = 1
        if ftu == .done, camp.state.talk?.person == i { openTalk(); return }
        if i == 0 {
            if ftu == .scout { Sound.play("ui_tap"); panel = .scout; return }
            if ftu == .done, camp.canScout { Sound.play("tu_point"); panel = .scout; return }
            stage3D.pose(0, "tu_wave", 1.6)
            Sound.play("tu_happy", volume: 0.7)
        } else if ftu == .done {
            stage3D.pose(i, "wave", 1.2)
            Sound.play("ui_tap")
            say(p.job == nil ? T("\(p.name) đang rảnh", "\(p.name) is idle") : "\(p.name) · \(p.job!.name)")
        }
    }

    private func wrong() {
        stage3D.pose(0, "tu_point", 1.4)
        Sound.play("ui_no", volume: 0.7)
        Sound.play("tu_point", volume: 0.7)
    }

    // MARK: - Trinh sát

    func sendScout() {
        guard camp.sendScout(now: Date().timeIntervalSince1970) else { return }
        panel = nil
        persist()
        let first = ftu == .scout
        if first { beatN = 1 }
        Sound.play("tu_hello", volume: 1)
        stage3D.shoot(x: 0, z: 5.4, k: 0.72, over: 1.2)
        after(0.4) { Sound.play("run_steps", volume: 0.5) }
        stage3D.leave(0) { [self] in
            stage3D.shoot(over: 1.4)
            if !UserDefaults.standard.bool(forKey: "askedNotify") { panel = .notify } else { Notify.schedule(at: camp.state.scoutEnd) }
            if first { finishFtu() }
            refreshStage()
        }
        objectWillChange.send()
    }

    func answerNotify(_ yes: Bool) {
        UserDefaults.standard.set(true, forKey: "askedNotify")
        panel = nil
        if yes { Notify.ask { [self] in Notify.schedule(at: camp.state.scoutEnd) } }
    }

    func returnScout() {
        guard let r = camp.claimScout(now: Date().timeIntervalSince1970) else { return }
        Notify.cancel()
        setReport(r)
        persist()
        refreshStage()
        stage3D.arrive(0)
        Sound.play("tu_hello")
        after(0.5) { [self] in panel = .scoutBack }
    }

    func openChest() {
        let g = camp.chestGoods
        guard camp.openChest() else { return }
        Sound.play("chest")
        Sound.winHaptic()
        persist()
        panel = nil
        say(T("Mở rương: ", "Chest: ") + g.text)
        objectWillChange.send()
    }
}

/// Thông báo tại máy, chỉ một loại: Bác Anton đã về.
enum Notify {
    static func ask(_ then: @escaping () -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in if ok { DispatchQueue.main.async { then() } } }
    }
    static func schedule(at t: Double?) {
        guard let t = t, t > Date().timeIntervalSince1970 + 60 else { return }
        UNUserNotificationCenter.current().getNotificationSettings { s in
            guard s.authorizationStatus == .authorized else { return }
            let c = UNMutableNotificationContent()
            c.title = T("Bác Anton đã về trại!", "Uncle Anton is back!")
            c.body = T("Có thứ mới được tìm thấy.", "He found something new.")
            c.sound = .default
            let q = UNTimeIntervalNotificationTrigger(timeInterval: t - Date().timeIntervalSince1970, repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "scout", content: c, trigger: q))
        }
    }
    /// Doanh trại: báo khi việc xây xong, và khi lính luyện xong hết. Nhiều nhất hai tin mỗi lần rời game.
    static func war(_ jobs: [Job]) {
        let now = Date().timeIntervalSince1970
        var list: [(String, Double, String)] = []
        if let j = jobs.filter({ $0.rush == .build }).min(by: { $0.end < $1.end }) { list.append(("war.build", j.end, T("Xây xong rồi, vào chọn nhà kế!", "Construction finished. Pick the next building!"))) }
        if let j = jobs.filter({ $0.rush != .build }).max(by: { $0.end < $1.end }) { list.append(("war.train", j.end, T("Lính đã sẵn sàng ra trận.", "Your soldiers are ready to march."))) }
        list = list.filter { $0.1 > now + 120 }
        guard !list.isEmpty else { return }
        UNUserNotificationCenter.current().getNotificationSettings { s in
            guard s.authorizationStatus == .authorized else { return }
            for (id, t, text) in list {
                let c = UNMutableNotificationContent()
                c.title = T("Doanh trại", "War base"); c.body = text; c.sound = .default
                UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: t - now, repeats: false)))
            }
        }
    }
    static func calmWar() {
        let ids = ["war.build", "war.train"]
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }
    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["scout"])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["scout"])
    }
}
