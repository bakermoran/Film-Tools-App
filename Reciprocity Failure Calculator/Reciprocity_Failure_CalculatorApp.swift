import SwiftUI

@main
struct Reciprocity_Failure_CalculatorApp: App {
    @State private var store = FilmStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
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
