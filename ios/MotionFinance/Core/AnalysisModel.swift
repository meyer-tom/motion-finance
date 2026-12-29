import Foundation
import Observation

/// Répartition par catégorie d'une période, comparée à la précédente. Les virements en sont exclus.
@MainActor
@Observable
final class AnalysisModel {
    struct Request: Hashable {
        let period: Period
        let revision: Int
    }

    struct Slice: Identifiable, Hashable {
        let id: String
        let label: ItemLabel?
        let total: Decimal
        let share: Double
        /// Rang de couleur : les catégories au-delà du cinquième rang partagent le gris.
        let rank: Int

        var name: String { label?.name ?? "Sans catégorie" }
    }

    static let coloredRanks = 5
    private static let trendMonths = 6

    var period = Period()
    var type = OperationType.expense

    private(set) var summary: Summary?
    private(set) var previous: Summary?
    private(set) var trend: [MonthTotal] = []
    private(set) var errorMessage: String?

    private let ledger: Ledger

    init(ledger: Ledger) {
        self.ledger = ledger
    }

    var request: Request { Request(period: period, revision: ledger.changeCount) }

    var total: Decimal { amount(in: summary) }

    var slices: [Slice] {
        let totals = (summary?.categories ?? []).filter { $0.type == type }.sorted { $0.total > $1.total }
        let whole = max(NSDecimalNumber(decimal: total).doubleValue, 0.01)
        return totals.enumerated().map { index, item in
            Slice(
                id: item.category?.id ?? "none",
                label: item.category,
                total: item.total,
                share: NSDecimalNumber(decimal: item.total).doubleValue / whole,
                rank: min(index, Self.coloredRanks)
            )
        }
    }

    /// Écart avec la période précédente, ou nil s'il n'y a rien à comparer.
    var difference: Decimal? {
        guard summary != nil, let previous, amount(in: previous) > 0 else { return nil }
        return total - amount(in: previous)
    }

    /// Décalage du mois affiché dans l'historique, dont le dernier est le mois en cours.
    func offset(of month: MonthTotal) -> Int {
        (trend.firstIndex(of: month) ?? trend.count - 1) - (trend.count - 1)
    }

    func isSelected(_ month: MonthTotal) -> Bool {
        period.unit == .month && period.offset == offset(of: month)
    }

    func amount(of month: MonthTotal) -> Decimal {
        type == .income ? month.income : month.expenses
    }

    private func amount(in summary: Summary?) -> Decimal {
        (type == .income ? summary?.income : summary?.expenses) ?? 0
    }

    func load() async {
        let request = request
        let (from, to) = request.period.bounds()
        let (previousFrom, previousTo) = request.period.moved(by: -1).bounds()
        let client = ledger.client
        do {
            async let summary = client.summary(from: from, to: to, accountId: nil)
            async let previous = client.summary(from: previousFrom, to: previousTo, accountId: nil)
            async let trend = client.trend(months: Self.trendMonths)
            let loaded = try await (summary, previous, trend)
            guard !Task.isCancelled, request == self.request else { return }
            self.summary = loaded.0
            self.previous = loaded.1
            self.trend = loaded.2
            errorMessage = nil
        } catch {
            if !Task.isCancelled { errorMessage = ledger.report(error) }
        }
    }
}
