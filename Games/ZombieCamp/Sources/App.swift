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
                    if p != .active { model.pauseIfFighting(); model.camp.sleep() } else { model.updateMusic(); if model.atHome { model.camp.wake() } }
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
                if camp.title {
                    HomeView().transition(.opacity)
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
        }
        .animation(.easeInOut(duration: 0.2), value: model.atHome)
        .animation(.easeInOut(duration: 0.2), value: camp.map)
        .animation(.easeInOut(duration: 0.3), value: camp.title)
    }
}
