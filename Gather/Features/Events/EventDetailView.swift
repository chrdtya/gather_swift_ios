import SwiftUI
import MapKit

struct EventDetailView: View {
    @Environment(Session.self) private var session
    let eventId: Int
    var preview: Event?

    @State private var event: Event?
    @State private var working = false
    @State private var newTicket: Ticket?
    @State private var errorMessage: String?
    @State private var confirmCancel = false
    @State private var expanded = false
    @State private var celebrate = false

    var body: some View {
        let e = event ?? preview
        ScrollView {
            if let e {
                VStack(alignment: .leading, spacing: 0) {
                    hero(e)
                    VStack(alignment: .leading, spacing: 22) {
                        infoGrid(e)
                        about(e)
                        speaker(e)
                        location(e)
                    }
                    .padding(20)
                    .padding(.bottom, 110)
                }
            }
        }
        .background(Theme.bg)
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) { if let e { actionBar(e) } }
        .task { await reload() }
        .sheet(item: $newTicket) { t in
            TicketView(ticket: t, celebrate: celebrate)
                .presentationDragIndicator(.visible)
        }
        .alert("Couldn't complete that", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }), actions: {
            Button("OK") { errorMessage = nil }
        }, message: { Text(errorMessage ?? "") })
        .confirmationDialog("Cancel your registration?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel registration", role: .destructive) { Task { await cancel() } }
        } message: {
            Text("Your seat will be released for someone else.")
        }
    }

    // MARK: sections

    private func hero(_ e: Event) -> some View {
        let c = Color(hex: e.coverColor)
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [c, c.opacity(0.4), Theme.bg], startPoint: .top, endPoint: .bottom)
            Image(systemName: symbol(for: e.category))
                .font(.system(size: 220, weight: .bold))
                .foregroundStyle(.white.opacity(0.10))
                .offset(x: 160, y: -70)
            VStack(alignment: .leading, spacing: 10) {
                Label(e.category, systemImage: symbol(for: e.category))
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                Text(e.title).font(.system(size: 30, weight: .bold, design: .rounded))
            }
            .padding(20)
        }
        .frame(height: 330)
        .foregroundStyle(.white)
    }

    private func infoGrid(_ e: Event) -> some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                info("calendar", "Date", e.startsAt.weekdayDayMonth)
                info("clock", "Time", "\(e.startsAt.time)–\(e.endsAt.time)")
            }
            GridRow {
                info("person.2", "Seats", e.isFull ? "Full" : "\(e.seatsLeft) of \(e.capacity) left")
                info("tag", "Price", e.isFree ? "Free" : e.price.rupiah)
            }
        }
    }

    private func info(_ icon: String, _ label: String, _ value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.headline).foregroundStyle(Theme.accent)
                .frame(width: 38, height: 38)
                .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func about(_ e: Event) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("About").font(.title3.bold())
            Text(e.description)
                .foregroundStyle(.secondary)
                .lineLimit(expanded ? nil : 4)
            Button(expanded ? "Show less" : "Read more") { withAnimation { expanded.toggle() } }
                .font(.subheadline.weight(.semibold))
        }
    }

    private func speaker(_ e: Event) -> some View {
        Card {
            HStack(spacing: 14) {
                Text(e.speaker.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined())
                    .font(.headline)
                    .frame(width: 52, height: 52)
                    .background(Color(hex: e.coverColor).gradient, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Speaker").font(.caption).foregroundStyle(.secondary)
                    Text(e.speaker).font(.headline)
                    Text(e.speakerTitle).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func location(_ e: Event) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Location").font(.title3.bold())
            if let lat = e.latitude, let lng = e.longitude {
                let coord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                Map(initialPosition: .region(MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)))) {
                    Marker(e.venue, systemImage: "ticket.fill", coordinate: coord).tint(Color(hex: e.coverColor))
                }
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .allowsHitTesting(false)
                Button {
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: coord))
                    item.name = e.venue
                    item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
                } label: {
                    Label("Directions in Maps", systemImage: "arrow.triangle.turn.up.right.diamond.fill").font(.subheadline.weight(.semibold))
                }
            }
            Text(e.venue).font(.headline)
            Text("\(e.address), \(e.city)").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func actionBar(_ e: Event) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            HStack(spacing: 12) {
                if let t = e.myTicket {
                    Button {
                        Task { await openMyTicket(code: t.code) }
                    } label: {
                        Label(t.status == "checked_in" ? "Checked in" : "View my ticket", systemImage: t.status == "checked_in" ? "checkmark.seal.fill" : "qrcode")
                    }
                    .buttonStyle(PrimaryButtonStyle(color: t.status == "checked_in" ? Theme.green : Theme.accent))
                    if t.status == "registered" {
                        Button { confirmCancel = true } label: {
                            Image(systemName: "xmark").font(.headline).frame(width: 56, height: 56)
                                .background(Theme.surfaceHi, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .tint(Theme.red)
                    }
                } else {
                    Button {
                        Task { await register() }
                    } label: {
                        if working { ProgressView().tint(.white) }
                        else if e.hasEnded { Text("Event has ended") }
                        else if e.isFull { Text("Event is full") }
                        else { Text(e.isFree ? "Register · Free" : "Register · \(e.price.rupiah)") }
                    }
                    .buttonStyle(PrimaryButtonStyle(color: e.isFull || e.hasEnded ? Theme.surfaceHi : Theme.accent))
                    .disabled(working || e.isFull || e.hasEnded)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.ultraThinMaterial)
    }

    // MARK: actions

    private func reload() async {
        do { event = try await session.api.event(eventId) } catch {}
    }

    private func register() async {
        working = true
        defer { working = false }
        do {
            let t = try await session.api.registerFor(eventId)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            session.ticketsChanged()
            await reload()
            celebrate = true
            newTicket = t
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            errorMessage = error.localizedDescription
            await reload()
        }
    }

    private func cancel() async {
        do {
            try await session.api.cancel(eventId)
            session.ticketsChanged()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func openMyTicket(code: String) async {
        do {
            if let t = try await session.api.tickets().first(where: { $0.code == code }) {
                celebrate = false
                newTicket = t
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
