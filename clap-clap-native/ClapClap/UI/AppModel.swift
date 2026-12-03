import SwiftUI
import SpriteKit
import Combine

enum Screen: Equatable { case title, levels, daily, partners, shop, howTo, game, results }

enum GameMode: Equatable {
    case classic
    case level(Int)
    case daily(Int)
}

/// Everything the results screen shows about the round that just ended.
struct RoundResult {
    var mode: GameMode
    var score: Int
    var goldenStars: Int
    var won: Bool
    var reason: String
    var coinsEarned: Int
    var newRecord: Bool
    var previousBest: Int
    var levelStars: Int = 0
    var levelNewStars: Int = 0
    var streak: Int = 0
    var dailyFirstWin: Bool = false
    var unlockedPartner: String? = nil
    var newStickers: Int = 0
}

final class DefaultsStore: KeyValueStore {
    func string(forKey key: String) -> String? { UserDefaults.standard.string(forKey: key) }
    func set(_ value: String, forKey key: String) { UserDefaults.standard.set(value, forKey: key) }
}

/// One round in progress: the scene plus the numbers the score bar shows.
final class GameSession: ObservableObject {
    let mode: GameMode
    let scene: GameScene
    let goalLabel: String?
    @Published var score = 0
    @Published var stars = 0
    @Published var paused = false

    init(mode: GameMode, setup: RoundSetup, goalLabel: String?) {
        self.mode = mode
        self.goalLabel = goalLabel
        self.scene = GameScene(setup: setup)
    }

    func pause() {
        guard !paused else { return }
        paused = true
        scene.pauseRound()
    }

    func resume() {
        guard paused else { return }
        paused = false
        scene.resumeRound()
    }
}

final class AppModel: ObservableObject {
    @Published var save: SaveData
    @Published var screen: Screen = .title
    @Published var session: GameSession?
    @Published var result: RoundResult?

    private let store = DefaultsStore()

    init() {
        let loaded = SaveStore.load(from: store)
        save = loaded
        Sound.shared.enabled = loaded.soundOn
        if !loaded.seenHow { screen = .howTo }
        // Write straight away so a 1.1 save is carried into the new format on first launch.
        SaveStore.write(loaded, to: store)
    }

    /// Whole days since 1970 in the player's own time zone.
    var today: Int {
        let now = Date()
        let offset = Double(TimeZone.current.secondsFromGMT(for: now))
        return Int(floor((now.timeIntervalSince1970 + offset) / 86400))
    }

    var currentPartner: Partner {
        let p = partner(id: save.partner)
        return save.isUnlocked(p) ? p : partners[0]
    }

    func persist() {
        SaveStore.write(save, to: store)
    }

    func go(_ next: Screen) {
        withAnimation(.easeOut(duration: 0.18)) { screen = next }
    }

    // MARK: Settings

    func setSpeed(_ name: String) { save.speed = name; persist() }
    func setCycle(_ n: Int) { save.cycle = max(3, min(7, n)); persist() }
    func setWords(_ on: Bool) { save.showWords = on; persist() }
    func toggleSound() {
        save.soundOn.toggle()
        Sound.shared.enabled = save.soundOn
        if save.soundOn { Sound.shared.play(.chime) }
        persist()
    }
    func finishHowTo() {
        if !save.seenHow { save.seenHow = true; persist() }
        go(.title)
    }

    // MARK: Partners and shop

    func choose(_ p: Partner) {
        guard save.isUnlocked(p) else { return }
        save.partner = p.id
        persist()
    }

    @discardableResult
    func buy(_ p: Partner) -> Bool {
        let ok = save.buy(partner: p)
        if ok {
            save.partner = p.id
            Sound.shared.play(.chime)
            Haptic.win()
            persist()
        } else {
            Haptic.fail()
        }
        return ok
    }

    @discardableResult
    func buyOrUse(_ item: ShopItem) -> Bool {
        let owned = save.owns(item)
        guard save.buy(item: item) else { Haptic.fail(); return false }
        switch item.kind {
        case .burst: save.burst = item.id
        case .theme: save.theme = item.id
        }
        if !owned { Sound.shared.play(.chime); Haptic.win() } else { Haptic.tap() }
        persist()
        return true
    }

    // MARK: Starting rounds

    func startClassic() {
        start(mode: .classic, pattern: classicPattern(cycle: save.cycle),
              speed: SpeedProfile.named(save.speed), goal: nil, goalLabel: nil)
    }

    func startLevel(_ level: Level) {
        guard save.isLevelOpen(level.number) else { return }
        start(mode: .level(level.number), pattern: level.pattern, speed: level.speed,
              goal: level.threeStars, goalLabel: "\(level.goal)")
    }

    func startDaily() {
        let day = today
        let c = dailyChallenge(day: day)
        start(mode: .daily(day), pattern: c.pattern, speed: c.speed, goal: c.goal, goalLabel: "\(c.goal)")
    }

    func replay() {
        guard let mode = (result?.mode ?? session?.mode) else { startClassic(); return }
        switch mode {
        case .classic: startClassic()
        case .level(let n): if let level = levels.first(where: { $0.number == n }) { startLevel(level) }
        case .daily: startDaily()
        }
    }

    private func start(mode: GameMode, pattern: [Move], speed: SpeedProfile, goal: Int?, goalLabel: String?) {
        let setup = RoundSetup(pattern: pattern, speed: speed, goal: goal, partner: currentPartner,
                               themeID: save.theme, burstID: save.burst, showWords: save.showWords,
                               guideFirstCycleOnly: mode == .classic && !save.showWords)
        let s = GameSession(mode: mode, setup: setup, goalLabel: goalLabel)
        s.scene.onScore = { [weak s] score, stars in
            s?.score = score
            s?.stars = stars
        }
        s.scene.onFinish = { [weak self] outcome in
            self?.finish(mode: mode, outcome: outcome)
        }
        result = nil
        session = s
        go(.game)
    }

    func quitRound() {
        session = nil
        go(.title)
    }

    // MARK: Ending rounds

    private func finish(mode: GameMode, outcome: RoundOutcome) {
        let unlockedBefore = partners.filter { save.isUnlocked($0) }.map { $0.id }
        let stickersBefore = save.stickers
        var r = RoundResult(mode: mode, score: outcome.score, goldenStars: outcome.stars, won: outcome.won,
                            reason: outcome.reason, coinsEarned: 0, newRecord: false, previousBest: save.best)
        save.roundsPlayed += 1

        switch mode {
        case .classic:
            r.coinsEarned = Rewards.classicCoins(score: outcome.score, stars: outcome.stars)
            if outcome.score > save.best {
                r.newRecord = save.best > 0
                save.best = outcome.score
            }
        case .level(let n):
            if let level = levels.first(where: { $0.number == n }) {
                r.levelStars = level.stars(for: outcome.score)
                r.levelNewStars = save.setStars(level: n, stars: r.levelStars)
                r.coinsEarned = Rewards.levelCoins(newStars: r.levelNewStars) + outcome.score / 10
                r.won = r.levelStars > 0
            }
        case .daily(let day):
            if outcome.won {
                r.dailyFirstWin = !save.dailyDone(today: day)
                r.streak = save.completeDaily(today: day)
                r.coinsEarned = r.dailyFirstWin ? Rewards.dailyCoins(streak: r.streak) : 2
            } else {
                r.streak = save.currentStreak(today: day)
                r.coinsEarned = outcome.score / 10
            }
        }
        save.coins += r.coinsEarned
        r.newStickers = save.stickers - stickersBefore
        r.unlockedPartner = partners.first { save.isUnlocked($0) && !unlockedBefore.contains($0.id) }?.name
        persist()
        result = r
        if r.newRecord || r.unlockedPartner != nil { Sound.shared.play(.chime) }
        go(.results)
    }
}
