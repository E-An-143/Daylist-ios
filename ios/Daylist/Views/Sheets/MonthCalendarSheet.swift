import SwiftUI

struct MonthCalendarSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    @State private var cursorMonth: String = DaylistLogic.startOfMonthKey(for: DaylistLogic.todayKey())

    private var todayKey: String {
        DaylistLogic.todayKey()
    }

    private var monthStats: (done: Int, total: Int, rate: Int) {
        let ym = DaylistLogic.yearAndMonth(cursorMonth)
        return DaylistLogic.monthProgress(todos: store.activeTodos, year: ym.year, month: ym.month)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    MonthCalendarGrid(
                        monthStartKey: cursorMonth,
                        cellStyle: { key in
                            CalendarCellStyle(
                                isSelected: key == store.selectedDate,
                                isToday: key == todayKey,
                                dot: dotForDate(key)
                            )
                        },
                        onShiftMonth: { delta in
                            cursorMonth = DaylistLogic.shiftMonth(cursorMonth, by: delta)
                        },
                        onTapMonthTitle: {
                            cursorMonth = DaylistLogic.startOfMonthKey(for: todayKey)
                        },
                        onSelectDate: { key in
                            store.goDay(key)
                            dismiss()
                        }
                    )

                    HStack(spacing: 16) {
                        legendItem(color: Theme.done, label: "完成")
                        legendItem(color: Theme.amber, label: "待办")
                        legendItem(color: Theme.danger, label: "超期")
                    }
                    .padding(.top, 4)
                }
                .padding(14)
                .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 12)

                monthSummaryCard

                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Theme.surface)
            .navigationTitle("月历")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("回到本月") {
                        cursorMonth = DaylistLogic.startOfMonthKey(for: todayKey)
                    }
                    .foregroundStyle(Theme.accent)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .onAppear {
            cursorMonth = DaylistLogic.startOfMonthKey(for: store.selectedDate)
        }
    }

    private func dotForDate(_ key: String) -> CalendarDayDot {
        let list = store.activeTodos.filter { $0.dateKey == key }
        guard !list.isEmpty else { return .none }
        if list.contains(where: { DaylistLogic.isOverdue($0, today: todayKey) }) {
            return .overdue
        }
        let doneCount = list.filter(\.done).count
        if doneCount == list.count {
            return .done
        }
        return .open
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
        }
    }

    private var monthSummaryCard: some View {
        let m = monthStats
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("当月进度")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text("\(m.rate)%")
                    .font(.system(size: 17, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.surface3)
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(0, proxy.size.width * CGFloat(m.rate) / 100.0))
                        .animation(Theme.sheetSpring, value: m.rate)
                }
            }
            .frame(height: 5)

            Text(m.total > 0 ? "已完成 \(m.done) / \(m.total) 项" : "共 0 项")
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(Theme.muted)
        }
        .padding(14)
        .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 12)
    }
}
