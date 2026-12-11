import SwiftUI

@main
struct KnowItAllApp: App {
    @State private var model: AppModel

    init() {
        let model = AppModel()
        DebugLaunch.seedIfAsked(model)
        DebugLaunch.paletteDemoIfAsked(model)
        // debug screenshot launches only; a no-op otherwise
        _model = State(initialValue: model)
        // Debug macOS CI only: runs even if no window ever appears, and logs what it finds.
        DebugLaunch.snapshotIfAsked {
            AnyView(RootView().environment(model).tint(Theme.teal).typeCap())
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.teal)
                .typeCap()
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 820)
        #endif
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    /// Starts on Path, unless a debug screenshot launch asks for another tab.
    @State private var tab = DebugLaunch.initialTab

    var body: some View {
        Group {
            if model.territories.isEmpty {
                ContentUnavailableView("Lessons missing", systemImage: "exclamationmark.triangle",
                                       description: Text("The lesson file didn't load. Check that grid.json is in the app target."))
            } else {
                TabView(selection: $tab) {
                    PathView()
                        .tabItem { Label("Path", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill") }
                        .tag(0)
                    MapView()
                        .tabItem { Label("Map", systemImage: "map.fill") }
                        .tag(1)
                    ProfileView()
                        .tabItem { Label("Field Book", systemImage: "book.closed.fill") }
                        .tag(2)
                }
            }
        }
        .task { model.syncSoon() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.rollDayIfNeeded(); model.syncSoon() }
        }
    }
}
