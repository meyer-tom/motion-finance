import SwiftUI

struct MainView: View {
    enum Tab: CaseIterable, Hashable {
        case home, operations, analysis

        var title: String {
            switch self {
            case .home: "Accueil"
            case .operations: "Opérations"
            case .analysis: "Analyse"
            }
        }

        var symbol: String {
            switch self {
            case .home: "house"
            case .operations: "list.bullet"
            case .analysis: "chart.bar"
            }
        }
    }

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
        // La barre du système est masquée par chaque écran : BottomBar la remplace.
        TabView(selection: $tab) {
            HomeView(model: model, store: ledger, onEdit: edit, onAdd: add, onShowAll: showAll)
                .tag(Tab.home)
            NavigationStack {
                OperationsView(ledger: ledger, model: operations, onEdit: edit)
            }
            .tag(Tab.operations)
            NavigationStack {
                AnalysisView(ledger: ledger, model: analysis, onEdit: edit)
            }
            .tag(Tab.analysis)
        }
        .overlay {
            VStack(spacing: 12) {
                Spacer(minLength: 0)
                ToastView(ledger: ledger)
                BottomBar(tab: $tab, canAdd: !ledger.accounts.isEmpty, onAdd: { add(.expense) })
            }
            .padding(.horizontal, 20)
            .padding(.bottom, Theme.barGap)
            .background(alignment: .bottom) { fade }
            // Le clavier de la recherche passe par-dessus la barre.
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .sensoryFeedback(.success, trigger: ledger.changeCount)
        .task { await ledger.refresh() }
        .fullScreenCover(item: $entry) { EntryView(ledger: ledger, request: $0) }
    }

    /// Estompe la liste derrière la barre.
    private var fade: some View {
        LinearGradient(colors: [Theme.background.opacity(0), Theme.background], startPoint: .top, endPoint: .bottom)
            .frame(height: 130)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }

    private func add(_ type: OperationType) {
        let accountId = switch tab {
        case .home: ledger.page.accountId
        case .operations: operations.accountId
        case .analysis: String?.none
        }
        entry = EntryRequest(form: EntryForm(type: type, accounts: ledger.accounts, accountId: accountId))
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

/// Confirmation d'une action, avec « Annuler » après une suppression.
private struct ToastView: View {
    let ledger: Ledger

    var body: some View {
        ZStack { content }.animation(.smooth(duration: 0.25), value: ledger.toast?.id)
    }

    @ViewBuilder
    private var content: some View {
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
