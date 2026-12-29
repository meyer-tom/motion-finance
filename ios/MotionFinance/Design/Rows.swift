import SwiftUI

struct SectionHeader: View {
    let title: String
    var detail: String?
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.weight(.semibold)).foregroundStyle(Color.primary)
            Spacer()
            if let detail { Text(detail).font(.callout.weight(.medium)) }
            if let actionTitle {
                Button(actionTitle, action: action).font(.callout.weight(.medium))
            }
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

struct OperationRow: View {
    let operation: BankOperation
    let currency: String
    /// Faux quand la date est déjà le titre du groupe.
    var showsDate = true
    let onEdit: () -> Void

    private var detail: String {
        let place = operation.type == .transfer
            ? "\(operation.account.name) → \(operation.toAccount?.name ?? "compte supprimé")"
            : operation.category?.name ?? "Sans catégorie"
        return showsDate ? "\(operation.date.label()) · \(place)" : place
    }

    var body: some View {
        Button(action: onEdit) {
            RowContent(
                symbol: CategoryIcon.symbol(for: operation.category, type: operation.type),
                title: operation.title.isEmpty ? (operation.category?.name ?? "Opération") : operation.title,
                detail: detail,
                amount: Money.signed(operation.amount, type: operation.type, currency: currency),
                isIncome: operation.type == .income
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

struct PendingRow: View {
    let item: PendingOperation
    let currency: String
    let onEdit: () -> Void
    let onValidate: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onEdit) {
                RowContent(
                    symbol: CategoryIcon.symbol(for: item.category, type: item.type),
                    title: item.title,
                    detail: "\(item.category?.name ?? "Sans catégorie") · \(item.account.name)",
                    amount: Money.signed(item.amount, type: item.type, currency: currency),
                    isIncome: item.type == .income,
                    isPending: true
                )
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            Button(action: onValidate) {
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.background, in: .circle)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Valider \(item.title), choisir la date")
        }
    }
}

private struct RowContent: View {
    let symbol: String
    let title: String
    let detail: String
    let amount: String
    let isIncome: Bool
    var isPending = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .frame(width: 42, height: 42)
                .background {
                    if isPending {
                        Circle().strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    } else {
                        Circle().fill(Theme.background)
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium).lineLimit(2)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(amount)
                .fontWeight(.medium)
                .foregroundStyle(isIncome ? Theme.income : Color.primary)
                .fixedSize()
        }
        .padding(.vertical, 4)
    }
}

struct RowPlaceholder: View {
    var body: some View {
        RowContent(symbol: "tag", title: "Opération", detail: "Hier · Catégorie", amount: "−00,00 €", isIncome: false)
            .redacted(reason: .placeholder)
            .accessibilityHidden(true)
    }
}
