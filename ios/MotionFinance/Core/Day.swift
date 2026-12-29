import Foundation

/// Jour civil (AAAA-MM-JJ), sans heure : c'est ce que l'API échange.
struct Day: Hashable, Comparable, Codable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    /// Même fuseau que l'API et l'app web.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        calendar.locale = Locale(identifier: "fr_FR")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }()

    init(_ date: Date) {
        let parts = Day.calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 1970
        month = parts.month ?? 1
        day = parts.day ?? 1
    }

    init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day)
        else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    static var today: Day { Day(Date()) }

    var text: String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Midi, pour rester dans le bon jour même aux changements d'heure.
    var date: Date {
        Day.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }

    func adding(days: Int) -> Day {
        Day(Day.calendar.date(byAdding: .day, value: days, to: date) ?? date)
    }

    static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = Day(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Jour invalide : \(text)")
        }
        self = day
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }

    /// « Aujourd’hui », « Hier » ou « 27 décembre » (avec l'année si elle diffère).
    func label(relativeTo today: Day = .today) -> String {
        if self == today { return "Aujourd’hui" }
        if self == today.adding(days: -1) { return "Hier" }
        return Day.format(date, year == today.year ? "d MMMM" : "d MMMM yyyy")
    }

    /// Titre d'un groupe : « Hier » ou « Dimanche 27 décembre ».
    func heading(relativeTo today: Day = .today) -> String {
        if self >= today.adding(days: -1), self <= today { return label(relativeTo: today) }
        let text = Day.format(date, year == today.year ? "EEEE d MMMM" : "EEEE d MMMM yyyy")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func format(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}
