import SwiftUI

/// Une couleur principale (violet), les couleurs d'état du système, et le reste en noir et blanc.
enum Theme {
    static let main = Color(red: 0.388, green: 0.212, blue: 0.847)
    static let card = Color(uiColor: .secondarySystemBackground)
    static let background = Color(uiColor: .systemBackground)
    static let heroPanel = Color(red: 0.07, green: 0.024, blue: 0.18).opacity(0.42)
    static let heroIncome = Color(red: 0.55, green: 0.94, blue: 0.70)

    static let accent = adaptive(
        light: UIColor(red: 0.388, green: 0.212, blue: 0.847, alpha: 1),
        dark: UIColor(red: 0.722, green: 0.635, blue: 1, alpha: 1)
    )
    static let income = adaptive(
        light: UIColor(red: 0.08, green: 0.48, blue: 0.23, alpha: 1),
        dark: UIColor(red: 0.29, green: 0.82, blue: 0.48, alpha: 1)
    )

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
