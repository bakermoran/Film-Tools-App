import SwiftUI

/// A row that opens the filter list. Shows the stack and its total.
struct FiltersRow: View {
    @Binding var filters: FilterStack

    var body: some View {
        NavigationLink {
            FilterPickerView(filters: $filters)
        } label: {
            LabeledContent {
                if !filters.isEmpty {
                    Text(FilterStack.stopsLabel(filters.stops)).monospacedDigit()
                }
            } label: {
                Text("Filters")
                Text(filters.summary ?? String(localized: "None"))
            }
        }
    }
}

struct FilterPickerView: View {
    @Binding var filters: FilterStack

    var body: some View {
        Form {
            Section {
                LabeledContent("Total", value: filters.isEmpty
                               ? String(localized: "None")
                               : FilterStack.stopsLabel(filters.stops))
                    .monospacedDigit()
            } footer: {
                SectionNote {
                    Text("The metered time is a reading without the filters, or from a meter that doesn't read through the lens. The app adds the filters before correcting for reciprocity.")
                }
            }

            ForEach(FilterGroup.allCases.filter { $0 != .other }) { group in
                Section {
                    ForEach(LensFilter.all.filter { $0.group == group }) { row($0) }
                } header: {
                    Text(group.label)
                        .foregroundStyle(Color.secondaryText)
                } footer: {
                    SectionNote {
                        switch group {
                        case .blackAndWhite:
                            Text("Typical factors. The real factor depends on the film and the light. Your filter maker's number is more accurate.")
                        default:
                            EmptyView()
                        }
                    }
                }
            }

            Section {
                ForEach(LensFilter.all.filter { $0.group == .other }) { row($0) }
                Stepper(value: $filters.extraThirds, in: 0...60) {
                    LabeledContent("Extra", value: filters.extraThirds == 0
                                   ? String(localized: "None")
                                   : FilterStack.stopsLabel(Double(filters.extraThirds) / 3))
                        .monospacedDigit()
                }
            } header: {
                Text(FilterGroup.other.label)
                    .foregroundStyle(Color.secondaryText)
            } footer: {
                SectionNote {
                    Text("For a variable ND, bellows extension, or any filter not listed. Steps are ⅓ stop.")
                }
            }
        }
        .groundBackground()
        .navigationTitle("Filters")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear") { filters = FilterStack() }
                    .disabled(filters.isEmpty)
            }
        }
    }

    private func row(_ filter: LensFilter) -> some View {
        Button {
            filters.toggle(filter)
        } label: {
            HStack {
                Text(filter.name).foregroundStyle(Color.primary)
                Spacer()
                Text(FilterStack.stopsLabel(filter.stops))
                    .monospacedDigit()
                    .foregroundStyle(Color.secondaryText)
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.accentColor)
                    .opacity(filters.contains(filter) ? 1 : 0)
            }
        }
        .accessibilityAddTraits(filters.contains(filter) ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var filters = FilterStack(ids: ["nd1000", "polarizer"])
    NavigationStack { FilterPickerView(filters: $filters) }
}
