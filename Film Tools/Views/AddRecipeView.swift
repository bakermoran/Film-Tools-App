import SwiftUI

/// Films that have development data, bundled or your own.
struct DevFilmPickerView: View {
    let selectedID: String
    let onPick: (DevFilm) -> Void

    @Environment(DevStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let groups = store.groupedFilms(matching: query)
        List {
            ForEach(groups) { group in
                TitledSection(group.brand) {
                    ForEach(group.films) { film in
                        Button {
                            onPick(film)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(film.name)
                                    HStack(spacing: 6) {
                                        Text("ISO \(film.iso)")
                                        if film.hasCommunity { Text("Community data") }
                                        if film.hasCustom { Text("Custom") }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(Color.secondaryText)
                                }
                                Spacer()
                                if film.id == selectedID {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .groundBackground()
        .overlay {
            if !query.isEmpty, groups.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Film or ISO")
        .navigationTitle("Films")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }
}

/// Your own time for a film/developer/dilution at one temperature. Saved to `custom-dev-times.json`.
struct AddRecipeView: View {
    struct Prefill {
        var film: DevFilm
        var developerID: String
        var dilution: String
    }

    struct TimeInput: Identifiable {
        let id = UUID()
        var ei = ""
        var time = ""
    }

    let prefill: Prefill?
    let ei: Int
    let tempC: Double
    let tempUnit: TempUnit
    let onSave: (DevRecipe) -> Void

    @Environment(DevStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var brand = ""
    @State private var stock = ""
    @State private var iso = ""
    @State private var developerID = ""
    @State private var dilution = ""
    @State private var temp = TemperatureInput()
    @State private var times = [TimeInput()]
    @State private var notes = ""
    @State private var addingDeveloper = false
    @State private var saveError: String?

    struct TemperatureInput { var celsius = 20.0 }

    var body: some View {
        NavigationStack {
            Form {
                TitledSection("Film") {
                    TextField("Brand", text: $brand)
                    TextField("Stock", text: $stock)
                    TextField("Box speed", text: $iso).keyboardType(.numberPad)
                }

                Section {
                    Picker("Developer", selection: $developerID) {
                        Text("Choose").tag("")
                        ForEach(store.developers.filter { $0.process == .bw }) { Text($0.fullName).tag($0.id) }
                    }
                    if let developer = store.developer(id: developerID), !developer.dilutions.isEmpty {
                        Picker("Dilution", selection: $dilution) {
                            ForEach(developer.dilutions, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    Button("Add a developer", systemImage: "plus") { addingDeveloper = true }
                } header: {
                    Text("Developer")
                        .foregroundStyle(Color.secondaryText)
                }

                TemperatureSection(tempC: $temp.celsius, unit: tempUnit)

                Section {
                    ForEach($times) { $row in
                        HStack {
                            TextField("EI", text: $row.ei).keyboardType(.numberPad)
                            Image(systemName: "arrow.right").foregroundStyle(Color.secondaryText)
                            TextField("Time (m:ss)", text: $row.time).keyboardType(.numbersAndPunctuation)
                        }
                    }
                    .onDelete { times.remove(atOffsets: $0) }
                    Button("Add EI", systemImage: "plus") { times.append(TimeInput()) }
                } header: {
                    Text("Times")
                        .foregroundStyle(Color.secondaryText)
                } footer: {
                    SectionNote {
                        Text("Minutes, or minutes:seconds (7.5 or 7:30). With more than one EI, the app can work out the ones in between.")
                    }
                }

                TitledSection("Notes") {
                    TextField("Optional", text: $notes, axis: .vertical)
                }

                if let message = validationMessage {
                    Section { Text(message).foregroundStyle(Color.secondaryText).font(.footnote) }
                }
            }
            .groundBackground()
            .keyboardDoneButton()
            .navigationTitle("Add Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(built == nil)
                }
            }
            .onChange(of: developerID) {
                let options = store.developer(id: developerID)?.dilutions ?? []
                if !options.contains(dilution) { dilution = options.first ?? "" }
            }
            .sheet(isPresented: $addingDeveloper) {
                AddDeveloperView { developerID = $0.id }
            }
            .alert("Couldn't save", isPresented: $saveError.isPresent) {
                Button("OK") {}
            } message: {
                Text(saveError ?? "")
            }
            .onAppear(perform: fill)
        }
    }

    private func fill() {
        temp.celsius = tempC
        guard let prefill, brand.isEmpty else { return }
        brand = prefill.film.brand
        stock = prefill.film.stock
        iso = String(prefill.film.iso)
        developerID = prefill.developerID
        dilution = prefill.dilution
        times = [TimeInput(ei: String(ei))]
    }

    private var trimmedBrand: String { brand.trimmingCharacters(in: .whitespaces) }
    private var trimmedStock: String { stock.trimmingCharacters(in: .whitespaces) }

    private var parsedTimes: [DevTime]? {
        let rows = times.filter { !$0.ei.isEmpty || !$0.time.isEmpty }
        guard !rows.isEmpty else { return nil }
        var result: [DevTime] = []
        for row in rows {
            guard let ei = Int(row.ei), ei > 0, let minutes = DevFormat.parseMinutes(row.time) else { return nil }
            result.append(DevTime(ei: ei, minutes: minutes))
        }
        guard Set(result.map(\.ei)).count == result.count else { return nil }
        return result.sorted { $0.ei < $1.ei }
    }

    private var built: DevRecipe? {
        guard !trimmedBrand.isEmpty, !trimmedStock.isEmpty, let isoValue = Int(iso), isoValue > 0,
              store.developer(id: developerID) != nil, !dilution.isEmpty, let parsedTimes
        else { return nil }
        let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        // Whole tenths of a degree, so °F entries don't make near-duplicate rows.
        let tempC = (temp.celsius * 10).rounded() / 10
        return DevRecipe(brand: trimmedBrand, stock: trimmedStock, iso: isoValue, developer: developerID,
                         dilution: dilution, tempC: tempC, times: parsedTimes,
                         notes: note.isEmpty ? nil : note, isCustom: true)
    }

    private var validationMessage: String? {
        if !iso.isEmpty, (Int(iso) ?? 0) <= 0 { return String(localized: "Box speed should be a whole number.") }
        if times.contains(where: { !$0.ei.isEmpty || !$0.time.isEmpty }), parsedTimes == nil {
            return String(localized: "Each row needs an EI and a time. No EI can repeat.")
        }
        if let built, store.customRecipes.contains(where: { $0.id == built.id }) {
            return String(localized: "Saving replaces your recipe for this film, developer, dilution and temperature.")
        }
        if let built, store.bundledRecipes.contains(where: { $0.id == built.id }) {
            return String(localized: "The data sheet already has times at this temperature. The app will use yours alongside them.")
        }
        return nil
    }

    private func save() {
        guard let recipe = built else { return }
        do {
            try store.addCustom(recipe)
            onSave(recipe)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Your own developer. Saved to `custom-developers.json`.
struct AddDeveloperView: View {
    let onSave: (Developer) -> Void

    @Environment(DevStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var brand = ""
    @State private var name = ""
    @State private var dilutions = ""
    @State private var curveID = "none"
    @State private var agitationID = ""
    @State private var notes = ""
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            Form {
                TitledSection("Developer") {
                    TextField("Brand", text: $brand)
                    TextField("Name", text: $name)
                }
                Section {
                    TextField("e.g. stock, 1+1, 1+3", text: $dilutions)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Dilutions")
                        .foregroundStyle(Color.secondaryText)
                } footer: {
                    SectionNote {
                        Text("Separate with commas.")
                    }
                }
                Section {
                    Picker("Temperature chart", selection: $curveID) {
                        Text("None").tag("none")
                        ForEach(store.curves) { Text($0.id.capitalized).tag($0.id) }
                    }
                    Picker("Agitation", selection: $agitationID) {
                        Text("None").tag("")
                        ForEach(store.agitations) { Text($0.label.devDataLocalized).tag($0.id) }
                    }
                } footer: {
                    SectionNote {
                        Text("With a temperature chart, the app can adjust your times for other temperatures. Without one, it only uses the temperatures you enter.")
                    }
                }
                TitledSection("Notes") {
                    TextField("Optional", text: $notes, axis: .vertical)
                }
                if !trimmedBrand.isEmpty, !trimmedName.isEmpty, store.containsDeveloper(brand: trimmedBrand, name: trimmedName) {
                    Section {
                        Text("\(trimmedBrand) \(trimmedName) is already in the list.").foregroundStyle(Color.secondaryText).font(.footnote)
                    }
                }
            }
            .groundBackground()
            .keyboardDoneButton()
            .navigationTitle("Add Developer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(built == nil)
                }
            }
            .alert("Couldn't save", isPresented: $saveError.isPresent) {
                Button("OK") {}
            } message: {
                Text(saveError ?? "")
            }
        }
    }

    private var trimmedBrand: String { brand.trimmingCharacters(in: .whitespaces) }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private var parsedDilutions: [String] {
        var seen = Set<String>()
        return dilutions.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    private var built: Developer? {
        guard !trimmedBrand.isEmpty, !trimmedName.isEmpty, !parsedDilutions.isEmpty,
              !store.containsDeveloper(brand: trimmedBrand, name: trimmedName)
        else { return nil }
        let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return Developer(id: "custom-" + UUID().uuidString.lowercased(), brand: trimmedBrand, name: trimmedName,
                         dilutions: parsedDilutions, tempCurve: curveID,
                         agitation: agitationID.isEmpty ? nil : agitationID,
                         notes: note.isEmpty ? nil : note, isCustom: true)
    }

    private func save() {
        guard let developer = built else { return }
        do {
            try store.addCustom(developer)
            onSave(developer)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
