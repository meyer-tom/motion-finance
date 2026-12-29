import SwiftUI

/// Clavier du code, commun au déverrouillage et à la création.
struct CodePad: View {
    let title: String
    let note: String
    let linkTitle: String
    var onFaceID: (() -> Void)?
    let onLink: () -> Void
    /// Appelé une fois les quatre chiffres saisis.
    let onComplete: (String) -> Void

    @State private var code = ""
    @State private var isLocked = false

    private let columns = Array(repeating: GridItem(.fixed(76), spacing: 28), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            Text(title).font(.title.weight(.semibold))
            Text(note)
                .padding(.top, 4)
                .frame(minHeight: 28)
                .multilineTextAlignment(.center)
            dots.padding(.vertical, 28)
            keypad
            Spacer(minLength: 20)
            Button(linkTitle, action: onLink)
                .font(.headline)
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .background(Theme.heroPanel, in: .capsule)
                .padding(.bottom, 12)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 24)
        .background(Theme.heroGradient.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: code)
    }

    private var dots: some View {
        HStack(spacing: 18) {
            ForEach(0..<PinPolicy.length, id: \.self) { index in
                Circle()
                    .strokeBorder(.white, lineWidth: 2)
                    .background(Circle().fill(index < code.count ? Color.white : .clear))
                    .frame(width: 15, height: 15)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(code.count) chiffres saisis sur \(PinPolicy.length)")
    }

    private var keypad: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(1..<10) { digitKey($0) }
            if let onFaceID {
                iconKey("faceid", label: "Ouvrir avec Face ID", action: onFaceID)
            } else {
                Color.clear.frame(width: 76, height: 76)
            }
            digitKey(0)
            iconKey("delete.left", label: "Effacer") { code = String(code.dropLast()) }
        }
        .disabled(isLocked)
    }

    private func digitKey(_ digit: Int) -> some View {
        Button { type(digit) } label: {
            Text(String(digit))
                .font(.system(size: 30, weight: .medium))
                .frame(width: 76, height: 76)
                .background(Theme.heroPanel, in: .circle)
                .contentShape(.circle)
        }
    }

    private func iconKey(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 26))
                .frame(width: 76, height: 76)
                .contentShape(.circle)
        }
        .accessibilityLabel(label)
    }

    private func type(_ digit: Int) {
        guard code.count < PinPolicy.length else { return }
        code.append(String(digit))
        guard code.count == PinPolicy.length else { return }
        isLocked = true
        Task {
            // Laisse voir le quatrième point avant de vider la saisie.
            try? await Task.sleep(for: .milliseconds(150))
            let entered = code
            code = ""
            isLocked = false
            onComplete(entered)
        }
    }
}
