import Foundation

/// Règles du code : 4 chiffres, 5 essais.
struct PinPolicy: Equatable, Sendable {
    static let length = 4
    static let maxAttempts = 5

    private(set) var failures = 0

    init(failures: Int = 0) {
        self.failures = max(0, failures)
    }

    var remaining: Int { max(0, Self.maxAttempts - failures) }
    var isExhausted: Bool { remaining == 0 }

    mutating func recordFailure() { failures += 1 }

    var message: String {
        "Code incorrect, \(remaining) essai\(remaining > 1 ? "s" : "") restant\(remaining > 1 ? "s" : "")"
    }
}
