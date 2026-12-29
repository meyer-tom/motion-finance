import SwiftUI

/// Carte violette : toute la surface se glisse d'un compte à l'autre.
struct HeroCard: View {
    @Bindable var store: HomeStore
    let onProfile: () -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(store.pages) { page in
                    HeroPage(page: page, summary: store.summary(for: page), store: store)
                        .containerRelativeFrame(.horizontal)
                        .id(page.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $store.pageID)
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .topLeading) { profileButton }
        .overlay(alignment: .bottom) { dots }
        .background {
            Theme.heroGradient
                .clipShape(.rect(bottomLeadingRadius: 40, bottomTrailingRadius: 40))
                .ignoresSafeArea(edges: .top)
        }
        .foregroundStyle(.white)
        .sensoryFeedback(.selection, trigger: store.pageID)
    }

    private var profileButton: some View {
        Button(action: onProfile) {
            Image(systemName: "person.fill")
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.18), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profil et réglages")
        .padding(.leading, 20)
        .padding(.top, 4)
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(store.pages) { page in
                Capsule()
                    .fill(.white.opacity(page.id == store.page.id ? 1 : 0.45))
                    .frame(width: page.id == store.page.id ? 18 : 7, height: 7)
            }
        }
        .animation(.smooth, value: store.page.id)
        .padding(.bottom, 14)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct HeroPage: View {
    let page: HomeStore.Page
    let summary: Summary?
    @Bindable var store: HomeStore

    private static let placeholder: Decimal = 1000

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(page.title).font(.callout)
                Text(Money.format(page.balance ?? Self.placeholder, currency: store.currency))
                    .font(.system(size: 46, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                    .animation(.smooth, value: page.balance)
                    .redacted(reason: page.balance == nil ? .placeholder : [])
            }
            .padding(.top, 48)
            .accessibilityElement(children: .combine)

            PeriodPicker(period: $store.period)

            HStack(spacing: 10) {
                tile("Revenus", "arrow.up.right", summary?.income, type: .income)
                tile("Dépenses", "arrow.down.left", summary?.expenses, type: .expense)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 36)
    }

    private func tile(_ title: String, _ symbol: String, _ amount: Decimal?, type: OperationType) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.16), in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.footnote)
                Text(Money.signed(amount ?? Self.placeholder, type: type, currency: store.currency))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(type == .income ? Theme.heroIncome : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .redacted(reason: amount == nil ? .placeholder : [])
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.heroPanel, in: .rect(cornerRadius: 24))
        .animation(.smooth, value: amount)
        .accessibilityElement(children: .combine)
    }
}

/// Flèches pour avancer ou reculer, appui sur le texte pour changer d'unité.
private struct PeriodPicker: View {
    @Binding var period: Period

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", label: "Période précédente") { period = period.moved(by: -1) }
            Menu {
                Picker("Période", selection: unit) {
                    ForEach(Period.Unit.allCases) { Text($0.name).tag($0) }
                }
            } label: {
                Text(period.label())
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 128, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Période : \(period.label())")
            arrow("chevron.right", label: "Période suivante") { period = period.moved(by: 1) }
                .disabled(!period.canGoForward)
                .opacity(period.canGoForward ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .background(Theme.heroPanel, in: .capsule)
    }

    private var unit: Binding<Period.Unit> {
        Binding(get: { period.unit }, set: { period = Period(unit: $0) })
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(label)
    }
}
