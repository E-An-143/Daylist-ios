import SwiftUI

enum CalendarDayDot: Equatable {
    case none
    case done
    case open
    case overdue
}

struct CalendarCellStyle {
    var isSelected: Bool = false
    var isInRange: Bool = false
    var isEdge: Bool = false
    var isToday: Bool = false
    var isDisabled: Bool = false
    var dot: CalendarDayDot = .none
}

struct MonthCalendarGrid: View {
    let monthStartKey: String
    let cellStyle: (String) -> CalendarCellStyle
    let onShiftMonth: (Int) -> Void
    let onTapMonthTitle: (() -> Void)?
    let onSelectDate: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)

    private var yearMonth: (year: Int, month: Int) {
        DaylistLogic.yearAndMonth(monthStartKey)
    }

    private var cells: [CalendarCellItem] {
        let ym = yearMonth
        return DaylistLogic.monthMatrix(year: ym.year, month: ym.month)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button {
                    onShiftMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                        .frame(width: 36, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("上个月")

                Spacer()

                if let onTapMonthTitle {
                    Button(action: onTapMonthTitle) {
                        Text("\(yearMonth.year)年\(yearMonth.month)月")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("\(yearMonth.year)年\(yearMonth.month)月")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }

                Spacer()

                Button {
                    onShiftMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                        .frame(width: 36, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("下个月")
            }

            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(DaylistLogic.mondayFirstHeaders, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .frame(height: 22)
                }
            }

            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(cells) { cell in
                    if let key = cell.dateKey, let dayNum = cell.dayNumber {
                        let style = cellStyle(key)
                        dayButton(key: key, dayNumber: dayNum, style: style)
                    } else {
                        Color.clear
                            .frame(height: 36)
                    }
                }
            }
        }
    }

    private func dayButton(key: String, dayNumber: Int, style: CalendarCellStyle) -> some View {
        let isSolidAccent = style.isSelected || style.isEdge
        let bgColor: Color = {
            if isSolidAccent { return Theme.accent }
            if style.isInRange { return Theme.accentSoft }
            return .clear
        }()
        let fgColor: Color = {
            if isSolidAccent { return .white }
            if style.isDisabled { return Theme.lineStrong }
            if style.isInRange { return Theme.accent }
            if style.isToday { return Theme.accent }
            return Theme.ink2
        }()

        return Button {
            onSelectDate(key)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(bgColor)

                if style.isToday && !isSolidAccent {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Theme.accent, lineWidth: 1.4)
                }

                VStack(spacing: 2) {
                    Text("\(dayNumber)")
                        .font(.system(size: 13, weight: (isSolidAccent || style.isToday) ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(fgColor)

                    if style.dot != .none {
                        Circle()
                            .fill(dotColor(style.dot))
                            .frame(width: 5, height: 5)
                            .overlay(
                                Circle()
                                    .stroke(isSolidAccent ? Color.white.opacity(0.6) : .clear, lineWidth: 1)
                            )
                    } else {
                        Color.clear.frame(width: 5, height: 5)
                    }
                }
            }
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(style.isDisabled)
    }

    private func dotColor(_ dot: CalendarDayDot) -> Color {
        switch dot {
        case .none: return .clear
        case .done: return Theme.done
        case .open: return Theme.amber
        case .overdue: return Theme.danger
        }
    }
}
