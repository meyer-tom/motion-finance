import SwiftUI

/// Ce que l'on ouvre dans le formulaire, avec la suppression s'il s'agit d'une modification.
struct EntryRequest: Identifiable {
    let form: EntryForm
    var delete: (() async -> Void)?

    var id: UUID { form.id }
}

struct EntryView: View {
    let ledger: Ledger
    let request: EntryRequest

    @Environment(\.dismiss) private var dismiss
    @State private var form: EntryForm
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var picksDate = false
    @State private var confirmsDelete = false
    @FocusState private var isTyping: Bool

    init(ledger: Ledger, request: EntryRequest) {
        self.ledger = ledger
        self.request = request
        _form = State(initialValue: request.form)
    }

    private var hasChanges: Bool { form != request.form }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 14) {
                    amount
                    titleField
                    if form.type == .transfer {
                        transferAccounts
                        dateButton
                    } else {
                        categories
                        HStack(spacing: 10) {
                            accountMenu("Compte", selection: account)
                            if !form.isPending { dateButton }
                        }
                        pendingToggle
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            footer
        }
        .background(Theme.background)
        .interactiveDismissDisabled(hasChanges)
        .sheet(isPresented: $picksDate) {
            DateSheet(title: "Quelle date ?", initial: form.day, allowsFuture: true, verb: "Choisir") {
                form.day = $0
            }
        }
        .confirmationDialog("Supprimer cette opération ?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                dismiss()
                Task { await request.delete?() }
            }
        }
    }

    // MARK: Haut

    private var header: some View {
        HStack(spacing: 10) {
            circleButton("xmark", label: "Fermer") { dismiss() }
            Picker("Type", selection: type) {
                Text("Dépense").tag(OperationType.expense)
                Text("Revenu").tag(OperationType.income)
                if canTransfer { Text("Virement").tag(OperationType.transfer) }
            }
            .pickerStyle(.segmented)
            if request.delete != nil {
                circleButton("trash", label: "Supprimer") { confirmsDelete = true }
                    .foregroundStyle(.red)
            }
        }
        .padding(16)
    }

    private var canTransfer: Bool { ledger.accounts.count > 1 || form.type == .transfer }

    private func circleButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .fontWeight(.semibold)
                .frame(width: 44, height: 44)
                .background(Theme.card, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var amount: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(form.amountText.isEmpty ? "0" : form.amountText)
                .foregroundStyle(form.amountText.isEmpty ? Color.secondary : Color.primary)
                .contentTransition(.numericText())
            Text(currencySymbol).foregroundStyle(.secondary)
        }
        .font(.system(size: 60, weight: .semibold))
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
        let locale = Locale(identifier: "fr_FR@currency=\(ledger.currency)")
        return locale.currencySymbol ?? ledger.currency
    }

    // MARK: Champs

    private var titleField: some View {
        TextField("Nom (facultatif)", text: $form.title)
            .focused($isTyping)
            .submitLabel(.done)
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .background(Theme.card, in: .capsule)
    }

    private var choices: [OperationCategory] {
        ledger.categories.filter { $0.type == form.type && (!$0.isHidden || $0.id == form.categoryId) }
    }

    private var categories: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(Array(choices.enumerated()).filter { $0.offset % 2 == row }, id: \.element.id) {
                                categoryChip($0.element).id($0.element.id)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
            .onAppear {
                if let id = form.categoryId { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func categoryChip(_ category: OperationCategory) -> some View {
        let isSelected = form.categoryId == category.id
        return Button { form.categoryId = category.id } label: {
            Label(category.name, systemImage: CategoryIcon.symbol(named: category.icon))
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .frame(height: 44)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(isSelected ? Theme.main : Theme.card, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var transferAccounts: some View {
        HStack(spacing: 8) {
            accountMenu("Depuis", selection: account)
            circleButton("arrow.left.arrow.right", label: "Inverser les comptes") { form.swapAccounts() }
            accountMenu("Vers", selection: destination)
        }
    }

    private func accountMenu(_ title: String, selection: Binding<String?>) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(ledger.accounts) { Text($0.name).tag(Optional($0.id)) }
            }
        } label: {
            field(title, ledger.accounts.first { $0.id == selection.wrappedValue }?.name ?? "Choisir")
        }
        .buttonStyle(.plain)
    }

    private var dateButton: some View {
        Button { picksDate = true } label: {
            field("Date", form.day.map { $0.label() } ?? "À choisir", isMissing: form.day == nil)
        }
        .buttonStyle(.plain)
    }

    private func field(_ title: String, _ value: String, isMissing: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.footnote).foregroundStyle(Color.secondary)
            Text(value)
                .font(.callout.weight(.semibold))
                .foregroundStyle(isMissing ? Theme.accent : Color.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .padding(.horizontal, 18)
        .background(Theme.card, in: .rect(cornerRadius: 22))
        .contentShape(.rect)
    }

    private var pendingToggle: some View {
        Toggle(isOn: pending) {
            VStack(alignment: .leading, spacing: 1) {
                Text("En attente").font(.callout.weight(.semibold))
                Text("Sans date, hors du solde").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .tint(Theme.main)
        .padding(.horizontal, 18)
        .frame(minHeight: 60)
        .background(Theme.card, in: .rect(cornerRadius: 22))
    }

    // MARK: Bas

    private var footer: some View {
        VStack(spacing: 10) {
            if let errorMessage {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            if !isTyping { AmountPad { form.press($0) } }
            Button(saveTitle, action: save)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(form.missing != nil || isSaving)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var saveTitle: String {
        if isSaving { return "Enregistrement…" }
        if let missing = form.missing { return missing }
        if form.origin != .new { return "Enregistrer" }
        let amount = Money.format(form.amount, currency: ledger.currency)
        return form.isPending ? "Mettre en attente \(amount)" : "Ajouter \(amount)"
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

    // MARK: Liaisons

    private var type: Binding<OperationType> {
        Binding(get: { form.type }, set: { form.select(type: $0, accounts: ledger.accounts) })
    }

    private var account: Binding<String?> {
        Binding(get: { form.accountId }, set: { id in
            if let id { form.select(accountId: id, accounts: ledger.accounts) }
        })
    }

    private var destination: Binding<String?> {
        Binding(get: { form.toAccountId }, set: { id in
            if let id { form.select(toAccountId: id) }
        })
    }

    private var pending: Binding<Bool> {
        Binding(get: { form.isPending }, set: { form.setPending($0) })
    }
}

private struct AmountPad: View {
    let onPress: (EntryForm.Key) -> Void

    @State private var presses = 0

    private let rows: [[EntryForm.Key]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.comma, .digit(0), .delete],
    ]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { key in button(key) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: presses)
    }

    private func button(_ key: EntryForm.Key) -> some View {
        Button {
            presses += 1
            onPress(key)
        } label: {
            label(key)
                .font(.title2.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Theme.card, in: .rect(cornerRadius: 18))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func label(_ key: EntryForm.Key) -> some View {
        switch key {
        case .digit(let digit): Text(String(digit))
        case .comma: Text(",").accessibilityLabel("Virgule")
        case .delete: Image(systemName: "delete.left").accessibilityLabel("Effacer")
        }
    }
}
