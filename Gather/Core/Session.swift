import Foundation
import Observation

@MainActor
@Observable
final class Session {
    let api = API()
    var user: User?
    var isRestoring = true
    /// Bumped whenever tickets change so lists can reload.
    var ticketsVersion = 0

    var isLoggedIn: Bool { user != nil }

    func restore() async {
        defer { isRestoring = false }
        guard let token = Keychain.read("token") else { return }
        api.token = token
        do {
            user = try await api.me().user
        } catch let e as APIError where e.status == 401 {
            signOut()
        } catch {
            // offline: keep the token, ask again later
            api.token = nil
        }
    }

    func login(email: String, password: String) async throws {
        apply(try await api.login(email: email, password: password))
    }

    func register(name: String, email: String, password: String) async throws {
        apply(try await api.register(name: name, email: email, password: password))
    }

    func signOut() {
        Keychain.delete("token")
        api.token = nil
        user = nil
    }

    func ticketsChanged() { ticketsVersion += 1 }

    private func apply(_ r: AuthResponse) {
        api.token = r.token
        Keychain.save(r.token, for: "token")
        user = r.user
    }
}
