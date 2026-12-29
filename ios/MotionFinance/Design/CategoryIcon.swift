import Foundation

/// Équivalents SF Symbols des icônes choisies dans l'app web.
enum CategoryIcon {
    private static let symbols = [
        "ShoppingCart": "cart", "UtensilsCrossed": "fork.knife", "Car": "car", "Home": "house",
        "Heart": "heart", "Gamepad2": "gamecontroller", "ShoppingBag": "bag",
        "RefreshCw": "arrow.clockwise", "GraduationCap": "graduationcap", "Dumbbell": "dumbbell",
        "Plane": "airplane", "Gift": "gift", "Briefcase": "briefcase", "Laptop": "laptopcomputer",
        "RotateCcw": "arrow.counterclockwise", "TrendingUp": "chart.line.uptrend.xyaxis",
        "PlusCircle": "plus.circle", "MoreHorizontal": "ellipsis", "Coffee": "cup.and.saucer",
        "Music": "music.note", "Film": "film", "Globe": "globe", "Star": "star", "Tag": "tag",
        "Zap": "bolt", "Wallet": "creditcard", "Building2": "building.2", "BookOpen": "book",
        "Headphones": "headphones", "Phone": "phone",
    ]

    static func symbol(named name: String?) -> String {
        name.flatMap { symbols[$0] } ?? "tag"
    }

    static func symbol(for category: ItemLabel?, type: OperationType) -> String {
        if type == .transfer { return "arrow.left.arrow.right" }
        return symbol(named: category?.icon)
    }
}
