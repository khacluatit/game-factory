import AVFoundation
import UIKit

/// Tiếng động nhiều biến thể, nhạc theo tình huống, tiếng nền. Dùng phiên .ambient nên theo công tắc im lặng của máy.
@MainActor
enum Sound {
    enum Track: String { case night = "m_night", camp = "m_camp", battle = "m_battle", win = "m_win" }

    // MARK: Cài đặt

    static var musicOff: Bool {
        get { UserDefaults.standard.bool(forKey: "musicOff") }
        set { UserDefaults.standard.set(newValue, forKey: "musicOff"); refresh() }
    }
    static var sfxOff: Bool {
        get { UserDefaults.standard.bool(forKey: "sfxOff") }
        set { UserDefaults.standard.set(newValue, forKey: "sfxOff"); refresh() }
    }
    private static var mute = false

    // MARK: Tiếng động

    private final class Voice {
        let player = AVAudioPlayerNode(), speed = AVAudioUnitVarispeed()
        var until: TimeInterval = 0
        var rank = 0
    }
    private static let engine = AVAudioEngine()
    private static var voices: [Voice] = []
    private static var buffers: [String: [AVAudioPCMBuffer]] = [:]
    private static var lastTake: [String: Int] = [:]
    private static var lastTime: [String: TimeInterval] = [:]
    private static var ready = false
    /// Tiếng báo nguy được chen ngang khi đã đủ 8 tiếng.
    private static let urgent: Set<String> = ["fire_hurt", "collapse", "fire_burst", "lose", "unlock", "ko", "upgrade", "star3", "chest", "bosswarn", "bossslam", "skill", "hero_cut", "pot_boom", "war_cheer", "build_done", "summon", "reveal"]
    /// Nhạc hiệu đúng tông với nhạc nền nên không đổi cao độ.
    private static let tuned: Set<String> = ["reward", "star1", "star2", "star3", "unlock", "upgrade", "task", "lose", "gem", "dawn", "chest", "cheer", "radio", "summon", "reveal"]
    /// Khoảnh khắc lớn: nhạc nền nhỏ lại chừng này giây.
    private static let big: [String: Double] = ["unlock": 1.4, "upgrade": 1.6, "star3": 1.6, "chest": 1.8, "lose": 2, "collapse": 0.8, "fire_burst": 1.2, "radio": 2.5, "hero_cut": 0.8, "war_cheer": 1.6, "summon": 1.2, "reveal": 1.8]
    /// Mức chung của tiếng động so với nhạc.
    private static let level: Float = 0.85

    static func prepare() {
        guard !ready else { return }
        ready = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        guard let f = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 32000, channels: 1, interleaved: false) else { return }
        for _ in 0..<8 {
            let v = Voice()
            engine.attach(v.player)
            engine.attach(v.speed)
            engine.connect(v.player, to: v.speed, format: f)
            engine.connect(v.speed, to: engine.mainMixerNode, format: f)
            voices.append(v)
        }
        engine.prepare()
        try? engine.start()
        let c = NotificationCenter.default
        for n in [AVAudioSession.interruptionNotification, .AVAudioEngineConfigurationChange] {
            c.addObserver(forName: n, object: nil, queue: .main) { _ in Task { @MainActor in wake() } }
        }
    }

    /// Chạy lại sau cuộc gọi hoặc khi đổi tai nghe.
    static func wake() {
        guard ready else { return }
        if !engine.isRunning { try? AVAudioSession.sharedInstance().setActive(true); try? engine.start() }
        refresh()
    }

    static func sleep() {
        for l in loops.values { l.pause() }
    }

    private static func takes(_ name: String) -> [AVAudioPCMBuffer] {
        if let b = buffers[name] { return b }
        var out: [AVAudioPCMBuffer] = []
        for i in 1...4 {
            guard let url = Bundle.main.url(forResource: "\(name)_\(i)", withExtension: "wav"),
                  let file = try? AVAudioFile(forReading: url),
                  let b = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: b)) != nil else { continue }
            out.append(b)
        }
        buffers[name] = out
        return out
    }

    /// Mỗi lần kêu đổi biến thể và cao độ một chút. `shift`: nâng cao độ thêm (nhặt liên tiếp thì cao dần).
    static func play(_ name: String, volume: Float = 1, shift: Float = 0) {
        guard !sfxOff, !mute else { return }
        prepare()
        guard engine.isRunning else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let t = lastTime[name], now - t < 0.045 { return }
        let all = takes(name)
        guard !all.isEmpty else { return }
        var k = Int.random(in: 0..<all.count)
        if all.count > 1, k == lastTake[name] { k = (k + 1) % all.count }
        let rank = urgent.contains(name) ? 1 : 0
        guard let v = voices.first(where: { $0.until <= now }) ?? voices.filter({ $0.rank <= rank && rank > 0 }).min(by: { $0.until < $1.until }) else { return }
        lastTake[name] = k
        lastTime[name] = now
        let b = all[k], rate = max(0.5, min(2, tuned.contains(name) ? 1 : Float.random(in: 0.95...1.05) + shift))
        v.speed.rate = rate
        v.player.volume = volume * level
        if let s = big[name] { duck(s) }
        // Kênh luôn mở sẵn, chỉ thay tiếng đang phát: khỏi gọi play() dồn dập, dễ văng khi hệ âm thanh vừa ngắt
        v.player.scheduleBuffer(b, at: nil, options: .interrupts)
        if !v.player.isPlaying {
            guard engine.isRunning, v.player.engine != nil else { return }
            v.player.play()
        }
        v.rank = rank
        v.until = now + Double(b.frameLength) / b.format.sampleRate / Double(rate)
    }

    static func tapHaptic() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func midHaptic() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func hurtHaptic() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func winHaptic() { UINotificationFeedbackGenerator().notificationOccurred(.success) }

    // MARK: Nhạc và tiếng nền

    /// Một bài lặp liền: bản sau vào chồng lên 1,5 giây cuối của bản trước đúng nhịp.
    private final class Loop {
        static let fade = 1.5
        let length: Double?
        var target: Float = 0
        private var a, b: AVAudioPlayer?
        private var armed = false
        private let url: URL

        init?(_ name: String, length: Double?) {
            guard let u = Bundle.main.url(forResource: name, withExtension: "m4a") else { return nil }
            url = u
            self.length = length
        }

        var playing: Bool { a?.isPlaying == true || b?.isPlaying == true }

        func set(_ volume: Float, over: Double, restart: Bool = false) {
            target = volume
            if volume <= 0 {
                a?.setVolume(0, fadeDuration: over)
                b?.setVolume(0, fadeDuration: over)
                return
            }
            if a == nil { a = try? AVAudioPlayer(contentsOf: url); a?.volume = 0 }
            if restart { b?.stop(); armed = false; a?.currentTime = 0 }
            // Bài chơi một lần thì hết là thôi
            if !playing { if length == nil, !restart { return }; a?.play() }
            a?.setVolume(volume, fadeDuration: over)
        }

        func pause() { a?.pause(); b?.stop(); b = nil; armed = false }

        /// Gọi vài lần mỗi giây.
        func beat() {
            guard let cur = a, cur.isPlaying else { return }
            if target <= 0 {
                if cur.volume < 0.005 { pause() }
                return
            }
            guard let n = length, !armed else { return }
            let left = n - cur.currentTime
            guard left < 0.8 else { return }
            armed = true
            guard let next = try? AVAudioPlayer(contentsOf: url) else { return }
            next.volume = 0
            next.prepareToPlay()
            let wait = max(0, left)
            next.play(atTime: next.deviceCurrentTime + wait)
            b = next
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                guard let me = self, me.armed else { return }
                next.setVolume(me.target, fadeDuration: Self.fade)
                cur.setVolume(0, fadeDuration: Self.fade)
                me.a = next
                me.b = cur
                me.armed = false
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.fade + 0.1) { if me.b === cur { cur.stop(); me.b = nil } }
            }
        }
    }

    private static var loops: [String: Loop] = [:]
    private static let lengths: [String: Double] = ["m_night": 41.143, "m_camp": 60, "m_battle": 43.52, "amb_fire": 12.5, "amb_night": 16.5, "amb_day": 16.5, "amb_woods": 16.5, "amb_base": 18, "amb_fight": 12]
    private static var track: Track?
    private static var trackVolume: Float = 0
    private static var ambience: [String: Float] = [:]
    private static var timer: Timer?
    private static var duckUntil: TimeInterval = 0

    private static func loop(_ name: String) -> Loop? {
        if let l = loops[name] { return l }
        guard let l = Loop(name, length: lengths[name]) else { return nil }
        loops[name] = l
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in Task { @MainActor in beat() } }
        }
        return l
    }

    private static func beat() {
        for l in loops.values { l.beat() }
        if duckUntil > 0, ProcessInfo.processInfo.systemUptime > duckUntil { duckUntil = 0; refresh(over: 1) }
    }

    static func music(_ t: Track?, volume: Float = 0.4, over: Double = 1.5) {
        prepare()
        let fresh = t != track
        track = t
        trackVolume = volume
        refresh(over: over, restart: fresh)
    }

    /// Âm lượng từng lớp tiếng nền, 0 là tắt.
    static func ambient(fire: Float = 0, night: Float = 0, day: Float = 0, woods: Float = 0, base: Float = 0, fight: Float = 0, over: Double = 1.5) {
        prepare()
        ambience = ["amb_fire": fire, "amb_night": night, "amb_day": day, "amb_woods": woods, "amb_base": base, "amb_fight": fight]
        refresh(over: over)
    }

    /// Nhạc nhỏ đi một lúc cho khoảnh khắc lớn.
    static func duck(_ seconds: Double) {
        duckUntil = ProcessInfo.processInfo.systemUptime + seconds
        refresh(over: 0.2)
    }

    private static func refresh(over: Double = 0.6, restart: Bool = false) {
        guard ready else { return }
        for t in [Track.night, .camp, .battle, .win] {
            let on = t == track && !musicOff && !mute
            if on { loop(t.rawValue)?.set(trackVolume * (duckUntil > 0 ? 0.35 : 1), over: over, restart: restart) } else { loops[t.rawValue]?.set(0, over: over) }
        }
        for (n, v) in ambience {
            let on = v > 0 && !sfxOff && !mute
            if on { loop(n)?.set(v, over: over) } else { loops[n]?.set(0, over: over) }
        }
    }

    /// Chụp ảnh kiểm tra thì tắt hẳn tiếng.
    static func silence() { mute = true }
}
