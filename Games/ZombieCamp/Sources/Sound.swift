import AVFoundation
import UIKit

/// Tiếng động ngắn và nhạc nền. Dùng phiên .ambient nên theo công tắc im lặng của máy.
@MainActor
enum Sound {
    private static var pools: [String: [AVAudioPlayer]] = [:]
    private static var last: [String: TimeInterval] = [:]
    private static var ready = false

    private static var music: AVAudioPlayer?
    static var musicOff: Bool {
        get { UserDefaults.standard.bool(forKey: "musicOff") }
        set { UserDefaults.standard.set(newValue, forKey: "musicOff"); if newValue { music?.pause() } }
    }

    private static func prepare() {
        guard !ready else { return }
        ready = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

    /// Âm lượng nhạc nền; 0 là lặng dần rồi dừng.
    static func setMusic(_ volume: Float) {
        prepare()
        if musicOff || volume <= 0 {
            music?.setVolume(0, fadeDuration: 0.6)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { if let m = music, m.volume < 0.01 { m.pause() } }
            return
        }
        if music == nil, let url = Bundle.main.url(forResource: "music", withExtension: "wav") {
            music = try? AVAudioPlayer(contentsOf: url)
            music?.numberOfLoops = -1
            music?.volume = 0
        }
        if music?.isPlaying == false { music?.play() }
        music?.setVolume(volume, fadeDuration: 0.6)
    }

    static func play(_ name: String, volume: Float = 0.8) {
        prepare()
        let now = ProcessInfo.processInfo.systemUptime
        if let t = last[name], now - t < 0.05 { return }
        last[name] = now
        var pool = pools[name] ?? []
        let free = pool.first { !$0.isPlaying }
        if let p = free {
            p.volume = volume
            p.currentTime = 0
            p.play()
            return
        }
        guard pool.count < 4, let url = Bundle.main.url(forResource: name, withExtension: "wav"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.volume = volume
        p.play()
        pool.append(p)
        pools[name] = pool
    }

    static func tapHaptic() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func hurtHaptic() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
}
