import SwiftUI

struct AttendeesView: View {
    @Environment(Session.self) private var session
    let event: StaffEvent
    @State private var people: [Attendee] = []
    @State private var search = ""
    @State private var filter = 0

    private var shown: [Attendee] {
        people.filter { p in
            (filter == 0 || (filter == 1 ? p.status == "checked_in" : p.status == "registered"))
                && (search.isEmpty || p.name.localizedCaseInsensitiveContains(search) || p.code.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        List {
            Section {
                Picker("", selection: $filter) {
                    Text("All (\(people.count))").tag(0)
                    Text("In (\(people.filter { $0.status == "checked_in" }.count))").tag(1)
                    Text("Not yet").tag(2)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }
            ForEach(shown) { p in
                HStack(spacing: 12) {
                    Image(systemName: p.status == "checked_in" ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(p.status == "checked_in" ? Theme.green : .secondary)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.body.weight(.semibold))
                        Text(p.email).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(p.code).font(.caption.monospaced())
                        if let at = p.checkedInAt { Text(at.time).font(.caption2).foregroundStyle(.secondary) }
                    }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .searchable(text: $search, prompt: "Name or ticket code")
        .navigationTitle("Attendees")
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        do {
            let p = try await session.api.attendees(event.id)
            withAnimation { people = p }
        } catch {}
    }
}
