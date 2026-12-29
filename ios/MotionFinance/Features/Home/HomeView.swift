import SwiftUI

struct HomeView: View {
    let model: AppModel
    @Bindable var store: Ledger
    let onEdit: (EditTarget) -> Void
    let onAdd: () -> Void
    let onShowAll: () -> Void

    @State private var showsProfile = false
    @State private var validating: PendingOperation?

    var body: some View {
        VStack(spacing: 0) {
            HeroCard(store: store) { showsProfile = true }
            list
        }
        .background(Theme.background)
        .task(id: Ledger.Key(pageID: store.page.id, period: store.period)) {
            await store.loadVisible()
        }
        .sheet(isPresented: $showsProfile) {
            ProfileView(model: model, store: store)
        }
        .sheet(item: $validating) { item in
            DateSheet(
                title: "Quelle date ?",
                subtitle: "\(item.title), \(Money.format(item.amount, currency: store.currency))",
                verb: "Valider"
            ) { day in
                Task { await store.validate(item, on: day) }
            }
        }
    }

    // MARK: Liste

    private var list: some View {
        List {
            if let message = store.errorMessage {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(message)
                        Button("Réessayer") { Task { await store.refresh() } }
                            .font(.headline)
                    }
                }
                .listRowBackground(Theme.card)
            }
            if !store.visiblePending.isEmpty { pendingSection }
            recentSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, 20, for: .scrollContent)
        .contentMargins(.bottom, Theme.bottomClearance, for: .scrollContent)
        .toolbar(.hidden, for: .tabBar)
        .refreshable { await store.refresh() }
    }

    private var pendingSection: some View {
        Section {
            ForEach(store.visiblePending) { item in
                PendingRow(
                    item: item,
                    currency: store.currency,
                    onEdit: { onEdit(.pending(item)) },
                    onValidate: { validating = item }
                )
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button("Supprimer", systemImage: "trash", role: .destructive) {
                            Task { await store.delete(item) }
                        }
                    }
            }
            if let balance = store.page.balance {
                HStack {
                    Text("Solde une fois validées").foregroundStyle(.secondary)
                    Spacer()
                    Text(Money.format(balance + store.pendingNet, currency: store.currency))
                        .fontWeight(.semibold)
                }
                .font(.subheadline)
            }
        } header: {
            SectionHeader(
                title: "En attente",
                detail: Money.signed(store.pendingNet, currency: store.currency)
            )
        }
        .listRowBackground(Theme.card)
    }

    private var recentSection: some View {
        Section {
            if let recent = store.recent {
                if recent.isEmpty {
                    emptyState
                }
                ForEach(recent) { operation in
                    OperationRow(operation: operation, currency: store.currency) { onEdit(.operation(operation)) }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button("Supprimer", systemImage: "trash", role: .destructive) {
                                Task { await store.delete(operation) }
                            }
                        }
                }
            } else if store.errorMessage == nil {
                ForEach(0..<4, id: \.self) { _ in RowPlaceholder() }
            }
        } header: {
            SectionHeader(
                title: "Dernières opérations",
                actionTitle: store.recent?.isEmpty == false ? "Tout voir" : nil,
                action: onShowAll
            )
        }
        .listRowBackground(Theme.card)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rien sur cette période").font(.headline)
            Text("Vos opérations apparaîtront ici.").foregroundStyle(.secondary)
            if !store.accounts.isEmpty {
                Button("Ajouter une opération", action: onAdd)
                    .buttonStyle(.borderless)
                    .font(.headline)
                    .frame(minHeight: 44)
            }
        }
        .padding(.vertical, 6)
    }
}
