import Foundation

public enum FailReason: Equatable {
    case tooSlow
    case wrongHand(expected: Target)
    case justOneHand
    case neededBoth
    case releasedEarly

    public var message: String {
        switch self {
        case .tooSlow: return "Too slow!"
        case .wrongHand(let t):
            switch t {
            case .left: return "Wrong hand! It was LEFT."
            case .right: return "Wrong hand! It was RIGHT."
            case .both: return "That one needed BOTH hands!"
            }
        case .justOneHand: return "Just one hand that time!"
        case .neededBoth: return "That one needed BOTH hands!"
        case .releasedEarly: return "You let go too soon!"
        }
    }
}

public enum EngineEvent: Equatable {
    /// A new move is on screen. `window` is how long the player has for its first tap.
    case cue(index: Int, move: Move, window: Double)
    /// One clap landed. `last` is true when the move needs no more taps.
    case step(move: Move, stepIndex: Int, target: Target, last: Bool)
    /// Both hands are down on a HOLD and must stay down for `duration`.
    case holdStarted(duration: Double)
    /// The whole move is done. `star` is true on every 10th clap.
    case moveDone(score: Int, star: Bool)
    /// The round is lost. `whiff` means the partner swung and met empty air.
    case failed(reason: FailReason, move: Move, whiff: Bool)
    /// The goal score was reached, so the round ends as a win.
    case goalReached(score: Int)
}

/// The rules of a round, with no drawing and no clocks of its own.
/// Feed it touches and the current time; it answers with events.
public final class Engine {
    // Tuning. All times in seconds.
    public static let bothGrace = 0.26      // time to land the second hand of a BOTH
    public static let singleGrace = 0.11    // a second hand inside this turns a single into a mistake
    public static let lagAllowance = 0.09   // touch-screen lag forgiven on every deadline
    public static let gap = 0.30            // pause between one move and the next cue
    public static let earlyTapFrom = 0.15   // taps this late in the gap count for the next cue
    public static let holdDuration = 0.60
    public static let starEvery = 10

    private enum State: Equatable {
        case idle
        case gap(until: Double, since: Double)
        case awaiting(deadline: Double)
        case singleGrace(side: Side, until: Double)
        case bothPending(first: Side, until: Double)
        case holding(until: Double)
        case paused
        case over
    }

    public let pattern: [Move]
    public let speed: SpeedProfile
    public let goal: Int?

    public private(set) var score = 0
    public private(set) var stars = 0
    public private(set) var moveIndex = 0
    public private(set) var stepIndex = 0
    public private(set) var window: Double
    public private(set) var isOver = false
    public private(set) var won = false

    private var state: State = .idle
    private var down: Set<Side> = []
    private var early: [Side] = []
    private var cueTime = 0.0
    private var cueWindow = 0.0

    public init(pattern: [Move], speed: SpeedProfile, goal: Int? = nil) {
        precondition(!pattern.isEmpty, "a round needs at least one move")
        self.pattern = pattern
        self.speed = speed
        self.goal = goal
        self.window = speed.start
    }

    public var currentMove: Move { pattern[moveIndex % pattern.count] }
    public var patternPosition: Int { moveIndex % pattern.count }
    private var target: Target { currentMove.steps[stepIndex] }
    public var isRunning: Bool {
        switch state {
        case .idle, .paused, .over: return false
        default: return true
        }
    }

    /// 1 when a cue has just appeared, falling to 0 at its deadline. For the timing ring.
    public func timeLeftFraction(now: Double) -> Double {
        switch state {
        case .awaiting(let deadline):
            let total = deadline - Engine.lagAllowance - cueTime
            guard total > 0 else { return 0 }
            return Swift.max(0, Swift.min(1, (deadline - Engine.lagAllowance - now) / total))
        case .holding(let until):
            return Swift.max(0, Swift.min(1, 1 - (until - now) / Engine.holdDuration))
        case .singleGrace, .bothPending:
            return Swift.max(0, Swift.min(1, (cueTime + cueWindow - now) / Swift.max(cueWindow, 0.001)))
        default:
            return 0
        }
    }

    // MARK: Driving the round

    public func start(now: Double) -> [EngineEvent] {
        guard state == .idle else { return [] }
        return showCue(now: now)
    }

    public func pause() {
        guard isRunning else { return }
        state = .paused
        early = []
        down = []
    }

    /// Puts the current move back on screen with a fresh timer.
    public func resume(now: Double) -> [EngineEvent] {
        guard state == .paused else { return [] }
        stepIndex = 0
        return showCue(now: now)
    }

    public func touchDown(_ side: Side, now: Double) -> [EngineEvent] {
        down.insert(side)
        return handleDown(side, now: now)
    }

    public func touchUp(_ side: Side, now: Double) -> [EngineEvent] {
        down.remove(side)
        if case .holding = state {
            return fail(.releasedEarly, whiff: false)
        }
        return []
    }

    public func tick(now: Double) -> [EngineEvent] {
        switch state {
        case .gap(let until, _):
            if now >= until { return showCue(now: now) }
        case .awaiting(let deadline):
            if now >= deadline { return fail(.tooSlow, whiff: true) }
        case .singleGrace(let side, let until):
            if now >= until { return completeStep(target: Target(side), now: now) }
        case .bothPending(_, let until):
            if now >= until { return fail(.neededBoth, whiff: false) }
        case .holding(let until):
            if now >= until { return finishMove(now: now) }
        case .idle, .paused, .over:
            break
        }
        return []
    }

    // MARK: Rules

    private func handleDown(_ side: Side, now: Double) -> [EngineEvent] {
        switch state {
        case .gap(_, let since):
            // A tap just before the next cue counts for it; a bounce right after a clap does not.
            if now - since > Engine.earlyTapFrom { early.append(side) }
            return []

        case .awaiting:
            switch target {
            case .both:
                state = .bothPending(first: side, until: now + Engine.bothGrace)
                return []
            case .left, .right:
                if target.side == side {
                    state = .singleGrace(side: side, until: now + Engine.singleGrace)
                    return []
                }
                return fail(.wrongHand(expected: target), whiff: false)
            }

        case .singleGrace(let first, _):
            let steps = currentMove.steps
            let next: Target? = stepIndex + 1 < steps.count ? steps[stepIndex + 1] : nil
            if side == first {
                // A quick second tap on the same side starts the second clap of a double.
                if next == Target(first) {
                    var events = completeStep(target: Target(first), now: now)
                    events += handleDown(side, now: now)
                    return events
                }
                return []
            }
            // The other hand: fine if the move rolls across to it, otherwise a mistake.
            if next == Target(side) {
                var events = completeStep(target: Target(first), now: now)
                events += handleDown(side, now: now)
                return events
            }
            return fail(.justOneHand, whiff: false)

        case .bothPending(let first, _):
            guard side != first else { return [] }
            return completeStep(target: .both, now: now)

        case .holding, .idle, .paused, .over:
            return []
        }
    }

    private func showCue(now: Double) -> [EngineEvent] {
        stepIndex = 0
        cueTime = now
        cueWindow = window
        state = .awaiting(deadline: now + window + Engine.lagAllowance)
        var events: [EngineEvent] = [.cue(index: patternPosition, move: currentMove, window: window)]
        let buffered = early
        early = []
        for side in buffered where isRunning {
            // Only replay hands that are still relevant; `down` already holds them.
            events += handleDown(side, now: now)
        }
        return events
    }

    private func completeStep(target hit: Target, now: Double) -> [EngineEvent] {
        let move = currentMove
        let steps = move.steps
        let last = stepIndex == steps.count - 1
        var events: [EngineEvent] = [.step(move: move, stepIndex: stepIndex, target: hit, last: last && !move.isHold)]

        if move.isHold {
            guard down.contains(.left), down.contains(.right) else {
                return events + fail(.releasedEarly, whiff: false)
            }
            state = .holding(until: now + Engine.holdDuration)
            events.append(.holdStarted(duration: Engine.holdDuration))
            return events
        }
        if !last {
            stepIndex += 1
            // Follow-up taps get a shorter window of their own.
            let follow = Swift.max(window * 0.6, 0.30)
            cueTime = now
            cueWindow = follow
            state = .awaiting(deadline: now + follow + Engine.lagAllowance)
            return events
        }
        return events + finishMove(now: now)
    }

    private func finishMove(now: Double) -> [EngineEvent] {
        score += 1
        let star = score % Engine.starEvery == 0
        if star { stars += 1 }
        var events: [EngineEvent] = [.moveDone(score: score, star: star)]
        if let goal = goal, score >= goal {
            state = .over
            isOver = true
            won = true
            events.append(.goalReached(score: score))
            return events
        }
        window = Swift.max(speed.min, window * speed.decay)
        moveIndex += 1
        stepIndex = 0
        early = []
        state = .gap(until: now + Engine.gap, since: now)
        return events
    }

    private func fail(_ reason: FailReason, whiff: Bool) -> [EngineEvent] {
        let move = currentMove
        state = .over
        isOver = true
        won = false
        return [.failed(reason: reason, move: move, whiff: whiff)]
    }
}
