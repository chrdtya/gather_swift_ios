import SwiftUI

struct ProfileView: View {
    @Environment(Session.self) private var session
    @State private var stats: MeResponse.Stats?
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            List {
                if let u = session.user {
                    Section {
                        HStack(spacing: 16) {
                            Text(u.initials)
                                .font(.title2.bold())
                                .frame(width: 64, height: 64)
                                .background(LinearGradient(colors: [Theme.accent, Color(hex: "#C084FC")], startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(u.name).font(.title3.bold())
                                Text(u.email).font(.subheadline).foregroundStyle(.secondary)
                                if u.isStaff {
                                    Label("Event staff", systemImage: "checkmark.shield.fill").font(.caption.weight(.bold)).foregroundStyle(Theme.green)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Theme.surface)

                    Section {
                        HStack {
                            stat("Tickets", stats.map { "\($0.tickets)" } ?? "–")
                            Divider()
                            stat("Attended", stats.map { "\($0.attended)" } ?? "–")
                        }
                    }
                    .listRowBackground(Theme.surface)
                }

                Section("App") {
                    LabeledContent("API server", value: Config.baseURL.absoluteString)
                    LabeledContent("Version", value: "1.0")
                }
                .listRowBackground(Theme.surface)

                Section {
                    Button("Log out", role: .destructive) { confirm = true }
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Profile")
            .task(id: session.ticketsVersion) { stats = try? await session.api.me().stats }
            .confirmationDialog("Log out of Gather?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Log out", role: .destructive) { session.signOut() }
            }
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title.bold()).contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
