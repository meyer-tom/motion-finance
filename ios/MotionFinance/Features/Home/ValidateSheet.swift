import SwiftUI

/// Demande la date d'une opération en attente, sans en présélectionner aucune.
struct ValidateSheet: View {
    let item: PendingOperation
    let currency: String
    let onValidate: (Day) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var day: Day?
    @State private var showsCalendar = false

    private let today = Day.today

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Quelle date ?").font(.title2.weight(.semibold))
                    Text("\(item.title), \(Money.format(item.amount, currency: currency))")
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    choice("Aujourd’hui", today)
                    choice("Hier", today.adding(days: -1))
                }
                if showsCalendar {
                    DatePicker("Date", selection: calendarDate, in: ...today.date, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .environment(\.calendar, Day.calendar)
                        .environment(\.timeZone, Day.calendar.timeZone)
                } else {
                    Button("Choisir une autre date", systemImage: "calendar") {
                        withAnimation { showsCalendar = true }
                    }
                    .frame(minHeight: 44)
                }
                Button(confirmTitle) {
                    guard let day else { return }
                    onValidate(day)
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
        .sensoryFeedback(.selection, trigger: day)
    }

    private var confirmTitle: String {
        guard let day else { return "Choisissez une date" }
        return day == today ? "Valider aujourd’hui" : "Valider au \(Day.format(day.date, "d MMMM"))"
    }

    private var calendarDate: Binding<Date> {
        Binding(get: { (day ?? today).date }, set: { day = Day($0) })
    }

    private func choice(_ title: String, _ value: Day) -> some View {
        Button { day = value } label: {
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
