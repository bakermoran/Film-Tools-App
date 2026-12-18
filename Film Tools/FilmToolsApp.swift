import SwiftUI

@main
struct FilmToolsApp: App {
    @State private var store = FilmStore()
    @State private var devStore = DevStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(devStore)
                // Lets Siri match film names, including custom ones, in spoken phrases.
                .task(id: store.all.map(\.id)) { FilmToolsShortcuts.updateAppShortcutParameters() }
        }
    }
}

enum AppTab: String {
    case reciprocity, meter, flash, develop
}

enum StorageKey {
    static let selectedTab = "selectedTab"
    /// Picked from the film chip in every tab's toolbar.
    static let selectedFilmID = "selectedFilmID"
    /// The ISO the film is shot at, shared by every tab. Picking a film sets it to box speed.
    static let iso = "iso"
    /// Also written by the Meter tab when you leave it.
    static let meteredInput = "meteredInput"
    /// The Flash tab's sync speed, read by the Meter tab when it hands off a reading.
    static let flashSync = "flash.sync"
    /// The Flash tab's "From your meter" aperture. Also written by the Meter tab when you leave it.
    static let flashMetered = "flash.metered"
    /// Shared by the Meter and Reciprocity tabs.
    static let filters = "filters"
}

private struct RootView: View {
    @AppStorage(StorageKey.selectedTab) private var tab = AppTab.reciprocity

    var body: some View {
        TabView(selection: $tab) {
            Tab("Reciprocity", systemImage: "hourglass", value: .reciprocity) {
                ReciprocityView()
            }
            Tab("Meter", systemImage: "camera.metering.spot", value: .meter) {
                MeterView()
            }
            Tab("Flash", systemImage: "bolt", value: .flash) {
                FlashView()
            }
            Tab("Develop", systemImage: "drop", value: .develop) {
                DevelopView()
            }
        }
    }
}
