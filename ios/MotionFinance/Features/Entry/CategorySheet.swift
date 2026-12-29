import SwiftUI

struct CategorySheet: View {
    let categories: [OperationCategory]
    let selectedID: String?
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 8, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Quelle catégorie ?").font(.title2.weight(.semibold))
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(categories) { category in cell(category) }
                }
            }
            .padding(EdgeInsets(top: 28, leading: 20, bottom: 20, trailing: 20))
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func cell(_ category: OperationCategory) -> some View {
        let isSelected = category.id == selectedID
        return Button {
            onSelect(category.id)
            dismiss()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: CategoryIcon.symbol(named: category.icon))
                    .font(.title3.weight(.medium))
                    .foregroundStyle(isSelected ? Color.white : Theme.accent)
                    .frame(width: 60, height: 60)
                    .background(isSelected ? Theme.main : Theme.accent.opacity(0.12), in: .circle)
                Text(category.name)
                    .font(.footnote.weight(isSelected ? .semibold : .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
