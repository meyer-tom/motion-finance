import SwiftUI

struct LoginView: View {
    let model: AppModel

    @State private var email = ""
    @State private var password = ""
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    private var canSubmit: Bool {
        email.contains("@") && !password.isEmpty && !model.isSigningIn
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                form.padding(24)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .ignoresSafeArea(.container, edges: .top)
        .background(Theme.background)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 48))
                .padding(.bottom, 12)
                .accessibilityHidden(true)
            Text("Motion Finance").font(.largeTitle.weight(.semibold))
            Text("Vos comptes, à jour en quelques secondes.")
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 130, leading: 28, bottom: 32, trailing: 28))
        .background(Theme.heroGradient, in: .rect(bottomLeadingRadius: 40, bottomTrailingRadius: 40))
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Adresse e-mail", text: $email)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($focus, equals: .email)
                .onSubmit { focus = .password }
                .modifier(FieldStyle())

            SecureField("Mot de passe", text: $password)
                .textContentType(.password)
                .submitLabel(.go)
                .focused($focus, equals: .password)
                .onSubmit { submit() }
                .modifier(FieldStyle())

            if let message = model.loginMessage {
                Text(message).font(.subheadline).foregroundStyle(.red)
            } else {
                Text("Une seule fois : ensuite, un code suffit.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button(model.isSigningIn ? "Connexion…" : "Se connecter", action: submit)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canSubmit)

            Link("Mot de passe oublié ?", destination: model.webURL.appendingPathComponent("forgot-password"))
                .font(.callout.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private func submit() {
        guard canSubmit else { return }
        focus = nil
        Task { await model.signIn(email: email, password: password) }
    }
}

private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 20)
            .frame(minHeight: 54)
            .background(Theme.card, in: .capsule)
    }
}
