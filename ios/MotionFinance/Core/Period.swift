import Foundation

/// Période affichée : une unité et un décalage (0 = en cours, -1 = précédente).
struct Period: Hashable, Sendable {
    enum Unit: String, CaseIterable, Identifiable, Sendable {
        case week, month, quarter, year

        var id: Self { self }

        var name: String {
            switch self {
            case .week: "Semaine"
            case .month: "Mois"
            case .quarter: "Trimestre"
            case .year: "Année"
            }
        }
    }

    var unit: Unit = .month
    var offset = 0

    var canGoForward: Bool { offset < 0 }

    func moved(by step: Int) -> Period {
        Period(unit: unit, offset: min(0, offset + step))
    }

    /// Premier et dernier jour, inclus.
    func bounds(today: Day = .today) -> (from: Day, to: Day) {
        let calendar = Day.calendar
        let start: Date
        let end: Date

        switch unit {
        case .week:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today.date)?.start ?? today.date
            start = calendar.date(byAdding: .day, value: 7 * offset, to: thisWeek) ?? thisWeek
            end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        case .month, .quarter, .year:
            let length = unit == .month ? 1 : unit == .quarter ? 3 : 12
            let firstMonth = (today.month - 1) / length * length + 1
            let base = DateComponents(year: today.year, month: firstMonth, day: 1, hour: 12)
            let current = calendar.date(from: base) ?? today.date
            start = calendar.date(byAdding: .month, value: length * offset, to: current) ?? current
            let next = calendar.date(byAdding: .month, value: length, to: start) ?? start
            end = calendar.date(byAdding: .day, value: -1, to: next) ?? next
        }
        return (Day(start), Day(end))
    }

    /// « le mois précédent », pour les comparaisons.
    var previousName: String {
        switch unit {
        case .week: "la semaine précédente"
        case .month: "le mois précédent"
        case .quarter: "le trimestre précédent"
        case .year: "l’année précédente"
        }
    }

    func label(today: Day = .today) -> String {
        let (from, to) = bounds(today: today)
        switch unit {
        case .week:
            if offset == 0 { return "Cette semaine" }
            let pattern = from.month == to.month ? "d" : "d MMM"
            return "\(Day.format(from.date, pattern)) – \(Day.format(to.date, "d MMM"))"
        case .month:
            let text = Day.format(from.date, "LLLL yyyy")
            return text.prefix(1).uppercased() + text.dropFirst()
        case .quarter:
            return "T\((from.month - 1) / 3 + 1) \(from.year)"
        case .year:
            return String(from.year)
        }
    }
}
