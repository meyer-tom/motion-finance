import SwiftUI

struct MainView: View {
    enum Tab: Hashable { case home, operations, analysis }

    let model: AppModel
    let ledger: Ledger

    @State private var tab = Tab.home
    @State private var operations: OperationsModel
    @State private var analysis: AnalysisModel
    @State private var entry: EntryRequest?

    init(model: AppModel, ledger: Ledger) {
        self.model = model
        self.ledger = ledger
        _operations = State(initialValue: OperationsModel(ledger: ledger))
        _analysis = State(initialValue: AnalysisModel(ledger: ledger))
    }

    var body: some View {
        TabView(selection: $tab) {
            HomeView(model: model, store: ledger, onEdit: edit, onAdd: add, onShowAll: showAll)
                .modifier(Chrome(ledger: ledger, onAdd: add))
                .tabItem { Label("Accueil", systemImage: "house") }
                .tag(Tab.home)
            NavigationStack {
                OperationsView(ledger: ledger, model: operations, onEdit: edit)
            }
            .modifier(Chrome(ledger: ledger, onAdd: add))
            .tabItem { Label("Opérations", systemImage: "list.bullet") }
            .tag(Tab.operations)
            NavigationStack {
                AnalysisView(ledger: ledger, model: analysis, onEdit: edit)
            }
            .modifier(Chrome(ledger: ledger, onAdd: add))
            .tabItem { Label("Analyse", systemImage: "chart.bar") }
            .tag(Tab.analysis)
        }
        .sensoryFeedback(.success, trigger: ledger.changeCount)
        .task { await ledger.refresh() }
        .sheet(item: $entry) { EntryView(ledger: ledger, request: $0) }
    }

    private func add() {
        let accountId = switch tab {
        case .home: ledger.page.accountId
        case .operations: operations.accountId
        case .analysis: String?.none
        }
        entry = EntryRequest(form: EntryForm(type: .expense, accounts: ledger.accounts, accountId: accountId))
    }

    private func edit(_ item: EditTarget) {
        switch item {
        case .operation(let operation):
            entry = EntryRequest(form: EntryForm(operation)) { await ledger.delete(operation) }
        case .pending(let pending):
            entry = EntryRequest(form: EntryForm(pending)) { await ledger.delete(pending) }
        }
    }

    private func showAll() {
        operations.search = ""
        operations.type = nil
        operations.accountId = ledger.page.accountId
        operations.period = ledger.period
        tab = .operations
    }
}

enum EditTarget {
    case operation(BankOperation)
    case pending(PendingOperation)
}

/// Bouton d'ajout et message, au-dessus de la barre d'onglets.
private struct Chrome: ViewModifier {
    let ledger: Ledger
    let onAdd: () -> Void

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                VStack(alignment: .trailing, spacing: 12) {
                    addButton
                    toast
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .animation(.smooth(duration: 0.25), value: ledger.toast?.id)
    }

    @ViewBuilder
    private var addButton: some View {
        if !ledger.accounts.isEmpty {
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(Theme.main, in: .circle)
                    .shadow(color: Theme.main.opacity(0.35), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ajouter une opération")
        }
    }

    @ViewBuilder
    private var toast: some View {
        if let toast = ledger.toast {
            HStack(spacing: 16) {
                Text(toast.message)
                Spacer(minLength: 0)
                if let draft = toast.restore {
                    Button("Annuler") { Task { await ledger.undo(draft) } }
                        .fontWeight(.semibold)
                        .frame(minHeight: 44)
                }
            }
            .font(.callout)
            .padding(.horizontal, 20)
            .frame(minHeight: 54)
            .background(.regularMaterial, in: .rect(cornerRadius: 27))
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: toast.id) {
                try? await Task.sleep(for: .seconds(5))
                if !Task.isCancelled, ledger.toast?.id == toast.id { ledger.toast = nil }
            }
        }
    }
}
