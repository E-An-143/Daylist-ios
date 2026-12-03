import SwiftUI

struct RangePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    @State private var editingField: RangeAnchor?
    @State private var cursorMonth: String = DaylistLogic.startOfMonthKey(for: DaylistLogic.todayKey())

    private var todayKey: String {
        DaylistLogic.todayKey()
    }

    private var dayCount: Int {
        max(1, DaylistLogic.daysBetween(store.rangeStart, to: store.rangeEnd) + 1)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let field = editingField {
                        calendarPickerSection(for: field)
                    } else {
                        overviewSection
                    }
                }
                .padding(16)
            }
            .background(Theme.surface)
            .navigationTitle("选择统计周期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
    }

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("统计周期（共 \(dayCount) 天，最多可选 \(DaylistLogic.rangeMaxDays) 天）")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)

            HStack(spacing: 8) {
                rangeDateField(label: "开始日期", value: store.rangeStart, anchor: .start)
                Text("—")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.lineStrong)
                    .padding(.top, 16)
                rangeDateField(label: "结束日期", value: store.rangeEnd, anchor: .end)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(RangePreset.allCases) { preset in
                    let isActive = isPresetActive(preset)
                    Button {
                        let next = DaylistLogic.presetRange(preset, today: todayKey)
                        store.rangeStart = next.start
                        store.rangeEnd = next.end
                    } label: {
                        Text(preset.label)
                            .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                            .foregroundStyle(isActive ? Theme.accent : Theme.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .paperCard(
                                background: isActive ? Theme.accentSoft : Theme.surface2,
                                borderColor: isActive ? Theme.accent : Theme.line,
                                cornerRadius: 9
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                let def = DaylistLogic.defaultRange(today: todayKey)
                store.rangeStart = def.start
                store.rangeEnd = def.end
            } label: {
                Text("恢复默认（前6天 + 今天起8天）")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .paperCard(background: Theme.surface, borderColor: Theme.line, cornerRadius: 9)
            }
            .buttonStyle(.plain)
        }
    }

    private func rangeDateField(label: String, value: String, anchor: RangeAnchor) -> some View {
        Button {
            editingField = anchor
            cursorMonth = DaylistLogic.startOfMonthKey(for: value)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                HStack {
                    Text(DaylistLogic.formatSlash(value))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "calendar")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.accent)
                }
                .padding(.horizontal, 10)
                .frame(height: 38)
                .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 8)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func calendarPickerSection(for field: RangeAnchor) -> some View {
        let selectedKey = field == .start ? store.rangeStart : store.rangeEnd
        return VStack(spacing: 12) {
            HStack {
                Button {
                    editingField = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("返回")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)

                Spacer()

                Text(field == .start ? "选择开始日期" : "选择结束日期")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)

                Spacer()

                Button("今天") {
                    applyPickedDate(todayKey, for: field)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
            }

            MonthCalendarGrid(
                monthStartKey: cursorMonth,
                cellStyle: { key in
                    let inRange = key > store.rangeStart && key < store.rangeEnd
                    let isEdge = key != selectedKey && (key == store.rangeStart || key == store.rangeEnd)
                    let disabled = field == .start ? key > store.rangeEnd : key < store.rangeStart
                    return CalendarCellStyle(
                        isSelected: key == selectedKey,
                        isInRange: inRange,
                        isEdge: isEdge,
                        isToday: key == todayKey,
                        isDisabled: disabled
                    )
                },
                onShiftMonth: { delta in
                    cursorMonth = DaylistLogic.shiftMonth(cursorMonth, by: delta)
                },
                onTapMonthTitle: nil,
                onSelectDate: { key in
                    applyPickedDate(key, for: field)
                }
            )
            .padding(12)
            .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 12)
        }
    }

    private func applyPickedDate(_ key: String, for field: RangeAnchor) {
        let clamped: (start: String, end: String)
        if field == .start {
            clamped = DaylistLogic.clampRange(start: key, end: store.rangeEnd, anchor: .start)
        } else {
            clamped = DaylistLogic.clampRange(start: store.rangeStart, end: key, anchor: .end)
        }
        store.rangeStart = clamped.start
        store.rangeEnd = clamped.end
        editingField = nil
    }

    private func isPresetActive(_ preset: RangePreset) -> Bool {
        let range = DaylistLogic.presetRange(preset, today: todayKey)
        return store.rangeStart == range.start && store.rangeEnd == range.end
    }
}
