import SwiftUI

struct HomeView: View {
    let model: AppModel
    @Bindable var store: HomeStore

    @State private var showsProfile = false
    @State private var validating: PendingOperation?

    var body: some View {
        VStack(spacing: 0) {
            HeroCard(store: store) { showsProfile = true }
            list
        }
        .background(Theme.background)
        .overlay(alignment: .bottom) { toast }
        .animation(.smooth(duration: 0.25), value: store.toast?.id)
        .sensoryFeedback(.success, trigger: store.changeCount)
        .task { await store.refresh() }
        .task(id: HomeStore.Key(pageID: store.page.id, period: store.period)) {
            await store.loadVisible()
        }
        .sheet(isPresented: $showsProfile) {
            ProfileView(model: model, store: store)
        }
        .sheet(item: $validating) { item in
            ValidateSheet(item: item, currency: store.currency) { day in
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
        .refreshable { await store.refresh() }
    }

    private var pendingSection: some View {
        Section {
            ForEach(store.visiblePending) { item in
                PendingRow(item: item, currency: store.currency) { validating = item }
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
                    Text("Aucune opération sur cette période.").foregroundStyle(.secondary)
                }
                ForEach(recent) { operation in
                    OperationRow(operation: operation, currency: store.currency)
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
            SectionHeader(title: "Dernières opérations")
        }
        .listRowBackground(Theme.card)
    }

    // MARK: Message

    @ViewBuilder
    private var toast: some View {
        if let toast = store.toast {
            HStack(spacing: 16) {
                Text(toast.message)
                Spacer(minLength: 0)
                if let draft = toast.restore {
                    Button("Annuler") { Task { await store.undo(draft) } }
                        .fontWeight(.semibold)
                        .frame(minHeight: 44)
                }
            }
            .font(.callout)
            .padding(.horizontal, 20)
            .frame(minHeight: 54)
            .background(.regularMaterial, in: .capsule)
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: toast.id) {
                try? await Task.sleep(for: .seconds(5))
                if !Task.isCancelled, store.toast?.id == toast.id { store.toast = nil }
            }
        }
    }
}
