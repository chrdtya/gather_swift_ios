import SwiftUI

enum Theme {
    static let bg = Color(hex: "#0B0B12")
    static let surface = Color(hex: "#15151F")
    static let surfaceHi = Color(hex: "#1E1E2B")
    static let line = Color.white.opacity(0.08)
    static let accent = Color(hex: "#7C7CFF")
    static let green = Color(hex: "#34D399")
    static let amber = Color(hex: "#FBBF24")
    static let red = Color(hex: "#F87171")
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Int {
    var rupiah: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        return "Rp" + (f.string(from: NSNumber(value: self)) ?? "\(self)")
    }
}

extension Date {
    var dayMonth: String { formatted(.dateTime.day().month(.abbreviated)) }
    var weekdayDayMonth: String { formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }
    var time: String { formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()) }
    var full: String { formatted(.dateTime.weekday(.wide).day().month(.wide).year()) }
}

/// Category → SF Symbol.
func symbol(for category: String) -> String {
    switch category {
    case "Tech": return "chevron.left.forwardslash.chevron.right"
    case "Design": return "paintpalette.fill"
    case "Business": return "chart.line.uptrend.xyaxis"
    case "Career": return "briefcase.fill"
    default: return "sparkles"
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.accent
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct ErrorBanner: View {
    let message: String
    var retry: (() -> Void)?
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(.secondary)
            Text(message).multilineTextAlignment(.center).foregroundStyle(.secondary)
            if let retry { Button("Try again", action: retry).fontWeight(.semibold) }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
