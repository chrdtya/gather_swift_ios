import SwiftUI

/// Full ticket with a real QR code. Raises screen brightness for scanning and
/// polls the server so the ticket turns green the moment staff check it in.
struct TicketView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State var ticket: Ticket
    var celebrate = false

    @State private var savedBrightness: CGFloat = 0.5
    @State private var appear = false
    @State private var justCheckedIn = false

    var body: some View {
        let c = Color(hex: ticket.event.coverColor)
        ScrollView {
            VStack(spacing: 18) {
                if celebrate {
                    VStack(spacing: 6) {
                        Image(systemName: "party.popper.fill").font(.system(size: 40)).foregroundStyle(Theme.amber)
                            .symbolEffect(.bounce, value: appear)
                        Text("You're in!").font(.title.bold())
                        Text("Show this QR code at the entrance.").foregroundStyle(.secondary)
                    }
                    .padding(.top, 10)
                }

                VStack(spacing: 0) {
                    // header
                    VStack(alignment: .leading, spacing: 8) {
                        StatusPill(ticket: ticket)
                        Text(ticket.event.title).font(.title2.bold())
                        Text("with \(ticket.event.speaker)").foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(22)
                    .foregroundStyle(.white)
                    .background(LinearGradient(colors: [c, c.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing))

                    // details
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 14) {
                        GridRow {
                            detail("Date", ticket.event.startsAt.weekdayDayMonth)
                            detail("Time", ticket.event.startsAt.time)
                        }
                        GridRow {
                            detail("Venue", ticket.event.venue)
                            detail("Ticket", ticket.code)
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // perforation with notches that always sit on the dashed line
                    HStack(spacing: 0) {
                        Circle().fill(Theme.bg).frame(width: 24, height: 24).offset(x: -12)
                        Line()
                            .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [6, 6]))
                            .frame(height: 1.5)
                            .foregroundStyle(Color.white.opacity(0.15))
                        Circle().fill(Theme.bg).frame(width: 24, height: 24).offset(x: 12)
                    }

                    // QR
                    ZStack {
                        if let qr = ticket.qr {
                            QRCodeView(payload: qr)
                                .padding(14)
                                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .opacity(ticket.isCheckedIn ? 0.25 : 1)
                                .blur(radius: ticket.isCheckedIn ? 2 : 0)
                        }
                        if ticket.isCheckedIn {
                            VStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 70))
                                    .foregroundStyle(Theme.green)
                                    .symbolEffect(.bounce, value: justCheckedIn)
                                Text("Checked in").font(.title3.bold())
                                if let at = ticket.checkedInAt { Text("at \(at.time)").foregroundStyle(.secondary) }
                            }
                            .transition(.scale.combined(with: .opacity))
                        }
                        if ticket.isCancelled {
                            Text("CANCELLED").font(.title.weight(.black)).foregroundStyle(Theme.red)
                                .padding(.horizontal, 16).padding(.vertical, 8)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.red, lineWidth: 3))
                                .rotationEffect(.degrees(-12))
                        }
                    }
                    .frame(width: 240, height: 240)
                    .padding(.vertical, 26)

                    Text(ticket.code).font(.system(.title3, design: .monospaced).weight(.bold)).kerning(3)
                    Text("Brightness is turned up while this ticket is open").font(.caption).foregroundStyle(.tertiary).padding(.top, 4).padding(.bottom, 24)
                }
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: c.opacity(0.25), radius: 30, y: 14)
                .scaleEffect(appear ? 1 : 0.92)
                .opacity(appear ? 1 : 0)

                VStack(alignment: .leading, spacing: 4) {
                    Label(ticket.event.address, systemImage: "mappin.and.ellipse").font(.subheadline)
                    Text(ticket.event.city).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)

                Button("Done") { dismiss() }.buttonStyle(PrimaryButtonStyle())
            }
            .padding(20)
        }
        .background(Theme.bg)
        .onAppear {
            savedBrightness = UIScreen.main.brightness
            if ticket.qr != nil && !ticket.isCheckedIn { UIScreen.main.brightness = 1 }
            withAnimation(.spring(duration: 0.6, bounce: 0.35)) { appear = true }
        }
        .onDisappear { UIScreen.main.brightness = savedBrightness }
        .task { await pollForCheckIn() }
    }

    private func detail(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(k.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            Text(v).font(.subheadline.weight(.semibold)).lineLimit(2)
        }
    }

    /// Light polling while the ticket is on screen (no WebSocket needed).
    private func pollForCheckIn() async {
        guard ticket.status == "registered" else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            guard let fresh = try? await session.api.tickets().first(where: { $0.code == ticket.code }) else { continue }
            if fresh.status != ticket.status {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                UIScreen.main.brightness = savedBrightness
                withAnimation(.spring(duration: 0.5)) { ticket = fresh; justCheckedIn.toggle() }
                session.ticketsChanged()
                return
            }
        }
    }
}

/// Horizontal line shape for the perforation.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
