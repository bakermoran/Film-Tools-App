// Siri and Shortcuts: "Reciprocity for HP5+ in Film Tools", then the metered time.

import AppIntents
import Foundation

struct FilmEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Film"
    static let defaultQuery = FilmQuery()

    let id: String
    let name: String
    let iso: Int?

    init(_ film: Film) {
        id = film.id
        name = film.name
        iso = film.iso
    }

    var displayRepresentation: DisplayRepresentation {
        if let iso { return DisplayRepresentation(title: "\(name)", subtitle: "ISO \(iso)") }
        return DisplayRepresentation(title: "\(name)")
    }
}

struct FilmQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [FilmEntity] {
        let store = FilmStore()
        return identifiers.compactMap(store.film(id:)).map(FilmEntity.init)
    }

    func entities(matching string: String) async throws -> [FilmEntity] {
        FilmStore().grouped(matching: string).flatMap(\.films).map(FilmEntity.init)
    }

    func suggestedEntities() async throws -> [FilmEntity] {
        FilmStore().grouped().flatMap(\.films).map(FilmEntity.init)
    }
}

struct CorrectExposureIntent: AppIntent {
    static let title: LocalizedStringResource = "Correct for Reciprocity Failure"
    static let description = IntentDescription(
        "Works out how long to expose a film for, from the metered time. Returns the time in seconds.")

    @Parameter(title: "Film")
    var film: FilmEntity

    @Parameter(title: "Metered time", description: "Like 30, 1/2, 2m30s or 4:00.",
               requestValueDialog: "What's the metered time?")
    var metered: String

    @Parameter(title: "Filter stops", description: "Stops of ND or other filters, added before the correction.",
               default: 0)
    var filterStops: Double

    static var parameterSummary: some ParameterSummary {
        Summary("Correct \(\.$metered) for \(\.$film)") {
            \.$filterStops
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        guard let seconds = ExposureFormat.parse(metered) else {
            throw $metered.needsValueError("Couldn't read that time. Times can be written as 30, 1/2, 2m30s or 4:00.")
        }
        guard let film = FilmStore().film(id: film.id) else { throw IntentError.filmNotFound }

        let filters = FilterStack(extraThirds: Int((filterStops * 3).rounded()))
        let result = film.model.result(forMetered: filters.exposure(forMetered: seconds))
        let corrected = ExposureFormat.string(fromSeconds: result.corrected)
        let base = ExposureFormat.string(fromSeconds: result.metered)
        let extra = ExposureFormat.extraStops(result.extraStops)

        let dialog: IntentDialog
        if !result.needsCorrection {
            dialog = "\(film.name) needs no correction at \(corrected)."
        } else if film.isEstimate {
            dialog = "\(film.name) needs about \(corrected). That's \(extra) over \(base). There's no manufacturer data for this film."
        } else if result.isExtrapolated {
            dialog = "\(film.name) needs about \(corrected). That's \(extra) over \(base). The manufacturer's data doesn't go this long."
        } else {
            dialog = "\(film.name) needs \(corrected). That's \(extra) over \(base)."
        }
        let value = result.corrected >= 1 ? result.corrected.rounded() : result.corrected
        return .result(value: value, dialog: dialog)
    }
}

enum IntentError: Error, CustomLocalizedStringResourceConvertible {
    case filmNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .filmNotFound: "That film isn't in the app anymore."
        }
    }
}

struct FilmToolsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CorrectExposureIntent(),
            phrases: [
                "Reciprocity for \(\.$film) in \(.applicationName)",
                "Correct for reciprocity in \(.applicationName)",
                "\(.applicationName) reciprocity",
            ],
            shortTitle: "Reciprocity",
            systemImageName: "hourglass")
    }
}
