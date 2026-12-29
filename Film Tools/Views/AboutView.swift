import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private static let support = URL(string: "https://github.com/bakermoran/Film-Tools-App/blob/main/SUPPORT.md")!
    private static let privacy = URL(string: "https://github.com/bakermoran/Film-Tools-App/blob/main/PRIVACY.md")!

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Link(destination: Self.support) {
                        Label("Support", systemImage: "questionmark.circle")
                    }
                    Link(destination: Self.privacy) {
                        Label("Privacy policy", systemImage: "hand.raised")
                    }
                } footer: {
                    SectionNote {
                        Text("Film Tools collects no data.")
                    }
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }
            .groundBackground()
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    AboutView()
}
