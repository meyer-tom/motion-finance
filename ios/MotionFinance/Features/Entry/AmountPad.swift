import SwiftUI

struct AmountPad: View {
    let onPress: (EntryForm.Key) -> Void

    @State private var presses = 0

    private let rows: [[EntryForm.Key]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.comma, .digit(0), .delete],
    ]

    var body: some View {
        VStack(spacing: 2) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(row, id: \.self) { key in button(key) }
                }
            }
        }
        .buttonStyle(KeyStyle())
        .sensoryFeedback(.selection, trigger: presses)
    }

    private func button(_ key: EntryForm.Key) -> some View {
        Button {
            presses += 1
            onPress(key)
        } label: {
            label(key)
        }
    }

    @ViewBuilder
    private func label(_ key: EntryForm.Key) -> some View {
        switch key {
        case .digit(let digit): Text(String(digit))
        case .comma: Text(",").accessibilityLabel("Virgule")
        case .delete: Image(systemName: "delete.left").font(.title2).accessibilityLabel("Effacer")
        }
    }
}

/// Touche sans fond, qui s'éclaire et s'enfonce sous le doigt.
private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.16 : 0), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .contentShape(.rect)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
