import SwiftUI
import SpriteKit

/// The table itself. It deliberately does not observe the score: if this view re-rendered on
/// every clap, SwiftUI would hand the scene back to SpriteKit mid-animation.
struct GameView: View {
    let session: GameSession

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                SpriteView(scene: session.scene)
                    .ignoresSafeArea()
                    .onAppear { applyInsets(geo) }
                    .onChange(of: geo.safeAreaInsets.top) { _ in applyInsets(geo) }
                    .onChange(of: geo.safeAreaInsets.bottom) { _ in applyInsets(geo) }
                GameHUD(session: session)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func applyInsets(_ geo: GeometryProxy) {
        session.scene.safeTop = geo.safeAreaInsets.top
        session.scene.safeBottom = geo.safeAreaInsets.bottom
    }
}

/// Score bar and pause sheet. Only this part redraws when the score changes.
struct GameHUD: View {
    @EnvironmentObject var app: AppModel
    @ObservedObject var session: GameSession

    var body: some View {
        ZStack(alignment: .top) {
            hud.padding(.horizontal, 14).padding(.top, 6).frame(maxWidth: 520)
            if session.paused { pauseSheet }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var hud: some View {
        HStack {
            pill(label: "SCORE", value: "\(session.score)")
            Spacer()
            Button { session.pause() } label: {
                HStack(spacing: 5) {
                    Capsule().fill(Theme.ink).frame(width: 6, height: 17)
                    Capsule().fill(Theme.ink).frame(width: 6, height: 17)
                }
                .frame(width: 46, height: 46)
            }
            .buttonStyle(ChipButtonStyle(radius: 15, depth: 4))
            .accessibilityLabel("Pause")
            Spacer()
            if let goal = session.goalLabel {
                pill(label: "GOAL", value: goal)
            } else {
                pill(label: "BEST", value: "\(max(app.save.best, session.score))")
            }
        }
    }

    /// Baloo has a very tall line box, so each line gets a fixed slot instead of its natural height.
    private func pill(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label).font(Theme.heavy(9)).kerning(1.6).foregroundColor(Theme.muted)
                .fixedSize().frame(height: 9)
            Text(value).font(Theme.heavy(20)).foregroundColor(Theme.ink)
                .lineLimit(1).fixedSize().frame(height: 19)
        }
        .frame(minWidth: 62)
        .padding(.horizontal, 14)
        .frame(height: 50)
        .sticker(radius: 25, depth: 4)
        .allowsHitTesting(false)
    }

    private var pauseSheet: some View {
        ZStack {
            Theme.cream.opacity(0.94).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("Paused").font(Theme.heavy(34)).foregroundColor(Theme.ink)
                Text("Take a breather. Your streak is safe.").font(Theme.bold(15)).foregroundColor(Theme.muted)
                Button { session.resume() } label: { Text("Resume").font(Theme.heavy(24)) }
                    .buttonStyle(StickerButtonStyle(fill: Theme.coral, text: .white))
                    .padding(.top, 6)
                Button { app.quitRound() } label: { Text("Quit to menu").font(Theme.heavy(19)) }
                    .buttonStyle(StickerButtonStyle(fill: Theme.panel, text: Theme.ink, height: 52))
            }
            .padding(20)
            .frame(maxWidth: 320)
            .sticker(radius: 26, depth: 6)
            .padding(.horizontal, 24)
        }
    }
}

struct ResultsView: View {
    @EnvironmentObject var app: AppModel
    @State private var armed = false

    var body: some View {
        let r = app.result ?? RoundResult(mode: .classic, score: 0, goldenStars: 0, won: false, reason: "",
                                          coinsEarned: 0, newRecord: false, previousBest: 0)
        return VStack(spacing: 12) {
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Text(title(r)).font(Theme.heavy(13)).kerning(3).foregroundColor(Theme.muted)
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in StarIcon(lit: i < starCount(r), size: 44) }
                }
                OutlineText(text: "\(r.score)", size: 62, fill: Theme.coral, width: 4).padding(.vertical, -10)
                Text("CLAPS IN A ROW").font(Theme.heavy(11)).kerning(2.4).foregroundColor(Theme.muted)
                if r.newRecord {
                    Text("NEW RECORD!").font(Theme.heavy(14)).kerning(1.5).foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.coral)).overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
                }
                Text(r.reason).font(Theme.heavy(17)).foregroundColor(Theme.ink).multilineTextAlignment(.center)
                ForEach(lines(r), id: \.self) { line in
                    Text(line).font(Theme.bold(14)).foregroundColor(Theme.muted).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    box(value: "+♪\(r.coinsEarned)", label: "NOTES EARNED")
                    box(value: second(r).0, label: second(r).1)
                }
                .padding(.top, 6)
                if case .classic = r.mode { stickers }
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .sticker(radius: 26, depth: 6)

            Button { app.replay() } label: { Text(primaryTitle(r)).font(Theme.heavy(24)) }
                .buttonStyle(StickerButtonStyle(fill: Theme.teal, text: .white))
            if let next = nextLevel(r) {
                Button { app.startLevel(next) } label: { Text("Next: \(next.name)").font(Theme.heavy(20)).lineLimit(1).minimumScaleFactor(0.7) }
                    .buttonStyle(StickerButtonStyle(fill: Theme.gold, text: Theme.ink, height: 52))
            }
            Button { app.session = nil; app.go(menuTarget(r)) } label: { Text("Menu").font(Theme.heavy(20)) }
                .buttonStyle(StickerButtonStyle(fill: Theme.panel, text: Theme.ink, height: 52))
            Spacer(minLength: 0)
        }
        // Players are tapping fast when a round ends, so the buttons wake up a moment later.
        .allowsHitTesting(armed)
        .opacity(armed ? 1 : 0.85)
        .onAppear {
            armed = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { armed = true }
        }
    }

    private func title(_ r: RoundResult) -> String {
        switch r.mode {
        case .classic: return "ROUND OVER"
        case .level(let n): return r.won ? "LEVEL \(n) CLEARED" : "LEVEL \(n)"
        case .daily: return r.won ? "DAILY CHALLENGE WON" : "DAILY CHALLENGE"
        }
    }

    private func starCount(_ r: RoundResult) -> Int {
        switch r.mode {
        case .classic: return min(3, r.goldenStars)
        case .level: return r.levelStars
        case .daily: return r.won ? 3 : 0
        }
    }

    private func lines(_ r: RoundResult) -> [String] {
        var out: [String] = []
        if let name = r.unlockedPartner { out.append("New partner unlocked: \(name)!") }
        switch r.mode {
        case .classic:
            let gap = r.previousBest - r.score
            if r.newRecord { out.append("You beat \(r.previousBest)!") }
            else if r.score > 0 && gap > 0 && gap <= 5 { out.append("So close! Just \(gap + 1) more to beat your record") }
            if r.newStickers > 0 { out.append("New sticker for your book!") }
        case .level(let n):
            if let level = levels.first(where: { $0.number == n }) {
                if r.levelStars == 0 { out.append("Clap \(level.goal) in a row to pass") }
                else if r.levelStars == 1 { out.append("\(level.twoStars) claps earns two stars") }
                else if r.levelStars == 2 { out.append("\(level.threeStars) claps earns three stars") }
            }
        case .daily:
            if r.dailyFirstWin { out.append("\(r.streak) day streak. Come back tomorrow!") }
            else if !r.won { out.append("Try again. It's the same pattern all day.") }
        }
        return out
    }

    private func second(_ r: RoundResult) -> (String, String) {
        switch r.mode {
        case .classic: return ("\(app.save.best)", "YOUR RECORD")
        case .level: return ("\(app.save.totalLevelStars)/\(levels.count * 3)", "LEVEL STARS")
        case .daily: return ("\(r.streak)", "DAY STREAK")
        }
    }

    private func primaryTitle(_ r: RoundResult) -> String {
        if case .daily = r.mode, r.won { return "Play again for fun" }
        return r.won ? "Play again" : "Try again"
    }

    private func nextLevel(_ r: RoundResult) -> Level? {
        guard case .level(let n) = r.mode, r.levelStars > 0 else { return nil }
        return levels.first { $0.number == n + 1 }
    }

    private func menuTarget(_ r: RoundResult) -> Screen {
        switch r.mode {
        case .classic: return .title
        case .level: return .levels
        case .daily: return .title
        }
    }

    private func box(value: String, label: String) -> some View {
        VStack(spacing: -3) {
            Text(value).font(Theme.heavy(22)).foregroundColor(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(Theme.heavy(9)).kerning(1.4).foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cream))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
    }

    private var stickers: some View {
        let have = app.save.stickers
        let next = stickerGoals.first { app.save.best < $0 }
        return VStack(spacing: 6) {
            Rectangle().fill(Theme.ink.opacity(0.14)).frame(height: 3).padding(.top, 4)
            HStack {
                Text("STICKER BOOK").font(Theme.heavy(11)).kerning(2).foregroundColor(Theme.muted)
                Spacer()
                Text("\(have) / \(stickerGoals.count)").font(Theme.heavy(11)).kerning(1).foregroundColor(Theme.muted)
            }
            HStack(spacing: 5) {
                ForEach(0..<stickerGoals.count, id: \.self) { i in
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(i < have ? Theme.gold.opacity(0.5) : Theme.cream)
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Theme.ink.opacity(i < have ? 1 : 0.3), style: StrokeStyle(lineWidth: 2.5, dash: i < have ? [] : [4, 3]))
                        if i < have { StarIcon(lit: true, size: 17) }
                    }
                    .frame(height: 30)
                }
            }
            Text(next.map { "Reach \($0) claps for the next sticker" } ?? "Every sticker collected. Amazing!")
                .font(Theme.bold(12)).foregroundColor(Theme.muted)
        }
    }
}
