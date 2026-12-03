import SwiftUI

struct OverviewScreen: View {
    @Bindable var store: DaylistStore

    let onOpenCreate: () -> Void
    let onOpenRangePicker: () -> Void
    let onOpenSettings: () -> Void

    private var todayKey: String {
        DaylistLogic.todayKey()
    }

    private var activeTodos: [TodoSnapshot] {
        store.activeTodos
    }

    private var stats: OverviewStats {
        DaylistLogic.computeOverviewStats(
            todos: activeTodos,
            today: todayKey,
            rangeStart: store.rangeStart,
            rangeEnd: store.rangeEnd
        )
    }

    private let statColumns = [
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9)
    ]

    private let cardColumns = [
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerBar

                if activeTodos.isEmpty {
                    onboardingCard
                } else {
                    kpiGrid
                    chartPanel
                    overduePanel
                    highlightsPanel
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            Text("总览")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Theme.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("备份与设置")
        }
    }

    private var onboardingCard: some View {
        VStack(spacing: 18) {
            Text("还没有发布待办")
                .font(.system(size: 23, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Button {
                onOpenCreate()
            } label: {
                Text("写第一条待办")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.accent)
                    )
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 20)
        .paperCard()
    }

    private var kpiGrid: some View {
        let s = stats
        let todayCount = s.todayTasks.count
        let todaySub = todayCount > 0
            ? (s.todayDone == todayCount ? "今天已全部完成" : "还剩 \(todayCount - s.todayDone) 项")
            : "今天还没有安排"
        let overdueSub = s.overdue.isEmpty ? "没有超期" : "最久已超期 \(s.maxOverdueDays) 天"
        let deltaPrefix = s.weekDelta >= 0 ? "+" : ""
        let weekSub = "较上周 \(deltaPrefix)\(s.weekDelta) · 完成率 \(s.weekRate)%"

        return LazyVGrid(columns: statColumns, spacing: 9) {
            statCard(
                label: "今日进度",
                value: "\(s.todayDone)",
                unit: " / \(todayCount) 项",
                subtitle: todaySub,
                valueColor: Theme.ink
            )
            statCard(
                label: "超期未完成",
                value: "\(s.overdue.count)",
                unit: " 项",
                subtitle: overdueSub,
                valueColor: s.overdue.isEmpty ? Theme.ink : Theme.danger2
            )
            statCard(
                label: "本周完成",
                value: "\(s.completedThisWeek)",
                unit: " 项",
                subtitle: weekSub,
                valueColor: Theme.done
            )
            statCard(
                label: "重点标记",
                value: "\(s.highlightedTodos.count)",
                unit: " 条",
                subtitle: "\(s.highlightedTodos.count) 条待办",
                valueColor: Theme.mark
            )
        }
    }

    private func statCard(
        label: String,
        value: String,
        unit: String,
        subtitle: String,
        valueColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(value)
                    .font(.system(size: 23, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                Text(unit)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }

            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .paperCard(cornerRadius: 12)
    }

    private var chartPanel: some View {
        let s = stats
        let maxTotal = max(1, s.chartDays.map(\.total).max() ?? 1)
        let rangeNote = s.rangeTotal > 0
            ? "周期内共 \(s.rangeTotal) 项 · 已完成 \(s.rangeDone) 项（\(s.rangeRate)%）· 超期 \(s.rangeOverdue) 项 · 待办 \(s.rangePlanned) 项"
            : "这个周期内还没有安排待办"

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("周期总览")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("共 \(s.chartDays.count) 天")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)

                    Spacer()

                    Button {
                        onOpenRangePicker()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar")
                                .font(.system(size: 12))
                            Text(DaylistLogic.formatRangeCompact(store.rangeStart, store.rangeEnd))
                                .font(.system(size: 11.5, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(Theme.ink2)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.surface2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Theme.line, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 12) {
                    legendDot(color: Theme.done, text: "已完成")
                    legendDot(color: Theme.planned, text: "待办")
                    legendDot(color: Theme.danger, text: "超期")
                }
            }

            if s.chartDays.count <= 14 {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(s.chartDays) { day in
                        chartColumn(day: day, maxTotal: maxTotal)
                            .frame(maxWidth: .infinity)
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(s.chartDays) { day in
                            chartColumn(day: day, maxTotal: maxTotal)
                                .frame(width: 28)
                        }
                    }
                }
            }

            Text(rangeNote)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
        }
        .padding(14)
        .paperCard()
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.muted)
        }
    }

    private func chartColumn(day: OverviewDayPoint, maxTotal: Int) -> some View {
        let trackHeight: CGFloat = 108
        let ratio = day.total > 0 ? max(0.05, CGFloat(day.total) / CGFloat(maxTotal)) : 0
        let stackHeight = trackHeight * ratio

        return Button {
            store.goDay(day.dateKey)
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .bottom) {
                    Color.clear.frame(height: trackHeight)

                    if day.total == 0 {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Theme.surface2)
                            .frame(maxWidth: 18)
                            .frame(height: 3)
                    } else {
                        VStack(spacing: 0) {
                            if day.planned > 0 {
                                Rectangle()
                                    .fill(Theme.planned)
                                    .frame(height: stackHeight * CGFloat(day.planned) / CGFloat(day.total))
                            }
                            if day.overdue > 0 {
                                Rectangle()
                                    .fill(Theme.danger)
                                    .frame(height: stackHeight * CGFloat(day.overdue) / CGFloat(day.total))
                            }
                            if day.done > 0 {
                                Rectangle()
                                    .fill(Theme.done)
                                    .frame(height: stackHeight * CGFloat(day.done) / CGFloat(day.total))
                            }
                        }
                        .frame(maxWidth: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }

                Text(day.weekdayLabel)
                    .font(.system(size: 9, weight: day.isToday ? .bold : .regular))
                    .foregroundStyle(day.isToday ? Theme.accent : Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text("\(day.dayNumber)")
                    .font(.system(size: 11, weight: day.isToday ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundStyle(day.isToday ? Theme.accent : Theme.ink2)
            }
        }
        .buttonStyle(.plain)
    }

    private var overduePanel: some View {
        let s = stats
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("超期情况")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("\(s.overdue.count) 项")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }

            if s.overdue.isEmpty {
                HStack(spacing: 9) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.done)
                    Text("没有超期事项")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: cardColumns, spacing: 9) {
                    ForEach(Array(s.overdue.prefix(5))) { todo in
                        Button {
                            store.goDay(todo.dateKey)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("超期 \(DaylistLogic.overdueDays(todo, today: todayKey)) 天")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(Theme.danger2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .fill(Theme.overdueBadgeBg)
                                        )
                                    Spacer()
                                    if todo.highlighted {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.mark)
                                    }
                                }

                                Text(todo.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 0)

                                Text("计划 \(DaylistLogic.formatShort(todo.dateKey))")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(Theme.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
                            .padding(11)
                            .paperCard(background: Theme.overdueCardBg, borderColor: Theme.dangerLine, cornerRadius: 10)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if s.overdue.count > 5 {
                    Button {
                        store.goDay(todayKey)
                    } label: {
                        HStack(spacing: 4) {
                            Text("还有 \(s.overdue.count - 5) 项，去今天查看")
                            Image(systemName: "arrow.right")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .paperCard()
    }

    private var highlightsPanel: some View {
        let items = stats.highlightedTodos
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("重点标记")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("\(items.count) 条")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }

            if items.isEmpty {
                HStack(spacing: 9) {
                    Image(systemName: "star")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.markStrong)
                    Text("没有重点标注的待办")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: cardColumns, spacing: 9) {
                    ForEach(items) { todo in
                        let overdue = DaylistLogic.isOverdue(todo, today: todayKey)
                        let badge = todo.done ? "已完成" : (overdue ? "超期 \(DaylistLogic.overdueDays(todo, today: todayKey)) 天" : "待办")

                        Button {
                            store.openTodoFromOverview(id: todo.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(badge)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(overdue ? Theme.danger2 : Theme.mark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(overdue ? Theme.overdueBadgeBg : Theme.markSoft)
                                    )

                                Text(todo.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 0)

                                Text(todo.done ? DaylistLogic.formatShort(todo.dateKey) : "计划 \(DaylistLogic.formatShort(todo.dateKey))")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(Theme.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
                            .padding(11)
                            .paperCard(background: Theme.markBg, borderColor: Theme.markBgLine, cornerRadius: 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .paperCard()
    }
}
