import SwiftUI

/// Une couleur principale (violet), les couleurs d'état du système, et le reste en noir et blanc.
enum Theme {
    static let main = Color(red: 0.388, green: 0.212, blue: 0.847)
    static let card = Color(uiColor: .secondarySystemBackground)
    static let background = Color(uiColor: .systemBackground)
    static let heroPanel = Color(red: 0.07, green: 0.024, blue: 0.18).opacity(0.42)
    static let heroIncome = Color(red: 0.55, green: 0.94, blue: 0.70)

    /// Place à laisser sous les listes pour que la barre du bas ne cache rien.
    static let bottomClearance = barHeight + barGap + 24
    static let barHeight: CGFloat = 64
    static let barGap: CGFloat = 6

    static let accent = adaptive(
        light: UIColor(red: 0.388, green: 0.212, blue: 0.847, alpha: 1),
        dark: UIColor(red: 0.722, green: 0.635, blue: 1, alpha: 1)
    )
    static let income = adaptive(
        light: UIColor(red: 0.08, green: 0.48, blue: 0.23, alpha: 1),
        dark: UIColor(red: 0.29, green: 0.82, blue: 0.48, alpha: 1)
    )

    /// Du plus gros au plus petit poste ; le reste est en gris.
    private static let ranks = [
        adaptive(light: hex(0x3D1A96), dark: hex(0xD9CCFF)),
        adaptive(light: hex(0x5B2FCE), dark: hex(0xB8A2FF)),
        adaptive(light: hex(0x7A52E8), dark: hex(0x9775F5)),
        adaptive(light: hex(0x9B7BF2), dark: hex(0x7A50E6)),
        adaptive(light: hex(0xB89FF9), dark: hex(0x6336D8)),
    ]

    static func rank(_ index: Int) -> Color {
        ranks.indices.contains(index) ? ranks[index] : Color(uiColor: .systemGray2)
    }

    static let heroGradient = LinearGradient(
        stops: [
            .init(color: Color(red: 0.086, green: 0.039, blue: 0.20), location: 0),
            .init(color: Color(red: 0.239, green: 0.102, blue: 0.588), location: 0.34),
            .init(color: main, location: 0.66),
            .init(color: Color(red: 0.545, green: 0.388, blue: 0.941), location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    private static func hex(_ value: Int) -> UIColor {
        UIColor(
            red: CGFloat(value >> 16 & 0xFF) / 255,
            green: CGFloat(value >> 8 & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// Bouton principal, un seul par écran.
struct PrimaryButtonStyle: ButtonStyle {
    var background: Color = Theme.main
    var foreground: Color = .white
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(isEnabled ? foreground : Color.secondary)
            .background(isEnabled ? background : Theme.card, in: .capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
