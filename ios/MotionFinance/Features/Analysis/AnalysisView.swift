import Charts
import SwiftUI

struct AnalysisView: View {
    let ledger: Ledger
    @Bindable var model: AnalysisModel
    let onEdit: (EditTarget) -> Void

    @State private var opened: AnalysisModel.Slice?

    private var isExpense: Bool { model.type == .expense }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("Type", selection: $model.type) {
                    Text("Revenus").tag(OperationType.income)
                    Text("Dépenses").tag(OperationType.expense)
                }
                .pickerStyle(.segmented)
                if let message = model.errorMessage { failure(message) }
                overview
                heading("Par catégorie")
                breakdown
                history
                Text("Tous comptes. Sans les virements ni les opérations en attente.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .animation(.smooth, value: model.slices)
        }
        .contentMargins(.bottom, Theme.bottomClearance, for: .scrollContent)
        .toolbar(.hidden, for: .tabBar)
        .background(Theme.background)
        .navigationTitle("Analyse")
        .refreshable { await model.load() }
        .task(id: model.request) { await model.load() }
        .navigationDestination(item: $opened) { slice in
            CategoryOperations(ledger: ledger, slice: slice, type: model.type, period: model.period, onEdit: onEdit)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.title2.weight(.semibold)).padding(.top, 10)
    }

    // MARK: Total

    private var overview: some View {
        VStack(spacing: 18) {
            PeriodPicker(period: $model.period, panel: Theme.background)
            ring
            Text(comparison).font(.subheadline.weight(.medium)).foregroundStyle(comparisonColor)
        }
        .padding(EdgeInsets(top: 14, leading: 14, bottom: 20, trailing: 14))
        .background(Theme.card, in: .rect(cornerRadius: 30))
    }

    private var ring: some View {
        Chart(model.slices) { slice in
            SectorMark(
                angle: .value("Montant", NSDecimalNumber(decimal: slice.total).doubleValue),
                innerRadius: .ratio(0.72),
                angularInset: 1
            )
            .foregroundStyle(Theme.rank(slice.rank))
        }
        .chartLegend(.hidden)
        .frame(width: 230, height: 230)
        .background {
            if model.slices.isEmpty {
                Circle().strokeBorder(Color(uiColor: .systemGray5), lineWidth: 32)
            }
        }
        .overlay {
            VStack(spacing: 2) {
                Text(isExpense ? "Dépensé" : "Reçu").font(.subheadline).foregroundStyle(.secondary)
                Text(Money.rounded(model.total, currency: ledger.currency))
                    .font(.system(size: 34, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .redacted(reason: model.summary == nil ? .placeholder : [])
            }
            .frame(width: 144)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(isExpense ? "Dépensé" : "Reçu") \(Money.rounded(model.total, currency: ledger.currency))"
        )
    }

    private var comparison: String {
        guard let difference = model.difference else { return "Pas de période précédente à comparer" }
        if abs(difference) < 1 { return "Autant que \(model.period.previousName)" }
        let amount = Money.rounded(abs(difference), currency: ledger.currency)
        return "\(amount) de \(difference > 0 ? "plus" : "moins") que \(model.period.previousName)"
    }

    private var comparisonColor: Color {
        guard let difference = model.difference, abs(difference) >= 1 else { return .secondary }
        return (difference > 0) == isExpense ? .red : Theme.income
    }

    // MARK: Catégories

    @ViewBuilder
    private var breakdown: some View {
        if model.slices.isEmpty {
            Text(model.summary == nil ? "Chargement…" : "Rien sur cette période.").foregroundStyle(.secondary)
        }
        VStack(spacing: 8) {
            ForEach(model.slices) { slice in
                if slice.label == nil {
                    row(slice)
                } else {
                    Button { opened = slice } label: { row(slice) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ slice: AnalysisModel.Slice) -> some View {
        HStack(spacing: 12) {
            Image(systemName: CategoryIcon.symbol(named: slice.label?.icon))
                .frame(width: 44, height: 44)
                .background(Theme.background, in: .circle)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                HStack {
                    Text(slice.name).fontWeight(.medium).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Money.rounded(slice.total, currency: ledger.currency)).fontWeight(.semibold)
                }
                GeometryReader { area in
                    Capsule()
                        .fill(Theme.rank(slice.rank))
                        .frame(width: max(7, area.size.width * slice.share))
                }
                .frame(height: 7)
                .background(Color(uiColor: .systemGray5), in: .capsule)
                .accessibilityHidden(true)
            }
            Text(slice.share, format: .percent.precision(.fractionLength(0)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
        .padding(12)
        .background(Theme.card, in: .rect(cornerRadius: 24))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    // MARK: Historique

    @ViewBuilder
    private var history: some View {
        if !model.trend.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                heading("Six derniers mois")
                Spacer()
                if let month = model.trend.first(where: model.isSelected) {
                    Text(Money.rounded(model.amount(of: month), currency: ledger.currency))
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(model.trend) { month in bar(month) }
            }
            .padding(16)
            .background(Theme.card, in: .rect(cornerRadius: 30))
        }
    }

    private func bar(_ month: MonthTotal) -> some View {
        let isSelected = model.isSelected(month)
        let highest = model.trend.map { model.amount(of: $0) }.max() ?? 0
        let ratio = highest > 0 ? NSDecimalNumber(decimal: model.amount(of: month) / highest).doubleValue : 0
        let date = Day("\(month.month)-01")?.date ?? .now
        return Button { model.period = Period(unit: .month, offset: model.offset(of: month)) } label: {
            VStack(spacing: 7) {
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Theme.accent : Color(uiColor: .systemGray3))
                    .frame(height: max(4, 104 * ratio))
                Text(Day.format(date, "MMM"))
                    .font(.footnote.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 136)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "\(Day.format(date, "MMMM yyyy")) : \(Money.rounded(model.amount(of: month), currency: ledger.currency))"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func failure(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
            Button("Réessayer") { Task { await model.load() } }.font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Theme.card, in: .rect(cornerRadius: 24))
    }
}

/// Opérations d'une catégorie, sur la période affichée dans l'analyse.
private struct CategoryOperations: View {
    let ledger: Ledger
    let name: String
    let onEdit: (EditTarget) -> Void

    @State private var model: OperationsModel

    init(
        ledger: Ledger, slice: AnalysisModel.Slice, type: OperationType, period: Period,
        onEdit: @escaping (EditTarget) -> Void
    ) {
        self.ledger = ledger
        name = slice.name
        self.onEdit = onEdit
        _model = State(initialValue: OperationsModel(ledger: ledger, period: period, type: type, categoryId: slice.id))
    }

    var body: some View {
        OperationsView(ledger: ledger, model: model, categoryName: name, onEdit: onEdit)
    }
}
