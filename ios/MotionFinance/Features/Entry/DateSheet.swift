import SwiftUI

/// Choix d'une date. Rien n'est présélectionné quand `initial` est nil.
struct DateSheet: View {
    let title: String
    var subtitle: String?
    var initial: Day?
    var allowsFuture = false
    /// Début du bouton : « Valider », « Choisir »…
    let verb: String
    let onChoose: (Day) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var picked: Day?
    @State private var showsCalendar = false

    private let today = Day.today

    private var day: Day? { picked ?? initial }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.weight(.semibold))
                    if let subtitle { Text(subtitle).foregroundStyle(.secondary) }
                }
                HStack(spacing: 10) {
                    choice("Aujourd’hui", today)
                    choice("Hier", today.adding(days: -1))
                }
                if showsCalendar {
                    calendar
                } else {
                    Button("Choisir une autre date", systemImage: "calendar") {
                        withAnimation { showsCalendar = true }
                    }
                    .frame(minHeight: 44)
                }
                Button(confirmTitle) {
                    guard let day else { return }
                    onChoose(day)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(day == nil)
            }
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(showsCalendar ? [.large] : [.height(330), .large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: picked)
    }

    private var calendar: some View {
        let range = Date.distantPast...(allowsFuture ? Date.distantFuture : today.date)
        return DatePicker("Date", selection: calendarDate, in: range, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .environment(\.calendar, Day.calendar)
            .environment(\.timeZone, Day.calendar.timeZone)
    }

    private var confirmTitle: String {
        guard let day else { return "Choisissez une date" }
        return day == today ? "\(verb) aujourd’hui" : "\(verb) le \(Day.format(day.date, "d MMMM"))"
    }

    private var calendarDate: Binding<Date> {
        Binding(get: { (day ?? today).date }, set: { picked = Day($0) })
    }

    private func choice(_ title: String, _ value: Day) -> some View {
        Button { picked = value } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(Day.format(value.date, "EEEE d")).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card, in: .rect(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(Theme.accent, lineWidth: day == value ? 2 : 0)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(day == value ? .isSelected : [])
    }
}
