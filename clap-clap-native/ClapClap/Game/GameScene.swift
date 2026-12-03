import SpriteKit
import UIKit

struct RoundSetup {
    var pattern: [Move]
    var speed: SpeedProfile
    var goal: Int?
    var partner: Partner
    var themeID: String
    var burstID: String
    var showWords: Bool
    /// With words off in a classic cycle, the picture of each move goes away after one pass.
    var guideFirstCycleOnly: Bool = false
}

struct RoundOutcome {
    var score: Int
    var stars: Int
    var won: Bool
    var reason: String
}

/// The clapping table: your hands at the bottom, your partner across from you.
final class GameScene: SKScene {
    var onScore: ((_ score: Int, _ stars: Int) -> Void)?
    var onFinish: ((RoundOutcome) -> Void)?
    /// Space taken by the notch and home indicator, set by the hosting view.
    var safeTop: CGFloat = 0 { didSet { if oldValue != safeTop { relayout() } } }
    var safeBottom: CGFloat = 0 { didSet { if oldValue != safeBottom { relayout() } } }

    private let setup: RoundSetup
    private let engine: Engine
    private let theme: SceneTheme

    private let backdrop = SKSpriteNode()
    private let table = SKShapeNode()
    private let decoLayer = SKNode()
    private let partnerNode: PartnerNode
    private var oppRight: HandNode   // their right hand, on your left
    private var oppLeft: HandNode
    private var myRight: HandNode
    private var myLeft: HandNode
    private let ringTrack = SKShapeNode()
    private let ringFill = SKShapeNode()
    private let cueLabel = OutlineLabel(size: 44, fill: Palette.coral)
    private let glyphHolder = SKNode()
    private let dotsHolder = SKNode()
    private let countLabel = OutlineLabel(size: 96, fill: Palette.gold)
    private let leftHint = SKNode()
    private let rightHint = SKNode()
    private let leftFlash = SKShapeNode()
    private let rightFlash = SKShapeNode()

    private struct Rest { var position: CGPoint; var rotation: CGFloat; var scale: CGFloat; var mirror: CGFloat }
    private var rest: [ObjectIdentifier: Rest] = [:]
    private var touchSides: [UITouch: Side] = [:]
    private var unit: CGFloat = 1
    private var fieldCenterX: CGFloat = 0
    private var ringRadius: CGFloat = 100
    private var built = false
    private var holdingPose = false
    private var cuesShown = 0
    private var finished = false
    private var countingDown = false
    private var userPaused = false
    private var started = false

    init(setup: RoundSetup) {
        self.setup = setup
        self.engine = Engine(pattern: setup.pattern, speed: setup.speed, goal: setup.goal)
        self.theme = SceneTheme.named(setup.themeID)
        self.partnerNode = PartnerNode(partner: setup.partner)
        let oppSkin = UIColor(hex: setup.partner.skin), oppHi = UIColor(hex: setup.partner.skinHi)
        let oppSleeve = UIColor(hex: setup.partner.outfit)
        oppRight = HandNode(back: false, skin: oppSkin, highlight: oppHi, sleeve: oppSleeve)
        oppLeft = HandNode(back: false, skin: oppSkin, highlight: oppHi, sleeve: oppSleeve)
        let mySkin = UIColor(hex: "F2B98E"), myHi = UIColor(hex: "FFD9B8")
        myRight = HandNode(back: true, skin: mySkin, highlight: myHi, sleeve: Palette.coral)
        myLeft = HandNode(back: true, skin: mySkin, highlight: myHi, sleeve: Palette.teal)
        super.init(size: CGSize(width: 390, height: 844))
        scaleMode = .resizeFill
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    var isPausedByUser: Bool { userPaused }
    var bestPossibleLabel: String { setup.goal.map { "\($0)" } ?? "" }

    // MARK: Setup

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = true   // BOTH needs two fingers at once
        if !built { build() }
        relayout()
        if !started {
            started = true
            countdown { [weak self] in self?.begin() }
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        relayout()
    }

    private func build() {
        built = true
        backgroundColor = theme.bottom
        backdrop.texture = theme.gradientTexture()
        backdrop.zPosition = -100
        addChild(backdrop)
        decoLayer.zPosition = -90
        addChild(decoLayer)
        // The table you both lean over. It gives the partner something to sit behind.
        table.fillColor = UIColor(white: 1, alpha: setup.themeID == "theme.night" ? 0.09 : 0.26)
        table.strokeColor = Palette.ink.withAlphaComponent(0.85)
        table.zPosition = -50
        addChild(table)

        partnerNode.zPosition = 1
        addChild(partnerNode)
        partnerNode.startIdle()

        ringTrack.strokeColor = theme.ringTrack
        ringTrack.fillColor = .clear
        ringTrack.zPosition = 2
        addChild(ringTrack)
        ringFill.fillColor = .clear
        ringFill.lineCap = .round
        ringFill.zPosition = 3
        addChild(ringFill)

        cueLabel.zPosition = 4
        addChild(cueLabel)
        glyphHolder.zPosition = 4
        addChild(glyphHolder)
        dotsHolder.zPosition = 4
        addChild(dotsHolder)
        countLabel.zPosition = 30
        countLabel.alpha = 0
        addChild(countLabel)

        for (hand, z) in [(oppRight, 5.0), (oppLeft, 5.0), (myRight, 8.0), (myLeft, 8.0)] {
            hand.zPosition = CGFloat(z)
            addChild(hand)
        }
        oppRight.startBobbing(distance: 6, phase: 0)
        oppLeft.startBobbing(distance: 6, phase: 0.4)
        myRight.startBobbing(distance: -8, phase: 0.2)
        myLeft.startBobbing(distance: -8, phase: 0.6)

        for flash in [leftFlash, rightFlash] {
            flash.strokeColor = .clear
            flash.alpha = 0
            flash.zPosition = 0
            addChild(flash)
        }
        for (holder, text) in [(leftHint, "LEFT"), (rightHint, "RIGHT")] {
            let pill = SKShapeNode(rectOf: CGSize(width: 78, height: 28), cornerRadius: 14)
            pill.fillColor = Palette.panel
            pill.strokeColor = Palette.ink
            pill.lineWidth = 3
            let label = SKLabelNode(fontNamed: Fonts.heavy)
            label.text = text
            label.fontSize = 13
            label.fontColor = Palette.muted
            label.verticalAlignmentMode = .center
            holder.addChild(pill)
            holder.addChild(label)
            holder.zPosition = 20
            holder.isHidden = !(setup.showWords || setup.guideFirstCycleOnly)
            addChild(holder)
        }
        cueLabel.isHidden = !(setup.showWords || setup.guideFirstCycleOnly)
        cueLabel.alpha = 0
        glyphHolder.alpha = 0
        dotsHolder.alpha = 0
        ringTrack.alpha = 0
        ringFill.alpha = 0
        buildDots()
    }

    /// Places everything for the current size. The play field is a phone-shaped column in the
    /// middle, so a wide iPad shows the same table with more background around it.
    private func relayout() {
        guard built, size.width > 10, size.height > 10 else { return }
        let w = size.width, h = size.height
        let field = Swift.min(w, h * 0.56, 760)
        unit = field / 400
        fieldCenterX = w / 2
        let cx = fieldCenterX

        backdrop.size = size
        backdrop.position = CGPoint(x: w / 2, y: h / 2)
        buildDeco()

        // Partner sits just under the score bar.
        let partnerWidth = field * 0.70
        partnerNode.setScale(partnerWidth / 300)
        let partnerHeight = partnerWidth * 200 / 300
        let partnerBottom = h - safeTop - 58 - partnerHeight
        partnerNode.position = CGPoint(x: cx, y: partnerBottom)

        let tableTop = partnerBottom + 3 * unit
        let overhang = 40 * unit
        table.path = CGPath(roundedRect: CGRect(x: -overhang, y: -overhang, width: w + overhang * 2, height: tableTop + overhang),
                            cornerWidth: 26 * unit, cornerHeight: 26 * unit, transform: nil)
        table.lineWidth = 5 * unit

        // Their hands hang below their shoulders, palms toward you.
        let oppWidth = field * 0.26
        let oppHeight = oppWidth * 1.35
        let oppY = partnerBottom - oppHeight * 0.28
        place(oppRight, at: CGPoint(x: cx - field * 0.28, y: oppY), rotation: 5, width: oppWidth, mirror: -1)
        place(oppLeft, at: CGPoint(x: cx + field * 0.28, y: oppY), rotation: -5, width: oppWidth, mirror: 1)

        // Your hands come up from the bottom corners, backs toward you.
        let myWidth = field * 0.46
        let myHeight = myWidth * 1.35
        let myY = safeBottom * 0.4 - h * 0.05 + myHeight / 2
        place(myRight, at: CGPoint(x: cx + field * 0.315, y: myY), rotation: 13, width: myWidth, mirror: 1)
        place(myLeft, at: CGPoint(x: cx - field * 0.315, y: myY), rotation: -13, width: myWidth, mirror: -1)

        // Timing ring and cue in the middle.
        ringRadius = field * 0.27
        let ringCenter = CGPoint(x: cx, y: meetingY + 8 * unit)
        ringTrack.path = CGPath(ellipseIn: CGRect(x: -ringRadius, y: -ringRadius, width: ringRadius * 2, height: ringRadius * 2), transform: nil)
        ringTrack.lineWidth = 9 * unit
        ringTrack.position = ringCenter
        ringFill.lineWidth = 9 * unit
        ringFill.position = ringCenter
        cueLabel.position = CGPoint(x: cx, y: ringCenter.y + 10 * unit)
        glyphHolder.position = CGPoint(x: cx, y: ringCenter.y - 34 * unit)
        dotsHolder.position = CGPoint(x: cx, y: ringCenter.y - ringRadius - 22 * unit)
        countLabel.position = ringCenter

        let hintY = safeBottom + 30
        leftHint.position = CGPoint(x: cx - field * 0.27, y: hintY)
        rightHint.position = CGPoint(x: cx + field * 0.27, y: hintY)

        let flashRadius = field * 0.42
        for (flash, x) in [(leftFlash, cx - field * 0.27), (rightFlash, cx + field * 0.27)] {
            flash.path = CGPath(ellipseIn: CGRect(x: -flashRadius, y: -flashRadius, width: flashRadius * 2, height: flashRadius * 2), transform: nil)
            flash.position = CGPoint(x: x, y: h * 0.16)
        }
    }

    private var meetingY: CGFloat { size.height * 0.45 }

    private func place(_ hand: HandNode, at p: CGPoint, rotation degrees: CGFloat, width: CGFloat, mirror: CGFloat) {
        let r = Rest(position: p, rotation: degrees * .pi / 180, scale: width / 200, mirror: mirror)
        rest[ObjectIdentifier(hand)] = r
        guard !holdingPose else { return }
        hand.removeAction(forKey: "pose")
        hand.removeAction(forKey: "settle")
        hand.position = r.position
        hand.zRotation = r.rotation
        hand.xScale = r.scale * r.mirror
        hand.yScale = r.scale
    }

    private func buildDeco() {
        decoLayer.removeAllChildren()
        var rng = SeededRandom(seed: 7)
        for _ in 0..<theme.decoCount {
            let x = CGFloat(rng.below(1000)) / 1000 * size.width
            let y = CGFloat(rng.below(1000)) / 1000 * size.height
            let node: SKShapeNode
            if theme.decoStars {
                node = SKShapeNode(circleOfRadius: CGFloat(1 + rng.below(3)))
                node.fillColor = theme.deco
                node.alpha = 0.35 + CGFloat(rng.below(50)) / 100
                let dim = SKAction.fadeAlpha(to: 0.2, duration: 1.2 + Double(rng.below(20)) / 10)
                let glow = SKAction.fadeAlpha(to: 0.85, duration: 1.2 + Double(rng.below(20)) / 10)
                node.run(.repeatForever(.sequence([dim, glow])))
            } else {
                node = SKShapeNode(circleOfRadius: CGFloat(18 + rng.below(46)))
                node.fillColor = theme.deco
                node.alpha = 0.16
                let drift = SKAction.moveBy(x: 0, y: CGFloat(10 + rng.below(14)), duration: 3 + Double(rng.below(30)) / 10)
                drift.timingMode = .easeInEaseOut
                node.run(.repeatForever(.sequence([drift, drift.reversed()])))
            }
            node.strokeColor = .clear
            node.position = CGPoint(x: x, y: y)
            decoLayer.addChild(node)
        }
    }

    private func buildDots() {
        dotsHolder.removeAllChildren()
        let n = setup.pattern.count
        let spacing: CGFloat = 16
        for i in 0..<n {
            let dot = SKShapeNode(circleOfRadius: 4.5)
            dot.fillColor = Palette.panel
            dot.strokeColor = Palette.ink
            dot.lineWidth = 2.5
            dot.position = CGPoint(x: (CGFloat(i) - CGFloat(n - 1) / 2) * spacing, y: 0)
            dot.name = "dot\(i)"
            dotsHolder.addChild(dot)
        }
    }

    // MARK: Round flow

    private func countdown(then done: @escaping () -> Void) {
        countingDown = true
        for node in [cueLabel, glyphHolder, dotsHolder, ringTrack, ringFill] as [SKNode] {
            node.run(.fadeOut(withDuration: 0.12))
        }
        let steps = ["3", "2", "1", "CLAP!"]
        var actions: [SKAction] = []
        for (i, text) in steps.enumerated() {
            actions.append(.run { [weak self] in
                guard let self = self else { return }
                self.countLabel.set(text, size: (i == 3 ? 62 : 96) * self.unit)
                self.countLabel.removeAllActions()
                self.countLabel.setScale(0.4)
                self.countLabel.alpha = 0
                let pop = SKAction.group([.fadeIn(withDuration: 0.1), .scale(to: 1.08, duration: 0.14)])
                self.countLabel.run(.sequence([pop, .scale(to: 1, duration: 0.08), .wait(forDuration: 0.2), .fadeOut(withDuration: 0.1)]))
                if i < 3 { Sound.shared.play(.tick, volume: 0.6); Haptic.tap() }
            })
            actions.append(.wait(forDuration: 0.52))
        }
        actions.append(.run { [weak self] in
            guard let self = self else { return }
            self.countingDown = false
            for node in [self.glyphHolder, self.dotsHolder, self.ringTrack, self.ringFill] as [SKNode] {
                node.run(.fadeIn(withDuration: 0.15))
            }
            self.cueLabel.run(.fadeIn(withDuration: 0.15))
            done()
        })
        run(.sequence(actions), withKey: "countdown")
    }

    private func begin() {
        handle(engine.start(now: CACurrentMediaTime()))
    }

    /// Stops the clock. Called by the pause button and when the app leaves the screen.
    func pauseRound() {
        guard !finished, !userPaused else { return }
        userPaused = true
        removeAction(forKey: "countdown")
        countLabel.removeAllActions()
        countLabel.alpha = 0
        engine.pause()
        touchSides.removeAll()
        if holdingPose { releaseHands() }
    }

    /// Counts in again, then replays the cue the player was on with a fresh timer.
    func resumeRound() {
        guard userPaused, !finished else { return }
        userPaused = false
        countdown { [weak self] in
            guard let self = self else { return }
            if self.engine.isRunning || self.engine.isOver { return }
            let now = CACurrentMediaTime()
            let events = self.engine.resume(now: now)
            self.handle(events.isEmpty ? self.engine.start(now: now) : events)
        }
    }

    override func update(_ currentTime: TimeInterval) {
        guard !finished, !userPaused, !countingDown else { return }
        let now = CACurrentMediaTime()
        handle(engine.tick(now: now))
        drawRing(now: now)
    }

    private func drawRing(now: Double) {
        let f = CGFloat(engine.timeLeftFraction(now: now))
        guard f > 0.001 else { ringFill.path = nil; return }
        let start = CGFloat.pi / 2
        let path = CGMutablePath()
        path.addArc(center: .zero, radius: ringRadius, startAngle: start, endAngle: start - f * 2 * .pi, clockwise: true)
        ringFill.path = path
        if engine.currentMove.isHold && holdingPose {
            ringFill.strokeColor = Palette.gold
        } else {
            ringFill.strokeColor = f < 0.3 ? Palette.coral : (f < 0.6 ? Palette.gold : Palette.teal)
        }
    }

    // MARK: Touches

    private func side(for touch: UITouch) -> Side {
        touch.location(in: self).x < size.width / 2 ? .left : .right
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !finished, !userPaused, !countingDown else { return }
        let now = CACurrentMediaTime()
        for touch in touches {
            let s = side(for: touch)
            touchSides[touch] = s
            let events = engine.touchDown(s, now: now)
            if !engine.isOver || events.contains(where: { if case .failed = $0 { return false }; return true }) {
                flash(s, good: true)
            }
            handle(events)
            if finished { break }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches)
    }

    private func lift(_ touches: Set<UITouch>) {
        let now = CACurrentMediaTime()
        for touch in touches {
            guard let s = touchSides.removeValue(forKey: touch) else { continue }
            guard !finished, !userPaused, !countingDown else { continue }
            handle(engine.touchUp(s, now: now))
        }
    }

    // MARK: Reacting to the rules

    private func handle(_ events: [EngineEvent]) {
        for event in events {
            switch event {
            case .cue(let index, let move, _):
                show(move: move, index: index)
            case .step(let move, _, let target, _):
                clap(target, stay: move.isHold)
            case .holdStarted:
                Haptic.thump()
            case .moveDone(let score, let star):
                if holdingPose { releaseHands() }
                onScore?(score, engine.stars)
                if score > 3 { leftHint.run(.fadeOut(withDuration: 0.3)); rightHint.run(.fadeOut(withDuration: 0.3)) }
                if star {
                    Sound.shared.play(.chime)
                    partnerNode.cheer()
                    praise("GOLDEN STAR ★")
                } else if score % 4 == 0 {
                    praise(["PERFECT!", "NICE!", "GREAT!", "SUPER!", "WOW!"][score / 4 % 5])
                }
            case .failed(let reason, let move, let whiff):
                lose(reason: reason, move: move, whiff: whiff)
            case .goalReached:
                win()
            }
        }
    }

    private func show(move: Move, index: Int) {
        let colour: UIColor
        switch move.steps[0] {
        case .right: colour = Palette.coral
        case .left: colour = Palette.teal
        case .both: colour = Palette.gold
        }
        let long = move.label.count > 7
        cueLabel.set(move.label, fill: colour, size: (long ? 30 : 44) * unit)
        cueLabel.removeAction(forKey: "pop")
        cueLabel.setScale(1.14)
        cueLabel.run(.scale(to: 1, duration: 0.11), withKey: "pop")

        cuesShown += 1
        let guided = !(setup.guideFirstCycleOnly && cuesShown > setup.pattern.count)
        glyphHolder.removeAllChildren()
        glyphHolder.isHidden = !guided
        let words = setup.showWords || (setup.guideFirstCycleOnly && guided)
        cueLabel.isHidden = !words
        if !guided { leftHint.isHidden = true; rightHint.isHidden = true }
        let glyph = MoveGlyphNode(move: move, dot: (words ? 13 : 26) * unit)
        glyphHolder.addChild(glyph)
        glyphHolder.position.y = ringTrack.position.y + (words ? -34 * unit : 0)

        for (i, node) in dotsHolder.children.enumerated() {
            guard let dot = node as? SKShapeNode else { continue }
            let on = i == index
            dot.fillColor = on ? (guided ? colour : Palette.ink) : Palette.panel
            dot.run(.scale(to: on ? 1.5 : 1, duration: 0.12))
        }
    }

    private func pose(_ hand: HandNode, to point: CGPoint, rotation degrees: CGFloat, scale factor: CGFloat) {
        guard let r = rest[ObjectIdentifier(hand)] else { return }
        let move = SKAction.move(to: point, duration: 0.11)
        let turn = SKAction.rotate(toAngle: degrees * .pi / 180, duration: 0.11, shortestUnitArc: true)
        let grow = SKAction.scaleX(to: r.scale * r.mirror * factor, y: r.scale * factor, duration: 0.11)
        let group = SKAction.group([move, turn, grow])
        group.timingMode = .easeOut
        // The way back runs under its own key. Sharing one key would cancel the clap before it starts.
        hand.removeAction(forKey: "settle")
        hand.run(group, withKey: "pose")
    }

    private func settle(_ hand: HandNode, after delay: TimeInterval) {
        guard let r = rest[ObjectIdentifier(hand)] else { return }
        let move = SKAction.move(to: r.position, duration: 0.18)
        let turn = SKAction.rotate(toAngle: r.rotation, duration: 0.18, shortestUnitArc: true)
        let size = SKAction.scaleX(to: r.scale * r.mirror, y: r.scale, duration: 0.18)
        let group = SKAction.group([move, turn, size])
        group.timingMode = .easeInEaseOut
        if delay <= 0 { hand.removeAction(forKey: "pose") }
        hand.run(.sequence([.wait(forDuration: delay), group]), withKey: "settle")
    }

    private func releaseHands() {
        holdingPose = false
        for hand in [oppRight, oppLeft, myRight, myLeft] { settle(hand, after: 0) }
    }

    /// Brings the right pair of hands together. On a HOLD they stay pressed until released.
    private func clap(_ target: Target, stay: Bool) {
        let cx = fieldCenterX, u = unit, y = meetingY
        var points: [CGPoint] = []
        switch target {
        case .right:   // your right hand meets their right, which is on your left
            let p = CGPoint(x: cx, y: y)
            pose(myRight, to: CGPoint(x: p.x + 10 * u, y: p.y - 54 * u), rotation: 12, scale: 0.9)
            pose(oppRight, to: CGPoint(x: p.x - 4 * u, y: p.y + 62 * u), rotation: 6, scale: 1.3)
            if !stay { settle(myRight, after: 0.19); settle(oppRight, after: 0.19) }
            points = [p]
        case .left:
            let p = CGPoint(x: cx, y: y)
            pose(myLeft, to: CGPoint(x: p.x - 10 * u, y: p.y - 54 * u), rotation: -12, scale: 0.9)
            pose(oppLeft, to: CGPoint(x: p.x + 4 * u, y: p.y + 62 * u), rotation: -6, scale: 1.3)
            if !stay { settle(myLeft, after: 0.19); settle(oppLeft, after: 0.19) }
            points = [p]
        case .both:    // straight across: your right meets their left, and the other way round
            let pr = CGPoint(x: cx + 84 * u, y: y + 4 * u), pl = CGPoint(x: cx - 84 * u, y: y + 4 * u)
            pose(myRight, to: CGPoint(x: pr.x, y: pr.y - 54 * u), rotation: 4, scale: 0.9)
            pose(oppLeft, to: CGPoint(x: pr.x, y: pr.y + 58 * u), rotation: -2, scale: 1.3)
            pose(myLeft, to: CGPoint(x: pl.x, y: pl.y - 54 * u), rotation: -4, scale: 0.9)
            pose(oppRight, to: CGPoint(x: pl.x, y: pl.y + 58 * u), rotation: 2, scale: 1.3)
            if !stay { for hand in [myRight, myLeft, oppRight, oppLeft] { settle(hand, after: 0.19) } }
            points = [pr, pl]
        }
        holdingPose = stay
        for p in points { burst(at: p) }
        partnerNode.nod()
        Sound.shared.play(target == .both ? .clapBoth : .clap)
        if target == .both { Haptic.thump() } else { Haptic.tap() }
        shake()
    }

    private func shake() {
        let a = SKAction.moveBy(x: 1.5 * unit, y: -1 * unit, duration: 0.04)
        let b = SKAction.moveBy(x: -3 * unit, y: 2 * unit, duration: 0.05)
        let c = SKAction.moveBy(x: 1.5 * unit, y: -1 * unit, duration: 0.04)
        for node in [partnerNode, ringTrack] as [SKNode] { node.run(.sequence([a, b, c])) }
    }

    private func burst(at p: CGPoint) {
        let u = unit
        switch setup.burstID {
        case "burst.hearts":
            for i in 0..<7 {
                let heart = shape(Glyphs.heart.path(Glyphs.heartPath), fill: i % 2 == 0 ? Palette.coral : UIColor(hex: "FF9DB0"), stroke: Palette.ink, line: 2.5)
                fling(heart, from: p, angle: CGFloat(i) / 7 * 2 * .pi + 0.3, distance: (46 + CGFloat(i % 3) * 12) * u, scale: 0.75 * u, spin: 0.4)
            }
        case "burst.confetti":
            let colours = [Palette.coral, Palette.teal, Palette.gold, UIColor(hex: "7C5CD6"), Palette.panel]
            for i in 0..<14 {
                let bit = SKShapeNode(rectOf: CGSize(width: 9, height: 5), cornerRadius: 1.5)
                bit.fillColor = colours[i % colours.count]
                bit.strokeColor = Palette.ink
                bit.lineWidth = 1.5
                fling(bit, from: p, angle: CGFloat(i) / 14 * 2 * .pi, distance: (40 + CGFloat(i % 4) * 14) * u, scale: u, spin: 5)
            }
        case "burst.bolt":
            for i in 0..<5 {
                let bolt = shape(Glyphs.bolt.path(Glyphs.boltPath), fill: Palette.gold, stroke: Palette.ink, line: 3)
                let angle = CGFloat(i) / 5 * 2 * .pi + 0.6
                bolt.zRotation = angle - .pi / 2
                fling(bolt, from: p, angle: angle, distance: 44 * u, scale: 0.62 * u, spin: 0)
            }
            let flashNode = SKShapeNode(circleOfRadius: 30 * u)
            flashNode.fillColor = UIColor(white: 1, alpha: 0.75)
            flashNode.strokeColor = .clear
            flashNode.position = p
            flashNode.zPosition = 11
            addChild(flashNode)
            flashNode.run(.sequence([.group([.scale(to: 1.5, duration: 0.14), .fadeOut(withDuration: 0.14)]), .removeFromParent()]))
        default:
            let star = shape(Glyphs.burst.path(Glyphs.burstPath), fill: Palette.gold, stroke: Palette.ink, line: 5)
            let dot = SKShapeNode(circleOfRadius: 15)
            dot.fillColor = Palette.panel
            dot.strokeColor = Palette.ink
            dot.lineWidth = 5
            star.addChild(dot)
            star.position = p
            star.zPosition = 12
            star.setScale(0.2 * u)
            addChild(star)
            let grow = SKAction.scale(to: 0.62 * u, duration: 0.32)
            grow.timingMode = .easeOut
            star.run(.sequence([.group([grow, .sequence([.wait(forDuration: 0.12), .fadeOut(withDuration: 0.2)])]), .removeFromParent()]))
        }
    }

    private func fling(_ node: SKNode, from p: CGPoint, angle: CGFloat, distance: CGFloat, scale: CGFloat, spin: CGFloat) {
        node.position = p
        node.zPosition = 12
        node.setScale(scale * 0.5)
        addChild(node)
        let out = SKAction.moveBy(x: cos(angle) * distance, y: sin(angle) * distance, duration: 0.42)
        out.timingMode = .easeOut
        let grow = SKAction.scale(to: scale, duration: 0.16)
        let fade = SKAction.sequence([.wait(forDuration: 0.22), .fadeOut(withDuration: 0.2)])
        var parts = [out, grow, fade]
        if spin != 0 { parts.append(.rotate(byAngle: spin, duration: 0.42)) }
        node.run(.sequence([.group(parts), .removeFromParent()]))
    }

    private func praise(_ text: String) {
        let label = OutlineLabel(size: 24 * unit, fill: Palette.gold, strokePercent: 26)
        label.set(text)
        label.position = CGPoint(x: fieldCenterX, y: ringTrack.position.y + ringRadius + 26 * unit)
        label.zPosition = 25
        label.setScale(0.55)
        label.alpha = 0
        addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 44 * unit, duration: 0.75)
        rise.timingMode = .easeOut
        let show = SKAction.sequence([.group([.fadeIn(withDuration: 0.12), .scale(to: 1.06, duration: 0.2)]),
                                      .scale(to: 1, duration: 0.1), .wait(forDuration: 0.2), .fadeOut(withDuration: 0.25)])
        label.run(.sequence([.group([rise, show]), .removeFromParent()]))
    }

    private func flash(_ side: Side, good: Bool) {
        let node = side == .left ? leftFlash : rightFlash
        node.fillColor = (good ? Palette.teal : Palette.coral).withAlphaComponent(good ? 0.18 : 0.28)
        node.removeAllActions()
        node.alpha = 1
        node.run(.fadeOut(withDuration: 0.22))
    }

    private func lose(reason: FailReason, move: Move, whiff: Bool) {
        guard !finished else { return }
        finished = true
        if holdingPose { releaseHands() }
        flash(.left, good: false)
        flash(.right, good: false)
        if whiff {
            // Too slow: your partner swings for the clap and meets empty air.
            let cx = fieldCenterX, u = unit, y = meetingY
            let target = move.steps[Swift.min(engine.stepIndex, move.steps.count - 1)]
            switch target {
            case .right:
                pose(oppRight, to: CGPoint(x: cx - 6 * u, y: y - 6 * u), rotation: 14, scale: 1.2); settle(oppRight, after: 0.42)
            case .left:
                pose(oppLeft, to: CGPoint(x: cx + 6 * u, y: y - 6 * u), rotation: -14, scale: 1.2); settle(oppLeft, after: 0.42)
            case .both:
                pose(oppLeft, to: CGPoint(x: cx + 84 * u, y: y - 8 * u), rotation: -2, scale: 1.18); settle(oppLeft, after: 0.42)
                pose(oppRight, to: CGPoint(x: cx - 84 * u, y: y - 8 * u), rotation: 2, scale: 1.18); settle(oppRight, after: 0.42)
            }
            Sound.shared.play(.whiff)
        }
        Sound.shared.play(.thud)
        Haptic.fail()
        partnerNode.sulk()
        ringFill.path = nil
        let outcome = RoundOutcome(score: engine.score, stars: engine.stars, won: false, reason: reason.message)
        run(.sequence([.wait(forDuration: whiff ? 0.95 : 0.65), .run { [weak self] in self?.onFinish?(outcome) }]))
    }

    private func win() {
        guard !finished else { return }
        finished = true
        if holdingPose { releaseHands() }
        partnerNode.cheer()
        Sound.shared.play(.win)
        Haptic.win()
        ringFill.path = nil
        for i in 0..<5 {
            let p = CGPoint(x: fieldCenterX + CGFloat(i - 2) * 60 * unit, y: meetingY + CGFloat((i % 2) * 40) * unit)
            run(.sequence([.wait(forDuration: Double(i) * 0.09), .run { [weak self] in self?.burst(at: p) }]))
        }
        praise("YOU DID IT!")
        let outcome = RoundOutcome(score: engine.score, stars: engine.stars, won: true, reason: "Goal reached!")
        run(.sequence([.wait(forDuration: 1.1), .run { [weak self] in self?.onFinish?(outcome) }]))
    }
}

/// A partner on a clear background, for menus. Blinks and sways like the one in the game.
final class PortraitScene: SKScene {
    let partnerID: String
    private let node: PartnerNode

    init(partner: Partner) {
        partnerID = partner.id
        node = PartnerNode(partner: partner)
        super.init(size: CGSize(width: 300, height: 200))
        scaleMode = .resizeFill
        backgroundColor = .clear
        addChild(node)
        node.startIdle()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        view.allowsTransparency = true
        fit()
    }

    override func didChangeSize(_ oldSize: CGSize) { fit() }

    private func fit() {
        guard size.width > 4, size.height > 4 else { return }
        let scale = Swift.min(size.width / 312, size.height / 212)
        node.setScale(scale)
        node.position = CGPoint(x: size.width / 2, y: (size.height - 200 * scale) / 2)
    }

    func cheer() { node.cheer() }
}
