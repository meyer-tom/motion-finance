import Foundation

/// Modèle récurrent, tel que l'API le propose (du plus probable au moins probable).
struct RecurringSuggestion: Decodable, Sendable {
    let id: String
    let name: String
    let type: OperationType
    let amount: Decimal
    let description: String?
    let categoryId: String?
    let accountId: String
    let toAccountId: String?
}

/// Proposition de pré-remplissage. Rien n'est jamais ajouté sans validation.
struct Suggestion: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let type: OperationType
    let amount: Decimal
    let categoryId: String?
    let accountId: String
    let toAccountId: String?
    let description: String?
    let isRecurring: Bool

    private static let maxHabits = 6

    init(_ recurring: RecurringSuggestion) {
        id = "recurring-\(recurring.id)"
        title = recurring.name
        type = recurring.type
        amount = recurring.amount
        categoryId = recurring.categoryId
        accountId = recurring.accountId
        toAccountId = recurring.toAccountId
        description = recurring.description
        isRecurring = true
    }

    private init(habit: BankOperation) {
        id = "habit-\(habit.id)"
        title = habit.title
        type = habit.type
        amount = habit.amount
        categoryId = habit.category?.id
        accountId = habit.account.id
        toAccountId = habit.toAccount?.id
        description = nil
        isRecurring = false
    }

    /// Les récurrentes d'abord, puis les opérations récentes les plus répétées, au dernier montant payé.
    static func list(recurring: [RecurringSuggestion], recent: [BankOperation], type: OperationType) -> [Suggestion] {
        let templates = recurring.filter { $0.type == type }.map(Suggestion.init)
        var known = Set(templates.map { $0.title.lowercased() })
        var counts: [String: Int] = [:]
        var latest: [BankOperation] = []

        for operation in recent where operation.type == type && !operation.title.isEmpty {
            let name = operation.title.lowercased()
            counts[name, default: 0] += 1
            if known.insert(name).inserted { latest.append(operation) }
        }
        let habits = latest.enumerated().sorted { left, right in
            let leftCount = counts[left.element.title.lowercased()] ?? 0
            let rightCount = counts[right.element.title.lowercased()] ?? 0
            return leftCount == rightCount ? left.offset < right.offset : leftCount > rightCount
        }
        return templates + habits.prefix(maxHabits).map { Suggestion(habit: $0.element) }
    }
}
