import SwiftUI

struct StaffHomeView: View {
    @Environment(Session.self) private var session
    @State private var events: [StaffEvent] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Choose the event you are checking people into.")
                        .foregroundStyle(.secondary)
                    if loading && events.isEmpty {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    } else if let error, events.isEmpty {
                        ErrorBanner(message: error) { Task { await load() } }
                    } else {
                        ForEach(events) { e in
                            NavigationLink(value: e) { StaffEventRow(event: e) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.bg)
            .navigationTitle("Check-in")
            .navigationDestination(for: StaffEvent.self) { CheckInDashboard(event: $0) }
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func load() async {
        defer { loading = false }
        do {
            events = try await session.api.staffEvents()
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct StaffEventRow: View {
    let event: StaffEvent
    var body: some View {
        let progress = event.registered == 0 ? 0 : Double(event.checkedIn) / Double(event.registered)
        HStack(spacing: 14) {
            ProgressRing(progress: progress, color: Color(hex: event.coverColor), lineWidth: 6)
                .frame(width: 54, height: 54)
                .overlay(Text("\(Int(progress * 100))%").font(.caption.bold()))
            VStack(alignment: .leading, spacing: 4) {
                if event.isToday {
                    Text("TODAY").font(.caption2.weight(.heavy)).foregroundStyle(Theme.green)
                }
                Text(event.title).font(.headline).lineLimit(2)
                Text("\(event.startsAt.weekdayDayMonth) · \(event.startsAt.time) · \(event.venue)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text("\(event.checkedIn) / \(event.registered) checked in").font(.caption.weight(.semibold))
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(event.isToday ? Theme.green.opacity(0.5) : Theme.line))
    }
}

struct ProgressRing: View {
    var progress: Double
    var color: Color
    var lineWidth: CGFloat = 10
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
        }
    }
}

/// Live counter for one event, with scanner, manual entry and attendee list.
struct CheckInDashboard: View {
    @Environment(Session.self) private var session
    let event: StaffEvent
    @State private var registered: Int
    @State private var checkedIn: Int
    @State private var showScanner = false
    @State private var manualCode = ""
    @State private var lastResult: ScanOutcome?

    init(event: StaffEvent) {
        self.event = event
        _registered = State(initialValue: event.registered)
        _checkedIn = State(initialValue: event.checkedIn)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    ProgressRing(progress: registered == 0 ? 0 : Double(checkedIn) / Double(registered), color: Color(hex: event.coverColor), lineWidth: 16)
                    VStack(spacing: 2) {
                        Text("\(checkedIn)").font(.system(size: 54, weight: .bold, design: .rounded)).contentTransition(.numericText())
                        Text("of \(registered) checked in").foregroundStyle(.secondary)
                    }
                }
                .frame(width: 220, height: 220)
                .padding(.top, 10)

                Button {
                    showScanner = true
                } label: {
                    Label("Scan tickets", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(PrimaryButtonStyle())

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Manual entry").font(.headline)
                        Text("If a QR won't scan, type the ticket code (e.g. GT-ABC123).").font(.caption).foregroundStyle(.secondary)
                        HStack {
                            TextField("GT-XXXXXX", text: $manualCode)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .font(.system(.body, design: .monospaced))
                                .padding(.horizontal, 14)
                                .frame(height: 48)
                                .background(Theme.surfaceHi, in: RoundedRectangle(cornerRadius: 14))
                            Button("Check in") { Task { await manual() } }
                                .fontWeight(.semibold)
                                .disabled(manualCode.trimmingCharacters(in: .whitespaces).count < 4)
                        }
                        if let r = lastResult {
                            Label(r.title + (r.subtitle.isEmpty ? "" : " · \(r.subtitle)"), systemImage: r.icon)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(r.color)
                        }
                    }
                }

                NavigationLink {
                    AttendeesView(event: event)
                } label: {
                    HStack {
                        Label("Attendee list", systemImage: "person.3.fill")
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .padding(16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(Theme.bg)
        .navigationTitle(event.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showScanner) {
            ScannerScreen(event: event) { counts in
                withAnimation { registered = counts.registered; checkedIn = counts.checkedIn }
            }
        }
    }

    private func manual() async {
        let code = manualCode.trimmingCharacters(in: .whitespaces)
        let outcome = await ScanOutcome.perform(api: session.api, eventId: event.id, qr: nil, code: code)
        withAnimation {
            lastResult = outcome
            if let c = outcome.counts { registered = c.registered; checkedIn = c.checkedIn }
        }
        if outcome.kind == .ok { manualCode = "" }
    }
}
