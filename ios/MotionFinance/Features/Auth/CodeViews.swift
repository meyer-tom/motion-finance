import SwiftUI

struct CreateCodeView: View {
    let cancelTitle: String
    let onCancel: () -> Void
    let onDone: (String) -> Void

    @State private var first: String?
    @State private var mismatch = 0

    private var note: String {
        if first != nil { return "Saisissez-le une seconde fois" }
        return mismatch > 0 ? "Les codes sont différents, recommencez" : "Il ouvrira l’app sur cet iPhone"
    }

    var body: some View {
        CodePad(
            title: first == nil ? "Choisissez un code" : "Confirmez votre code",
            note: note,
            linkTitle: cancelTitle,
            onLink: onCancel
        ) { code in
            guard let expected = first else {
                first = code
                return
            }
            if code == expected {
                onDone(code)
            } else {
                first = nil
                mismatch += 1
            }
        }
        .sensoryFeedback(.error, trigger: mismatch)
    }
}

struct LockView: View {
    let model: AppModel

    @State private var failures = 0

    var body: some View {
        CodePad(
            title: "Bonjour",
            note: model.policy.failures > 0 ? model.policy.message : "Entrez votre code",
            linkTitle: "Code oublié ?",
            onFaceID: model.usesFaceID && Biometrics.isAvailable ? { askFaceID() } : nil,
            onLink: { model.forgotCode() }
        ) { code in
            if !model.unlock(code: code) { failures += 1 }
        }
        .sensoryFeedback(.error, trigger: failures)
        .task { await model.unlockWithFaceID() }
    }

    private func askFaceID() {
        Task { await model.unlockWithFaceID() }
    }
}

struct FaceIDOfferView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "faceid")
                .font(.system(size: 96, weight: .light))
                .padding(.bottom, 20)
                .accessibilityHidden(true)
            Text("Ouvrir avec Face ID ?").font(.largeTitle.weight(.semibold))
            Text("Un regard suffira pour retrouver vos comptes. Votre code restera utilisable.")
            Spacer()
            Button("Activer Face ID") { answer(true) }
                .buttonStyle(PrimaryButtonStyle(background: .white, foreground: Theme.main))
            Button("Plus tard") { answer(false) }
                .font(.headline)
                .buttonStyle(.plain)
                .frame(minHeight: 48)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Theme.heroGradient.ignoresSafeArea())
    }

    private func answer(_ accepted: Bool) {
        Task { await model.finishFaceIDOffer(accepted: accepted) }
    }
}
