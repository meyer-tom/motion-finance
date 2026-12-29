import SwiftUI

extension BankAccount {
    var symbol: String { type.symbol }
}

extension BankAccount.Kind {
    var symbol: String { self == .savings ? "banknote" : "creditcard" }
    var title: String { self == .savings ? "Épargne" : "Courant" }
}

/// Ligne d'un compte : icône, nom et solde.
struct AccountRow: View {
    let account: BankAccount
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: account.symbol)
                .foregroundStyle(Theme.accent)
                .frame(width: 42, height: 42)
                .background(Theme.accent.opacity(0.12), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(account.name).fontWeight(.medium).lineLimit(1)
                Text(Money.format(account.balance, currency: currency))
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Choix d'un compte, avec la possibilité d'en créer un.
struct AccountSheet: View {
    let title: String
    let ledger: Ledger
    let selectedID: String?
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var createsAccount = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title2.weight(.semibold)).padding(.bottom, 8)
                ForEach(ledger.accounts) { account in row(account) }
                Button("Nouveau compte", systemImage: "plus") { createsAccount = true }
                    .font(.headline)
                    .frame(minHeight: 52)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 28, leading: 20, bottom: 20, trailing: 20))
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $createsAccount) { NewAccountSheet(ledger: ledger) }
    }

    private func row(_ account: BankAccount) -> some View {
        let isSelected = account.id == selectedID
        return Button {
            onSelect(account.id)
            dismiss()
        } label: {
            HStack {
                AccountRow(account: account, currency: ledger.currency)
                if isSelected {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.accent)
                }
            }
            .padding(12)
            .background(Theme.card, in: .rect(cornerRadius: 24))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
