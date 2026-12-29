import Foundation

enum Money {
    static func format(_ amount: Decimal, currency: String = "EUR") -> String {
        amount.formatted(.currency(code: currency).locale(Locale(identifier: "fr_FR")))
            .replacingOccurrences(of: "-", with: "−")
    }

    /// Sans les centimes, pour les totaux et les graphiques.
    static func rounded(_ amount: Decimal, currency: String = "EUR") -> String {
        amount.formatted(
            .currency(code: currency).precision(.fractionLength(0)).locale(Locale(identifier: "fr_FR"))
        )
        .replacingOccurrences(of: "-", with: "−")
    }

    /// Avec un signe explicite : +2 650,00 € ou −41,90 €.
    static func signed(_ amount: Decimal, currency: String = "EUR") -> String {
        (amount > 0 ? "+" : "") + format(amount, currency: currency)
    }

    static func signed(_ amount: Decimal, type: OperationType, currency: String = "EUR") -> String {
        switch type {
        case .expense: signed(-amount, currency: currency)
        case .income: signed(amount, currency: currency)
        case .transfer: format(amount, currency: currency)
        }
    }
}
