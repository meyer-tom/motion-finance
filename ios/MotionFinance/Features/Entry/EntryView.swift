import SwiftUI

/// Ce que l'on ouvre dans le formulaire, avec la suppression s'il s'agit d'une modification.
struct EntryRequest: Identifiable {
    let form: EntryForm
    var delete: (() async -> Void)?

    var id: UUID { form.id }
}

struct EntryView: View {
    /// Choix ouverts dans une feuille, par-dessus le formulaire.
    private enum Choice: String, Identifiable {
        case category, account, destination, date

        var id: Self { self }
    }

    let ledger: Ledger
    let request: EntryRequest

    @Environment(\.dismiss) private var dismiss
    @State private var form: EntryForm
    @State private var choice: Choice?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirmsDelete = false
    @FocusState private var isTyping: Bool
    @Namespace private var selection

    init(ledger: Ledger, request: EntryRequest) {
        self.ledger = ledger
        self.request = request
        _form = State(initialValue: request.form)
    }

    private var isNew: Bool { form.origin == .new }

    var body: some View {
        VStack(spacing: 0) {
            hero
            ScrollView {
                VStack(spacing: 10) {
                    if !suggestions.isEmpty { suggestionRow }
                    if form.type == .transfer {
                        transferTiles
                        dateTile
                    } else {
                        HStack(spacing: 10) {
                            categoryTile
                            accountTile("Compte", id: form.accountId, opens: .account)
                        }
                        HStack(spacing: 10) {
                            dateTile
                            pendingTile
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            footer
        }
        .background(Theme.background)
        .animation(.snappy(duration: 0.25), value: form.type)
        .animation(.snappy(duration: 0.25), value: suggestions)
        .interactiveDismissDisabled(form != request.form)
        .task { if isNew { await ledger.loadSuggestions() } }
        .sheet(item: $choice) { sheet(for: $0) }
        .confirmationDialog("Supprimer cette opération ?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                dismiss()
                Task { await request.delete?() }
            }
        }
    }

    @ViewBuilder
    private func sheet(for choice: Choice) -> some View {
        switch choice {
        case .category:
            CategorySheet(categories: categories, selectedID: form.categoryId) { form.categoryId = $0 }
        case .account:
            AccountSheet(
                title: form.type == .transfer ? "Depuis quel compte ?" : "Quel compte ?",
                ledger: ledger, selectedID: form.accountId
            ) {
                form.select(accountId: $0, accounts: ledger.accounts)
            }
        case .destination:
            AccountSheet(title: "Vers quel compte ?", ledger: ledger, selectedID: form.toAccountId) {
                form.select(toAccountId: $0)
            }
        case .date:
            DateSheet(title: "Quelle date ?", initial: form.day, allowsFuture: true, verb: "Choisir") {
                form.setPending(false)
                form.day = $0
            }
        }
    }

    // MARK: Haut

    private var hero: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                heroButton("xmark", label: "Fermer") { dismiss() }
                typePicker
                if request.delete != nil {
                    heroButton("trash", label: "Supprimer") { confirmsDelete = true }
                }
            }
            amount.padding(.top, 14)
            TextField("Libellé", text: $form.title, prompt: Text("Ajouter un libellé").foregroundStyle(.white.opacity(0.7)))
                .font(.body.weight(.medium))
                .multilineTextAlignment(.center)
                .focused($isTyping)
                .submitLabel(.done)
                .tint(.white)
                .frame(maxWidth: 280, minHeight: 44)
        }
        .foregroundStyle(.white)
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 14, trailing: 16))
        .background {
            Theme.heroGradient
                .clipShape(.rect(bottomLeadingRadius: 36, bottomTrailingRadius: 36))
                .ignoresSafeArea(edges: .top)
        }
    }

    private func heroButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .fontWeight(.semibold)
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.18), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Un virement demande deux comptes.
    private var types: [(type: OperationType, name: String)] {
        let all: [(type: OperationType, name: String)] = [
            (.expense, "Dépense"), (.income, "Revenu"), (.transfer, "Virement"),
        ]
        let canTransfer = ledger.accounts.count > 1 || form.type == .transfer
        return canTransfer ? all : Array(all.dropLast())
    }

    private var typePicker: some View {
        HStack(spacing: 0) {
            ForEach(types, id: \.type) { item in
                let isSelected = form.type == item.type
                Button { form.select(type: item.type, accounts: ledger.accounts) } label: {
                    Text(item.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isSelected ? Theme.main : Color.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if isSelected {
                                Capsule().fill(.white).matchedGeometryEffect(id: "type", in: selection)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(.white.opacity(0.18), in: .capsule)
        .sensoryFeedback(.selection, trigger: form.type)
    }

    private var amount: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(form.amountText.isEmpty ? "0" : form.amountText)
                .contentTransition(.numericText())
                .opacity(form.amountText.isEmpty ? 0.6 : 1)
            Text(currencySymbol).opacity(0.6)
        }
        .font(.system(size: 64, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .animation(.snappy(duration: 0.2), value: form.amountText)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .onTapGesture { isTyping = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Montant : \(Money.format(form.amount, currency: ledger.currency))")
    }

    private var currencySymbol: String {
        Locale(identifier: "fr_FR@currency=\(ledger.currency)").currencySymbol ?? ledger.currency
    }

    // MARK: Suggestions

    private var suggestions: [Suggestion] {
        isNew && form.amountText.isEmpty ? ledger.suggestions(for: form.type) : []
    }

    private var suggestionRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(suggestions) { suggestion in
                    Button { form.apply(suggestion, accounts: ledger.accounts) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: suggestion.isRecurring ? "repeat" : "clock.arrow.circlepath")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                            Text(suggestion.title).fontWeight(.medium)
                            Text(Money.format(suggestion.amount, currency: ledger.currency))
                                .foregroundStyle(Color.secondary)
                        }
                        .font(.subheadline)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Theme.accent.opacity(0.1), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Pré-remplit le formulaire")
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }

    // MARK: Champs

    private var categories: [OperationCategory] {
        ledger.categories.filter { $0.type == form.type && (!$0.isHidden || $0.id == form.categoryId) }
    }

    private var categoryTile: some View {
        let category = categories.first { $0.id == form.categoryId }
        return tile(
            "Catégorie",
            value: category?.name,
            symbol: category.map { CategoryIcon.symbol(named: $0.icon) } ?? "square.grid.2x2",
            opens: .category
        )
    }

    private func accountTile(_ title: String, id: String?, opens choice: Choice) -> some View {
        let account = ledger.accounts.first { $0.id == id }
        return tile(title, value: account?.name, symbol: account?.symbol ?? "creditcard", opens: choice)
    }

    private var dateTile: some View {
        tile(
            "Date",
            value: form.isPending ? "Sans date" : form.day?.label(),
            symbol: "calendar",
            opens: .date
        )
    }

    private var transferTiles: some View {
        HStack(spacing: 10) {
            accountTile("De", id: form.accountId, opens: .account)
            accountTile("Vers", id: form.toAccountId, opens: .destination)
        }
        .overlay {
            Button { form.swapAccounts() } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.background, in: .circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Inverser les comptes")
        }
    }

    private func tile(_ title: String, value: String?, symbol: String, opens target: Choice) -> some View {
        Button {
            isTyping = false
            choice = target
        } label: {
            tileContent(title, value: value ?? "Choisir", symbol: symbol, isSet: value != nil)
        }
        .buttonStyle(.plain)
    }

    private var pendingTile: some View {
        Button { form.setPending(!form.isPending) } label: {
            tileContent(
                "En attente",
                value: form.isPending ? "Oui, hors solde" : "Non",
                symbol: form.isPending ? "clock.fill" : "clock",
                isSet: true
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(Theme.accent, lineWidth: form.isPending ? 2 : 0)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: form.isPending)
        .accessibilityHint("Sans date, hors du solde jusqu’à la validation")
        .accessibilityAddTraits(form.isPending ? .isSelected : [])
    }

    private func tileContent(_ title: String, value: String, symbol: String, isSet: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.callout.weight(.medium))
                .foregroundStyle(isSet ? Color.white : Theme.accent)
                .frame(width: 36, height: 36)
                .background(isSet ? Theme.main : Theme.accent.opacity(0.14), in: .circle)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption).foregroundStyle(Color.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSet ? Color.primary : Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 62)
        .background(Theme.card, in: .rect(cornerRadius: 22))
        .contentShape(.rect)
    }

    // MARK: Bas

    private var footer: some View {
        VStack(spacing: 8) {
            if let errorMessage {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            if !isTyping { AmountPad { form.press($0) } }
            Button(saveTitle, action: continueOrSave)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(form.missingField == .amount || isSaving)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private var saveTitle: String {
        if isSaving { return "Enregistrement…" }
        if let missing = form.missing { return missing }
        if !isNew { return "Enregistrer" }
        let amount = Money.format(form.amount, currency: ledger.currency)
        return form.isPending ? "Mettre en attente \(amount)" : "Ajouter \(amount)"
    }

    /// S'il manque un choix, le bouton l'ouvre directement.
    private func continueOrSave() {
        isTyping = false
        switch form.missingField {
        case .amount: break
        case .category: choice = .category
        case .account: choice = .account
        case .destination: choice = .destination
        case .date: choice = .date
        case nil: save()
        }
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        errorMessage = nil
        Task {
            errorMessage = await ledger.save(form)
            isSaving = false
            if errorMessage == nil { dismiss() }
        }
    }
}
