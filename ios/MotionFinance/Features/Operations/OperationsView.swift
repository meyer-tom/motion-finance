import SwiftUI

struct OperationsView: View {
    let ledger: Ledger
    @Bindable var model: OperationsModel
    /// Nom de la catégorie quand la page est ouverte depuis l'analyse.
    var categoryName: String?
    let onEdit: (EditTarget) -> Void

    @State private var validating: PendingOperation?

    private static let types: [(OperationType, String)] = [
        (.income, "Revenus"), (.expense, "Dépenses"), (.transfer, "Virements"),
    ]

    var body: some View {
        if categoryName == nil {
            list.searchable(
                text: $model.search,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Rechercher"
            )
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if !model.isSearching { controls }
            if let message = model.errorMessage { failure(message) }
            if !model.pending.isEmpty { pendingSection }
            if model.hasLoaded {
                ForEach(model.groups) { group in daySection(group) }
                if model.canLoadMore, model.errorMessage == nil { nextPage }
                if model.items.isEmpty, model.pending.isEmpty { empty }
            } else if model.errorMessage == nil {
                Section { ForEach(0..<6, id: \.self) { _ in RowPlaceholder() } }
                    .listRowBackground(Theme.card)
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(16)
        .contentMargins(.bottom, Theme.bottomClearance, for: .scrollContent)
        .toolbar(.hidden, for: .tabBar)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(categoryName ?? "Opérations")
        .refreshable {
            await ledger.refresh()
            await model.load()
        }
        .task(id: model.request) { await model.load() }
        .sheet(item: $validating) { item in
            DateSheet(
                title: "Quelle date ?",
                subtitle: "\(item.title), \(Money.format(item.amount, currency: ledger.currency))",
                verb: "Valider"
            ) { day in
                Task { await ledger.validate(item, on: day) }
            }
        }
    }

    // MARK: Filtres

    private var controls: some View {
        Section {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    accountMenu
                    PeriodPicker(period: $model.period)
                }
                if categoryName == nil {
                    HStack(spacing: 8) {
                        ForEach(Self.types, id: \.0) { type, name in typeTile(type, name) }
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var accountMenu: some View {
        Menu {
            Picker("Compte", selection: $model.accountId) {
                Text("Tous les comptes").tag(String?.none)
                ForEach(ledger.accounts) { Text($0.name).tag(Optional($0.id)) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(ledger.accounts.first { $0.id == model.accountId }?.name ?? "Tous").lineLimit(1)
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Theme.card, in: .capsule)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 130, alignment: .leading)
        .accessibilityLabel("Changer de compte")
    }

    private func typeTile(_ type: OperationType, _ name: String) -> some View {
        let isSelected = model.type == type
        return Button { model.type = isSelected ? nil : type } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.footnote).foregroundStyle(Color.secondary)
                Text(Money.rounded(total(type), currency: ledger.currency))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(type == .income ? Theme.income : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .redacted(reason: model.summary == nil ? .placeholder : [])
            }
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .padding(.horizontal, 14)
            .background(Theme.card, in: .rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(Theme.accent, lineWidth: isSelected ? 2 : 0)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func total(_ type: OperationType) -> Decimal {
        guard let summary = model.summary else { return 0 }
        return switch type {
        case .income: summary.income
        case .expense: summary.expenses
        case .transfer: summary.transfers
        }
    }

    // MARK: Sections

    private var pendingSection: some View {
        Section {
            ForEach(model.pending) { item in
                PendingRow(
                    item: item,
                    currency: ledger.currency,
                    onEdit: { onEdit(.pending(item)) },
                    onValidate: { validating = item }
                )
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button("Supprimer", systemImage: "trash", role: .destructive) {
                        Task { await ledger.delete(item) }
                    }
                }
            }
        } header: {
            dayHeader("En attente", net: nil)
        }
        .listRowBackground(Theme.card)
    }

    private func daySection(_ group: OperationsModel.Group) -> some View {
        Section {
            ForEach(group.items) { operation in
                OperationRow(operation: operation, currency: ledger.currency, showsDate: false) {
                    onEdit(.operation(operation))
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button("Supprimer", systemImage: "trash", role: .destructive) {
                        Task { await model.delete(operation) }
                    }
                }
            }
        } header: {
            dayHeader(group.day.heading(), net: group.net)
        }
        .listRowBackground(Theme.card)
    }

    private func dayHeader(_ title: String, net: Decimal?) -> some View {
        HStack {
            Text(title).foregroundStyle(Color.primary)
            Spacer()
            if let net { Text(Money.signed(net, currency: ledger.currency)) }
        }
        .font(.subheadline.weight(.semibold))
        .textCase(nil)
    }

    private var nextPage: some View {
        Section {
            RowPlaceholder().task(id: model.items.count) { await model.loadMore() }
        }
        .listRowBackground(Theme.card)
    }

    private var empty: some View {
        ContentUnavailableView(
            model.isSearching ? "Aucun résultat" : "Rien sur cette période",
            systemImage: model.isSearching ? "magnifyingglass" : "tray",
            description: Text(model.isSearching ? "Essayez un autre mot." : "Changez de période ou de filtre.")
        )
        .listRowBackground(Color.clear)
    }

    private func failure(_ message: String) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(message)
                Button("Réessayer") { Task { await model.load() } }.font(.headline)
            }
        }
        .listRowBackground(Theme.card)
    }
}
