import SwiftUI

/// Onglets à gauche, ajout à droite, au même niveau.
struct BottomBar: View {
    @Binding var tab: MainView.Tab
    let canAdd: Bool
    let onAdd: () -> Void

    @Namespace private var selection

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(MainView.Tab.allCases, id: \.self) { item in tabButton(item) }
            }
            .padding(5)
            .frame(height: Theme.barHeight)
            .modifier(BarSurface())
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Navigation")

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: Theme.barHeight, height: Theme.barHeight)
                    .background(Theme.main, in: .circle)
                    .contentShape(.circle)
            }
            .disabled(!canAdd)
            .opacity(canAdd ? 1 : 0.4)
            .accessibilityLabel("Ajouter une opération")
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: tab)
    }

    private func tabButton(_ item: MainView.Tab) -> some View {
        let isSelected = tab == item
        return Button {
            withAnimation(.snappy(duration: 0.25)) { tab = item }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.symbol)
                    .symbolVariant(isSelected ? .fill : .none)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 24)
                Text(item.title).font(.caption2.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(isSelected ? Theme.accent : Color.primary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .matchedGeometryEffect(id: "selection", in: selection)
                }
            }
            .contentShape(.capsule)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct BarSurface: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content
                .background(.regularMaterial, in: .capsule)
                .shadow(color: .black.opacity(0.14), radius: 12, y: 6)
        }
    }
}
