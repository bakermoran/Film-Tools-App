import SwiftUI

/// The film and ISO shown in every tab's toolbar. Tap to change the film.
struct FilmToolbarItem: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { FilmChip() }
    }
}

private struct FilmChip: View {
    @Environment(FilmStore.self) private var store
    @AppStorage(StorageKey.selectedFilmID) private var selectedFilmID = ""
    @AppStorage(StorageKey.iso) private var iso = 400
    @State private var showingPicker = false

    var body: some View {
        let film = store.selectedFilm(id: selectedFilmID)
        Button { showingPicker = true } label: {
            if let film {
                Text(verbatim: "\(film.stock) · \(iso)")
                    .monospacedDigit()
                    .lineLimit(1)
            } else {
                Text("Choose a film")
            }
        }
        .accessibilityLabel(film.map { Text("Film: \($0.name) at ISO \(iso)") } ?? Text("Choose a film"))
        .sheet(isPresented: $showingPicker) {
            NavigationStack { FilmPickerView() }
        }
    }
}

/// The shooting ISO, shared by every tab. Picking a film sets it to box speed; change it here to push or pull.
struct FilmISOPicker: View {
    @Environment(FilmStore.self) private var store
    @AppStorage(StorageKey.selectedFilmID) private var selectedFilmID = ""
    @AppStorage(StorageKey.iso) private var iso = 400

    var body: some View {
        let film = store.selectedFilm(id: selectedFilmID)
        Picker("Film ISO", selection: $iso) {
            ForEach(Set(LightMeter.isoChoices + [iso] + (film?.iso.map { [$0] } ?? [])).sorted(), id: \.self) {
                Text(verbatim: "\($0)").tag($0)
            }
        }
        if let film, let boxSpeed = film.iso, boxSpeed != iso {
            Button("Use \(film.name) at ISO \(boxSpeed)") { iso = boxSpeed }
        }
    }
}

struct FilmPickerView: View {
    @Environment(FilmStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(StorageKey.selectedFilmID) private var selectedFilmID = ""
    @AppStorage(StorageKey.iso) private var iso = 400
    @State private var query = ""
    @State private var showingAdd = false
    @State private var saveError: String?

    var body: some View {
        let groups = store.grouped(matching: query)
        List {
            ForEach(groups) { group in
                TitledSection(group.brand) {
                    ForEach(group.films) { film in
                        Button {
                            select(film)
                            dismiss()
                        } label: {
                            HStack {
                                FilmRow(film: film)
                                Spacer()
                                if film.id == selectedFilmID {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            if film.isCustom {
                                Button("Delete", role: .destructive) { delete(film) }
                            }
                        }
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
            ToolbarItem(placement: .primaryAction) {
                Button("Add film", systemImage: "plus") { showingAdd = true }
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddFilmView { select($0) }
        }
        .alert("Couldn't save", isPresented: $saveError.isPresent) {
            Button("OK") {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func select(_ film: Film) {
        selectedFilmID = film.id
        if let boxSpeed = film.iso { iso = boxSpeed }
    }

    private func delete(_ film: Film) {
        do {
            try store.deleteCustom(id: film.id)
        } catch {
            saveError = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        FilmPickerView()
    }
    .environment(FilmStore())
}
