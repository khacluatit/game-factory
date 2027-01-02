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
                    if p != .active { model.pauseIfFighting(); model.raid?.hold(); model.siege?.hold(); model.town?.hold(); model.camp.sleep(); if p == .background { Sound.sleep() } } else { Sound.wake(); model.siege?.wake(); model.updateMusic(); if model.atHome, model.raid == nil, model.siege == nil, model.town == nil { model.camp.wake() }; model.town?.resume() }
                }
        }
    }
}

/// Giữ màn hình sáng khi đang đánh hoặc đang dạo phố. Trong trại, lúc tạm dừng và ở màn kết quả thì máy tự tắt màn hình như thường.
private struct StayAwake: ViewModifier {
    let on: Bool
    @State private var id = UUID()
    @MainActor private static var holders: Set<UUID> = []
    @MainActor private func set(_ v: Bool) {
        if v { Self.holders.insert(id) } else { Self.holders.remove(id) }
        UIApplication.shared.isIdleTimerDisabled = !Self.holders.isEmpty
    }
    func body(content: Content) -> some View {
        content.onAppear { set(on) }.onChange(of: on) { set($0) }.onDisappear { set(false) }
    }
}
extension View { func stayAwake(_ on: Bool) -> some View { modifier(StayAwake(on: on)) } }

struct RootView: View {
    @EnvironmentObject var model: GameModel
    @EnvironmentObject var camp: CampModel
    /// Đổi ngôn ngữ thì dựng lại toàn bộ chữ.
    @AppStorage(Lang.key) private var lang = ""

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let t = model.town {
                TownView(town: t).transition(.opacity)
            } else if let s = model.siege {
                SiegeView(siege: s).transition(.opacity)
            } else if let r = model.raid {
                RaidView(raid: r).transition(.opacity)
            } else if model.atHome {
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
            if CampModel.demo { FrameMeter() }
            Color.black.opacity(model.curtain).ignoresSafeArea().allowsHitTesting(model.curtain > 0.5).accessibilityHidden(true)
        }
        .animation(.easeInOut(duration: 0.2), value: model.atHome)
        .animation(.easeInOut(duration: 0.2), value: model.raid == nil)
        .animation(.easeInOut(duration: 0.2), value: model.siege == nil)
        .animation(.easeInOut(duration: 0.2), value: model.town == nil)
        .animation(.easeInOut(duration: 0.2), value: camp.map)
        .id(lang)
    }
}

/// Chỉ hiện khi chạy -demo 1: số khung hình mỗi giây và khung chậm nhất.
struct FrameMeter: View {
    final class Clock: ObservableObject {
        @Published var text = ""
        private var link: CADisplayLink?, last = 0.0, start = 0.0, n = 0, worst = 0.0, main = UInt64(0), all = UInt64(0)
        init() { link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common) }
        @objc private func tick(_ l: CADisplayLink) {
            if last > 0 { worst = max(worst, l.timestamp - last) } else { start = l.timestamp }
            last = l.timestamp
            n += 1
            guard last - start > 1 else { return }
            // Thời gian CPU thật: khung chậm mà CPU thấp là do máy ảo, không phải do game
            let m = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID), a = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID), d = (last - start) * 1e7
            text = "\(Int(Double(n) / (last - start))) fps, \(Int(worst * 1000)) ms, main \(Int(Double(m - main) / d))% app \(Int(Double(a - all) / d))%"
            start = last; n = 0; worst = 0; main = m; all = a
        }
    }
    @StateObject private var clock = Clock()
    /// Bản gọn ở góc dưới, dùng khi thử hình 3D.
    var low = false
    var body: some View {
        Text(low ? String(clock.text.prefix { $0 != "," }) : clock.text).font(.system(size: 13, weight: .bold)).padding(4).background(Color.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: low ? .bottomLeading : .topLeading).padding(4).allowsHitTesting(false)
    }
}
