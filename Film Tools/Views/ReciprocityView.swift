import SwiftUI

struct ReciprocityView: View {
    @Environment(FilmStore.self) private var store
    @AppStorage(StorageKey.selectedFilmID) private var selectedFilmID = ""
    @AppStorage(StorageKey.meteredInput) private var meteredInput = ""
    @AppStorage(StorageKey.filters) private var filters = FilterStack()
    @State private var timerSeconds: TimerDuration?
    @State private var showingAbout = false
    @FocusState private var inputFocused: Bool

    private var film: Film? { store.selectedFilm(id: selectedFilmID) }
    private var metered: Double? { ExposureFormat.parse(meteredInput) }

    /// With a strong ND, the metered time is usually a fraction of a second.
    private var presets: [String] {
        (filters.isEmpty ? [] : ["1/250", "1/125", "1/60", "1/30", "1/15", "1/8", "1/4", "1/2"])
            + ["1", "2", "4", "8", "15", "30", "1m", "2m", "4m", "8m"]
    }

    var body: some View {
        NavigationStack {
            Form {
                if let error = store.loadError {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                }

                Section {
                    TextField("e.g. 30, 1/2, 2m30s, 4:00", text: $meteredInput)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .focused($inputFocused)
                        .submitLabel(.done)
                        .font(.title3.monospacedDigit())
                    PresetRow(presets: presets, text: $meteredInput) {
                        $0.hasSuffix("m") || $0.contains("/") ? $0 : $0 + "s"
                    }
                } header: {
                    Text("Metered exposure")
                        .foregroundStyle(Color.secondaryText)
                } footer: {
                    SectionNote {
                        if !meteredInput.isEmpty, metered == nil {
                            Text("Couldn't read that time. Times can be written as 30, 1/2, 2m30s or 4:00.")
                                .foregroundStyle(.red)
                        }
                    }
                }

                Section {
                    FiltersRow(filters: $filters)
                }

                if let film, let metered {
                    ResultSection(film: film, filters: filters,
                                  result: film.model.result(forMetered: filters.exposure(forMetered: metered))) {
                        inputFocused = false
                        timerSeconds = TimerDuration(seconds: $0)
                    }
                }

                if let film {
                    TitledSection("Quick reference") {
                        ReferenceTable(model: film.model)
                    }
                    FilmDetailsSection(film: film)
                }
            }
            .groundBackground()
            .navigationTitle("Reciprocity")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                FilmToolbarItem()
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAbout = true } label: {
                        Label("About", systemImage: "info.circle")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { inputFocused = false }
                }
            }
            .sheet(isPresented: $showingAbout) { AboutView() }
            .sheet(item: $timerSeconds) { duration in
                ExposureTimerView(duration: duration.seconds, filmName: film?.name ?? "")
            }
        }
    }
}

struct TimerDuration: Identifiable {
    let seconds: Double
    var id: Double { seconds }
}

private struct ResultSection: View {
    let film: Film
    let filters: FilterStack
    /// For the time through the filters.
    let result: ReciprocityResult
    let startTimer: (Double) -> Void

    var body: some View {
        TitledSection("Corrected exposure") {
            ResultText(ExposureFormat.string(fromSeconds: result.corrected), detail: detail)

            if !filters.isEmpty {
                LabeledContent("Through filters") {
                    Text("\(ExposureFormat.string(fromSeconds: result.metered)) (\(FilterStack.stopsLabel(filters.stops)))")
                        .monospacedDigit()
                }
            }

            if film.isEstimate, result.needsCorrection {
                WarningLabel("There's no manufacturer data for this film. These times are a best guess.")
            } else if result.isExtrapolated {
                WarningLabel("This time is past the manufacturer's data. It's an estimate.")
            }

            if result.corrected >= 1 {
                StartButton("Start \(ExposureFormat.clock(fromSeconds: result.corrected)) timer") {
                    startTimer(result.corrected.rounded())
                }
            }
        }
    }

    private var detail: LocalizedStringKey {
        if result.needsCorrection {
            return filters.isEmpty
                ? "\(ExposureFormat.extraStops(result.extraStops)) over the metered \(ExposureFormat.string(fromSeconds: result.metered))"
                : "\(ExposureFormat.extraStops(result.extraStops)) for reciprocity"
        }
        return "No correction needed below \(ExposureFormat.string(fromSeconds: film.model.correctionStartsAt))"
    }
}

private struct ReferenceTable: View {
    let model: ReciprocityModel
    private let times: [Double] = [1, 2, 4, 8, 15, 30, 60, 120, 240, 480]

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text("Metered").tableCell(.leading); Text("Corrected").tableCell(); Text("Extra").tableCell()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.secondaryText)
            ForEach(times, id: \.self) { t in
                let r = model.result(forMetered: t)
                TableDivider()
                GridRow {
                    Text(ExposureFormat.string(fromSeconds: t)).tableCell(.leading)
                    Text(ExposureFormat.string(fromSeconds: r.corrected))
                        .fontWeight(.semibold)
                        .foregroundStyle(r.isExtrapolated ? Color.caution : .primary)
                        .tableCell()
                    Text(r.needsCorrection ? ExposureFormat.extraStops(r.extraStops) : "—")
                        .foregroundStyle(Color.secondaryText)
                        .tableCell()
                }
                .font(.subheadline.monospacedDigit())
            }
        }
        .padding(.vertical, 4)
    }
}

private struct FilmDetailsSection: View {
    let film: Film

    var body: some View {
        TitledSection("About \(film.name)") {
            if film.isEstimate {
                WarningLabel("No manufacturer data for long exposures. These numbers are a best guess based on similar films.")
            }
            if let type = film.type {
                LabeledContent("Type", value: String(localized: type.label))
            }
            if let iso = film.iso {
                LabeledContent("ISO", value: "\(iso)")
            }
            switch film.model {
            case let .power(exponent, threshold):
                LabeledContent("Formula", value: "t^\(exponent.formatted())")
                LabeledContent("Applies above", value: ExposureFormat.string(fromSeconds: threshold))
            case let .table(points):
                LabeledContent("Data", value: String(localized: "\(points.count)-point table"))
                LabeledContent("Correction from", value: ExposureFormat.string(fromSeconds: points.first?.metered ?? 0))
            }
            if let notes = film.notes {
                Text(notes).font(.footnote).foregroundStyle(Color.secondaryText)
            }
            if let source = film.source {
                Link(destination: source) {
                    Label(film.isEstimate ? "Film data sheet" : "Manufacturer data sheet", systemImage: "doc.text")
                }
            }
        }
    }
}

#Preview {
    ReciprocityView()
        .environment(FilmStore())
}
