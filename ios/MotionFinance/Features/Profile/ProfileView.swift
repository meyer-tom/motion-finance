import SwiftUI

struct ProfileView: View {
    @Bindable var model: AppModel
    let store: Ledger

    @Environment(\.dismiss) private var dismiss
    @State private var changesCode = false
    @State private var createsAccount = false
    @State private var editedAccount: BankAccount?
    @State private var confirmsSignOut = false

    var body: some View {
        NavigationStack {
            List {
                if let profile = store.profile {
                    Section {
                        HStack(spacing: 14) {
                            Text(profile.initials)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 56, height: 56)
                                .background(Theme.main, in: .circle)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(profile.fullName).font(.headline)
                                Text(profile.email).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Comptes") {
                    ForEach(store.accounts) { account in
                        Button { editedAccount = account } label: {
                            HStack {
                                AccountRow(account: account, currency: store.currency)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Modifier ou supprimer")
                    }
                    Button("Nouveau compte", systemImage: "plus") { createsAccount = true }
                }
                Section("Sécurité") {
                    if Biometrics.isAvailable {
                        Toggle("Ouvrir avec Face ID", systemImage: "faceid", isOn: $model.usesFaceID)
                    }
                    Button("Changer le code", systemImage: "lock") { changesCode = true }
                    Button("Verrouiller maintenant", systemImage: "power") {
                        dismiss()
                        model.lock()
                    }
                }
                Section {
                    Button(role: .destructive) {
                        confirmsSignOut = true
                    } label: {
                        Label {
                            Text("Se déconnecter")
                        } icon: {
                            Image(systemName: "rectangle.portrait.and.arrow.right").foregroundStyle(.red)
                        }
                    }
                }
            }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .confirmationDialog("Se déconnecter ?", isPresented: $confirmsSignOut, titleVisibility: .visible) {
                Button("Se déconnecter", role: .destructive) {
                    dismiss()
                    Task { await model.signOut() }
                }
            } message: {
                Text("Il faudra ressaisir votre mot de passe et choisir un nouveau code.")
            }
            .sheet(isPresented: $createsAccount) { AccountEditor(ledger: store) }
            .sheet(item: $editedAccount) { AccountEditor(ledger: store, account: $0) }
            .fullScreenCover(isPresented: $changesCode) {
                CreateCodeView(cancelTitle: "Annuler", onCancel: { changesCode = false }) { code in
                    model.changeCode(code)
                    changesCode = false
                }
            }
        }
    }
}
