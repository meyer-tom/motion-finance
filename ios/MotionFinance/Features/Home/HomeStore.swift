import Foundation
import Observation

/// Données de l'accueil : une page « tous les comptes », puis une par compte.
@MainActor
@Observable
final class HomeStore {
    nonisolated static let allAccounts = "all"
    private static let recentLimit = 20

    struct Page: Identifiable, Hashable {
        let id: String
        let title: String
        let balance: Decimal?

        var accountId: String? { id == HomeStore.allAccounts ? nil : id }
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
    private(set) var pending: [PendingOperation] = []
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    private(set) var changeCount = 0

    var pageID: String? = HomeStore.allAccounts
    var period = Period()
    var toast: Toast?

    private var summaries: [Key: Summary] = [:]
    private var operations: [Key: [BankOperation]] = [:]

    private let client: APIClient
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
            async let pending = client.pending()
            let loaded = try await (profile, accounts, pending)
            self.profile = loaded.0
            self.accounts = loaded.1
            self.pending = loaded.2
            hasLoaded = true
            if !pages.contains(where: { $0.id == pageID }) { pageID = Self.allAccounts }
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
            from: from, to: to, accountId: current.accountId, limit: Self.recentLimit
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

    // MARK: Actions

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

    func undo(_ draft: OperationDraft) async {
        await change(toast: nil) { try await client.create(draft) }
    }

    /// Envoie une modification puis relit tout : le solde vient toujours du serveur.
    private func change(toast success: Toast?, _ action: () async throws -> Void) async {
        toast = nil
        do {
            try await action()
            changeCount += 1
            toast = success
        } catch APIError.unauthorized {
            onUnauthorized()
            return
        } catch {
            toast = Toast(message: error.localizedDescription)
        }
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
