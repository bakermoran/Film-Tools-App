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
                .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .animation(.default, value: value)
            if let detail {
                Text(detail)
            }
        }
        .padding(.vertical, 4)
    }
}

struct StartButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "timer")
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .foregroundStyle(Color.onAccent)
        .controlSize(.large)
        .padding(.vertical, 4)
    }
}

struct TitledSection<Content: View>: View {
    private let title: Text
    private let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.content = content()
    }

    @_disfavoredOverload
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.content = content()
    }

    var body: some View {
        Section {
            content
        } header: {
            title.foregroundStyle(Color.secondaryText)
        }
    }
}

struct SectionNote<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Group { content }.foregroundStyle(Color.secondaryText)
    }
}

/// The line between rows of a reference table.
struct TableDivider: View {
    var body: some View {
        Divider().gridCellUnsizedAxes(.horizontal)
    }
}

struct WarningLabel: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.black, .yellow)
        }
        .font(.footnote)
    }
}

struct TimerRing: View {
    let remaining: Double
    let finished: Bool

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 14)
            Circle()
                .trim(from: 0, to: remaining)
                .stroke(finished ? AnyShapeStyle(.green) : AnyShapeStyle(gradient),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }

    private var gradient: LinearGradient {
        LinearGradient(colors: [.ringStart, .ringEnd], startPoint: .leading, endPoint: .trailing)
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
                        .tint(text == preset ? .accentColor : .secondaryText)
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
            .foregroundStyle(Color.secondaryText)
        }
    }
}

extension View {
    func tableCell(_ alignment: Alignment = .trailing) -> some View {
        frame(maxWidth: .infinity, alignment: alignment)
    }

    func groundBackground() -> some View {
        scrollContentBackground(.hidden).background(Color.ground)
    }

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
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
