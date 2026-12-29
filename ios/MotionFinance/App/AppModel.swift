import Foundation
import Observation

/// Parcours d'ouverture : connexion une seule fois, puis code ou Face ID.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case login, createCode, offerFaceID, locked, home
    }

    private static let faceIDKey = "faceID"
    private static let lockDelay: TimeInterval = 60

    private(set) var phase: Phase
    private(set) var policy: PinPolicy
    private(set) var isSigningIn = false
    var loginMessage: String?
    var usesFaceID: Bool {
        didSet { UserDefaults.standard.set(usesFaceID, forKey: Self.faceIDKey) }
    }

    private(set) var ledger: Ledger?

    private let vault = SessionVault()
    private let baseURL: URL
    private var backgroundedAt: Date?

    init(baseURL: URL) {
        self.baseURL = baseURL
        usesFaceID = UserDefaults.standard.bool(forKey: Self.faceIDKey)
        policy = vault.policy
        if vault.token != nil, vault.hasCode {
            phase = .locked
        } else {
            phase = .login
            vault.clear()
        }
    }

    var webURL: URL { baseURL }

    // MARK: Connexion

    func signIn(email: String, password: String) async {
        guard !isSigningIn else { return }
        isSigningIn = true
        loginMessage = nil
        defer { isSigningIn = false }
        do {
            let token = try await APIClient(baseURL: baseURL).signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            guard vault.save(token: token) else {
                loginMessage = "Impossible d’enregistrer la session sur cet iPhone."
                return
            }
            phase = .createCode
        } catch is CancellationError {
            return
        } catch {
            loginMessage = error.localizedDescription
        }
    }

    func signOut() async {
        let client = client
        close(message: nil)
        // La session locale est déjà effacée : un échec réseau ne bloque pas la déconnexion.
        try? await client.signOut()
    }

    private func close(message: String?) {
        vault.clear()
        ledger = nil
        usesFaceID = false
        policy = PinPolicy()
        loginMessage = message
        phase = .login
    }

    // MARK: Code

    func finishCreatingCode(_ code: String) {
        changeCode(code)
        if Biometrics.isAvailable {
            phase = .offerFaceID
        } else {
            open()
        }
    }

    func changeCode(_ code: String) {
        vault.save(code: code)
        policy = PinPolicy()
    }

    func cancelCreatingCode() {
        close(message: nil)
    }

    func finishFaceIDOffer(accepted: Bool) async {
        usesFaceID = accepted ? await Biometrics.authenticate() : false
        open()
    }

    /// Renvoie vrai si le code est bon. Au cinquième échec, il faut se reconnecter.
    func unlock(code: String) -> Bool {
        if vault.matches(code: code) {
            open()
            return true
        }
        policy.recordFailure()
        vault.save(policy: policy)
        if policy.isExhausted {
            close(message: "Trop d’essais : reconnectez-vous.")
        }
        return false
    }

    func unlockWithFaceID() async {
        guard phase == .locked, usesFaceID, Biometrics.isAvailable else { return }
        if await Biometrics.authenticate(), phase == .locked {
            open()
        }
    }

    func forgotCode() {
        close(message: "Reconnectez-vous pour choisir un nouveau code.")
    }

    func lock() {
        if phase == .home { phase = .locked }
    }

    private func open() {
        policy = PinPolicy()
        vault.save(policy: policy)
        if ledger == nil {
            ledger = Ledger(client: client) { [weak self] in
                self?.close(message: APIError.unauthorized.localizedDescription)
            }
        }
        phase = .home
    }

    // MARK: Mise en arrière-plan

    func didEnterBackground() {
        backgroundedAt = Date()
    }

    func didBecomeActive() {
        defer { backgroundedAt = nil }
        guard let backgroundedAt else { return }
        if Date().timeIntervalSince(backgroundedAt) >= Self.lockDelay {
            lock()
        }
    }

    private var client: APIClient {
        APIClient(baseURL: baseURL, token: vault.token)
    }
}
