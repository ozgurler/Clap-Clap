import SwiftUI
import SpriteKit
import UIKit

extension Color {
    init(hex: String) { self.init(UIColor(hex: hex)) }
}

enum Theme {
    static let ink = Color(hex: "2F1F4A")
    static let coral = Color(hex: "F9636A")
    static let teal = Color(hex: "2FBFA0")
    static let gold = Color(hex: "FFC53D")
    static let cream = Color(hex: "FDEEC4")
    static let creamDeep = Color(hex: "F9DFA8")
    static let panel = Color(hex: "FFF8E2")
    static let muted = Color(hex: "8B8394")
    static let lilac = Color(hex: "EFE7FB")

    static func heavy(_ size: CGFloat) -> Font { .custom(Fonts.heavy, size: size) }
    static func bold(_ size: CGFloat) -> Font { .custom(Fonts.bold, size: size) }

    static func color(for target: Target) -> Color {
        switch target {
        case .left: return teal
        case .right: return coral
        case .both: return gold
        }
    }
}

/// The chunky sticker look: filled shape, thick ink outline, hard shadow underneath.
struct StickerBackground: View {
    var fill: Color = Theme.panel
    var radius: CGFloat = 22
    var depth: CGFloat = 5
    var line: CGFloat = 4
    var dashed = false
    var outline: Color = Theme.ink

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(outline)
                .offset(y: depth)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(outline, style: StrokeStyle(lineWidth: line, dash: dashed ? [8, 6] : []))
        }
    }
}

extension View {
    func sticker(fill: Color = Theme.panel, radius: CGFloat = 22, depth: CGFloat = 5) -> some View {
        self.background(StickerBackground(fill: fill, radius: radius, depth: depth))
            .padding(.bottom, depth)
    }
}

/// A big press-down button.
struct StickerButtonStyle: ButtonStyle {
    var fill: Color = Theme.gold
    var text: Color = Theme.ink
    var radius: CGFloat = 22
    var depth: CGFloat = 6
    var height: CGFloat = 58

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .foregroundColor(text)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Theme.ink)
                        .offset(y: pressed ? 0 : depth)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.ink, lineWidth: 4)
                }
            )
            .offset(y: pressed ? depth : 0)
            .padding(.bottom, depth)
            .animation(.easeOut(duration: 0.07), value: pressed)
    }
}

/// Small square or pill button used in headers and rows.
struct ChipButtonStyle: ButtonStyle {
    var fill: Color = Theme.panel
    var text: Color = Theme.ink
    var radius: CGFloat = 14
    var depth: CGFloat = 3

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .foregroundColor(text)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Theme.ink)
                        .offset(y: pressed ? 0 : depth)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3)
                }
            )
            .offset(y: pressed ? depth : 0)
            .padding(.bottom, depth)
    }
}

/// Text with an ink outline, drawn by stacking shifted copies behind the fill.
struct OutlineText: View {
    let text: String
    var size: CGFloat
    var fill: Color
    var width: CGFloat = 3

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * Double.pi
                Text(text)
                    .font(Theme.heavy(size))
                    .foregroundColor(Theme.ink)
                    .offset(x: CGFloat(cos(angle)) * width, y: CGFloat(sin(angle)) * width)
            }
            Text(text)
                .font(Theme.heavy(size))
                .foregroundColor(fill)
        }
        .fixedSize()
    }
}

struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let pts: [(CGFloat, CGFloat)] = [(22, 3), (28, 16), (42, 18), (32, 28), (34, 42), (22, 35), (10, 42), (12, 28), (2, 18), (16, 16)]
        var p = Path()
        for (i, pt) in pts.enumerated() {
            let point = CGPoint(x: rect.minX + pt.0 / 44 * rect.width, y: rect.minY + pt.1 / 44 * rect.height)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

struct StarIcon: View {
    var lit = true
    var size: CGFloat = 28
    var body: some View {
        StarShape()
            .fill(lit ? Theme.gold : Theme.creamDeep)
            .overlay(StarShape().stroke(Theme.ink.opacity(lit ? 1 : 0.3), style: StrokeStyle(lineWidth: size * 0.09, lineJoin: .round)))
            .frame(width: size, height: size)
    }
}

/// The coin counter. Coins are musical notes.
struct CoinPill: View {
    let coins: Int
    var body: some View {
        HStack(spacing: 6) {
            Text("♪").font(Theme.heavy(19)).foregroundColor(Theme.coral)
            Text("\(coins)").font(Theme.heavy(17)).foregroundColor(Theme.ink)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .sticker(radius: 19, depth: 4)
    }
}

/// The little picture of a move: one pair of dots per tap.
struct MoveGlyph: View {
    let move: Move
    var dot: CGFloat = 12

    var body: some View {
        HStack(spacing: dot * 0.8) {
            ForEach(Array(move.steps.enumerated()), id: \.offset) { _, step in
                ZStack {
                    if move.isHold {
                        Capsule().fill(Theme.gold)
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                            .frame(width: dot * 2.2, height: dot * 0.5)
                    }
                    HStack(spacing: dot * 0.35) {
                        circle(on: step == .left || step == .both, colour: Theme.color(for: step))
                        circle(on: step == .right || step == .both, colour: Theme.color(for: step))
                    }
                }
            }
        }
    }

    private func circle(on: Bool, colour: Color) -> some View {
        Circle()
            .fill(on ? colour : Theme.panel)
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
            .frame(width: dot, height: dot)
    }
}

/// Header used by every sub-screen: back button, title, optional small line under it.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    let back: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            Button(action: back) {
                Text("‹").font(Theme.heavy(30)).frame(width: 48, height: 44).offset(y: -2)
            }
            .buttonStyle(ChipButtonStyle(radius: 16, depth: 4))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Theme.heavy(26)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                if let s = subtitle {
                    Text(s).font(Theme.heavy(11)).kerning(2).foregroundColor(Theme.muted)
                }
            }
            Spacer(minLength: 4)
            trailing()
        }
    }
}

/// A live, blinking partner for menus.
struct PartnerPortrait: View {
    let partner: Partner
    @StateObject private var holder = PortraitHolder()

    var body: some View {
        SpriteView(scene: holder.scene(for: partner), options: [.allowsTransparency])
            .allowsHitTesting(false)
    }
}

final class PortraitHolder: ObservableObject {
    private var scene: PortraitScene?
    func scene(for partner: Partner) -> PortraitScene {
        if let s = scene, s.partnerID == partner.id { return s }
        let s = PortraitScene(partner: partner)
        scene = s
        return s
    }
}
