import SwiftUI

@main
struct GatherApp: App {
    @State private var session = Session()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task { await session.restore() }
        }
    }
}
