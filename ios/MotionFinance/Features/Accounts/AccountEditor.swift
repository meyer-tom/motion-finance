import SwiftUI

/// Création d'un compte, ou modification et suppression si `account` est fourni.
struct AccountEditor: View {
    let ledger: Ledger
    let account: BankAccount?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var kind: BankAccount.Kind
    @State private var balanceText = ""
    @State private var isWorking = false
    @State private var confirmsDelete = false
    @State private var errorMessage: String?

    init(ledger: Ledger, account: BankAccount? = nil) {
        self.ledger = ledger
        self.account = account
        _name = State(initialValue: account?.name ?? "")
        _kind = State(initialValue: account?.type ?? (ledger.accounts.isEmpty ? .checking : .savings))
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// nil si la saisie n'est pas un montant.
    private var balance: Decimal? { balanceText.isEmpty ? 0 : Money.parse(balanceText) }

    private var canSave: Bool { !trimmedName.isEmpty && balance != nil && !isWorking }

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
                if let account { existing(account) } else { startingBalance }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle(account == nil ? "Nouveau compte" : "Modifier le compte")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(account == nil ? "Créer" : "Enregistrer", action: save).disabled(!canSave)
                }
            }
        }
        .interactiveDismissDisabled(isWorking)
    }

    private var startingBalance: some View {
        Section {
            TextField("0,00", text: $balanceText)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
        } header: {
            Text("Solde de départ")
        } footer: {
            Text("Il ne pourra plus être modifié : ensuite, le solde suit vos opérations.")
        }
    }

    @ViewBuilder
    private func existing(_ account: BankAccount) -> some View {
        Section {
            LabeledContent("Solde", value: Money.format(account.balance, currency: ledger.currency))
        } footer: {
            Text("Le solde suit vos opérations, il ne se modifie pas ici.")
        }
        Section {
            Button("Supprimer le compte", role: .destructive) { confirmsDelete = true }
                .disabled(isWorking)
                .confirmationDialog(
                    "Supprimer « \(account.name) » ?",
                    isPresented: $confirmsDelete,
                    titleVisibility: .visible
                ) {
                    Button("Supprimer définitivement", role: .destructive) { delete(account) }
                } message: {
                    Text("Ses opérations seront supprimées aussi. C’est irréversible.")
                }
        }
    }

    private func save() {
        guard let balance else { return }
        if let account {
            let update = AccountUpdate(name: trimmedName, type: kind, color: account.color, icon: account.icon)
            run { await ledger.updateAccount(id: account.id, update) }
        } else {
            let draft = AccountDraft(
                name: trimmedName,
                type: kind,
                startingBalance: balance,
                color: "#6d28d9",
                icon: kind == .savings ? "PiggyBank" : "Wallet"
            )
            run { await ledger.createAccount(draft) }
        }
    }

    private func delete(_ account: BankAccount) {
        run { await ledger.deleteAccount(id: account.id) }
    }

    /// Ferme la feuille si tout s'est bien passé, sinon affiche le message.
    private func run(_ action: @escaping @MainActor () async -> String?) {
        guard !isWorking else { return }
        isWorking = true
        Task {
            errorMessage = await action()
            isWorking = false
            if errorMessage == nil { dismiss() }
        }
    }
}
