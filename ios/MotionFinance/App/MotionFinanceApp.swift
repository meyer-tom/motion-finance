import SwiftUI

@main
struct MotionFinanceApp: App {
    @State private var model = AppModel(baseURL: MotionFinanceApp.baseURL)
    @Environment(\.scenePhase) private var scenePhase

    /// Adresse du serveur, définie par API_BASE_URL dans les réglages du projet.
    private static var baseURL: URL {
        guard let text = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
              let url = URL(string: text), url.scheme != nil
        else { preconditionFailure("API_BASE_URL absente ou invalide") }
        return url
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .tint(Theme.accent)
                .environment(\.locale, Locale(identifier: "fr_FR"))
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: model.didEnterBackground()
            case .active: model.didBecomeActive()
            default: break
            }
        }
    }
}
