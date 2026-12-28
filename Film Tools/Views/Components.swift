import SwiftUI

struct ResultText: View {
    let value: String
    let detail: LocalizedStringKey?

    init(_ value: String, detail: LocalizedStringKey? = nil) {
        self.value = value
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
                .animation(.default, value: value)
            if let detail {
                Text(detail).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct WarningLabel: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .foregroundStyle(.orange)
    }
}

struct PresetRow: View {
    let presets: [String]
    @Binding var text: String
    var title: (String) -> String = { $0 }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(presets, id: \.self) { preset in
                    Button(title(preset)) { text = preset }
                        .buttonStyle(.bordered)
                        .tint(text == preset ? .accentColor : .secondary)
                }
            }
        }
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
    }
}

struct FilmRow: View {
    let film: Film

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(film.name)
            HStack(spacing: 6) {
                if let iso = film.iso { Text("ISO \(iso)") }
                if let type = film.type { Text(type.label) }
                if film.isEstimate { Text("Estimated data") }
                if film.isCustom { Text("Custom") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

extension View {
    /// A Done button above the keyboard that closes it, whichever field in the view is being edited.
    func keyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }
}

extension Optional {
    /// Setting false clears the value, so `$error.isPresent` can drive an alert.
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
