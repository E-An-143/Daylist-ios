import SwiftUI

struct MoveDaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    let todoId: String

    @State private var cursorMonth: String = DaylistLogic.startOfMonthKey(for: DaylistLogic.todayKey())

    private var todo: TodoSnapshot? {
        store.activeTodos.first(where: { $0.id == todoId })
    }

    private var groupName: String? {
        guard let gid = todo?.groupId else { return nil }
        return store.activeGroups.first(where: { $0.id == gid })?.name
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                MonthCalendarGrid(
                    monthStartKey: cursorMonth,
                    cellStyle: { key in
                        CalendarCellStyle(
                            isSelected: key == todo?.dateKey,
                            isToday: key == DaylistLogic.todayKey()
                        )
                    },
                    onShiftMonth: { delta in
                        cursorMonth = DaylistLogic.shiftMonth(cursorMonth, by: delta)
                    },
                    onTapMonthTitle: nil,
                    onSelectDate: { key in
                        store.moveTodoToDate(id: todoId, dateKey: key)
                        dismiss()
                    }
                )
                .padding(14)
                .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 12)

                if let groupName {
                    Text("当前在「\(groupName)」分组，移动后分组保持不变")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Theme.surface)
            .navigationTitle("移动到哪一天")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .onAppear {
            if let dateKey = todo?.dateKey {
                cursorMonth = DaylistLogic.startOfMonthKey(for: dateKey)
            }
        }
    }
}
