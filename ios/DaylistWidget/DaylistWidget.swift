import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

struct ToggleTodoWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "切换待办完成状态"
    static let description = IntentDescription("在桌面小组件中直接完成或取消完成一条待办。")

    @Parameter(title: "待办ID")
    var todoId: String

    init() {
        self.todoId = ""
    }

    init(todoId: String) {
        self.todoId = todoId
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let targetId = todoId
        guard !targetId.isEmpty else { return .result() }
        let container = SharedModelContainer.makeContainer()
        let context = container.mainContext
        let descriptor = FetchDescriptor<TodoRecord>(
            predicate: #Predicate { $0.id == targetId }
        )
        if let record = try? context.fetch(descriptor).first, record.deletedAt == nil {
            record.done.toggle()
            let now = Date()
            record.completedAt = record.done ? now : nil
            record.updatedAt = now
            try? context.save()
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct DaylistWidgetEntry: TimelineEntry, Sendable {
    let date: Date
    let todayKey: String
    let totalCount: Int
    let doneCount: Int
    let overdueCount: Int
    let topTasks: [TodoSnapshot]
}

struct DaylistTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaylistWidgetEntry {
        let today = DaylistLogic.todayKey()
        return DaylistWidgetEntry(
            date: Date(),
            todayKey: today,
            totalCount: 4,
            doneCount: 2,
            overdueCount: 1,
            topTasks: [
                TodoSnapshot(
                    id: "sample-1",
                    dateKey: today,
                    title: "整理本周会议纪要",
                    done: false,
                    highlighted: true,
                    groupId: nil,
                    createdAt: Date(),
                    updatedAt: Date(),
                    completedAt: nil,
                    deletedAt: nil,
                    notes: []
                ),
                TodoSnapshot(
                    id: "sample-2",
                    dateKey: today,
                    title: "确认项目排期",
                    done: false,
                    highlighted: false,
                    groupId: nil,
                    createdAt: Date(),
                    updatedAt: Date(),
                    completedAt: nil,
                    deletedAt: nil,
                    notes: []
                )
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DaylistWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaylistWidgetEntry>) -> Void) {
        let entry = loadEntry()
        // Refresh around next hour or midnight
        let now = Date()
        let nextHour = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextHour)))
    }

    private func loadEntry() -> DaylistWidgetEntry {
        let now = Date()
        let today = DaylistLogic.todayKey(reference: now)
        let container = SharedModelContainer.makeContainer()
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<TodoRecord>(sortBy: [SortDescriptor(\.createdAt)])
        let records = (try? context.fetch(descriptor)) ?? []
        let active = records.filter { $0.deletedAt == nil }.map(\.snapshot)

        let todayTasks = active.filter { $0.dateKey == today }
        let doneCount = todayTasks.filter(\.done).count
        let overdueCount = DaylistLogic.overdueTodos(from: active, today: today).count

        let pending = todayTasks
            .filter { !$0.done }
            .sorted { a, b in
                if a.highlighted != b.highlighted { return a.highlighted }
                return a.createdAt < b.createdAt
            }

        return DaylistWidgetEntry(
            date: now,
            todayKey: today,
            totalCount: todayTasks.count,
            doneCount: doneCount,
            overdueCount: overdueCount,
            topTasks: Array(pending.prefix(3))
        )
    }
}

struct DaylistWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DaylistWidgetEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            default:
                mediumView
            }
        }
        .containerBackground(Theme.surface, for: .widget)
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("今天")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Spacer()
                Text(DaylistLogic.formatShort(entry.todayKey))
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(entry.doneCount)")
                    .font(.system(size: 30, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text("/ \(entry.totalCount)")
                    .font(.system(size: 14, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }

            progressBar

            if entry.overdueCount > 0 {
                Text("超期 \(entry.overdueCount) 项")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Theme.danger2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.overdueBadgeBg)
                    )
            } else {
                Text(entry.totalCount == 0 ? "暂无安排" : (entry.doneCount == entry.totalCount ? "全部完成" : "还有 \(entry.totalCount - entry.doneCount) 项"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("今天")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Spacer()
                    Text(DaylistLogic.formatShort(entry.todayKey))
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 0)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(entry.doneCount)")
                        .font(.system(size: 28, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Text("/ \(entry.totalCount)")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }

                progressBar

                if entry.overdueCount > 0 {
                    Text("超期 \(entry.overdueCount) 项")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Theme.danger2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Theme.overdueBadgeBg)
                        )
                } else {
                    Text(entry.totalCount == 0 ? "暂无安排" : (entry.doneCount == entry.totalCount ? "已全部完成" : "还有 \(entry.totalCount - entry.doneCount) 项"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 104, alignment: .leading)

            Rectangle()
                .fill(Theme.line)
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 7) {
                if entry.topTasks.isEmpty {
                    Spacer(minLength: 0)
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(Theme.done)
                        Text(entry.totalCount == 0 ? "今天还没有安排" : "今天的待办已全部完成")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                } else {
                    ForEach(entry.topTasks) { todo in
                        Button(intent: ToggleTodoWidgetIntent(todoId: todo.id)) {
                            HStack(spacing: 7) {
                                Circle()
                                    .strokeBorder(Theme.lineStrong, lineWidth: 1.5)
                                    .frame(width: 16, height: 16)

                                Text(todo.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)

                                Spacer(minLength: 0)

                                if todo.highlighted {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(Theme.mark)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(todo.highlighted ? Theme.markBg : Theme.surface2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var progressBar: some View {
        let ratio = entry.totalCount > 0 ? CGFloat(entry.doneCount) / CGFloat(entry.totalCount) : 0
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.surface3)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: max(0, proxy.size.width * ratio))
            }
        }
        .frame(height: 5)
    }
}

@main
struct DaylistWidget: Widget {
    let kind: String = "DaylistWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaylistTimelineProvider()) { entry in
            DaylistWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("今日待办")
        .description("快速查看今日进度与优先待办，支持在桌面直接勾选完成。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
