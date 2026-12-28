import AVFoundation
import UIKit

/// 8 tiếng động ngắn. Dùng phiên .ambient nên theo công tắc im lặng của máy.
@MainActor
enum Sound {
    private static var pools: [String: [AVAudioPlayer]] = [:]
    private static var last: [String: TimeInterval] = [:]
    private static var ready = false

    static func play(_ name: String, volume: Float = 0.8) {
        if !ready {
            ready = true
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        }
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
