import SwiftUI

/// Flèches pour avancer ou reculer, appui sur le texte pour changer d'unité.
struct PeriodPicker: View {
    @Binding var period: Period
    var panel: Color = Theme.card
    var ink: Color = .primary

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
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(ink)
                    .frame(minWidth: 128, maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Période : \(period.label())")
            arrow("chevron.right", label: "Période suivante") { period = period.moved(by: 1) }
                .disabled(!period.canGoForward)
                .opacity(period.canGoForward ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .background(panel, in: .capsule)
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
