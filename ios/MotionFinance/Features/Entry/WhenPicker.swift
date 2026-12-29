import SwiftUI

/// Une seule question, « Quand ? » : un jour, ou pas encore de date.
struct WhenPicker: View {
    let day: Day?
    let isPending: Bool
    /// Un virement a toujours une date.
    let allowsPending: Bool
    let onDay: (Day) -> Void
    let onOtherDay: () -> Void
    let onPending: () -> Void

    private let today = Day.today

    private var yesterday: Day { today.adding(days: -1) }

    /// La date choisie, si ce n'est ni aujourd'hui ni hier.
    private var otherDay: Day? {
        guard let day, day != today, day != yesterday else { return nil }
        return day
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quand ?").font(.footnote.weight(.medium)).foregroundStyle(Color.secondary).padding(.leading, 6)
            HStack(spacing: 6) {
                chip("Aujourd’hui", isSelected: day == today) { onDay(today) }
                chip("Hier", isSelected: day == yesterday) { onDay(yesterday) }
                chip(
                    otherDay.map { Day.format($0.date, "d MMM") },
                    symbol: "calendar",
                    isSelected: otherDay != nil,
                    action: onOtherDay
                )
                .accessibilityLabel(otherDay.map { "Autre date : \($0.label())" } ?? "Choisir une autre date")
                if allowsPending {
                    chip("En attente", isSelected: isPending, action: onPending)
                }
            }
            if isPending {
                Text("Pas encore de date : elle ne compte pas dans le solde.")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .padding(.leading, 6)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy(duration: 0.2), value: day)
        .animation(.snappy(duration: 0.2), value: isPending)
        .sensoryFeedback(.selection, trigger: day)
        .sensoryFeedback(.selection, trigger: isPending)
    }

    private func chip(
        _ title: String?, symbol: String? = nil, isSelected: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol) }
                if let title { Text(title).lineLimit(1).minimumScaleFactor(0.8) }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(minWidth: 44, minHeight: 44)
            .background(isSelected ? Theme.main : Theme.card, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
