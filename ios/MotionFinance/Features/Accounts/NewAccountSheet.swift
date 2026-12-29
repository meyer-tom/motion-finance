import SwiftUI

struct NewAccountSheet: View {
    let ledger: Ledger

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var kind = BankAccount.Kind.savings
    @State private var balanceText = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// nil si la saisie n'est pas un montant.
    private var balance: Decimal? { balanceText.isEmpty ? 0 : Money.parse(balanceText) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom, par exemple Livret A", text: $name)
                    Picker("Type", selection: $kind) {
                        Text(BankAccount.Kind.checking.title).tag(BankAccount.Kind.checking)
                        Text(BankAccount.Kind.savings.title).tag(BankAccount.Kind.savings)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    TextField("0,00", text: $balanceText)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                } header: {
                    Text("Solde de départ")
                } footer: {
                    Text("Il ne pourra plus être modifié : ensuite, le solde suit vos opérations.")
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Nouveau compte")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer", action: save)
                        .disabled(trimmedName.isEmpty || balance == nil || isSaving)
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
    }

    private func save() {
        guard let balance, !isSaving else { return }
        isSaving = true
        let draft = AccountDraft(
            name: trimmedName,
            type: kind,
            startingBalance: balance,
            color: "#6d28d9",
            icon: kind == .savings ? "PiggyBank" : "Wallet"
        )
        Task {
            errorMessage = await ledger.createAccount(draft)
            isSaving = false
            if errorMessage == nil { dismiss() }
        }
    }
}
