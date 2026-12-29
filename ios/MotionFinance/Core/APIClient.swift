import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum APIError: LocalizedError, Equatable {
    case unauthorized
    case server(String)
    case unreachable

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Votre session a expiré, reconnectez-vous."
        case .server(let message): message
        case .unreachable: "Impossible de joindre le serveur. Vérifiez votre connexion."
        }
    }
}

/// Accès à l'API décrite dans docs/api.md.
struct APIClient: Sendable {
    let baseURL: URL
    var token: String?

    private struct Envelope<Value: Decodable>: Decodable {
        let data: Value
    }

    private struct Failure: Decodable {
        let error: String?
        let message: String?
    }

    private static let session: URLSession = {
        // Ni cookie ni cache : le jeton suffit, et les montants ne restent pas sur le disque.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 20
        return URLSession(configuration: configuration)
    }()

    // MARK: Connexion

    /// Renvoie le jeton signé à conserver dans le Trousseau.
    func signIn(email: String, password: String) async throws -> String {
        let body = ["email": email, "password": password]
        let (_, response) = try await send("POST", "api/auth/sign-in/email", body: body, isSignIn: true)
        guard let token = response.value(forHTTPHeaderField: "set-auth-token") else {
            throw APIError.server("Connexion impossible, réessayez.")
        }
        return token
    }

    func signOut() async throws {
        _ = try await send("POST", "api/auth/sign-out", body: [String: String]())
    }

    // MARK: Données

    func profile() async throws -> Profile { try await get("me") }

    func accounts() async throws -> [BankAccount] { try await get("accounts") }

    func summary(from: Day, to: Day, accountId: String?) async throws -> Summary {
        try await get("summary", query: ["from": from.text, "to": to.text, "accountId": accountId])
    }

    func pending() async throws -> [PendingOperation] { try await get("pending") }

    func operations(_ query: OperationQuery, cursor: String? = nil) async throws -> OperationPage {
        try await get("transactions", query: [
            "from": query.from?.text, "to": query.to?.text, "accountId": query.accountId,
            "type": query.type?.rawValue, "categoryId": query.categoryId, "search": query.search,
            "limit": String(query.limit), "cursor": cursor,
        ])
    }

    func categories() async throws -> [OperationCategory] { try await get("categories") }

    func recurringSuggestions() async throws -> [RecurringSuggestion] { try await get("recurring/suggestions") }

    func create(_ account: AccountDraft) async throws {
        _ = try await send("POST", "api/v1/accounts", body: account)
    }

    func update(accountId: String, _ account: AccountUpdate) async throws {
        _ = try await send("PUT", "api/v1/accounts/\(accountId)", body: account)
    }

    func deleteAccount(id: String) async throws {
        _ = try await send("DELETE", "api/v1/accounts/\(id)")
    }

    func trend(months: Int) async throws -> [MonthTotal] {
        try await get("trend", query: ["months": String(months)])
    }

    func create(_ draft: OperationDraft) async throws {
        let path = draft.date == nil ? "pending" : "transactions"
        _ = try await send("POST", "api/v1/\(path)", body: draft)
    }

    func update(operationId: String, _ draft: OperationDraft) async throws {
        _ = try await send("PUT", "api/v1/transactions/\(operationId)", body: draft)
    }

    func update(pendingId: String, _ draft: OperationDraft) async throws {
        _ = try await send("PUT", "api/v1/pending/\(pendingId)", body: draft)
    }

    func validatePending(id: String, on day: Day) async throws {
        _ = try await send("POST", "api/v1/pending/\(id)/validate", body: ["date": day])
    }

    func deleteOperation(id: String) async throws {
        _ = try await send("DELETE", "api/v1/transactions/\(id)")
    }

    func deletePending(id: String) async throws {
        _ = try await send("DELETE", "api/v1/pending/\(id)")
    }

    // MARK: Transport

    private func get<Value: Decodable>(_ path: String, query: [String: String?] = [:]) async throws -> Value {
        let (data, _) = try await send("GET", "api/v1/\(path)", query: query)
        do {
            return try JSONDecoder().decode(Envelope<Value>.self, from: data).data
        } catch {
            throw APIError.server("Réponse du serveur illisible.")
        }
    }

    private func send(
        _ method: String,
        _ path: String,
        query: [String: String?] = [:],
        body: (any Encodable)? = nil,
        isSignIn: Bool = false
    ) async throws -> (Data, HTTPURLResponse) {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        let items = query.compactMap { key, value in value.map { URLQueryItem(name: key, value: $0) } }
        if !items.isEmpty { components?.queryItems = items }
        guard let url = components?.url else { throw APIError.unreachable }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Le serveur refuse les connexions sans origine connue.
        request.setValue(origin, forHTTPHeaderField: "Origin")
        if let token, !isSignIn {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await Self.session.data(for: request)
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled {
                throw CancellationError()
            }
            throw APIError.unreachable
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.unreachable }

        switch http.statusCode {
        case 200..<300:
            return (data, http)
        case 401 where isSignIn:
            throw APIError.server("E-mail ou mot de passe incorrect.")
        case 401:
            throw APIError.unauthorized
        case 429:
            throw APIError.server("Trop de tentatives, patientez un instant.")
        default:
            let failure = try? JSONDecoder().decode(Failure.self, from: data)
            throw APIError.server(failure?.error ?? "Une erreur est survenue (\(http.statusCode)).")
        }
    }

    private var origin: String {
        var components = URLComponents()
        components.scheme = baseURL.scheme
        components.host = baseURL.host
        components.port = baseURL.port
        return components.string ?? baseURL.absoluteString
    }
}
