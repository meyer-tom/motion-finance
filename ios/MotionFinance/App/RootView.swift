import SwiftUI

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            screen
            if scenePhase != .active, model.phase == .home {
                // Masque les montants dans le sélecteur d'apps.
                Theme.heroGradient.ignoresSafeArea()
            }
        }
        .animation(.smooth(duration: 0.3), value: model.phase)
    }

    @ViewBuilder
    private var screen: some View {
        switch model.phase {
        case .login:
            LoginView(model: model)
        case .createCode:
            CreateCodeView(
                cancelTitle: "Annuler",
                onCancel: { model.cancelCreatingCode() },
                onDone: { model.finishCreatingCode($0) }
            )
        case .offerFaceID:
            FaceIDOfferView(model: model)
        case .locked:
            LockView(model: model)
        case .home:
            if let ledger = model.ledger {
                MainView(model: model, ledger: ledger)
            }
        }
    }
}
