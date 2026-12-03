import SwiftUI

struct LevelsView: View {
    @EnvironmentObject var app: AppModel
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(spacing: 12) {
            ScreenHeader(title: "Levels", subtitle: "\(app.save.totalLevelStars) OF \(levels.count * 3) STARS", back: { app.go(.title) }) {
                CoinPill(coins: app.save.coins)
            }
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(levels, id: \.number) { level in
                        card(level)
                    }
                }
                .padding(.bottom, 12)
                .padding(.top, 2)
            }
        }
    }

    private func card(_ level: Level) -> some View {
        let open = app.save.isLevelOpen(level.number)
        let stars = app.save.stars(level: level.number)
        return Button { app.startLevel(level) } label: {
            VStack(spacing: 5) {
                HStack {
                    Text("\(level.number)").font(Theme.heavy(22)).foregroundColor(open ? Theme.ink : Theme.muted)
                    Spacer()
                    if open {
                        HStack(spacing: 1) {
                            ForEach(0..<3, id: \.self) { i in StarIcon(lit: i < stars, size: 18) }
                        }
                    } else {
                        Text("LOCKED").font(Theme.heavy(10)).kerning(1.5).foregroundColor(Theme.muted)
                    }
                }
                Text(level.name).font(Theme.heavy(16)).foregroundColor(open ? Theme.ink : Theme.muted)
                    .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    if let fresh = level.newMoves.first, open {
                        Text("NEW").font(Theme.heavy(9)).foregroundColor(.white).padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Capsule().fill(Theme.coral))
                        MoveGlyph(move: fresh, dot: 8)
                    } else {
                        Text(open ? "Clap \(level.goal) to pass" : "Pass level \(level.number - 1) first")
                            .font(Theme.bold(12)).foregroundColor(Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                }
                .frame(height: 18)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(StickerBackground(fill: open ? (stars == 3 ? Theme.gold.opacity(0.45) : Theme.panel) : Theme.creamDeep,
                                          radius: 20, depth: 5, dashed: !open,
                                          outline: open ? Theme.ink : Theme.ink.opacity(0.35)))
            .padding(.bottom, 5)
        }
        .buttonStyle(.plain)
        .disabled(!open)
    }
}

struct DailyView: View {
    @EnvironmentObject var app: AppModel

    var body: some View {
        let day = app.today
        let challenge = dailyChallenge(day: day)
        let done = app.save.dailyDone(today: day)
        let streak = app.save.currentStreak(today: day)
        return VStack(spacing: 12) {
            ScreenHeader(title: "Daily challenge", subtitle: Self.dateText, back: { app.go(.title) }) {
                CoinPill(coins: app.save.coins)
            }
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    stat(value: "\(streak)", label: "DAY STREAK", tint: Theme.coral)
                    stat(value: "\(app.save.dailyBestStreak)", label: "BEST STREAK", tint: Theme.ink)
                    stat(value: "♪\(Rewards.dailyCoins(streak: done ? streak : streak + 1))", label: done ? "EARNED" : "REWARD", tint: Theme.teal)
                }
                Rectangle().fill(Theme.ink.opacity(0.14)).frame(height: 3)
                Text("TODAY'S PATTERN").font(Theme.heavy(11)).kerning(2).foregroundColor(Theme.muted)
                VStack(spacing: 7) {
                    ForEach(Array(challenge.pattern.enumerated()), id: \.offset) { i, move in
                        HStack(spacing: 10) {
                            Text("\(i + 1)").font(Theme.heavy(13)).foregroundColor(Theme.muted).frame(width: 16)
                            MoveGlyph(move: move, dot: 11).frame(width: 66, alignment: .leading)
                            Text(move.label).font(Theme.heavy(15)).foregroundColor(Theme.ink)
                            Spacer()
                        }
                    }
                }
                Text("Clap \(challenge.goal) in a row to win. The pattern repeats.")
                    .font(Theme.bold(14)).foregroundColor(Theme.muted).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .sticker(radius: 26, depth: 6)

            if done {
                Text("Done for today. Come back tomorrow to keep your streak.")
                    .font(Theme.heavy(14)).foregroundColor(Theme.ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button { app.startDaily() } label: { Text(done ? "Play again for fun" : "Start").font(Theme.heavy(24)) }
                .buttonStyle(StickerButtonStyle(fill: done ? Theme.panel : Theme.coral, text: done ? Theme.ink : .white))
            Spacer(minLength: 0)
        }
    }

    private func stat(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: -2) {
            Text(value).font(Theme.heavy(26)).foregroundColor(tint)
            Text(label).font(Theme.heavy(9)).kerning(1.2).foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private static var dateText: String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f.string(from: Date()).uppercased()
    }
}

struct PartnersView: View {
    @EnvironmentObject var app: AppModel
    @State private var shortOf: String? = nil
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let unlocked = partners.filter { app.save.isUnlocked($0) }.count
        return VStack(spacing: 12) {
            ScreenHeader(title: "Pick a partner", subtitle: "\(unlocked) OF \(partners.count) UNLOCKED", back: { app.go(.title) }) {
                CoinPill(coins: app.save.coins)
            }
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(partners, id: \.id) { p in card(p) }
                }
                .padding(.top, 2)
                .padding(.bottom, 12)
            }
            Button { app.go(.title) } label: { Text("Clap with \(app.currentPartner.name)").font(Theme.heavy(22)) }
                .buttonStyle(StickerButtonStyle(fill: Theme.coral, text: .white))
        }
    }

    private func card(_ p: Partner) -> some View {
        let open = app.save.isUnlocked(p)
        let selected = open && app.currentPartner.id == p.id
        return VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                PartnerPortrait(partner: p)
                    .frame(height: 96)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(open ? Theme.cream : Theme.creamDeep))
                    .opacity(open ? 1 : 0.45)
                if selected {
                    Text("✓").font(Theme.heavy(15)).foregroundColor(Theme.ink).frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.panel)).overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                        .padding(5)
                }
            }
            Text(p.name).font(Theme.heavy(17)).foregroundColor(Theme.ink)
            Text(open ? p.trait : "Reach \(p.unlockScore) claps, or")
                .font(Theme.bold(12)).foregroundColor(selected ? Theme.ink.opacity(0.7) : Theme.muted)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                .frame(height: 30)
            if open {
                Button { app.choose(p) } label: {
                    Text(selected ? "Chosen" : "Choose").font(Theme.heavy(14)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(ChipButtonStyle(fill: selected ? Theme.cream : Theme.panel, radius: 15, depth: 3))
                .disabled(selected)
            } else {
                Button {
                    if !app.buy(p) {
                        shortOf = p.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { if shortOf == p.id { shortOf = nil } }
                    }
                } label: {
                    Text(shortOf == p.id ? "Need ♪\(p.price - app.save.coins) more" : "Unlock ♪\(p.price)")
                        .font(Theme.heavy(14)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(ChipButtonStyle(fill: Theme.gold, radius: 15, depth: 3))
            }
        }
        .padding(9)
        .background(StickerBackground(fill: selected ? Theme.teal : Theme.panel, radius: 22, depth: 5))
        .padding(.bottom, 5)
    }
}

struct ShopView: View {
    @EnvironmentObject var app: AppModel
    @State private var shortOf: String? = nil

    var body: some View {
        VStack(spacing: 12) {
            ScreenHeader(title: "Shop", subtitle: "SPEND YOUR NOTES", back: { app.go(.title) }) {
                CoinPill(coins: app.save.coins)
            }
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    section("CLAP BURSTS")
                    ForEach(shopItems.filter { $0.kind == .burst }, id: \.id) { row($0) }
                    section("BACKGROUNDS").padding(.top, 6)
                    ForEach(shopItems.filter { $0.kind == .theme }, id: \.id) { row($0) }
                    Text("Earn notes by clapping, clearing levels and winning the daily challenge. Partners can be unlocked with notes too, from the partner screen.")
                        .font(Theme.bold(13)).foregroundColor(Theme.muted).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
                .padding(.top, 2)
                .padding(.bottom, 12)
            }
        }
    }

    private func section(_ text: String) -> some View {
        Text(text).font(Theme.heavy(11)).kerning(2).foregroundColor(Theme.muted)
    }

    private func row(_ item: ShopItem) -> some View {
        let owned = app.save.owns(item)
        let inUse = item.kind == .burst ? app.save.burst == item.id : app.save.theme == item.id
        return HStack(spacing: 12) {
            swatch(item)
            VStack(alignment: .leading, spacing: -3) {
                Text(item.name).font(Theme.heavy(17)).foregroundColor(Theme.ink)
                Text(item.blurb).font(Theme.bold(13)).foregroundColor(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Button {
                if !app.buyOrUse(item) {
                    shortOf = item.id
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { if shortOf == item.id { shortOf = nil } }
                }
            } label: {
                Text(inUse ? "In use" : (owned ? "Use" : (shortOf == item.id ? "♪\(item.price - app.save.coins) short" : "♪\(item.price)")))
                    .font(Theme.heavy(14)).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 82, height: 32)
            }
            .buttonStyle(ChipButtonStyle(fill: inUse ? Theme.teal : (owned ? Theme.panel : Theme.gold), text: inUse ? .white : Theme.ink, radius: 16, depth: 3))
            .disabled(inUse)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .sticker(radius: 20, depth: 5)
    }

    @ViewBuilder
    private func swatch(_ item: ShopItem) -> some View {
        let box = RoundedRectangle(cornerRadius: 12, style: .continuous)
        switch item.id {
        case "theme.night":
            box.fill(LinearGradient(colors: [Color(hex: "241A40"), Color(hex: "4A3A7A")], startPoint: .top, endPoint: .bottom))
                .overlay(Text("✦").font(.system(size: 14)).foregroundColor(Color(hex: "FFE9A8")))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "theme.candy":
            box.fill(LinearGradient(colors: [Color(hex: "FFC2D6"), Color(hex: "FFE9F0")], startPoint: .top, endPoint: .bottom))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "theme.ocean":
            box.fill(LinearGradient(colors: [Color(hex: "8FD8F2"), Color(hex: "DDF6F4")], startPoint: .top, endPoint: .bottom))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "theme.sunny":
            box.fill(LinearGradient(colors: [Theme.creamDeep, Color(hex: "FFF6E0")], startPoint: .top, endPoint: .bottom))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "burst.hearts":
            box.fill(Theme.cream).overlay(Text("♥").font(.system(size: 22, weight: .heavy)).foregroundColor(Theme.coral))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "burst.confetti":
            box.fill(Theme.cream)
                .overlay(HStack(spacing: 3) {
                    Capsule().fill(Theme.coral).frame(width: 7, height: 4).rotationEffect(.degrees(30))
                    Capsule().fill(Theme.teal).frame(width: 7, height: 4).rotationEffect(.degrees(-40))
                    Capsule().fill(Theme.gold).frame(width: 7, height: 4).rotationEffect(.degrees(70))
                })
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        case "burst.bolt":
            box.fill(Theme.cream).overlay(Text("⚡︎").font(.system(size: 22, weight: .heavy)).foregroundColor(Theme.gold))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        default:
            box.fill(Theme.cream).overlay(StarIcon(lit: true, size: 26))
                .overlay(box.strokeBorder(Theme.ink, lineWidth: 3)).frame(width: 44, height: 44)
        }
    }
}
