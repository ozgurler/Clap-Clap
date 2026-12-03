import Foundation

var failures = 0
var checks = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !ok { failures += 1; print("FAIL line \(line): \(what)") }
}

/// Plays a round like a person: reacts `react` seconds after each cue appears.
/// `mistakeAt` makes one deliberate wrong tap at that move number.
func play(pattern: [Move], speed: SpeedProfile, goal: Int? = nil, react: Double, maxMoves: Int = 400,
          betweenTaps: Double = 0.20, bothGap: Double = 0.025) -> (engine: Engine, fail: FailReason?) {
    let e = Engine(pattern: pattern, speed: speed, goal: goal)
    var now = 0.0
    var events = e.start(now: now)
    var failed: FailReason? = nil
    var plan: [(Double, () -> [EngineEvent])] = []   // scheduled touches
    func schedule(for move: Move, from t: Double) {
        var at = t + react
        for target in move.steps {
            let when = at
            switch target {
            case .left:
                plan.append((when, { e.touchDown(.left, now: when) }))
                plan.append((when + 0.06, { e.touchUp(.left, now: when + 0.06) }))
            case .right:
                plan.append((when, { e.touchDown(.right, now: when) }))
                plan.append((when + 0.06, { e.touchUp(.right, now: when + 0.06) }))
            case .both:
                let hold = move.isHold ? Engine.holdDuration + 0.15 : 0.06
                plan.append((when, { e.touchDown(.left, now: when) }))
                plan.append((when + bothGap, { e.touchDown(.right, now: when + bothGap) }))
                plan.append((when + bothGap + hold, { e.touchUp(.left, now: when + bothGap + hold) }))
                plan.append((when + bothGap + hold, { e.touchUp(.right, now: when + bothGap + hold) }))
            }
            at += betweenTaps
        }
    }
    func absorb(_ evs: [EngineEvent]) {
        for ev in evs {
            switch ev {
            case .cue(_, let move, _): plan.removeAll(); schedule(for: move, from: now)
            case .failed(let reason, _, _): failed = reason
            default: break
            }
        }
    }
    absorb(events)
    let dt = 0.004
    while !e.isOver && e.score < maxMoves && now < 2000 {
        now += dt
        plan.sort { $0.0 < $1.0 }
        while let first = plan.first, first.0 <= now {
            plan.removeFirst()
            events = first.1()
            absorb(events)
            if e.isOver { break }
        }
        if e.isOver { break }
        absorb(e.tick(now: now))
    }
    return (e, failed)
}

// ---- Classic pattern ----
for n in 3...7 {
    let p = classicPattern(cycle: n)
    check(p.count == n && p.last == .both && !p.dropLast().contains(.both), "classic cycle \(n)")
    check(p[0] == .right && p[1] == .left, "classic starts right, left")
}
check(classicPattern(cycle: 1).count == 3 && classicPattern(cycle: 99).count == 7, "cycle is clamped")

// ---- A fair player survives every speed in classic ----
for (name, speed) in [("easy", SpeedProfile.easy), ("normal", .normal), ("fast", .fast)] {
    for cycle in [3, 4, 7] {
        let r = play(pattern: classicPattern(cycle: cycle), speed: speed, react: 0.30, maxMoves: 120)
        check(r.fail == nil && r.engine.score == 120, "\(name) cycle \(cycle): 300ms player reached \(r.engine.score), fail \(String(describing: r.fail))")
    }
}
// ---- A slow player on Fast fails for being slow, and not before the window gets tight ----
do {
    let r = play(pattern: classicPattern(cycle: 4), speed: .fast, react: 0.62, maxMoves: 200)
    check(r.fail == .tooSlow, "slow player on fast fails with tooSlow, got \(String(describing: r.fail))")
    check(r.engine.score >= 5 && r.engine.score < 40, "slow player's score is plausible: \(r.engine.score)")
}

// ---- Every level can be finished with three stars by a steady player ----
for level in levels {
    let r = play(pattern: level.pattern, speed: level.speed, goal: level.threeStars, react: 0.30)
    check(r.engine.won && r.engine.score == level.threeStars, "level \(level.number) \(level.name): reached \(r.engine.score)/\(level.threeStars), fail \(String(describing: r.fail))")
    check(level.stars(for: level.goal - 1) == 0 && level.stars(for: level.goal) == 1 &&
          level.stars(for: level.twoStars) == 2 && level.stars(for: level.threeStars) == 3, "level \(level.number) star thresholds")
}
check(levels.count == 12 && levels.map { $0.number } == Array(1...12), "twelve levels numbered in order")
check(levels[0].newMoves == [.right, .left, .both], "level 1 teaches the three basic moves")
check(levels[1].newMoves == [.doubleRight, .doubleLeft], "level 2 teaches doubles")
check(levels[3].newMoves == [.hold], "level 4 teaches hold")
check(Set(levels.flatMap { $0.pattern }) == Set(Move.allCases), "levels use every move")

// ---- Daily challenges: stable per day, varied across days, always winnable ----
var seenPatterns = Set<String>()
for day in 20780..<20840 {
    let a = dailyChallenge(day: day), b = dailyChallenge(day: day)
    check(a == b, "daily \(day) is the same every time it is asked for")
    check(a.pattern.count >= 5 && a.pattern.count <= 7, "daily \(day) length \(a.pattern.count)")
    check([20, 25, 30].contains(a.goal), "daily goal")
    var repeats = false
    for i in 1..<a.pattern.count where a.pattern[i] == a.pattern[i - 1] { repeats = true }
    check(!repeats, "daily \(day) never repeats a move back to back")
    let specials = a.pattern.filter { ![Move.right, .left, .both].contains($0) }.count
    check(specials >= 2, "daily \(day) has at least two special moves (\(specials))")
    seenPatterns.insert(a.pattern.map { $0.rawValue }.joined(separator: ","))
    if day % 6 == 0 {
        let r = play(pattern: a.pattern, speed: a.speed, goal: a.goal, react: 0.30)
        check(r.engine.won, "daily \(day) is winnable, reached \(r.engine.score)/\(a.goal) \(String(describing: r.fail))")
    }
}
check(seenPatterns.count >= 50, "60 days give \(seenPatterns.count) different patterns")

// ---- Rules, one at a time ----
func fresh(_ pattern: [Move]) -> Engine {
    let e = Engine(pattern: pattern, speed: .normal)
    _ = e.start(now: 0)
    return e
}
func failed(_ evs: [EngineEvent]) -> FailReason? {
    for e in evs { if case .failed(let r, _, _) = e { return r } }
    return nil
}
do {   // wrong hand ends the round at once
    let e = fresh([.right, .left, .both])
    check(failed(e.touchDown(.left, now: 0.3)) == .wrongHand(expected: .right), "wrong hand fails")
    check(e.isOver && !e.won && e.score == 0, "round is over after one mistake")
}
do {   // both hands on a single-hand cue is a mistake, not a lucky clap
    let e = fresh([.right, .left, .both])
    check(e.touchDown(.right, now: 0.3).isEmpty, "correct tap waits out the grace")
    check(failed(e.touchDown(.left, now: 0.35)) == .justOneHand, "second hand inside the grace fails")
}
do {   // a correct single tap scores after the grace
    let e = fresh([.right, .left, .both])
    _ = e.touchDown(.right, now: 0.3)
    check(e.tick(now: 0.35).isEmpty, "still inside grace")
    let evs = e.tick(now: 0.42)
    check(evs.contains(.step(move: .right, stepIndex: 0, target: .right, last: true)), "clap event")
    check(evs.contains(.moveDone(score: 1, star: false)), "score 1")
}
do {   // BOTH: first finger stops the cue timer; one hand alone fails after the grace
    let e = fresh([.both])
    _ = e.touchDown(.left, now: 2.05)          // just inside window + lag
    check(e.tick(now: 2.2).isEmpty, "cue timer no longer runs once a hand is down")
    check(failed(e.tick(now: 2.05 + 0.27)) == .neededBoth, "one hand on BOTH fails")
}
do {   // BOTH with both hands
    let e = fresh([.both])
    _ = e.touchDown(.left, now: 0.3)
    let evs = e.touchDown(.right, now: 0.33)
    check(evs.contains(.moveDone(score: 1, star: false)), "both scores")
}
do {   // timeout: partner whiffs
    let e = fresh([.right])
    check(e.tick(now: 2.05).isEmpty, "lag allowance keeps the round alive just past the window")
    let evs = e.tick(now: 2.10)
    check(evs == [.failed(reason: .tooSlow, move: .right, whiff: true)], "timeout fails with a whiff")
}
do {   // double: two taps, one point
    let e = fresh([.doubleRight])
    _ = e.touchDown(.right, now: 0.3); _ = e.touchUp(.right, now: 0.36)
    let first = e.tick(now: 0.42)
    check(first == [.step(move: .doubleRight, stepIndex: 0, target: .right, last: false)], "first of double")
    check(e.score == 0, "no point until the second tap")
    _ = e.touchDown(.right, now: 0.55)
    let second = e.tick(now: 0.67)
    check(second.contains(.moveDone(score: 1, star: false)), "double scores once")
}
do {   // double: a very fast second tap inside the grace still counts
    let e = fresh([.doubleLeft])
    _ = e.touchDown(.left, now: 0.30); _ = e.touchUp(.left, now: 0.34)
    let evs = e.touchDown(.left, now: 0.38)
    check(evs.contains(.step(move: .doubleLeft, stepIndex: 0, target: .left, last: false)), "fast double: first clap lands")
    check(e.tick(now: 0.50).contains(.moveDone(score: 1, star: false)), "fast double: second clap lands")
}
do {   // double: stopping after one tap is too slow
    let e = fresh([.doubleRight])
    _ = e.touchDown(.right, now: 0.3)
    _ = e.tick(now: 0.42)
    check(failed(e.tick(now: 0.42 + 1.2 + 0.1)) == .tooSlow, "half a double times out")
}
do {   // cross: a quick roll from one side to the other is accepted
    let e = fresh([.crossLR])
    _ = e.touchDown(.left, now: 0.30)
    let evs = e.touchDown(.right, now: 0.36)
    check(evs.contains(.step(move: .crossLR, stepIndex: 0, target: .left, last: false)), "roll: left lands")
    check(failed(evs) == nil, "roll is not a two-hand mistake")
    check(e.tick(now: 0.48).contains(.moveDone(score: 1, star: false)), "roll scores")
}
do {   // cross: wrong order fails
    let e = fresh([.crossLR])
    check(failed(e.touchDown(.right, now: 0.3)) == .wrongHand(expected: .left), "cross in the wrong order fails")
}
do {   // hold: stays down long enough
    let e = fresh([.hold])
    _ = e.touchDown(.left, now: 0.3)
    let evs = e.touchDown(.right, now: 0.33)
    check(evs.contains(.holdStarted(duration: Engine.holdDuration)), "hold starts")
    check(e.tick(now: 0.6).isEmpty && e.score == 0, "hold not done early")
    check(e.tick(now: 0.33 + Engine.holdDuration + 0.01).contains(.moveDone(score: 1, star: false)), "hold completes")
}
do {   // hold: letting go early fails
    let e = fresh([.hold])
    _ = e.touchDown(.left, now: 0.3); _ = e.touchDown(.right, now: 0.33)
    check(failed(e.touchUp(.left, now: 0.5)) == .releasedEarly, "releasing a hold early fails")
}
do {   // hold: first hand already lifted when the second lands
    let e = fresh([.hold])
    _ = e.touchDown(.left, now: 0.3); _ = e.touchUp(.left, now: 0.35)
    check(failed(e.touchDown(.right, now: 0.4)) == .releasedEarly, "hold needs both hands still down")
}
do {   // a tap late in the gap counts for the next cue; a bounce right after a clap does not
    let e = fresh([.right, .left])
    _ = e.touchDown(.right, now: 0.30); _ = e.tick(now: 0.42)          // clap 1 done at 0.42, gap until 0.72
    _ = e.touchDown(.right, now: 0.47)                                  // bounce, 50ms after: ignored
    _ = e.touchDown(.left, now: 0.66)                                   // early tap for LEFT: kept
    let cue = e.tick(now: 0.73)
    check(cue.first == .cue(index: 1, move: .left, window: 2.0 * 0.965), "second cue appears")
    check(failed(cue) == nil, "the bounce did not cost the next cue")
    check(e.tick(now: 0.73 + 0.12).contains(.moveDone(score: 2, star: false)), "early tap scored the next cue")
}
do {   // stars every ten, goal ends the round as a win
    let r = play(pattern: classicPattern(cycle: 3), speed: .easy, goal: 30, react: 0.3)
    check(r.engine.won && r.engine.score == 30 && r.engine.stars == 3, "30 claps = 3 stars and a win")
}
do {   // pause freezes the round; resume replays the cue with a fresh window
    let e = fresh([.right, .left])
    e.pause()
    check(e.tick(now: 50).isEmpty && !e.isOver, "no timeout while paused")
    check(e.touchDown(.left, now: 51).isEmpty && !e.isOver, "touches ignored while paused")
    let evs = e.resume(now: 60)
    check(evs == [.cue(index: 0, move: .right, window: 2.0)], "resume replays the cue")
    check(e.tick(now: 61).isEmpty, "fresh window after resume")
}
do {   // window shrinks and bottoms out
    let r = play(pattern: classicPattern(cycle: 3), speed: .fast, react: 0.25, maxMoves: 100)
    check(abs(r.engine.window - 0.40) < 0.0001, "fast window floors at 0.40, got \(r.engine.window)")
}

// ---- Saving ----
do {
    let store = MemoryStore()
    check(SaveStore.load(from: store) == SaveData(), "empty store gives a fresh save")
    // A real 1.1 save, exactly as the web build wrote it.
    store.values[SaveStore.legacyKey] = "{\"best\":47,\"coins\":9,\"unlocked\":4,\"partner\":4,\"speed\":\"fast\",\"cycleN\":5,\"soundOn\":false,\"seenHow\":true,\"showWords\":false}"
    let s = SaveStore.load(from: store)
    check(s.best == 47 && s.coins == 9, "1.1 record and coins carried over")
    check(s.partner == "rex", "1.1 partner carried over (Rex, unlocked by a best of 47)")
    check(s.speed == "fast" && s.cycle == 5 && !s.soundOn && s.seenHow && !s.showWords, "1.1 settings carried over")
    check(s.stickers == 4, "sticker count follows the record")
    SaveStore.write(s, to: store)
    check(SaveStore.load(from: store) == s, "save round-trips")
    // A 1.1 save that points at a partner the record does not unlock falls back to Pip.
    let odd = SaveStore.migrate(legacyJSON: "{\"best\":3,\"partner\":5}")
    check(odd?.partner == "pip", "locked partner in an old save falls back to Pip")
    check(SaveStore.migrate(legacyJSON: "not json") == nil, "garbage is rejected")
    // An older v2 save missing newer keys still loads.
    store.values[SaveStore.key] = "{\"best\":12,\"coins\":300}"
    let partial = SaveStore.load(from: store)
    check(partial.best == 12 && partial.coins == 300 && partial.theme == "theme.sunny", "partial save loads with defaults")
}
do {   // buying
    var s = SaveData(); s.coins = 200
    let rex = partner(id: "rex"), mo = partner(id: "mo")
    check(!s.isUnlocked(rex), "Rex starts locked")
    check(s.buy(partner: rex) && s.coins == 50 && s.isUnlocked(rex), "150 coins buy Rex")
    check(!s.buy(partner: mo) && s.coins == 50 && !s.isUnlocked(mo), "cannot afford Grandpa Mo")
    check(s.buy(partner: rex) && s.coins == 50, "buying twice costs nothing")
    s.best = 60
    check(s.isUnlocked(mo), "a best of 60 unlocks Grandpa Mo for free")
    let hearts = shopItems.first { $0.id == "burst.hearts" }!
    check(!s.owns(hearts) && !s.buy(item: hearts), "50 coins cannot buy 60-coin hearts")
    s.coins = 60
    check(s.buy(item: hearts) && s.coins == 0 && s.owns(hearts), "hearts bought")
    check(s.owns(shopItems[0]), "free items are owned from the start")
}
do {   // levels and daily streaks
    var s = SaveData()
    check(s.isLevelOpen(1) && !s.isLevelOpen(2), "only level 1 is open at first")
    check(s.setStars(level: 1, stars: 2) == 2 && s.isLevelOpen(2), "clearing level 1 opens level 2")
    check(s.setStars(level: 1, stars: 1) == 0 && s.stars(level: 1) == 2, "a worse run never removes stars")
    check(s.setStars(level: 1, stars: 3) == 1 && s.totalLevelStars == 3, "only new stars are counted")
    check(s.currentStreak(today: 100) == 0, "no streak before the first win")
    check(s.completeDaily(today: 100) == 1 && s.dailyDone(today: 100), "first daily win")
    check(s.completeDaily(today: 100) == 1, "winning again the same day does not add to the streak")
    check(s.completeDaily(today: 101) == 2, "next day extends the streak")
    check(s.currentStreak(today: 102) == 2 && !s.dailyDone(today: 102), "streak still alive the following day")
    check(s.currentStreak(today: 103) == 0, "streak lapses after a missed day")
    check(s.completeDaily(today: 104) == 1 && s.dailyBestStreak == 2, "a new streak starts at 1, best is kept")
    check(Rewards.dailyCoins(streak: 1) == 30 && Rewards.dailyCoins(streak: 20) == 60, "daily reward grows with the streak, up to 7 days")
    check(Rewards.classicCoins(score: 23, stars: 2) == 8, "classic coins")
}

// ---- Artwork path reader ----
do {
    let p = parseSVGPath("M48 200 C48 148 92 122 150 122 C208 122 252 148 252 200 Z")
    check(p.count == 4 && p[0] == .move(48, 200) && p[3] == .close, "absolute path")
    check(p[1] == .cubic(c1x: 48, c1y: 148, c2x: 92, c2y: 122, x: 150, y: 122), "cubic")
    let q = parseSVGPath("M40 138 q-16 40 12 66 l24 -12 q-24 -22 -18 -54 Z")
    check(q[1] == .quad(cx: 24, cy: 178, x: 52, y: 204), "relative quad")
    check(q[2] == .line(76, 192), "relative line")
    check(q[3] == .quad(cx: 52, cy: 170, x: 58, y: 138), "second relative quad")
    let h = parseSVGPath("M100 62 h100 v-10")
    check(h == [.move(100, 62), .line(200, 62), .line(200, 52)], "h and v")
    let m = parseSVGPath("M150 2 l11 20 h-22 Z")
    check(m == [.move(150, 2), .line(161, 22), .line(139, 22), .close], "triangle")
    let poly = parseSVGPath("M22 3 L28 16 L42 18 Z")
    check(poly.count == 4, "polygon")
    check(parseSVGPath("M10-5L-3-4") == [.move(10, -5), .line(-3, -4)], "numbers packed together")
}

print(failures == 0 ? "ALL \(checks) CHECKS PASSED" : "\(failures) of \(checks) checks FAILED")
exit(failures == 0 ? 0 : 1)
