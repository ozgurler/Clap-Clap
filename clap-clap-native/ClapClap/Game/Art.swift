import SpriteKit
import UIKit

extension UIColor {
    /// "F9636A" style hex.
    convenience init(hex: String, alpha: CGFloat = 1) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255,
                  green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255,
                  alpha: alpha)
    }
}

enum Palette {
    static let ink = UIColor(hex: "2F1F4A")
    static let coral = UIColor(hex: "F9636A")
    static let teal = UIColor(hex: "2FBFA0")
    static let gold = UIColor(hex: "FFC53D")
    static let cream = UIColor(hex: "FDEEC4")
    static let panel = UIColor(hex: "FFF8E2")
    static let muted = UIColor(hex: "8B8394")

    static func color(for target: Target) -> UIColor {
        switch target {
        case .left: return teal
        case .right: return coral
        case .both: return gold
        }
    }
}

enum Fonts {
    /// Baloo 2 ships inside the app. If it ever fails to load, fall back to a system face.
    static let heavy: String = UIFont(name: "Baloo2-ExtraBold", size: 12) != nil ? "Baloo2-ExtraBold" : "AvenirNext-Heavy"
    static let bold: String = UIFont(name: "Baloo2-Bold", size: 12) != nil ? "Baloo2-Bold" : "AvenirNext-Bold"
}

/// Artwork is authored in SVG-style coordinates (origin top-left, y down) on a fixed canvas.
/// These helpers turn it into SpriteKit paths centred on the canvas with y up.
struct Canvas {
    let width: CGFloat
    let height: CGFloat

    private var flip: CGAffineTransform {
        CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -width / 2, ty: height / 2)
    }

    func path(_ svg: String) -> CGPath {
        let p = CGMutablePath()
        for command in parseSVGPath(svg) {
            switch command {
            case .move(let x, let y): p.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): p.addLine(to: CGPoint(x: x, y: y))
            case .quad(let cx, let cy, let x, let y):
                p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
            case .close: p.closeSubpath()
            }
        }
        var t = flip
        return p.copy(using: &t) ?? p
    }

    /// A rounded rectangle, optionally rotated by `degrees` (clockwise on screen) about a point.
    func roundRect(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, r: CGFloat,
                   rotate degrees: CGFloat = 0, about: CGPoint = .zero) -> CGPath {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        let radius = Swift.min(r, Swift.min(w, h) / 2)
        let base = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        var t = CGAffineTransform(translationX: about.x, y: about.y)
            .rotated(by: degrees * .pi / 180)
            .translatedBy(x: -about.x, y: -about.y)
            .concatenating(flip)
        return base.copy(using: &t) ?? base
    }

    func ellipse(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat,
                 rotate degrees: CGFloat = 0) -> CGPath {
        let base = CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2), transform: nil)
        var t = CGAffineTransform(translationX: cx, y: cy)
            .rotated(by: degrees * .pi / 180)
            .translatedBy(x: -cx, y: -cy)
            .concatenating(flip)
        return base.copy(using: &t) ?? base
    }

    /// A canvas point in node coordinates.
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x - width / 2, y: height / 2 - y)
    }
}

func shape(_ path: CGPath, fill: UIColor? = nil, stroke: UIColor? = nil, line: CGFloat = 0, z: CGFloat = 0) -> SKShapeNode {
    let node = SKShapeNode(path: path)
    node.fillColor = fill ?? .clear
    node.strokeColor = stroke ?? .clear
    node.lineWidth = stroke == nil ? 0 : line
    node.lineJoin = .round
    node.lineCap = .round
    node.zPosition = z
    node.isAntialiased = true
    return node
}

/// Text with the sticker outline: an ink stroke behind a coloured fill.
final class OutlineLabel: SKNode {
    private let back = SKLabelNode()
    private let front = SKLabelNode()
    private let fontName: String
    private var size: CGFloat
    private var fill: UIColor
    private let strokePercent: CGFloat

    init(size: CGFloat, fill: UIColor, fontName: String = Fonts.heavy, strokePercent: CGFloat = 22) {
        self.size = size
        self.fill = fill
        self.fontName = fontName
        self.strokePercent = strokePercent
        super.init()
        for label in [back, front] {
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            addChild(label)
        }
        front.zPosition = 1
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func set(_ text: String, fill newFill: UIColor? = nil, size newSize: CGFloat? = nil) {
        if let f = newFill { fill = f }
        if let s = newSize { size = s }
        let font = UIFont(name: fontName, size: size) ?? UIFont.systemFont(ofSize: size, weight: .heavy)
        back.attributedText = NSAttributedString(string: text, attributes: [
            .font: font, .strokeColor: Palette.ink, .strokeWidth: strokePercent, .foregroundColor: Palette.ink])
        front.attributedText = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: fill])
    }
}

// MARK: Hands

/// One hand drawn from shapes. `back` shows knuckles and nails (your hands);
/// otherwise it shows a palm (your partner's hands).
final class HandNode: SKNode {
    static let canvas = Canvas(width: 200, height: 270)
    /// The drawing bobs gently inside this node, so clap moves never fight the idle motion.
    let art = SKNode()
    private var skinShapes: [SKShapeNode] = []
    private var highlight: SKShapeNode?

    init(back: Bool, skin: UIColor, highlight hi: UIColor, nail: UIColor = UIColor(hex: "FFE7CE")) {
        super.init()
        addChild(art)
        let c = HandNode.canvas
        let ink = Palette.ink
        let pieces: [CGPath] = [
            c.roundRect(x: 64, y: 206, w: 72, h: 64, r: 26),                                   // wrist
            c.path("M40 138 q-16 40 12 66 l24 -12 q-24 -22 -18 -54 Z"),                        // thumb
            c.roundRect(x: 55, y: 26, w: 28, h: 114, r: 14, rotate: -4, about: CGPoint(x: 69, y: 83)),
            c.roundRect(x: 87, y: 12, w: 29, h: 128, r: 14.5),
            c.roundRect(x: 118, y: 22, w: 27, h: 120, r: 13.5, rotate: 3, about: CGPoint(x: 131, y: 82)),
            c.roundRect(x: 146, y: 47, w: 23, h: 98, r: 11.5, rotate: 7, about: CGPoint(x: 157, y: 96)),
            c.roundRect(x: 48, y: 96, w: 126, h: 128, r: 36),                                  // palm
        ]
        for (i, p) in pieces.enumerated() {
            let s = shape(p, fill: skin, stroke: ink, line: 7, z: CGFloat(i))
            skinShapes.append(s)
            art.addChild(s)
        }
        if back {
            let glow = shape(c.ellipse(cx: 104, cy: 152, rx: 54, ry: 48), fill: hi.withAlphaComponent(0.42), z: 10)
            highlight = glow
            art.addChild(glow)
            let nails: [CGPath] = [
                c.roundRect(x: 61, y: 33, w: 17, h: 20, r: 7.5, rotate: -4, about: CGPoint(x: 69, y: 43)),
                c.roundRect(x: 93, y: 19, w: 18, h: 21, r: 8),
                c.roundRect(x: 123, y: 29, w: 17, h: 20, r: 7.5, rotate: 3, about: CGPoint(x: 131, y: 39)),
                c.roundRect(x: 150, y: 52, w: 15, h: 18, r: 7, rotate: 7, about: CGPoint(x: 157, y: 61)),
            ]
            for p in nails { art.addChild(shape(p, fill: nail, stroke: ink, line: 3.4, z: 11)) }
            for d in ["M61 124 q9 -7 18 0", "M92 118 q10 -7 19 0", "M123 122 q9 -7 18 0", "M149 130 q8 -6 16 0"] {
                art.addChild(shape(c.path(d), stroke: ink.withAlphaComponent(0.4), line: 4, z: 11))
            }
        } else {
            let glow = shape(c.ellipse(cx: 112, cy: 162, rx: 50, ry: 44), fill: hi.withAlphaComponent(0.5), z: 10)
            highlight = glow
            art.addChild(glow)
            for d in ["M72 134 Q102 152 148 140", "M68 156 Q100 174 150 160", "M78 210 Q64 182 82 152"] {
                art.addChild(shape(c.path(d), stroke: ink.withAlphaComponent(0.45), line: 4, z: 11))
            }
        }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func startBobbing(distance: CGFloat, phase: TimeInterval) {
        let up = SKAction.moveBy(x: 0, y: distance, duration: 1.3)
        up.timingMode = .easeInEaseOut
        let down = up.reversed()
        art.run(.sequence([.wait(forDuration: phase), .repeatForever(.sequence([up, down]))]), withKey: "bob")
    }
}

// MARK: Partners

enum Mood { case happy, cheer, sad }

/// A partner's head and shoulders, built from shapes so it can blink, cheer and sulk.
/// The node's origin is the bottom centre of the drawing; it is 300 wide and 200 tall.
final class PartnerNode: SKNode {
    static let canvas = Canvas(width: 300, height: 200)
    let partner: Partner
    private let body = SKNode()
    private var eyes: [SKShapeNode] = []
    private var smile = SKShapeNode()
    private var open = SKShapeNode()
    private var frown = SKShapeNode()

    init(partner p: Partner) {
        partner = p
        super.init()
        let c = PartnerNode.canvas
        let ink = Palette.ink
        let skin = UIColor(hex: p.skin), skinHi = UIColor(hex: p.skinHi)
        let hair = UIColor(hex: p.hair), outfit = UIColor(hex: p.outfit), accent = UIColor(hex: p.accent)
        body.position = CGPoint(x: 0, y: 100)
        addChild(body)
        var z: CGFloat = 0
        func add(_ node: SKShapeNode) { z += 1; node.zPosition = z; body.addChild(node) }

        add(shape(c.path("M48 200 C48 148 92 122 150 122 C208 122 252 148 252 200 Z"), fill: outfit, stroke: ink, line: 6))
        add(shape(c.roundRect(x: 134, y: 96, w: 32, h: 32, r: 13), fill: skin, stroke: ink, line: 6))
        add(shape(c.ellipse(cx: 150, cy: 60, rx: 48, ry: 48), fill: skin, stroke: ink, line: 6))

        var extras: [SKShapeNode] = []
        switch p.look {
        case "curls":
            for (cx, cy, r) in [(112.0, 30.0, 21.0), (150, 20, 23), (188, 30, 21), (103, 56, 18), (197, 56, 18)] {
                add(shape(c.ellipse(cx: cx, cy: cy, rx: r, ry: r), fill: hair, stroke: ink, line: 6))
            }
            add(shape(c.path("M110 39 h80"), stroke: ink, line: 19))
            add(shape(c.path("M110 39 h80"), stroke: accent, line: 12))
        case "cap":
            add(shape(c.path("M102 54 C102 22 124 8 150 8 C176 8 198 22 198 54 C198 40 182 30 150 30 C118 30 102 40 102 54 Z"), fill: hair, stroke: ink, line: 6))
            add(shape(c.path("M99 50 C99 20 122 6 150 6 C178 6 201 20 201 50 Z"), fill: accent, stroke: ink, line: 6))
            add(shape(c.path("M201 44 q26 4 24 18 q-14 4 -26 -4 Z"), fill: accent, stroke: ink, line: 6))
        case "braids":
            add(shape(c.path("M100 60 C100 24 124 8 150 8 C176 8 200 24 200 60 C200 44 182 32 150 32 C118 32 100 44 100 60 Z"), fill: hair, stroke: ink, line: 6))
            add(shape(c.roundRect(x: 86, y: 52, w: 22, h: 62, r: 11), fill: hair, stroke: ink, line: 6))
            add(shape(c.roundRect(x: 192, y: 52, w: 22, h: 62, r: 11), fill: hair, stroke: ink, line: 6))
            add(shape(c.ellipse(cx: 97, cy: 120, rx: 13, ry: 13), fill: accent == ink ? Palette.coral : accent, stroke: ink, line: 6))
            add(shape(c.ellipse(cx: 203, cy: 120, rx: 13, ry: 13), fill: accent == ink ? Palette.coral : accent, stroke: ink, line: 6))
            extras.append(shape(c.ellipse(cx: 133, cy: 60, rx: 17, ry: 17), stroke: ink, line: 5))
            extras.append(shape(c.ellipse(cx: 167, cy: 60, rx: 17, ry: 17), stroke: ink, line: 5))
            extras.append(shape(c.path("M116 57 h-9"), stroke: ink, line: 5))
            extras.append(shape(c.path("M184 57 h9"), stroke: ink, line: 5))
        case "scarf":
            add(shape(c.path("M98 66 C98 26 122 8 150 8 C178 8 202 26 202 66 C202 74 198 82 196 88 L104 88 C102 82 98 74 98 66 Z"), fill: outfit, stroke: ink, line: 6))
            add(shape(c.ellipse(cx: 150, cy: 64, rx: 39, ry: 40), fill: skin, stroke: ink, line: 6))
            add(shape(c.path("M104 100 q46 16 92 0 l-6 20 q-40 12 -80 0 Z"), fill: accent, stroke: ink, line: 6))
            extras.append(shape(c.ellipse(cx: 104, cy: 86, rx: 11, ry: 11), stroke: Palette.gold, line: 5))
            extras.append(shape(c.ellipse(cx: 196, cy: 86, rx: 11, ry: 11), stroke: Palette.gold, line: 5))
        case "hood":
            add(shape(c.path("M92 78 C92 28 118 6 150 6 C182 6 208 28 208 78 C208 92 202 100 196 104 L104 104 C98 100 92 92 92 78 Z"), fill: outfit, stroke: ink, line: 6))
            for d in ["M150 2 l11 20 h-22 Z", "M120 12 l10 17 h-20 Z", "M180 12 l10 17 h-20 Z"] {
                add(shape(c.path(d), fill: accent, stroke: ink, line: 5))
            }
            add(shape(c.ellipse(cx: 150, cy: 66, rx: 42, ry: 42), fill: skin, stroke: ink, line: 6))
        default: // beard
            add(shape(c.path("M104 58 C104 26 126 10 150 10 C174 10 196 26 196 58 C196 44 180 34 150 34 C120 34 104 44 104 58 Z"), fill: hair, stroke: ink, line: 6))
            add(shape(c.path("M108 74 q6 58 42 58 q36 0 42 -58 q-16 22 -42 22 q-26 0 -42 -22 Z"), fill: hair, stroke: ink, line: 6))
        }

        add(shape(c.ellipse(cx: 138, cy: 50, rx: 26, ry: 20), fill: skinHi.withAlphaComponent(0.22)))
        add(shape(c.ellipse(cx: 119, cy: 74, rx: 8, ry: 5.5), fill: Palette.coral.withAlphaComponent(0.33)))
        add(shape(c.ellipse(cx: 181, cy: 74, rx: 8, ry: 5.5), fill: Palette.coral.withAlphaComponent(0.33)))

        // Eyes sit in their own nodes so a blink can squash them where they are.
        for cx in [133.0, 167.0] {
            let eye = SKShapeNode(circleOfRadius: 5.5)
            eye.fillColor = ink
            eye.strokeColor = .clear
            eye.position = c.point(CGFloat(cx), 60)
            eyes.append(eye)
            add(eye)
        }

        let my: CGFloat = p.look == "beard" ? 5 : 0
        smile = shape(c.path("M136 \(79 + my) Q150 \(92 + my) 164 \(79 + my)"), stroke: ink, line: 5)
        open = shape(c.ellipse(cx: 150, cy: 84 + my, rx: 10, ry: 9), fill: ink, stroke: ink, line: 3)
        frown = shape(c.path("M138 \(89 + my) Q150 \(80 + my) 162 \(89 + my)"), stroke: ink, line: 5)
        add(smile); add(open); add(frown)
        for e in extras { add(e) }
        set(mood: .happy)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func set(mood: Mood) {
        smile.isHidden = mood != .happy
        open.isHidden = mood != .cheer
        frown.isHidden = mood != .sad
    }

    /// Sway and blink for as long as the node is on screen.
    func startIdle() {
        let lean = SKAction.rotate(toAngle: 0.024, duration: 1.7)
        lean.timingMode = .easeInEaseOut
        let back = SKAction.rotate(toAngle: -0.024, duration: 1.7)
        back.timingMode = .easeInEaseOut
        run(.repeatForever(.sequence([lean, back])), withKey: "sway")
        scheduleBlink()
    }

    private func scheduleBlink() {
        let wait = SKAction.wait(forDuration: 3.2, withRange: 2.4)
        let shut = SKAction.scaleY(to: 0.12, duration: 0.06)
        let openUp = SKAction.scaleY(to: 1, duration: 0.09)
        let blink = SKAction.run { [weak self] in
            self?.eyes.forEach { $0.run(.sequence([shut, openUp])) }
        }
        run(.repeatForever(.sequence([wait, blink])), withKey: "blink")
    }

    /// A happy hop with an open mouth.
    func cheer() {
        set(mood: .cheer)
        let up = SKAction.moveBy(x: 0, y: 14, duration: 0.12)
        up.timingMode = .easeOut
        let down = SKAction.moveBy(x: 0, y: -14, duration: 0.16)
        down.timingMode = .easeIn
        body.run(.sequence([up, down, up, down, .wait(forDuration: 0.25), .run { [weak self] in self?.set(mood: .happy) }]), withKey: "mood")
    }

    /// A tiny nod on every clap.
    func nod() {
        guard body.action(forKey: "mood") == nil else { return }
        let squash = SKAction.scaleY(to: 0.97, duration: 0.05)
        let restore = SKAction.scaleY(to: 1, duration: 0.10)
        body.run(.sequence([squash, restore]), withKey: "nod")
    }

    func sulk() {
        body.removeAction(forKey: "mood")
        set(mood: .sad)
        let droop = SKAction.moveBy(x: 0, y: -6, duration: 0.25)
        droop.timingMode = .easeOut
        body.run(droop)
    }
}

// MARK: Small shapes

enum Glyphs {
    static let star = Canvas(width: 44, height: 44)
    static let starPath = "M22 3 L28 16 L42 18 L32 28 L34 42 L22 35 L10 42 L12 28 L2 18 L16 16 Z"
    static let burst = Canvas(width: 120, height: 120)
    static let burstPath = "M60 6 L70 39 L103 27 L82 55 L114 60 L82 65 L103 93 L70 81 L60 114 L50 81 L17 93 L38 65 L6 60 L38 55 L17 27 L50 39 Z"
    static let heart = Canvas(width: 32, height: 30)
    static let heartPath = "M16 28 C4 19 1 13 1 9 C1 4 5 1 9 1 C12 1 15 3 16 6 C17 3 20 1 23 1 C27 1 31 4 31 9 C31 13 28 19 16 28 Z"
    static let bolt = Canvas(width: 40, height: 60)
    static let boltPath = "M24 2 L6 34 L18 34 L12 58 L34 22 L21 22 Z"

    static func starNode(size: CGFloat, fill: UIColor = Palette.gold) -> SKShapeNode {
        let n = shape(star.path(starPath), fill: fill, stroke: Palette.ink, line: 4)
        n.setScale(size / 44)
        return n
    }
}

/// The little picture of a move: one pair of dots per tap, left dot teal, right dot coral, both gold.
final class MoveGlyphNode: SKNode {
    init(move: Move, dot: CGFloat) {
        super.init()
        let steps = move.steps
        let pair = dot * 2 + dot * 0.35
        let gap = dot * 0.9
        let total = CGFloat(steps.count) * pair + CGFloat(steps.count - 1) * gap
        var x = -total / 2
        for step in steps {
            let leftOn = step == .left || step == .both
            let rightOn = step == .right || step == .both
            let colour = Palette.color(for: step)
            if move.isHold {
                let bar = SKShapeNode(rectOf: CGSize(width: pair, height: dot * 0.5), cornerRadius: dot * 0.25)
                bar.fillColor = Palette.gold
                bar.strokeColor = Palette.ink
                bar.lineWidth = 2.5
                bar.position = CGPoint(x: x + pair / 2, y: 0)
                addChild(bar)
            }
            for (on, cx) in [(leftOn, x + dot / 2), (rightOn, x + pair - dot / 2)] {
                let c = SKShapeNode(circleOfRadius: dot / 2)
                c.fillColor = on ? colour : Palette.panel
                c.strokeColor = Palette.ink
                c.lineWidth = 2.5
                c.position = CGPoint(x: cx, y: 0)
                c.zPosition = 1
                addChild(c)
            }
            x += pair + gap
        }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }
}

// MARK: Themes

struct SceneTheme {
    let top: UIColor
    let bottom: UIColor
    let deco: UIColor
    let decoCount: Int
    let decoStars: Bool
    let ringTrack: UIColor

    static func named(_ id: String) -> SceneTheme {
        switch id {
        case "theme.night":
            return SceneTheme(top: UIColor(hex: "241A40"), bottom: UIColor(hex: "4A3A7A"), deco: UIColor(hex: "FFE9A8"),
                              decoCount: 26, decoStars: true, ringTrack: UIColor(white: 1, alpha: 0.22))
        case "theme.candy":
            return SceneTheme(top: UIColor(hex: "FFC2D6"), bottom: UIColor(hex: "FFE9F0"), deco: UIColor(hex: "FFFFFF"),
                              decoCount: 10, decoStars: false, ringTrack: UIColor(hex: "2F1F4A", alpha: 0.16))
        case "theme.ocean":
            return SceneTheme(top: UIColor(hex: "8FD8F2"), bottom: UIColor(hex: "DDF6F4"), deco: UIColor(hex: "FFFFFF"),
                              decoCount: 12, decoStars: false, ringTrack: UIColor(hex: "2F1F4A", alpha: 0.16))
        default:
            return SceneTheme(top: UIColor(hex: "F9DFA8"), bottom: UIColor(hex: "FFF6E0"), deco: UIColor(hex: "FFC53D"),
                              decoCount: 8, decoStars: false, ringTrack: UIColor(hex: "2F1F4A", alpha: 0.14))
        }
    }

    func gradientTexture() -> SKTexture {
        let size = CGSize(width: 8, height: 256)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [top.cgColor, bottom.cgColor] as CFArray
            let space = CGColorSpaceCreateDeviceRGB()
            if let g = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
        }
        return SKTexture(image: image)
    }
}
