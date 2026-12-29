import Foundation
import Observation

/// Données partagées par les écrans, et toutes les modifications.
/// L'accueil a une page « tous les comptes », puis une par compte.
@MainActor
@Observable
final class Ledger {
    nonisolated static let allAccounts = "all"
    private static let recentLimit = 5

    struct Page: Identifiable, Hashable {
        let id: String
        let title: String
        let balance: Decimal?

        var accountId: String? { id == Ledger.allAccounts ? nil : id }
    }

    struct Key: Hashable {
        let pageID: String
        let period: Period
    }

    struct Toast: Identifiable {
        let id = UUID()
        let message: String
        var restore: OperationDraft?
    }

    private(set) var profile: Profile?
    private(set) var accounts: [BankAccount] = []
    private(set) var categories: [OperationCategory] = []
    private(set) var pending: [PendingOperation] = []
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    /// Augmente à chaque modification : les autres écrans rechargent alors leurs données.
    private(set) var changeCount = 0

    var pageID: String? = Ledger.allAccounts
    var period = Period()
    var toast: Toast?

    private var recurring: [RecurringSuggestion] = []
    private var habits: [BankOperation] = []
    private var summaries: [Key: Summary] = [:]
    private var operations: [Key: [BankOperation]] = [:]

    let client: APIClient
    private let onUnauthorized: @MainActor () -> Void

    init(client: APIClient, onUnauthorized: @escaping @MainActor () -> Void) {
        self.client = client
        self.onUnauthorized = onUnauthorized
    }

    // MARK: Lecture

    var currency: String { profile?.currency ?? "EUR" }

    var pages: [Page] {
        let total = Page(
            id: Self.allAccounts,
            title: "Solde total",
            balance: hasLoaded ? accounts.reduce(0) { $0 + $1.balance } : nil
        )
        return [total] + accounts.map { Page(id: $0.id, title: $0.name, balance: $0.balance) }
    }

    var page: Page { pages.first { $0.id == pageID } ?? pages[0] }

    func summary(for page: Page) -> Summary? {
        summaries[Key(pageID: page.id, period: period)]
    }

    /// nil tant que la période n'a pas été chargée.
    var recent: [BankOperation]? {
        operations[Key(pageID: page.id, period: period)]
    }

    /// Une opération en attente n'a pas de date : elle ne concerne que la période en cours.
    var visiblePending: [PendingOperation] {
        guard period.offset == 0 else { return [] }
        return pending.filter { page.accountId == nil || $0.account.id == page.accountId }
    }

    var pendingNet: Decimal { visiblePending.reduce(0) { $0 + $1.signedAmount } }

    // MARK: Chargement

    func refresh() async {
        await perform {
            async let profile = client.profile()
            async let accounts = client.accounts()
            async let categories = client.categories()
            async let pending = client.pending()
            let loaded = try await (profile, accounts, categories, pending)
            self.profile = loaded.0
            self.accounts = loaded.1
            self.categories = loaded.2
            self.pending = loaded.3
            // L'accueil s'ouvre sur le compte courant, et y revient si le compte affiché disparaît.
            if !hasLoaded || !pages.contains(where: { $0.id == pageID }) {
                pageID = self.accounts.first { $0.type == .checking }?.id ?? Self.allAccounts
            }
            hasLoaded = true
            try await loadPeriod(reloadsAll: true)
        }
    }

    /// Charge la page affichée, puis les totaux des autres pour que le glissement soit immédiat.
    func loadVisible() async {
        guard hasLoaded else { return }
        await perform { try await loadPeriod() }
    }

    private func loadPeriod(reloadsAll: Bool = false) async throws {
        let period = period
        let current = page
        let (from, to) = period.bounds()
        let client = client

        async let list = client.operations(
            OperationQuery(from: from, to: to, accountId: current.accountId, limit: Self.recentLimit)
        )
        let missing = pages.filter {
            reloadsAll || $0.id == current.id || summaries[Key(pageID: $0.id, period: period)] == nil
        }
        let totals = try await withThrowingTaskGroup(of: (String, Summary).self) { group in
            for page in missing {
                let id = page.id
                let accountId = page.accountId
                group.addTask {
                    (id, try await client.summary(from: from, to: to, accountId: accountId))
                }
            }
            return try await group.reduce(into: [String: Summary]()) { $0[$1.0] = $1.1 }
        }
        let items = try await list.items

        for (id, summary) in totals {
            summaries[Key(pageID: id, period: period)] = summary
        }
        operations[Key(pageID: current.id, period: period)] = items
    }

    /// Facultatif : en cas d'échec, le formulaire s'ouvre simplement sans suggestion.
    func loadSuggestions() async {
        let client = client
        async let recurring = client.recurringSuggestions()
        async let recent = client.operations(OperationQuery())
        if let loaded = try? await recurring { self.recurring = loaded }
        if let loaded = try? await recent { habits = loaded.items }
    }

    func suggestions(for type: OperationType) -> [Suggestion] {
        Suggestion.list(recurring: recurring, recent: habits, type: type)
    }

    // MARK: Actions

    // Ces trois actions renvoient un message en cas d'échec, pour laisser le formulaire ouvert.

    func createAccount(_ draft: AccountDraft) async -> String? {
        await attempt("Compte ajouté") { try await client.create(draft) }
    }

    func updateAccount(id: String, _ update: AccountUpdate) async -> String? {
        await attempt("Compte modifié") { try await client.update(accountId: id, update) }
    }

    /// Supprime aussi les opérations du compte, côté serveur.
    func deleteAccount(id: String) async -> String? {
        await attempt("Compte supprimé") { try await client.deleteAccount(id: id) }
    }

    private func attempt(_ success: String, _ action: () async throws -> Void) async -> String? {
        do {
            try await action()
        } catch {
            return report(error)
        }
        await didChange(toast: Toast(message: success))
        return nil
    }

    func delete(_ operation: BankOperation) async {
        for (key, items) in operations {
            operations[key] = items.filter { $0.id != operation.id }
        }
        await change(toast: Toast(message: "Opération supprimée", restore: OperationDraft(operation))) {
            try await client.deleteOperation(id: operation.id)
        }
    }

    func delete(_ item: PendingOperation) async {
        pending.removeAll { $0.id == item.id }
        await change(toast: Toast(message: "Opération supprimée", restore: OperationDraft(item))) {
            try await client.deletePending(id: item.id)
        }
    }

    func validate(_ item: PendingOperation, on day: Day) async {
        pending.removeAll { $0.id == item.id }
        await change(toast: Toast(message: "Validée : \(day.label().lowercased())")) {
            try await client.validatePending(id: item.id, on: day)
        }
    }

    /// Enregistre le formulaire. Renvoie un message en cas d'échec, pour le laisser ouvert.
    func save(_ form: EntryForm) async -> String? {
        guard let draft = form.draft(categories: categories) else { return form.missing }
        do {
            switch (form.origin, draft.date) {
            case (.new, _):
                try await client.create(draft)
            case (.operation(let id), .some):
                try await client.update(operationId: id, draft)
            case (.pending(let id), nil):
                try await client.update(pendingId: id, draft)
            case (.pending(let id), .some(let day)) where draft.type != .transfer:
                try await client.update(pendingId: id, draft)
                try await client.validatePending(id: id, on: day)
            case (.pending(let id), .some):
                try await client.create(draft)
                try await client.deletePending(id: id)
            case (.operation(let id), nil):
                try await client.create(draft)
                try await client.deleteOperation(id: id)
            }
        } catch {
            return report(error)
        }
        let message = form.origin == .new
            ? (draft.date == nil ? "Mise en attente" : "Opération ajoutée")
            : "Opération modifiée"
        await didChange(toast: Toast(message: message))
        return nil
    }

    /// Message à afficher, après avoir géré une session expirée.
    func report(_ error: Error) -> String? {
        if error is CancellationError { return nil }
        if error as? APIError == .unauthorized { onUnauthorized() }
        return error.localizedDescription
    }

    func undo(_ draft: OperationDraft) async {
        await change(toast: nil) { try await client.create(draft) }
    }

    /// Envoie une modification puis relit tout : le solde vient toujours du serveur.
    private func change(toast success: Toast?, _ action: () async throws -> Void) async {
        toast = nil
        do {
            try await action()
            await didChange(toast: success)
        } catch APIError.unauthorized {
            onUnauthorized()
        } catch {
            toast = Toast(message: error.localizedDescription)
            await refresh()
        }
    }

    private func didChange(toast message: Toast?) async {
        changeCount += 1
        toast = message
        // Les autres périodes et comptes en mémoire ne sont plus à jour.
        summaries = summaries.filter { $0.key.period == period }
        operations = operations.filter { $0.key == Key(pageID: page.id, period: period) }
        await refresh()
    }

    private func perform(_ action: () async throws -> Void) async {
        do {
            try await action()
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch APIError.unauthorized {
            onUnauthorized()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
