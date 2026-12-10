import SwiftUI

struct LoginView: View {
    @Environment(Session.self) private var session
    @State private var isRegister = false
    @State private var name = ""
    @State private var email = "radit@gather.test"
    @State private var password = "password123"
    @State private var loading = false
    @State private var fieldErrors: [String: String] = [:]
    @State private var errorMessage: String?
    @FocusState private var focus: Field?

    enum Field { case name, email, password }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            Circle()
                .fill(Theme.accent.opacity(0.35))
                .frame(width: 360)
                .blur(radius: 90)
                .offset(x: 140, y: -320)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Image(systemName: "ticket.fill").font(.system(size: 40)).foregroundStyle(Theme.accent)
                        .padding(.top, 60)
                    Text(isRegister ? "Join the\ncommunity." : "Good things\nhappen together.")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .contentTransition(.opacity)
                    Text(isRegister ? "Create an account to register for events in seconds." : "Log in to find seminars and workshops near you.")
                        .foregroundStyle(.secondary)

                    VStack(spacing: 12) {
                        if isRegister {
                            field("Full name", text: $name, key: "name", icon: "person")
                                .focused($focus, equals: .name)
                                .textContentType(.name)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        field("Email", text: $email, key: "email", icon: "envelope")
                            .focused($focus, equals: .email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                        field("Password", text: $password, key: "password", icon: "lock", secure: true)
                            .focused($focus, equals: .password)
                            .textContentType(isRegister ? .newPassword : .password)
                    }

                    if let errorMessage, fieldErrors.isEmpty {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.red)
                    }

                    Button(action: submit) {
                        if loading { ProgressView().tint(.white) } else { Text(isRegister ? "Create account" : "Log in") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(loading)

                    Button {
                        withAnimation(.spring(duration: 0.4)) {
                            isRegister.toggle()
                            fieldErrors = [:]
                            errorMessage = nil
                            if isRegister { email = ""; password = "" }
                        }
                    } label: {
                        Text(isRegister ? "Already have an account? **Log in**" : "New here? **Create an account**")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)

                    if !isRegister {
                        VStack(spacing: 4) {
                            Text("Demo attendee: radit@gather.test")
                            Text("Demo staff (scanner): staff@gather.test")
                            Text("Password: password123")
                        }
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func field(_ title: String, text: Binding<String>, key: String, icon: String, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(.secondary).frame(width: 20)
                if secure { SecureField(title, text: text) } else { TextField(title, text: text) }
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(fieldErrors[key] == nil ? Theme.line : Theme.red))
            if let msg = fieldErrors[key] {
                Text(msg).font(.caption).foregroundStyle(Theme.red).padding(.leading, 6)
            }
        }
    }

    private func submit() {
        focus = nil
        fieldErrors = [:]
        errorMessage = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                if isRegister {
                    try await session.register(name: name.trimmingCharacters(in: .whitespaces), email: email, password: password)
                } else {
                    try await session.login(email: email, password: password)
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch let e as APIError {
                withAnimation { fieldErrors = e.fields; errorMessage = e.message }
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
