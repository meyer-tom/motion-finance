import Foundation
import Observation

/// Liste d'opérations filtrée et chargée au fil du défilement.
@MainActor
@Observable
final class OperationsModel {
    struct Request: Hashable {
        let query: OperationQuery
        let revision: Int
    }

    struct Group: Identifiable {
        let day: Day
        let items: [BankOperation]
        /// nil si la journée n'est pas entièrement chargée.
        let net: Decimal?

        var id: Day { day }
    }

    var accountId: String?
    var period: Period
    var type: OperationType?
    var search = ""

    private(set) var items: [BankOperation] = []
    private(set) var summary: Summary?
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    private(set) var canLoadMore = false

    private let categoryId: String?
    private let ledger: Ledger
    private var cursor: String?
    private var loaded: Request?

    init(ledger: Ledger, period: Period = Period(), type: OperationType? = nil, categoryId: String? = nil) {
        self.ledger = ledger
        self.period = period
        self.type = type
        self.categoryId = categoryId
    }

    private var term: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isSearching: Bool { !term.isEmpty }

    /// Une recherche porte sur toutes les périodes et tous les types.
    var request: Request {
        let bounds = period.bounds()
        return Request(
            query: OperationQuery(
                from: isSearching ? nil : bounds.from,
                to: isSearching ? nil : bounds.to,
                accountId: accountId,
                type: isSearching ? nil : type,
                categoryId: categoryId,
                search: isSearching ? term : nil
            ),
            revision: ledger.changeCount
        )
    }

    var pending: [PendingOperation] {
        guard categoryId == nil else { return [] }
        return ledger.pending.filter { item in
            guard accountId == nil || item.account.id == accountId else { return false }
            if isSearching {
                return item.title.localizedStandardContains(term)
                    || item.category?.name.localizedStandardContains(term) == true
            }
            return period.offset == 0 && (type == nil || type == item.type)
        }
    }

    var groups: [Group] {
        var days: [Day] = []
        var byDay: [Day: [BankOperation]] = [:]
        for item in items {
            if byDay[item.date] == nil { days.append(item.date) }
            byDay[item.date, default: []].append(item)
        }
        return days.map { day in
            let items = byDay[day] ?? []
            let isComplete = !canLoadMore || day != days.last
            let net = items.reduce(Decimal(0)) { total, item in
                switch item.type {
                case .income: total + item.amount
                case .expense: total - item.amount
                case .transfer: total
                }
            }
            return Group(day: day, items: items, net: isComplete && items.count > 1 ? net : nil)
        }
    }

    func load() async {
        let request = request
        if isSearching {
            // Attend une pause dans la frappe avant d'interroger le serveur.
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
        }
        do {
            let client = ledger.client
            async let page = client.operations(request.query)
            var totals: Summary?
            if let from = request.query.from, let to = request.query.to {
                totals = try await client.summary(from: from, to: to, accountId: request.query.accountId)
            }
            let first = try await page
            guard !Task.isCancelled, request == self.request else { return }
            items = first.items
            cursor = first.nextCursor
            canLoadMore = first.nextCursor != nil
            summary = totals ?? summary
            loaded = request
            hasLoaded = true
            errorMessage = nil
        } catch {
            if !Task.isCancelled { errorMessage = ledger.report(error) }
        }
    }

    /// Retire la ligne tout de suite ; elle revient si le serveur refuse.
    func delete(_ operation: BankOperation) async {
        items.removeAll { $0.id == operation.id }
        let revision = ledger.changeCount
        await ledger.delete(operation)
        if ledger.changeCount == revision { await load() }
    }

    func loadMore() async {
        guard let cursor, let request = loaded, request == self.request else { return }
        do {
            let page = try await ledger.client.operations(request.query, cursor: cursor)
            guard request == self.request, cursor == self.cursor else { return }
            let known = Set(items.map(\.id))
            items += page.items.filter { !known.contains($0.id) }
            self.cursor = page.nextCursor
            canLoadMore = page.nextCursor != nil
        } catch {
            if !Task.isCancelled { errorMessage = ledger.report(error) }
        }
    }
}
