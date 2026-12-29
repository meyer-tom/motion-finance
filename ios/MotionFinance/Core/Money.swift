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

    /// Lit « 1 250,50 » ou « -20 ». Renvoie nil si ce n'est pas un montant.
    static func parse(_ text: String) -> Decimal? {
        let plain = text
            .filter { !$0.isWhitespace }
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: ".")
        guard plain.wholeMatch(of: #/-?\d{1,8}(\.\d{1,2})?/#) != nil else { return nil }
        return Decimal(string: plain, locale: Locale(identifier: "en_US_POSIX"))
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
