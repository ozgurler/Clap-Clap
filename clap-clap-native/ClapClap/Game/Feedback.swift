import AVFoundation
import UIKit

enum SoundName: String, CaseIterable {
    case clap, clapBoth = "clap_both", whiff, thud, chime, tick, win
}

/// Plays the short effect sounds. Uses the ambient category, so the ring/silent switch mutes it
/// and it never interrupts the player's own music.
final class Sound {
    static let shared = Sound()
    var enabled = true
    private var players: [SoundName: [AVAudioPlayer]] = [:]
    private var next: [SoundName: Int] = [:]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for name in SoundName.allCases {
            guard let url = Bundle.main.url(forResource: name.rawValue, withExtension: "wav") else { continue }
            // Two copies of each sound so fast claps can overlap.
            var pool: [AVAudioPlayer] = []
            for _ in 0..<2 {
                if let p = try? AVAudioPlayer(contentsOf: url) {
                    p.prepareToPlay()
                    pool.append(p)
                }
            }
            players[name] = pool
            next[name] = 0
        }
    }

    func play(_ name: SoundName, volume: Float = 1) {
        guard enabled, let pool = players[name], !pool.isEmpty else { return }
        let i = next[name] ?? 0
        let p = pool[i % pool.count]
        next[name] = (i + 1) % pool.count
        p.volume = volume
        p.currentTime = 0
        p.play()
    }
}

enum Haptic {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let notice = UINotificationFeedbackGenerator()

    static func tap() { light.impactOccurred() }
    static func thump() { medium.impactOccurred() }
    static func fail() { notice.notificationOccurred(.error) }
    static func win() { notice.notificationOccurred(.success) }
}
