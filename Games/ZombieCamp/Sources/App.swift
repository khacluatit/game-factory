import SwiftUI

@main
struct ZombieCampApp: App {
    @StateObject private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .onChange(of: scenePhase) { p in
                    if p != .active { model.pauseIfFighting() } else { model.updateMusic() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: GameModel

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if model.atHome {
                HomeView().transition(.opacity)
            } else {
                PlayView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.atHome)
    }
}
