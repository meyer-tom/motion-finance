import Foundation

enum OperationType: String, Codable, Sendable {
    case expense = "EXPENSE"
    case income = "INCOME"
    case transfer = "TRANSFER"
}

struct ItemLabel: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let icon: String
    let color: String
}

struct Profile: Codable, Equatable, Sendable {
    let id: String
    let email: String
    let firstName: String
    let lastName: String
    let currency: String

    var fullName: String { "\(firstName) \(lastName)" }
    var initials: String { "\(firstName.prefix(1))\(lastName.prefix(1))".uppercased() }
}

struct BankAccount: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case checking = "CHECKING"
        case savings = "SAVINGS"
    }

    let id: String
    let name: String
    let type: Kind
    let icon: String
    let color: String
    let balance: Decimal
}

struct AccountDraft: Encodable, Sendable {
    let name: String
    let type: BankAccount.Kind
    let startingBalance: Decimal
    let color: String
    let icon: String
}

struct AccountUpdate: Encodable, Sendable {
    let name: String
    let type: BankAccount.Kind
    let color: String
    let icon: String
}

/// Opération datée : elle compte dans le solde.
struct BankOperation: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let type: OperationType
    let title: String
    let amount: Decimal
    let date: Day
    let description: String?
    let tags: [String]
    let category: ItemLabel?
    let account: ItemLabel
    let toAccount: ItemLabel?
}

/// Opération en attente : sans date, hors solde.
struct PendingOperation: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let type: OperationType
    let title: String
    let amount: Decimal
    let description: String?
    let tags: [String]
    let category: ItemLabel?
    let account: ItemLabel

    var signedAmount: Decimal { type == .income ? amount : -amount }
}

struct PendingTotal: Codable, Equatable, Sendable {
    let count: Int
    let net: Decimal
}

struct Summary: Codable, Equatable, Sendable {
    let income: Decimal
    let expenses: Decimal
    let transfers: Decimal
    let categories: [CategoryTotal]
    let pending: PendingTotal
}

struct CategoryTotal: Codable, Equatable, Sendable {
    let type: OperationType
    let category: ItemLabel?
    let count: Int
    let total: Decimal
}

struct OperationCategory: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let icon: String
    let type: OperationType
    let isHidden: Bool
}

struct MonthTotal: Codable, Equatable, Identifiable, Sendable {
    /// AAAA-MM
    let month: String
    let income: Decimal
    let expenses: Decimal

    var id: String { month }
}

struct OperationQuery: Hashable, Sendable {
    var from: Day?
    var to: Day?
    var accountId: String?
    var type: OperationType?
    var categoryId: String?
    var search: String?
    var limit = 50
}

struct OperationPage: Codable, Sendable {
    let items: [BankOperation]
    let nextCursor: String?
}

/// Corps envoyé pour créer une opération, datée ou en attente.
struct OperationDraft: Encodable, Sendable {
    let type: OperationType
    let title: String
    let amount: Decimal
    let accountId: String
    let categoryId: String?
    let toAccountId: String?
    let description: String?
    let tags: [String]
    var date: Day?

    init(
        type: OperationType, title: String, amount: Decimal, accountId: String,
        categoryId: String?, toAccountId: String?, description: String?, tags: [String], date: Day?
    ) {
        self.type = type
        self.title = title
        self.amount = amount
        self.accountId = accountId
        self.categoryId = categoryId
        self.toAccountId = toAccountId
        self.description = description
        self.tags = tags
        self.date = date
    }

    init(_ operation: BankOperation) {
        type = operation.type
        title = operation.title
        amount = operation.amount
        accountId = operation.account.id
        categoryId = operation.category?.id
        toAccountId = operation.toAccount?.id
        description = operation.description
        tags = operation.tags
        date = operation.date
    }

    init(_ pending: PendingOperation) {
        type = pending.type
        title = pending.title
        amount = pending.amount
        accountId = pending.account.id
        categoryId = pending.category?.id
        toAccountId = nil
        description = pending.description
        tags = pending.tags
        date = nil
    }
}
