import SwiftUI

@main
struct ZombieCampApp: App {
    @StateObject private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.camp)
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .onChange(of: scenePhase) { p in
                    if p != .active { model.pauseIfFighting(); model.camp.sleep(); if p == .background { Sound.sleep() } } else { Sound.wake(); model.updateMusic(); if model.atHome { model.camp.wake() } }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: GameModel
    @EnvironmentObject var camp: CampModel

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if model.atHome {
                if camp.shot == "home" {
                    HomeView()
                } else {
                    ZStack {
                        if camp.map { StageMap().transition(.opacity) } else { CampView().transition(.opacity) }
                        CampPanels()
                    }
                    .transition(.opacity)
                }
            } else {
                PlayView().transition(.opacity)
            }
            Color.black.opacity(model.curtain).ignoresSafeArea().allowsHitTesting(model.curtain > 0.5).accessibilityHidden(true)
        }
        .animation(.easeInOut(duration: 0.2), value: model.atHome)
        .animation(.easeInOut(duration: 0.2), value: camp.map)
    }
}
