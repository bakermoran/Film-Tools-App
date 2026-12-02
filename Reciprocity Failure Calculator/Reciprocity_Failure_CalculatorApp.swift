import SwiftUI

@main
struct Reciprocity_Failure_CalculatorApp: App {
    @State private var store = FilmStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                // Lets Siri match film names, including custom ones, in spoken phrases.
                .task(id: store.all.map(\.id)) { FilmToolsShortcuts.updateAppShortcutParameters() }
        }
    }
}

enum AppTab: String {
    case reciprocity, meter, flash
}

enum StorageKey {
    static let selectedTab = "selectedTab"
    static let selectedFilmID = "selectedFilmID"
    /// Also written by the Meter tab when it hands off a long exposure.
    static let meteredInput = "meteredInput"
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
        }
    }
}
