import SwiftUI

struct RootView: View {
    @Environment(Session.self) private var session

    var body: some View {
        Group {
            if session.isRestoring {
                SplashView()
            } else if let user = session.user {
                MainTabs(user: user)
            } else {
                LoginView()
            }
        }
        .animation(.easeInOut(duration: 0.35), value: session.isLoggedIn)
        .animation(.easeInOut(duration: 0.35), value: session.isRestoring)
    }
}

private struct SplashView: View {
    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "ticket.fill").font(.system(size: 52)).foregroundStyle(Theme.accent)
                Text("gather").font(.system(size: 34, weight: .heavy, design: .rounded))
            }
        }
    }
}

private struct MainTabs: View {
    let user: User

    var body: some View {
        TabView {
            EventsView()
                .tabItem { Label("Explore", systemImage: "sparkles") }
            TicketsView()
                .tabItem { Label("Tickets", systemImage: "ticket") }
            if user.isStaff {
                StaffHomeView()
                    .tabItem { Label("Check-in", systemImage: "qrcode.viewfinder") }
            }
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
    }
}
