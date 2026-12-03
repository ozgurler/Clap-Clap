import Foundation

/// Everything the game remembers between launches.
public struct SaveData: Codable, Equatable {
    public var best = 0
    public var coins = 0
    public var partner = "pip"
    public var speed = "normal"
    public var cycle = 3
    public var soundOn = true
    public var showWords = true
    public var seenHow = false
    public var purchased: [String] = []
    public var burst = "burst.star"
    public var theme = "theme.sunny"
    public var levelStars: [Int] = []
    public var dailyLastDay = -1
    public var dailyStreak = 0
    public var dailyBestStreak = 0
    public var roundsPlayed = 0

    public init() {}

    // Missing keys fall back to defaults, so saves from older builds always load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SaveData()
        best = try c.decodeIfPresent(Int.self, forKey: .best) ?? d.best
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? d.coins
        partner = try c.decodeIfPresent(String.self, forKey: .partner) ?? d.partner
        speed = try c.decodeIfPresent(String.self, forKey: .speed) ?? d.speed
        cycle = try c.decodeIfPresent(Int.self, forKey: .cycle) ?? d.cycle
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? d.soundOn
        showWords = try c.decodeIfPresent(Bool.self, forKey: .showWords) ?? d.showWords
        seenHow = try c.decodeIfPresent(Bool.self, forKey: .seenHow) ?? d.seenHow
        purchased = try c.decodeIfPresent([String].self, forKey: .purchased) ?? d.purchased
        burst = try c.decodeIfPresent(String.self, forKey: .burst) ?? d.burst
        theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? d.theme
        levelStars = try c.decodeIfPresent([Int].self, forKey: .levelStars) ?? d.levelStars
        dailyLastDay = try c.decodeIfPresent(Int.self, forKey: .dailyLastDay) ?? d.dailyLastDay
        dailyStreak = try c.decodeIfPresent(Int.self, forKey: .dailyStreak) ?? d.dailyStreak
        dailyBestStreak = try c.decodeIfPresent(Int.self, forKey: .dailyBestStreak) ?? d.dailyBestStreak
        roundsPlayed = try c.decodeIfPresent(Int.self, forKey: .roundsPlayed) ?? d.roundsPlayed
    }

    // MARK: Questions

    public func isUnlocked(_ p: Partner) -> Bool {
        p.unlockScore == 0 || best >= p.unlockScore || purchased.contains("partner." + p.id)
    }
    public func owns(_ item: ShopItem) -> Bool { item.price == 0 || purchased.contains(item.id) }
    public var stickers: Int { stickerGoals.filter { best >= $0 }.count }
    public func stars(level number: Int) -> Int {
        let i = number - 1
        return i >= 0 && i < levelStars.count ? levelStars[i] : 0
    }
    public func isLevelOpen(_ number: Int) -> Bool { number <= 1 || stars(level: number - 1) > 0 }
    public var totalLevelStars: Int { levelStars.reduce(0, +) }
    public func dailyDone(today: Int) -> Bool { dailyLastDay == today }
    /// The streak as the player should see it today: it lapses after a missed day.
    public func currentStreak(today: Int) -> Int {
        (dailyLastDay == today || dailyLastDay == today - 1) ? dailyStreak : 0
    }

    // MARK: Changes

    /// Spends coins on a partner. Returns false when there are not enough.
    public mutating func buy(partner p: Partner) -> Bool {
        guard !isUnlocked(p) else { return true }
        guard coins >= p.price else { return false }
        coins -= p.price
        purchased.append("partner." + p.id)
        return true
    }
    public mutating func buy(item: ShopItem) -> Bool {
        guard !owns(item) else { return true }
        guard coins >= item.price else { return false }
        coins -= item.price
        purchased.append(item.id)
        return true
    }
    public mutating func setStars(level number: Int, stars: Int) -> Int {
        let i = number - 1
        guard i >= 0 else { return 0 }
        while levelStars.count <= i { levelStars.append(0) }
        let gained = Swift.max(0, stars - levelStars[i])
        levelStars[i] = Swift.max(levelStars[i], stars)
        return gained
    }
    /// Records today's daily win and returns the new streak. Winning twice in a day changes nothing.
    public mutating func completeDaily(today: Int) -> Int {
        if dailyLastDay == today { return dailyStreak }
        dailyStreak = dailyLastDay == today - 1 ? dailyStreak + 1 : 1
        dailyLastDay = today
        dailyBestStreak = Swift.max(dailyBestStreak, dailyStreak)
        return dailyStreak
    }
}

/// A place to keep small strings. UserDefaults on the phone, a dictionary in tests.
public protocol KeyValueStore: AnyObject {
    func string(forKey key: String) -> String?
    func set(_ value: String, forKey key: String)
}

public final class MemoryStore: KeyValueStore {
    public var values: [String: String] = [:]
    public init() {}
    public func string(forKey key: String) -> String? { values[key] }
    public func set(_ value: String, forKey key: String) { values[key] = value }
}

public enum SaveStore {
    public static let key = "clapclap.save.v2"
    /// Where version 1.1 (the web build) kept its progress.
    public static let legacyKey = "CapacitorStorage.clapclap-save"

    public static func load(from store: KeyValueStore) -> SaveData {
        if let text = store.string(forKey: key), let data = text.data(using: .utf8),
           let save = try? JSONDecoder().decode(SaveData.self, from: data) {
            return save
        }
        if let legacy = store.string(forKey: legacyKey), let migrated = migrate(legacyJSON: legacy) {
            return migrated
        }
        return SaveData()
    }

    public static func write(_ save: SaveData, to store: KeyValueStore) {
        guard let data = try? JSONEncoder().encode(save), let text = String(data: data, encoding: .utf8) else { return }
        store.set(text, forKey: key)
    }

    /// Carries a 1.1 player's record, coins, partner and settings into the new format.
    public static func migrate(legacyJSON: String) -> SaveData? {
        guard let data = legacyJSON.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data),
              let old = raw as? [String: Any] else { return nil }
        var save = SaveData()
        if let v = old["best"] as? Int { save.best = Swift.max(0, v) }
        if let v = old["coins"] as? Int { save.coins = Swift.max(0, v) }
        if let v = old["partner"] as? Int, v >= 0, v < partners.count, save.isUnlocked(partners[v]) {
            save.partner = partners[v].id
        }
        if let v = old["speed"] as? String, ["easy", "normal", "fast"].contains(v) { save.speed = v }
        if let v = old["cycleN"] as? Int { save.cycle = Swift.max(3, Swift.min(7, v)) }
        if let v = old["soundOn"] as? Bool { save.soundOn = v }
        if let v = old["showWords"] as? Bool { save.showWords = v }
        if let v = old["seenHow"] as? Bool { save.seenHow = v }
        return save
    }
}
