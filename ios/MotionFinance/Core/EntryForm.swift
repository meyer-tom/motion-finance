import Foundation

/// Saisie d'une opération : règles du clavier, des champs obligatoires et des valeurs par défaut.
struct EntryForm: Identifiable, Equatable, Sendable {
    enum Origin: Equatable, Sendable {
        case new
        case operation(String)
        case pending(String)
    }

    enum Key: Hashable, Sendable {
        case digit(Int), comma, delete
    }

    private static let maxDigits = 7

    let id = UUID()
    let origin: Origin
    private(set) var type: OperationType
    /// Texte saisi, avec une virgule : « 12,5 ».
    private(set) var amountText: String
    var title: String
    var categoryId: String?
    private(set) var accountId: String?
    private(set) var toAccountId: String?
    private(set) var isPending: Bool
    /// nil tant que la date reste à choisir.
    var day: Day?

    private var description: String?
    private let tags: [String]

    init(type: OperationType, accounts: [BankAccount], accountId: String? = nil) {
        origin = .new
        self.type = type
        amountText = ""
        title = ""
        let first = accounts.first { $0.type == .checking } ?? accounts.first
        self.accountId = accountId ?? first?.id
        isPending = false
        day = .today
        description = nil
        tags = []
        pickDestination(in: accounts)
    }

    init(_ operation: BankOperation) {
        origin = .operation(operation.id)
        type = operation.type
        amountText = Self.text(operation.amount)
        title = operation.title
        categoryId = operation.category?.id
        accountId = operation.account.id
        toAccountId = operation.toAccount?.id
        isPending = false
        day = operation.date
        description = operation.description
        tags = operation.tags
    }

    init(_ pending: PendingOperation) {
        origin = .pending(pending.id)
        type = pending.type
        amountText = Self.text(pending.amount)
        title = pending.title
        categoryId = pending.category?.id
        accountId = pending.account.id
        isPending = true
        day = nil
        description = pending.description
        tags = pending.tags
    }

    private static func text(_ amount: Decimal) -> String {
        let number = NSDecimalNumber(decimal: amount)
        let isWhole = number.doubleValue == number.doubleValue.rounded()
        return String(format: isWhole ? "%.0f" : "%.2f", number.doubleValue)
            .replacingOccurrences(of: ".", with: ",")
    }

    // MARK: Clavier

    var amount: Decimal {
        Decimal(string: amountText.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    mutating func press(_ key: Key) {
        let parts = amountText.split(separator: ",", omittingEmptySubsequences: false)
        switch key {
        case .delete:
            amountText = String(amountText.dropLast())
            if amountText == "0" { amountText = "" }
        case .comma:
            guard parts.count < 2 else { return }
            amountText = (amountText.isEmpty ? "0" : amountText) + ","
        case .digit(let digit):
            if parts.count == 2 {
                guard parts[1].count < 2 else { return }
            } else {
                guard amountText.count < Self.maxDigits, !(amountText.isEmpty && digit == 0) else { return }
            }
            amountText += String(digit)
        }
    }

    // MARK: Champs

    mutating func select(type newType: OperationType, accounts: [BankAccount]) {
        guard newType != type else { return }
        type = newType
        categoryId = nil
        if newType == .transfer {
            // Un virement a toujours une date.
            setPending(false)
            pickDestination(in: accounts)
        } else {
            toAccountId = nil
        }
    }

    mutating func select(accountId newId: String, accounts: [BankAccount]) {
        if type == .transfer, newId == toAccountId { toAccountId = accountId }
        accountId = newId
        pickDestination(in: accounts)
    }

    mutating func select(toAccountId newId: String) {
        if newId == accountId { accountId = toAccountId }
        toAccountId = newId
    }

    mutating func swapAccounts() {
        guard toAccountId != nil else { return }
        swap(&accountId, &toAccountId)
    }

    mutating func setPending(_ value: Bool) {
        guard value != isPending else { return }
        isPending = value
        if value {
            day = nil
        } else if origin == .new {
            day = .today
        }
        // Une opération déjà en attente n'a pas de date évidente : elle reste à choisir.
    }

    private mutating func pickDestination(in accounts: [BankAccount]) {
        guard type == .transfer, toAccountId == nil || toAccountId == accountId else { return }
        toAccountId = accounts.first { $0.id != accountId }?.id
    }

    /// Pré-remplit la saisie, sans toucher à la date.
    mutating func apply(_ suggestion: Suggestion, accounts: [BankAccount]) {
        select(type: suggestion.type, accounts: accounts)
        amountText = Self.text(suggestion.amount)
        title = suggestion.title
        categoryId = suggestion.categoryId
        description = suggestion.description
        if accounts.contains(where: { $0.id == suggestion.accountId }) { accountId = suggestion.accountId }
        if type == .transfer { toAccountId = suggestion.toAccountId }
        pickDestination(in: accounts)
    }

    // MARK: Enregistrement

    enum Field { case amount, account, destination, category, date }

    var missingField: Field? {
        if amount <= 0 { return .amount }
        if accountId == nil { return .account }
        if type == .transfer {
            if toAccountId == nil { return .destination }
        } else if categoryId == nil {
            return .category
        }
        return !isPending && day == nil ? .date : nil
    }

    /// Ce qu'il reste à remplir, ou nil si tout est prêt.
    var missing: String? {
        switch missingField {
        case .amount: "Saisissez un montant"
        case .account: "Choisissez un compte"
        case .destination: "Il faut un deuxième compte"
        case .category: "Choisissez une catégorie"
        case .date: "Choisissez une date"
        case nil: nil
        }
    }

    func draft(categories: [OperationCategory]) -> OperationDraft? {
        guard missing == nil, let accountId else { return nil }
        let typed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = categories.first { $0.id == categoryId }?.name ?? (type == .transfer ? "Virement" : "Opération")
        return OperationDraft(
            type: type,
            title: String((typed.isEmpty ? fallback : typed).prefix(100)),
            amount: amount,
            accountId: accountId,
            categoryId: type == .transfer ? nil : categoryId,
            toAccountId: type == .transfer ? toAccountId : nil,
            description: description,
            tags: tags,
            date: isPending ? nil : day
        )
    }
}
