import SwiftUI

struct TicketsView: View {
    @Environment(Session.self) private var session
    @State private var tickets: [Ticket] = []
    @State private var tab = 0
    @State private var loading = true
    @State private var error: String?
    @State private var selected: Ticket?

    private var shown: [Ticket] {
        tab == 0
            ? tickets.filter { $0.isUpcoming && !$0.isCancelled }
            : tickets.filter { !$0.isUpcoming || $0.isCancelled }.sorted { $0.event.startsAt > $1.event.startsAt }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("", selection: $tab) {
                    Text("Upcoming").tag(0)
                    Text("History").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)

                ScrollView {
                    LazyVStack(spacing: 14) {
                        if loading && tickets.isEmpty {
                            ProgressView().padding(40)
                        } else if let error, tickets.isEmpty {
                            ErrorBanner(message: error) { Task { await load() } }
                        } else if shown.isEmpty {
                            ContentUnavailableView(tab == 0 ? "No upcoming tickets" : "No past tickets",
                                                   systemImage: "ticket",
                                                   description: Text(tab == 0 ? "Register for an event and your ticket will appear here." : "Events you attended will show up here."))
                                .padding(.top, 40)
                        } else {
                            ForEach(shown) { t in
                                Button { selected = t } label: { TicketRow(ticket: t) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
                .refreshable { await load() }
            }
            .background(Theme.bg)
            .navigationTitle("My tickets")
            .task(id: session.ticketsVersion) { await load() }
            .sheet(item: $selected, onDismiss: { Task { await load() } }) { t in
                TicketView(ticket: t).presentationDragIndicator(.visible)
            }
        }
    }

    private func load() async {
        defer { loading = false }
        do {
            let t = try await session.api.tickets()
            withAnimation { tickets = t; error = nil }
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct TicketRow: View {
    let ticket: Ticket
    var body: some View {
        let c = Color(hex: ticket.event.coverColor)
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                StatusPill(ticket: ticket)
                Text(ticket.event.title).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                Text("\(ticket.event.startsAt.weekdayDayMonth) · \(ticket.event.startsAt.time)").font(.subheadline).foregroundStyle(.secondary)
                Text(ticket.event.venue).font(.caption).foregroundStyle(.secondary)
            }
            .padding(16)
            Spacer(minLength: 0)
            // stub
            ZStack {
                c.opacity(ticket.isCancelled ? 0.2 : 1)
                Image(systemName: ticket.isCheckedIn ? "checkmark.seal.fill" : "qrcode")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 86)
            .overlay(alignment: .leading) {
                DashedLine().stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])).foregroundStyle(Theme.bg).frame(width: 1.5)
            }
        }
        .frame(minHeight: 120)
        .background(Theme.surface)
        .clipShape(TicketShape(notchX: nil))
        .opacity(ticket.isCancelled ? 0.6 : 1)
    }
}

struct StatusPill: View {
    let ticket: Ticket
    var body: some View {
        let (text, color): (String, Color) = {
            if ticket.isCancelled { return ("Cancelled", Theme.red) }
            if ticket.isCheckedIn { return ("Checked in", Theme.green) }
            if !ticket.isUpcoming { return ("Missed", Theme.amber) }
            return (Calendar.current.isDateInToday(ticket.event.startsAt) ? "Today" : "Registered", Theme.accent)
        }()
        Text(text)
            .font(.caption2.weight(.heavy))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }
}

struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return p
    }
}

/// Rounded rectangle with half-circle notches, like a paper ticket.
/// notchX = nil puts the notches on the top and bottom edges, at the right-hand stub.
struct TicketShape: Shape {
    var notchX: CGFloat?
    func path(in rect: CGRect) -> Path {
        let n: CGFloat = 10
        let x = notchX ?? rect.maxX - 86
        return Path(roundedRect: rect, cornerRadius: 20, style: .continuous)
            .subtracting(Path(ellipseIn: CGRect(x: x - n, y: rect.minY - n, width: n * 2, height: n * 2)))
            .subtracting(Path(ellipseIn: CGRect(x: x - n, y: rect.maxY - n, width: n * 2, height: n * 2)))
    }
}
