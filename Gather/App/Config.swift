import Foundation

enum Config {
    /// Simulator reaches the Mac's localhost directly.
    /// On a real iPhone use your Mac's LAN IP, e.g. "http://192.168.1.10:3000/api"
    /// (both devices on the same Wi-Fi; the API listens on 0.0.0.0).
    static let baseURL = URL(string: "http://127.0.0.1:3000/api")!
}
