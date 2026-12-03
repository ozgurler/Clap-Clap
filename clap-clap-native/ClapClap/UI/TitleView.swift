import SwiftUI

struct TitleView: View {
    @EnvironmentObject var app: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CoinPill(coins: app.save.coins)
                Spacer()
                Button { app.go(.howTo) } label: {
                    Text("?").font(Theme.heavy(22)).frame(width: 44, height: 40)
                }
                .buttonStyle(ChipButtonStyle(radius: 15, depth: 4))
                Button { app.toggleSound() } label: {
                    ZStack {
                        Text("♪").font(Theme.heavy(22)).opacity(app.save.soundOn ? 1 : 0.35)
                        if !app.save.soundOn {
                            Capsule().fill(Theme.coral).frame(width: 28, height: 4).rotationEffect(.degrees(-45))
                        }
                    }
                    .frame(width: 44, height: 40)
                }
                .buttonStyle(ChipButtonStyle(radius: 15, depth: 4))
                .accessibilityLabel(app.save.soundOn ? "Sound on" : "Sound off")
            }

            VStack(spacing: -14) {
                OutlineText(text: "Clap", size: 54, fill: Theme.coral, width: 4).rotationEffect(.degrees(-3))
                OutlineText(text: "Clap!", size: 62, fill: Theme.teal, width: 4).rotationEffect(.degrees(2))
            }
            .padding(.top, 2)
            Text("MATCH THE RHYTHM").font(Theme.heavy(12)).kerning(3).foregroundColor(Theme.muted).padding(.top, 2)

            PartnerPortrait(partner: app.currentPartner)
                .id(app.currentPartner.id)
                .frame(minHeight: 44, maxHeight: 230)
                .layoutPriority(-1)
                .padding(.vertical, 4)

            settings
            Button { app.startClassic() } label: { Text("PLAY").font(Theme.heavy(30)).kerning(1) }
                .buttonStyle(StickerButtonStyle(fill: Theme.coral, text: .white, radius: 24, depth: 7, height: 62))
                .padding(.top, 10)

            HStack(spacing: 10) {
                modeButton(title: "Levels", detail: "★ \(app.save.totalLevelStars)/\(levels.count * 3)", fill: Theme.gold) { app.go(.levels) }
                modeButton(title: "Daily", detail: dailyDetail, fill: app.save.dailyDone(today: app.today) ? Theme.panel : Theme.teal) { app.go(.daily) }
                modeButton(title: "Shop", detail: "♪ spend", fill: Theme.lilac) { app.go(.shop) }
            }
            .padding(.top, 8)

            partnerRow.padding(.top, 8)
        }
    }

    private var dailyDetail: String {
        let streak = app.save.currentStreak(today: app.today)
        if app.save.dailyDone(today: app.today) { return "Done ✓ \(streak)🔥" }
        return streak > 0 ? "\(streak)🔥 keep it" : "New today"
    }

    private func modeButton(title: String, detail: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: -2) {
                Text(title).font(Theme.heavy(18))
                Text(detail).font(Theme.heavy(11)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(StickerButtonStyle(fill: fill, text: Theme.ink, radius: 18, depth: 5, height: 52))
    }

    private var settings: some View {
        VStack(spacing: 8) {
            HStack {
                label("SPEED")
                Spacer()
                HStack(spacing: 6) {
                    ForEach(["easy", "normal", "fast"], id: \.self) { name in
                        seg(name.capitalized, on: app.save.speed == name) { app.setSpeed(name) }
                    }
                }
            }
            Rectangle().fill(Theme.ink.opacity(0.14)).frame(height: 3)
            HStack(spacing: 8) {
                label("WORDS")
                HStack(spacing: 5) {
                    seg("On", on: app.save.showWords) { app.setWords(true) }
                    seg("Off", on: !app.save.showWords) { app.setWords(false) }
                }
                Spacer(minLength: 4)
                label("CYCLE")
                HStack(spacing: 6) {
                    stepper("−") { app.setCycle(app.save.cycle - 1) }
                    Text("\(app.save.cycle)").font(Theme.heavy(20)).foregroundColor(Theme.ink).frame(minWidth: 16)
                    stepper("+") { app.setCycle(app.save.cycle + 1) }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .sticker(radius: 22, depth: 5)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(Theme.heavy(10)).kerning(1.8).foregroundColor(Theme.muted)
    }

    private func seg(_ text: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(Theme.heavy(14)).padding(.horizontal, 10).frame(height: 30)
        }
        .buttonStyle(ChipButtonStyle(fill: on ? Theme.teal : Theme.panel, text: on ? .white : Theme.ink, radius: 12, depth: 3))
    }

    private func stepper(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(Theme.heavy(19)).frame(width: 30, height: 28)
        }
        .buttonStyle(ChipButtonStyle(radius: 10, depth: 2))
    }

    private var partnerRow: some View {
        HStack(spacing: 10) {
            PartnerPortrait(partner: app.currentPartner)
                .id("thumb-" + app.currentPartner.id)
                .frame(width: 46, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.cream))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
            VStack(alignment: .leading, spacing: -3) {
                Text("PARTNER").font(Theme.heavy(10)).kerning(2).foregroundColor(Theme.muted)
                Text(app.currentPartner.name).font(Theme.heavy(18)).foregroundColor(Theme.ink)
            }
            Spacer()
            Button { app.go(.partners) } label: {
                Text("Change").font(Theme.heavy(15)).padding(.horizontal, 16).frame(height: 34)
            }
            .buttonStyle(ChipButtonStyle(radius: 17, depth: 3))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .sticker(radius: 20, depth: 5)
    }
}

struct HowToView: View {
    @EnvironmentObject var app: AppModel
    private let basics: [Move] = [.right, .left, .both]
    private let extras: [Move] = [.doubleRight, .crossLR, .hold]

    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 11) {
                Text("How to play").font(Theme.heavy(28)).foregroundColor(Theme.ink)
                Text("Your partner raises their palms. Tap in time, before the ring runs out.")
                    .font(Theme.bold(15)).foregroundColor(Theme.muted).fixedSize(horizontal: false, vertical: true)
                ForEach(basics, id: \.self) { row($0) }
                Text("IN THE LEVELS AND DAILY CHALLENGE").font(Theme.heavy(10)).kerning(1.6).foregroundColor(Theme.muted).padding(.top, 2)
                ForEach(extras, id: \.self) { row($0) }
                HStack(spacing: 12) {
                    Text("!").font(Theme.heavy(22)).foregroundColor(Theme.ink).frame(width: 74, height: 34)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.cream))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
                    Text("One mistake ends the round").font(Theme.heavy(15)).foregroundColor(Theme.ink)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sticker(radius: 26, depth: 6)
            Button { app.finishHowTo() } label: { Text("Got it").font(Theme.heavy(24)) }
                .buttonStyle(StickerButtonStyle(fill: Theme.coral, text: .white))
            Spacer(minLength: 0)
        }
    }

    private func row(_ move: Move) -> some View {
        HStack(spacing: 12) {
            MoveGlyph(move: move, dot: 12)
                .frame(width: 74, height: 34)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.cream))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
            VStack(alignment: .leading, spacing: -3) {
                Text(move.label).font(Theme.heavy(15)).foregroundColor(Theme.color(for: move.steps[0]) == Theme.gold ? Theme.ink : Theme.color(for: move.steps[0]))
                Text(move.hint).font(Theme.bold(14)).foregroundColor(Theme.ink)
            }
        }
    }
}
