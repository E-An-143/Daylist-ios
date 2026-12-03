import SwiftUI

struct CloneSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    let todoId: String

    enum CloneField {
        case start
        case end
    }

    @State private var pattern: ClonePattern = .range
    @State private var startDate: String?
    @State private var endDate: String?
    @State private var activeField: CloneField = .start
    @State private var cursorMonth: String = DaylistLogic.startOfMonthKey(for: DaylistLogic.todayKey())

    private var todo: TodoSnapshot? {
        store.activeTodos.first(where: { $0.id == todoId })
    }

    private var isAdvanced: Bool {
        pattern != .range
    }

    private var targetDates: [String] {
        guard let todo else { return [] }
        return DaylistLogic.cloneTargetDates(
            sourceDate: todo.dateKey,
            start: startDate,
            end: endDate,
            pattern: pattern
        )
    }

    private var targetDateSet: Set<String> {
        Set(targetDates)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let todo {
                        Text("克隆「\(todo.title)」")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            dateFieldButton(field: .start, label: "开始日期", value: startDate, disabled: isAdvanced)
                            Text("—")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.lineStrong)
                                .padding(.top, 16)
                            dateFieldButton(field: .end, label: "结束日期", value: endDate, disabled: false)
                        }

                        MonthCalendarGrid(
                            monthStartKey: cursorMonth,
                            cellStyle: { key in
                                let selectedKey = activeField == .start ? startDate : endDate
                                let disabled = key <= todo.dateKey || ((isAdvanced || activeField == .end) && startDate != nil && key < startDate!)
                                let inRange = targetDateSet.contains(key)
                                let isEdge = inRange && (key == startDate || key == endDate)
                                return CalendarCellStyle(
                                    isSelected: key == selectedKey,
                                    isInRange: inRange,
                                    isEdge: isEdge,
                                    isToday: key == DaylistLogic.todayKey(),
                                    isDisabled: disabled
                                )
                            },
                            onShiftMonth: { delta in
                                cursorMonth = DaylistLogic.shiftMonth(cursorMonth, by: delta)
                            },
                            onTapMonthTitle: nil,
                            onSelectDate: { key in
                                selectDay(key, sourceDate: todo.dateKey)
                            }
                        )
                        .padding(12)
                        .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 12)

                        HStack {
                            Menu {
                                ForEach([ClonePattern.daily, .weekdays, .weekends, .range]) { item in
                                    Button {
                                        selectPattern(item, sourceDate: todo.dateKey)
                                    } label: {
                                        if pattern == item {
                                            Label("\(item.label)（\(item.hint)）", systemImage: "checkmark")
                                        } else {
                                            Text("\(item.label)（\(item.hint)）")
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text("高级选项")
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 10))
                                }
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(isAdvanced ? Theme.accent : Theme.ink2)
                                .padding(.horizontal, 11)
                                .frame(height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isAdvanced ? Theme.accentSoft : Theme.surface2)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(isAdvanced ? Theme.accent : Theme.line, lineWidth: 1)
                                )
                            }

                            Spacer()

                            if isAdvanced {
                                Text(pattern.label)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }

                        if endDate != nil && targetDates.isEmpty {
                            Text("当前范围没有符合条件的日期，请重新选择。")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.danger)
                        }

                        HStack(spacing: 10) {
                            Button {
                                dismiss()
                            } label: {
                                Text("取消")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.ink2)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 42)
                                    .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 10)
                            }
                            .buttonStyle(.plain)

                            Button {
                                submitClone()
                            } label: {
                                Text(targetDates.isEmpty ? "确认克隆" : "克隆 \(targetDates.count) 项")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 42)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(targetDates.isEmpty ? Theme.accent.opacity(0.45) : Theme.accent)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(targetDates.isEmpty)
                        }
                    } else {
                        Text("原待办已不存在，请关闭后重新选择。")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(16)
            }
            .background(Theme.surface)
            .navigationTitle(activeField == .start ? "选择开始日期" : "选择结束日期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .onAppear {
            if let todo {
                let nextDay = DaylistLogic.addDays(todo.dateKey, by: 1)
                cursorMonth = DaylistLogic.startOfMonthKey(for: nextDay)
            }
        }
    }

    private func dateFieldButton(field: CloneField, label: String, value: String?, disabled: Bool) -> some View {
        let isActive = activeField == field && !disabled
        return Button {
            guard !disabled else { return }
            activeField = field
            if let key = value ?? startDate {
                cursorMonth = DaylistLogic.startOfMonthKey(for: key)
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                HStack {
                    Text(value.map(DaylistLogic.formatSlash) ?? "请选择")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(value == nil ? Theme.muted : Theme.ink)
                    Spacer()
                    if !disabled {
                        Image(systemName: "calendar")
                            .font(.system(size: 13))
                            .foregroundStyle(isActive ? Theme.accent : Theme.muted)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ? Theme.accentSoft : Theme.surface2)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isActive ? Theme.accent : Theme.line, lineWidth: 1)
                )
            }
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .frame(maxWidth: .infinity)
    }

    private func selectDay(_ key: String, sourceDate: String) {
        guard key > sourceDate else { return }
        if pattern != .range || activeField == .end {
            if let s = startDate, key < s { return }
            if startDate == nil { startDate = key }
            endDate = key
        } else {
            startDate = key
            endDate = key
            activeField = .end
        }
    }

    private func selectPattern(_ newPattern: ClonePattern, sourceDate: String) {
        pattern = newPattern
        if newPattern == .range {
            startDate = nil
            endDate = nil
            activeField = .start
            cursorMonth = DaylistLogic.startOfMonthKey(for: DaylistLogic.addDays(sourceDate, by: 1))
        } else {
            let nextDay = DaylistLogic.addDays(sourceDate, by: 1)
            startDate = nextDay
            endDate = nil
            activeField = .end
            cursorMonth = DaylistLogic.startOfMonthKey(for: nextDay)
        }
    }

    private func submitClone() {
        let dates = targetDates
        guard !dates.isEmpty else { return }
        let count = store.cloneTodo(id: todoId, dates: dates)
        dismiss()
        if count > 0 {
            let dest = dates.count == 1
                ? DaylistLogic.formatSlash(dates[0])
                : "\(DaylistLogic.formatSlash(dates[0])) 至 \(DaylistLogic.formatSlash(dates[dates.count - 1]))"
            store.showToast("已克隆 \(count) 项待办到 \(dest)")
        }
    }
}
