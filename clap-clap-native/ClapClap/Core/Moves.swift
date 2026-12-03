import Foundation

/// Which half of the screen a touch landed on.
public enum Side: String, Codable, Equatable {
    case left, right
    public var other: Side { self == .left ? .right : .left }
}

/// What one step of a move asks for.
public enum Target: String, Codable, Equatable {
    case left, right, both
    public init(_ side: Side) { self = side == .left ? .left : .right }
    public var side: Side? {
        switch self {
        case .left: return .left
        case .right: return .right
        case .both: return nil
        }
    }
}

/// Every clap move in the game. A move is one cue; it can take more than one tap.
public enum Move: String, Codable, CaseIterable, Equatable {
    case right, left, both
    case doubleRight, doubleLeft, doubleBoth
    case crossLR, crossRL
    case hold

    /// The taps this move needs, in order.
    public var steps: [Target] {
        switch self {
        case .right: return [.right]
        case .left: return [.left]
        case .both: return [.both]
        case .doubleRight: return [.right, .right]
        case .doubleLeft: return [.left, .left]
        case .doubleBoth: return [.both, .both]
        case .crossLR: return [.left, .right]
        case .crossRL: return [.right, .left]
        case .hold: return [.both]
        }
    }

    public var isHold: Bool { self == .hold }

    public var label: String {
        switch self {
        case .right: return "RIGHT"
        case .left: return "LEFT"
        case .both: return "BOTH"
        case .doubleRight: return "RIGHT ×2"
        case .doubleLeft: return "LEFT ×2"
        case .doubleBoth: return "BOTH ×2"
        case .crossLR: return "LEFT → RIGHT"
        case .crossRL: return "RIGHT → LEFT"
        case .hold: return "HOLD"
        }
    }

    /// Short teaching line for the How to play and level screens.
    public var hint: String {
        switch self {
        case .right: return "Tap the right side"
        case .left: return "Tap the left side"
        case .both: return "Tap both sides together"
        case .doubleRight: return "Tap the right side twice"
        case .doubleLeft: return "Tap the left side twice"
        case .doubleBoth: return "Tap both sides twice"
        case .crossLR: return "Tap left, then right"
        case .crossRL: return "Tap right, then left"
        case .hold: return "Press both sides and hold"
        }
    }
}

/// How fast the clap window shrinks. Times are in seconds.
public struct SpeedProfile: Codable, Equatable {
    public var start: Double
    public var min: Double
    public var decay: Double
    public init(start: Double, min: Double, decay: Double) {
        self.start = start; self.min = min; self.decay = decay
    }
    public static let easy = SpeedProfile(start: 2.6, min: 0.90, decay: 0.980)
    public static let normal = SpeedProfile(start: 2.0, min: 0.52, decay: 0.965)
    public static let fast = SpeedProfile(start: 1.0, min: 0.40, decay: 0.940)

    public static func named(_ name: String) -> SpeedProfile {
        switch name {
        case "easy": return .easy
        case "fast": return .fast
        default: return .normal
        }
    }
}

/// The classic game: right and left alternate, and the last clap of the cycle is BOTH.
public func classicPattern(cycle: Int) -> [Move] {
    let n = Swift.max(3, Swift.min(7, cycle))
    return (0..<n).map { i in
        if i == n - 1 { return .both }
        return i % 2 == 0 ? .right : .left
    }
}
