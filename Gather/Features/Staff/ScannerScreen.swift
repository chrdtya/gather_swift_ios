import SwiftUI

/// Result of one scan, mapped to a colour, icon and haptic.
struct ScanOutcome: Equatable {
    enum Kind { case ok, already, error }
    let kind: Kind
    let title: String
    let subtitle: String
    var counts: CheckInResponse.Counts?

    static func == (a: ScanOutcome, b: ScanOutcome) -> Bool { a.kind == b.kind && a.title == b.title && a.subtitle == b.subtitle }

    var color: Color {
        switch kind {
        case .ok: return Theme.green
        case .already: return Theme.amber
        case .error: return Theme.red
        }
    }
    var icon: String {
        switch kind {
        case .ok: return "checkmark.circle.fill"
        case .already: return "exclamationmark.circle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    static func perform(api: API, eventId: Int, qr: String?, code: String?) async -> ScanOutcome {
        do {
            let r = try await api.checkIn(eventId: eventId, qr: qr, code: code)
            if r.result == "already" {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                let when = r.checkedInAt.map { "at \($0.time)" } ?? ""
                return ScanOutcome(kind: .already, title: "Already checked in", subtitle: "\(r.attendee.name) \(when)", counts: r.counts)
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return ScanOutcome(kind: .ok, title: "Welcome, \(r.attendee.name.split(separator: " ").first.map(String.init) ?? r.attendee.name)!", subtitle: r.code, counts: r.counts)
        } catch let e as APIError {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            let title: String
            switch e.result {
            case "invalid": title = "Not a Gather ticket"
            case "wrong_event": title = "Wrong event"
            case "cancelled": title = "Ticket cancelled"
            case "not_found": title = "Ticket not found"
            default: title = "Couldn't check in"
            }
            return ScanOutcome(kind: .error, title: title, subtitle: e.message)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return ScanOutcome(kind: .error, title: "Couldn't check in", subtitle: error.localizedDescription)
        }
    }
}

struct ScannerScreen: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let event: StaffEvent
    var onCounts: (CheckInResponse.Counts) -> Void

    @State private var permission: Bool?
    @State private var busy = false
    @State private var outcome: ScanOutcome?
    @State private var torch = false
    @State private var scanLine = false
    @State private var counts: CheckInResponse.Counts?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if permission == true {
                QRScanner(isActive: outcome == nil && !busy, torchOn: torch) { value in
                    Task { await handle(value) }
                }
                .ignoresSafeArea()
                viewfinder
            } else if permission == false {
                ContentUnavailableView {
                    Label("Camera access needed", systemImage: "camera.fill")
                } description: {
                    Text("Allow camera access in Settings to scan tickets. You can still type codes by hand on the previous screen.")
                } actions: {
                    Button("Open Settings") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                }
            }

            VStack {
                topBar
                Spacer()
                if let counts {
                    Text("\(counts.checkedIn) / \(counts.registered) checked in")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 30)
                        .contentTransition(.numericText())
                }
            }

            if let outcome { resultOverlay(outcome) }
        }
        .task { permission = await CameraPermission.request() }
        .statusBarHidden()
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44).background(.ultraThinMaterial, in: Circle())
            }
            Spacer()
            VStack(spacing: 2) {
                Text("Scanning for").font(.caption).foregroundStyle(.white.opacity(0.7))
                Text(event.title).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            Spacer()
            Button { torch.toggle() } label: {
                Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill").font(.headline).frame(width: 44, height: 44).background(.ultraThinMaterial, in: Circle())
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var viewfinder: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height) * 0.68
            ZStack {
                // dim everything except the square
                Rectangle().fill(.black.opacity(0.55))
                    .reverseMask { RoundedRectangle(cornerRadius: 28).frame(width: side, height: side) }
                RoundedRectangle(cornerRadius: 28)
                    .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [side * 0.18, side * 0.64]))
                    .frame(width: side, height: side)
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, Theme.accent.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: side - 30, height: 2)
                    .shadow(color: Theme.accent, radius: 8)
                    .offset(y: scanLine ? side / 2 - 20 : -side / 2 + 20)
                    .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: scanLine)
                Text(busy ? "Checking…" : "Point the camera at a ticket QR")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .offset(y: side / 2 + 34)
            }
            .frame(width: g.size.width, height: g.size.height)
            .onAppear { scanLine = true }
        }
        .ignoresSafeArea()
    }

    private func resultOverlay(_ o: ScanOutcome) -> some View {
        ZStack {
            o.color.opacity(0.94).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: o.icon)
                    .font(.system(size: 110, weight: .bold))
                    .symbolEffect(.bounce, value: o)
                Text(o.title).font(.system(size: 30, weight: .bold, design: .rounded)).multilineTextAlignment(.center)
                Text(o.subtitle).font(.headline).opacity(0.85).multilineTextAlignment(.center)
                Text("Tap to scan next").font(.footnote).opacity(0.7).padding(.top, 20)
            }
            .foregroundStyle(o.kind == .already ? .black : .white)
            .padding(30)
        }
        .transition(.opacity.combined(with: .scale(scale: 1.08)))
        .onTapGesture { withAnimation { outcome = nil } }
    }

    private func handle(_ value: String) async {
        guard !busy, outcome == nil else { return }
        busy = true
        let o = await ScanOutcome.perform(api: session.api, eventId: event.id, qr: value, code: nil)
        busy = false
        withAnimation(.spring(duration: 0.35)) {
            outcome = o
            if let c = o.counts { counts = c; onCounts(c) }
        }
        // auto-continue after a moment so the queue keeps moving
        try? await Task.sleep(for: .seconds(o.kind == .ok ? 1.6 : 2.6))
        if outcome == o { withAnimation { outcome = nil } }
    }
}

extension View {
    /// Cuts the given shape out of this view.
    func reverseMask<Mask: View>(@ViewBuilder _ mask: () -> Mask) -> some View {
        self.mask {
            Rectangle()
                .overlay { mask().blendMode(.destinationOut) }
                .compositingGroup()
        }
    }
}
