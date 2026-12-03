import SwiftUI

struct WeekStripView: View {
    let selectedDate: String
    let todayKey: String
    let onSelectDate: (String) -> Void

    private var weekDates: [String] {
        let start = DaylistLogic.addDays(selectedDate, by: -3)
        return (0..<7).map { DaylistLogic.addDays(start, by: $0) }
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(weekDates, id: \.self) { key in
                let isSelected = key == selectedDate
                let isToday = key == todayKey
                let weekday = DaylistLogic.weekdayLabels[DaylistLogic.weekdayIndex(key)]
                let dayNumber = DaylistLogic.dayOfMonth(key)

                Button {
                    onSelectDate(key)
                } label: {
                    VStack(spacing: 2) {
                        Text(weekday)
                            .font(.system(size: 10, weight: .regular))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.9) : Theme.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Text("\(dayNumber)")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? Color.white : Theme.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isSelected ? Theme.accent : Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                isSelected ? Theme.accent : (isToday ? Theme.accent : Theme.line),
                                lineWidth: isToday && !isSelected ? 1.4 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(DaylistLogic.formatFull(key))")
            }
        }
    }
}
