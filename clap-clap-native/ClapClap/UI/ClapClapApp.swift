import SwiftUI

@main
struct ClapClapApp: App {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.light)
                .statusBarHidden(app.screen == .game)
                .onChange(of: phase) { newPhase in
                    // A call, a notification or switching apps pauses the round instead of losing it.
                    if newPhase != .active, app.screen == .game { app.session?.pause() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppModel

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            switch app.screen {
            case .title: menu { TitleView() }
            case .howTo: menu { HowToView() }
            case .levels: menu { LevelsView() }
            case .daily: menu { DailyView() }
            case .partners: menu { PartnersView() }
            case .shop: menu { ShopView() }
            case .results: menu { ResultsView() }
            case .game:
                if let session = app.session {
                    GameView(session: session).id(ObjectIdentifier(session))
                } else {
                    menu { TitleView() }
                }
            }
        }
    }

    private var background: some View {
        LinearGradient(colors: [Color(hex: "FFF6DC"), Theme.cream, Theme.creamDeep], startPoint: .top, endPoint: .bottom)
    }

    /// Menus keep a phone-width column so they look right on an iPad too.
    private func menu<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: 460)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 10)
            .transition(.opacity)
    }
}
