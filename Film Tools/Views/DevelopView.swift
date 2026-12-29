import SwiftUI

enum DevelopMode: String, CaseIterable, Identifiable {
    case bw, color
    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .bw: "Black & White"
        case .color: "Color"
        }
    }
}

struct TimerRun: Identifiable {
    let id = UUID()
    let title: String
    let steps: [TimerStep]
}

struct DevelopView: View {
    @Environment(DevStore.self) private var store
    @AppStorage("develop.mode") private var mode = DevelopMode.bw
    @AppStorage("develop.tempUnit") private var tempUnit = TempUnit.preferred
    @State private var run: TimerRun?
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            Form {
                if let error = store.loadError {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                }

                Picker("Process", selection: $mode) {
                    ForEach(DevelopMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                switch mode {
                case .bw: BlackAndWhiteSections(tempUnit: tempUnit, saveError: $saveError) { run = $0 }
                case .color: ColorSections(tempUnit: tempUnit) { run = $0 }
                }
            }
            .groundBackground()
            .navigationTitle("Develop")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                // iOS 26 puts each toolbar item on a glass capsule, and the segmented
                // control draws its own, so hide the toolbar's to avoid a double bubble.
                if #available(iOS 26, *) {
                    ToolbarItem(placement: .topBarTrailing) { unitPicker }
                        .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .topBarTrailing) { unitPicker }
                }
            }
            .alert("Couldn't delete", isPresented: $saveError.isPresent) {
                Button("OK") {}
            } message: {
                Text(saveError ?? "")
            }
            .fullScreenCover(item: $run) { run in
                DevTimerView(title: run.title, steps: run.steps, tempUnit: tempUnit)
            }
        }
    }

    private var unitPicker: some View {
        Picker("Temperature unit", selection: $tempUnit) {
            ForEach(TempUnit.allCases) { Text($0.symbol).tag($0) }
        }
        .pickerStyle(.segmented)
        // Room for the selection pill; .fixedSize() squeezes each segment to its label.
        .frame(width: 112)
    }
}

// MARK: - Black and white

private struct BlackAndWhiteSections: View {
    let tempUnit: TempUnit
    @Binding var saveError: String?
    let startRun: (TimerRun) -> Void

    @Environment(DevStore.self) private var store
    @AppStorage(StorageKey.selectedFilmID) private var sharedFilmID = ""
    @AppStorage("develop.film") private var filmID = ""
    @AppStorage("develop.developer") private var developerID = ""
    @AppStorage("develop.dilution") private var dilutionChoice = ""
    @AppStorage("develop.ei") private var ei = 400
    @AppStorage("develop.tempC") private var tempC = 20.0
    @AppStorage("develop.adjustments") private var adjustments = KeyedInts()
    @AppStorage("develop.postSteps") private var postSteps = PostDevSteps.standard
    @State private var showingFilms = false
    @FocusState private var eiFocused: Bool
    /// What's typed in the EI field. Kept apart from `ei` so the field can be cleared mid-edit.
    @State private var eiText = ""

    /// The Develop tab keeps its own film, starting from the one picked in the other tabs.
    private var film: DevFilm? {
        store.film(id: filmID) ?? store.film(id: sharedFilmID)
            ?? store.films.min { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var developers: [Developer] { film.map { store.developers(forFilm: $0.id) } ?? [] }

    /// The saved developer if this film has data for it, else the film maker's own, else the first.
    private var developer: Developer? {
        developers.first { $0.id == developerID }
            ?? developers.first { $0.brand == film?.brand }
            ?? developers.first
    }

    private var dilutions: [String] {
        guard let film, let developer else { return [] }
        return store.dilutions(film: film.id, developer: developer.id)
    }

    private var dilution: String? { dilutions.contains(dilutionChoice) ? dilutionChoice : dilutions.first }

    private var combo: (film: DevFilm, developer: Developer, dilution: String)? {
        guard let film, let developer, let dilution else { return nil }
        return (film, developer, dilution)
    }

    var body: some View {
        Section {
            Button { showingFilms = true } label: {
                LabeledContent("Film") {
                    Text(film?.name ?? String(localized: "Choose")).foregroundStyle(.tint)
                }
            }
            .foregroundStyle(.primary)
            // On the button: a sheet on a Section goes to each of its rows, and then none of them open it.
            .sheet(isPresented: $showingFilms) {
                NavigationStack {
                    DevFilmPickerView(selectedID: film?.id ?? "") { picked in
                        filmID = picked.id
                        ei = picked.iso
                    }
                }
            }
            if !developers.isEmpty {
                Picker("Developer", selection: Binding(get: { developer?.id ?? "" }, set: { developerID = $0 })) {
                    ForEach(developers) { Text($0.fullName).tag($0.id) }
                }
                .tint(.accentColor)
            }
            if dilutions.count > 1 {
                Picker("Dilution", selection: Binding(get: { dilution ?? "" }, set: { dilutionChoice = $0 })) {
                    ForEach(dilutions, id: \.self) { Text(dilutionLabel($0)).tag($0) }
                }
                .tint(.accentColor)
            } else if let dilution {
                LabeledContent("Dilution", value: dilutionLabel(dilution))
            }
        }

        if let combo {
            eiSection(combo)
            TemperatureSection(tempC: $tempC, unit: tempUnit)
            resultSection(combo)
            aboutSection(combo)
        }

        Section {
            NavigationLink {
                PostStepsEditor(steps: $postSteps)
            } label: {
                LabeledContent("After the developer") {
                    Text(postSteps.steps.map(\.name).formatted(.list(type: .and, width: .narrow)))
                        .lineLimit(1)
                }
            }
            addRecipeButton
        } footer: {
            SectionNote {
                Text("Stop, fix, wash and the other steps depend on your chemistry more than the film. They're set once here for every film.")
            }
        }
    }

    private var addRecipeButton: some View {
        AddRecipeButton(prefill: combo.map { .init(film: $0.film, developerID: $0.developer.id, dilution: $0.dilution) },
                        ei: ei, tempC: tempC, tempUnit: tempUnit) { saved in
            filmID = saved.filmID
            developerID = saved.developer
            dilutionChoice = saved.dilution
        }
    }

    private func dilutionLabel(_ d: String) -> String {
        d == "stock" ? String(localized: "Stock") : d
    }

    // MARK: EI

    private func eiSection(_ combo: (film: DevFilm, developer: Developer, dilution: String)) -> some View {
        let published = store.publishedEIs(film: combo.film.id, developer: combo.developer.id, dilution: combo.dilution)
        return Section {
            HStack {
                Text("EI")
                TextField(String(combo.film.iso), text: $eiText)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .focused($eiFocused)
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.tint)
                Text(ei > 0 ? DevFormat.eiStops(ei: ei, iso: combo.film.iso) : "")
                    .foregroundStyle(Color.secondaryText)
                    .fixedSize()
            }
            .contentShape(Rectangle())
            .onTapGesture { eiFocused = true }
            .onAppear { eiText = String(ei) }
            // Update the time as each digit is typed, not only when the field loses focus.
            .onChange(of: eiText) { if let typed = Int(eiText), typed > 0, typed != ei { ei = typed } }
            // Picking a film or a published EI sets `ei` from outside the field.
            .onChange(of: ei) { if Int(eiText) != ei { eiText = String(ei) } }
            .onChange(of: eiFocused) { if !eiFocused { eiText = String(ei) } }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { eiFocused = false }
                }
            }
            if published.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(published, id: \.self) { value in
                            Button(String(value)) { ei = value; eiFocused = false }
                                .buttonStyle(.bordered)
                                .tint(ei == value ? .accentColor : .secondaryText)
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
        } header: {
            Text("Exposure index")
                .foregroundStyle(Color.secondaryText)
        } footer: {
            SectionNote {
                if published.count > 1 {
                    Text("Box speed is \(combo.film.iso). A higher EI is a push and a lower EI is a pull. The buttons are the data sheet's EIs.")
                } else {
                    Text("Box speed is \(combo.film.iso). A higher EI is a push and a lower EI is a pull.")
                }
            }
        }
    }

    // MARK: Result

    @ViewBuilder
    private func resultSection(_ combo: (film: DevFilm, developer: Developer, dilution: String)) -> some View {
        let outcome = ei > 0
            ? store.result(film: combo.film.id, developer: combo.developer.id, dilution: combo.dilution, ei: ei, tempC: tempC)
            : .failure(.noDataForEI(published: []))
        TitledSection("Development time") {
            switch outcome {
            case let .success(result):
                let percent = adjustments[result.recipe.comboID]
                let minutes = Develop.adjusted(result.minutes, percent: percent)
                ResultText(DevFormat.minutes(minutes),
                           detail: "\(combo.developer.name) \(dilutionLabel(combo.dilution)) · EI \(ei) · \(DevFormat.temperature(tempC, unit: tempUnit))")
                flags(result, minutes: minutes)
                Stepper(value: $adjustments[result.recipe.comboID], in: -50...50, step: 5) {
                    LabeledContent("My adjustment", value: percent == 0 ? String(localized: "None") : "\(percent > 0 ? "+" : "")\(percent)%")
                }
                if let pattern = store.agitation(for: result.recipe) {
                    Label(pattern.label.devDataLocalized, systemImage: "arrow.triangle.2.circlepath")
                        .font(.footnote)
                }
                StartButton("Start \(DevFormat.minutes(minutes)) develop") {
                    startRun(TimerRun(title: "\(combo.film.stock) · \(combo.developer.name) \(combo.dilution)",
                                      steps: steps(developerMinutes: minutes, recipe: result.recipe)))
                }
            case let .failure(reason):
                unavailable(reason)
            }
        }
    }

    @ViewBuilder
    private func flags(_ result: DevResult, minutes: Double) -> some View {
        switch result.eiMatch {
        case .published: EmptyView()
        case .interpolated:
            InfoLabel("This time is interpolated between two published EIs.")
        case .estimate:
            WarningLabel("This EI is past the data sheet's range. The time is an estimate.")
        }
        switch result.tempMatch {
        case .published: EmptyView()
        case .interpolated:
            InfoLabel("Interpolated between the data sheet's temperatures.")
        case let .compensated(from):
            InfoLabel("Adjusted from \(DevFormat.temperature(from, unit: tempUnit)) with the time/temperature chart.")
        }
        if result.eiMatch == .published, result.tempMatch == .published,
           let max = result.recipe.times.first(where: { $0.ei == ei })?.minutesMax {
            InfoLabel("The data sheet gives \(DevFormat.minutes(result.recipe.times.first { $0.ei == ei }!.minutes))–\(DevFormat.minutes(max)). This uses the shorter time for lower contrast.")
        }
        if result.recipe.isCommunity {
            WarningLabel("This recipe comes from the community.")
        }
        if result.recipe.isCustom {
            InfoLabel("Your recipe.")
        }
        if minutes < 5 {
            InfoLabel("Times under 5 minutes can develop unevenly. A more dilute developer or a lower temperature gives more margin.")
        }
    }

    @ViewBuilder
    private func unavailable(_ reason: DevUnavailable) -> some View {
        switch reason {
        case .noData:
            Text("No data for this combination.").foregroundStyle(Color.secondaryText)
        case let .noDataForEI(published):
            VStack(alignment: .leading, spacing: 6) {
                Text("No published data for EI \(ei)").font(.headline)
                if !published.isEmpty {
                    Text("The data sheet covers EI \(published.map(String.init).formatted(.list(type: .and))). Times are only estimated up to 1 stop past those.")
                        .foregroundStyle(Color.secondaryText)
                }
            }
            addRecipeButton
        case let .temperatureOutOfRange(minC, maxC):
            VStack(alignment: .leading, spacing: 6) {
                Text("Outside the published temperatures").font(.headline)
                Text(minC == maxC
                     ? "This developer only has times for \(DevFormat.temperature(minC, unit: tempUnit))."
                     : "The temperature has to be from \(DevFormat.temperature(minC, unit: tempUnit)) to \(DevFormat.temperature(maxC, unit: tempUnit)).")
                    .foregroundStyle(Color.secondaryText)
            }
        }
    }

    private func steps(developerMinutes: Double, recipe: DevRecipe) -> [TimerStep] {
        [TimerStep(name: String(localized: "Developer"), seconds: (developerMinutes * 60).rounded(),
                   tempC: tempC, agitation: store.agitation(for: recipe))]
            + postSteps.steps.map { TimerStep(name: $0.name, seconds: $0.seconds) }
    }

    // MARK: About

    private func aboutSection(_ combo: (film: DevFilm, developer: Developer, dilution: String)) -> some View {
        let rows = store.rows(film: combo.film.id, developer: combo.developer.id, dilution: combo.dilution)
            .sorted { $0.tempC < $1.tempC }
        let curve = store.curve(for: rows)
        return TitledSection("Data") {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(DevFormat.temperature(row.tempC, unit: tempUnit)).font(.caption.weight(.semibold)).foregroundStyle(Color.secondaryText)
                    Text(row.times.sorted { $0.ei < $1.ei }.map { time in
                        let minutes = DevFormat.minutes(time.minutes) + (time.minutesMax.map { "–" + DevFormat.minutes($0) } ?? "")
                        return String(localized: "EI \(time.ei): \(minutes)")
                    }
                    .joined(separator: "   "))
                        .font(.subheadline.monospacedDigit())
                    if let notes = row.notes {
                        Text(notes.devDataLocalized).font(.footnote).foregroundStyle(Color.secondaryText)
                    }
                    if let source = row.source {
                        Link(destination: source) {
                            Label(row.page.map { String(localized: "Data sheet, \($0.devDataLocalized)") } ?? String(localized: "Data sheet"),
                                  systemImage: "doc.text")
                                .font(.footnote)
                        }
                    }
                }
                .swipeActions {
                    if row.isCustom {
                        Button("Delete", role: .destructive) { delete(row) }
                    }
                }
            }
            if let curve {
                LabeledContent("Temperature range",
                               value: "\(DevFormat.temperature(curve.minC, unit: tempUnit)) – \(DevFormat.temperature(curve.maxC, unit: tempUnit))")
            }
            if let notes = combo.developer.notes {
                Text(notes.devDataLocalized).font(.footnote).foregroundStyle(Color.secondaryText)
            }
        }
    }

    private func delete(_ row: DevRecipe) {
        do { try store.deleteCustomRecipe(id: row.id) } catch { saveError = error.localizedDescription }
    }
}

struct TemperatureSection: View {
    @Binding var tempC: Double
    let unit: TempUnit

    var body: some View {
        TitledSection("Temperature") {
            Stepper {
                Text(DevFormat.temperature(tempC, unit: unit)).font(.body.monospacedDigit())
            } onIncrement: {
                step(by: 1)
            } onDecrement: {
                step(by: -1)
            }
        }
    }

    /// Half a degree in Celsius, a whole degree in Fahrenheit, snapping to the grid.
    private func step(by direction: Double) {
        let increment = unit == .celsius ? 0.5 : 1
        let value = unit.value(fromCelsius: tempC)
        let snapped = ((value / increment).rounded() + direction) * increment
        tempC = min(40, max(10, unit.celsius(from: snapped)))
    }
}

struct InfoLabel: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(Color.secondaryText)
    }
}

// MARK: - Color

private struct ColorSections: View {
    let tempUnit: TempUnit
    let startRun: (TimerRun) -> Void

    @Environment(DevStore.self) private var store
    @AppStorage("develop.process") private var processID = ""
    @AppStorage("develop.push") private var pushStops = 0
    @AppStorage("develop.rolls") private var rolls = KeyedInts()

    private var process: ColorProcess? { store.process(id: processID) ?? store.processes.first }

    var body: some View {
        if store.processes.isEmpty {
            Section { Text("No color processes in the database.").foregroundStyle(Color.secondaryText) }
        } else if let process {
            Section {
                Picker("Process", selection: Binding(get: { process.id }, set: { processID = $0; pushStops = 0 })) {
                    ForEach(DevProcess.allCases.filter { $0 != .bw }) { kind in
                        let items = store.processes.filter { $0.process == kind }
                        if !items.isEmpty {
                            Section(String(localized: kind.label)) {
                                ForEach(items) { Text($0.fullName).tag($0.id) }
                            }
                        }
                    }
                }
                .tint(.accentColor)
                if process.pushChoices.count > 1 {
                    Picker("Push / pull", selection: Binding(
                        get: { process.pushChoices.contains(pushStops) ? pushStops : 0 },
                        set: { pushStops = $0 })) {
                        ForEach(process.pushChoices, id: \.self) { Text(DevFormat.stops($0)).tag($0) }
                    }
                    .tint(.accentColor)
                }
                if let reuse = process.reuse {
                    Stepper(value: $rolls[process.id], in: 0...max(0, (reuse.maxRolls ?? 99))) {
                        LabeledContent("Rolls already developed", value: "\(rolls[process.id])")
                    }
                    if rolls[process.id] > 0 {
                        Button("New chemistry", systemImage: "arrow.counterclockwise") { rolls[process.id] = 0 }
                    }
                }
            } footer: {
                SectionNote {
                    if let reuse = process.reuse, let max = reuse.maxRolls {
                        Text("This chemistry is rated for \(max) rolls. Two rolls in one tank count as two.")
                    }
                }
            }

            resultSection(process)

            TitledSection("Tips") {
                ForEach(process.tips ?? [], id: \.self) { tip in
                    Text(tip.devDataLocalized).font(.subheadline)
                }
                if let source = process.source {
                    Link(destination: source) {
                        Label {
                            Text("Instructions")
                            if let page = process.page {
                                Text(page.devDataLocalized).font(.caption).foregroundStyle(Color.secondaryText)
                            }
                        } icon: {
                            Image(systemName: "doc.text")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultSection(_ process: ColorProcess) -> some View {
        let stops = process.pushChoices.contains(pushStops) ? pushStops : 0
        let used = rolls[process.id]
        TitledSection("Development") {
            switch process.developerMinutes(pushStops: stops, rollsDeveloped: used) {
            case let .success(minutes):
                let devStep = process.push?.step ?? process.reuse?.step ?? process.steps.first?.name ?? ""
                let devStepName = devStep.devDataLocalized
                if let temp = process.developerTemp {
                    ResultText(DevFormat.minutes(minutes),
                               detail: "\(devStepName) at \(DevFormat.temperature(temp, unit: tempUnit))")
                } else {
                    ResultText(DevFormat.minutes(minutes), detail: "\(devStepName)")
                }
                if stops != 0, let films = process.push?.appliesTo, !films.isEmpty {
                    WarningLabel("Push times are published for \(films.map { $0.replacingOccurrences(of: "|", with: " ") }.formatted(.list(type: .and))) only.")
                }
                if let steps = process.timerSteps(pushStops: stops, rollsDeveloped: used, agitation: { store.agitation(id: $0) }) {
                    ForEach(steps) { step in
                        LabeledContent {
                            Text(ExposureFormat.clock(fromSeconds: step.seconds)).monospacedDigit()
                        } label: {
                            Text(step.name)
                            if let temp = step.tempC {
                                Text(DevFormat.temperature(temp, unit: tempUnit))
                            }
                        }
                    }
                    StartButton("Start process") {
                        startRun(TimerRun(title: process.fullName, steps: steps))
                    }
                }
            case let .failure(.noPushData(stops)):
                Text("No published time for \(DevFormat.stops(stops)).").foregroundStyle(Color.secondaryText)
            case let .failure(.exhausted(max)):
                WarningLabel("This chemistry has done all \(max) of its rolls.")
            }
        }
    }
}

private struct AddRecipeButton: View {
    let prefill: AddRecipeView.Prefill?
    let ei: Int
    let tempC: Double
    let tempUnit: TempUnit
    let onSave: (DevRecipe) -> Void

    @State private var showing = false

    var body: some View {
        Button("Add your own recipe", systemImage: "plus") { showing = true }
            .sheet(isPresented: $showing) {
                AddRecipeView(prefill: prefill, ei: ei, tempC: tempC, tempUnit: tempUnit, onSave: onSave)
            }
    }
}

// MARK: - Post-developer steps

private struct PostStepsEditor: View {
    @Binding var steps: PostDevSteps
    @State private var editing: [EditableStep] = []

    struct EditableStep: Identifiable {
        var id: UUID
        var name: String
        var time: String
    }

    var body: some View {
        Form {
            Section {
                ForEach($editing) { $step in
                    HStack {
                        TextField("Step", text: $step.name)
                        TextField("m:ss", text: $step.time)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .font(.body.monospacedDigit())
                            .frame(maxWidth: 80)
                            .foregroundStyle(DevFormat.parseMinutes(step.time) == nil ? .red : .primary)
                    }
                }
                .onDelete { editing.remove(atOffsets: $0); save() }
                .onMove { editing.move(fromOffsets: $0, toOffset: $1); save() }
                Button("Add step", systemImage: "plus") {
                    editing.append(EditableStep(id: UUID(), name: String(localized: "New step"), time: "1:00"))
                    save()
                }
            } footer: {
                SectionNote {
                    Text("Times in minutes, or minutes:seconds. These run after the developer in every black and white timer.")
                }
            }
            Section {
                Button("Restore defaults") {
                    steps = .standard
                    load()
                }
            }
        }
        .groundBackground()
        .keyboardDoneButton()
        .navigationTitle("After the developer")
        .toolbar { EditButton() }
        .onAppear(perform: load)
        .onChange(of: editing.map(\.name)) { save() }
        .onChange(of: editing.map(\.time)) { save() }
    }

    private func load() {
        editing = steps.steps.map { EditableStep(id: $0.id, name: $0.name, time: DevFormat.minutes($0.seconds / 60)) }
    }

    private func save() {
        steps = PostDevSteps(steps: editing.compactMap { step in
            let name = step.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty, let minutes = DevFormat.parseMinutes(step.time) else { return nil }
            return PostDevSteps.Step(id: step.id, name: name, seconds: (minutes * 60).rounded())
        })
    }
}

#Preview {
    DevelopView()
        .environment(DevStore())
}
