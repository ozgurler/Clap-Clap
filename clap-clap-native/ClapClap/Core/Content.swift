import Foundation

// MARK: Partners

public struct Partner: Equatable {
    public let id: String
    public let name: String
    public let trait: String
    public let look: String
    public let skin: String, skinHi: String, hair: String, outfit: String, accent: String
    /// Best score that unlocks this partner for free. 0 means always available.
    public let unlockScore: Int
    /// Coin price to unlock early.
    public let price: Int
}

public let partners: [Partner] = [
    Partner(id: "pip", name: "Pip", trait: "Always up for one more round", look: "curls",
            skin: "C98B62", skinHi: "E3AE84", hair: "3A2A1F", outfit: "2FBFA0", accent: "F9636A", unlockScore: 0, price: 0),
    Partner(id: "bo", name: "Bo", trait: "Claps a little too hard", look: "cap",
            skin: "F2B98E", skinHi: "FFD6B0", hair: "6B4A2F", outfit: "F9636A", accent: "FFC53D", unlockScore: 0, price: 0),
    Partner(id: "nana", name: "Nana Rue", trait: "Never misses a beat", look: "braids",
            skin: "8D5A3B", skinHi: "AE7550", hair: "2B1B12", outfit: "FFC53D", accent: "2F1F4A", unlockScore: 0, price: 0),
    Partner(id: "zia", name: "Zia", trait: "Counts the beat out loud", look: "scarf",
            skin: "A9714B", skinHi: "C68F63", hair: "2B1B12", outfit: "7C5CD6", accent: "C9B6F5", unlockScore: 0, price: 0),
    Partner(id: "rex", name: "Rex", trait: "Loves the BOTH claps best", look: "hood",
            skin: "E8B48C", skinHi: "FFD2AE", hair: "4A3324", outfit: "3FAE5A", accent: "2FBFA0", unlockScore: 40, price: 150),
    Partner(id: "mo", name: "Grandpa Mo", trait: "Been clapping for seventy years", look: "beard",
            skin: "D9A57A", skinHi: "F0C39A", hair: "F2EDE4", outfit: "4A7BC8", accent: "E9E4DA", unlockScore: 60, price: 250),
]

public func partner(id: String) -> Partner {
    partners.first { $0.id == id } ?? partners[0]
}

// MARK: Shop

public enum ShopKind: String { case burst, theme }

public struct ShopItem: Equatable {
    public let id: String
    public let kind: ShopKind
    public let name: String
    public let blurb: String
    public let price: Int
}

public let shopItems: [ShopItem] = [
    ShopItem(id: "burst.star", kind: .burst, name: "Star", blurb: "The classic clap burst", price: 0),
    ShopItem(id: "burst.hearts", kind: .burst, name: "Hearts", blurb: "A puff of little hearts", price: 60),
    ShopItem(id: "burst.confetti", kind: .burst, name: "Confetti", blurb: "Paper bits everywhere", price: 100),
    ShopItem(id: "burst.bolt", kind: .burst, name: "Lightning", blurb: "Zap on every clap", price: 140),
    ShopItem(id: "theme.sunny", kind: .theme, name: "Sunny", blurb: "Warm cream, the original", price: 0),
    ShopItem(id: "theme.night", kind: .theme, name: "Night", blurb: "Clap under the stars", price: 80),
    ShopItem(id: "theme.candy", kind: .theme, name: "Candy", blurb: "Pink and sweet", price: 120),
    ShopItem(id: "theme.ocean", kind: .theme, name: "Ocean", blurb: "Cool blue water", price: 120),
]

// MARK: Levels

public struct Level: Equatable {
    public let number: Int
    public let name: String
    public let pattern: [Move]
    public let speed: SpeedProfile
    /// Claps for one star. Two stars at 1.5x, three at 2x, where the level ends.
    public let goal: Int

    public var twoStars: Int { goal + goal / 2 }
    public var threeStars: Int { goal * 2 }

    public func stars(for score: Int) -> Int {
        if score >= threeStars { return 3 }
        if score >= twoStars { return 2 }
        if score >= goal { return 1 }
        return 0
    }
    /// Moves this level uses that no earlier level did.
    public var newMoves: [Move] {
        let earlier = Set(levels.filter { $0.number < number }.flatMap { $0.pattern })
        var seen = Set<Move>()
        return pattern.filter { !earlier.contains($0) && seen.insert($0).inserted }
    }
}

private let gentle = SpeedProfile(start: 2.4, min: 0.85, decay: 0.975)
private let steady = SpeedProfile(start: 2.0, min: 0.65, decay: 0.970)
private let brisk = SpeedProfile(start: 1.6, min: 0.52, decay: 0.962)
private let quick = SpeedProfile(start: 1.25, min: 0.45, decay: 0.955)

public let levels: [Level] = [
    Level(number: 1, name: "Warm Up", pattern: [.right, .left, .both], speed: gentle, goal: 10),
    Level(number: 2, name: "Double Trouble", pattern: [.doubleRight, .doubleLeft, .both], speed: gentle, goal: 10),
    Level(number: 3, name: "Crossing", pattern: [.crossLR, .both, .crossRL, .both], speed: gentle, goal: 10),
    Level(number: 4, name: "Hold On", pattern: [.right, .left, .hold], speed: gentle, goal: 10),
    Level(number: 5, name: "Mix It", pattern: [.right, .doubleRight, .left, .doubleLeft, .both], speed: steady, goal: 12),
    Level(number: 6, name: "Zigzag", pattern: [.crossLR, .crossRL, .doubleBoth], speed: steady, goal: 12),
    Level(number: 7, name: "Patience", pattern: [.hold, .right, .hold, .left, .both], speed: steady, goal: 12),
    Level(number: 8, name: "Quick Hands", pattern: [.right, .left, .right, .left, .doubleBoth], speed: quick, goal: 15),
    Level(number: 9, name: "Twister", pattern: [.crossLR, .doubleLeft, .crossRL, .doubleRight, .both], speed: brisk, goal: 15),
    Level(number: 10, name: "Squeeze", pattern: [.both, .hold, .doubleBoth, .hold], speed: brisk, goal: 15),
    Level(number: 11, name: "Everything", pattern: [.right, .doubleLeft, .crossLR, .hold, .doubleBoth, .crossRL], speed: brisk, goal: 18),
    Level(number: 12, name: "Grand Finale",
          pattern: [.crossRL, .doubleRight, .both, .crossLR, .doubleLeft, .hold, .right, .left, .doubleBoth],
          speed: quick, goal: 20),
]

// MARK: Daily challenge

/// Small, repeatable random numbers so everyone gets the same pattern on the same day.
public struct SeededRandom {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    public mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    public mutating func below(_ n: Int) -> Int { Int(next() % UInt64(Swift.max(1, n))) }
}

public struct DailyChallenge: Equatable {
    public let day: Int
    public let pattern: [Move]
    public let speed: SpeedProfile
    public let goal: Int
}

/// `day` is a whole number of days since 1970 in the player's own time zone.
public func dailyChallenge(day: Int) -> DailyChallenge {
    var rng = SeededRandom(seed: UInt64(bitPattern: Int64(day)) &* 2654435761)
    let singles: [Move] = [.right, .left]
    let specials: [Move] = [.doubleRight, .doubleLeft, .doubleBoth, .crossLR, .crossRL, .hold]
    let length = 5 + rng.below(3)
    var pattern: [Move] = []
    var specialCount = 0
    for i in 0..<(length - 1) {
        // Never two of the same move in a row, and at least two special moves a day.
        let needSpecial = specialCount < 2 && i >= length - 3
        var pick: Move
        var tries = 0
        repeat {
            if needSpecial || rng.below(100) < 45 {
                pick = specials[rng.below(specials.count)]
            } else {
                pick = singles[rng.below(singles.count)]
            }
            tries += 1
        } while pick == pattern.last && tries < 8
        if specials.contains(pick) { specialCount += 1 }
        pattern.append(pick)
    }
    pattern.append(pattern.last == .both ? .doubleBoth : .both)
    let goal = 20 + 5 * rng.below(3)
    return DailyChallenge(day: day, pattern: pattern,
                          speed: SpeedProfile(start: 1.9, min: 0.60, decay: 0.968), goal: goal)
}

// MARK: Rewards

public let stickerGoals = [10, 20, 30, 45, 60, 80, 110, 150]

public enum Rewards {
    public static func classicCoins(score: Int, stars: Int) -> Int { score / 5 + stars * 2 }
    public static func levelCoins(newStars: Int) -> Int { newStars * 10 }
    public static let dailyBase = 25
    public static func dailyCoins(streak: Int) -> Int { dailyBase + 5 * Swift.min(Swift.max(streak, 1), 7) }
}
