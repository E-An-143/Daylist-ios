import Foundation

enum ClonePattern: String, CaseIterable, Identifiable, Sendable {
    case range
    case daily
    case weekdays
    case weekends

    var id: String { rawValue }

    var label: String {
        switch self {
        case .range: return "自选起止日期"
        case .daily: return "克隆至后续每一天"
        case .weekdays: return "克隆至后续工作日"
        case .weekends: return "克隆至后续休息日"
        }
    }

    var hint: String {
        switch self {
        case .range: return "包含起止之间的每一天"
        case .daily: return "包含工作日和休息日"
        case .weekdays: return "周一至周五"
        case .weekends: return "周六、周日"
        }
    }
}

enum RangePreset: Int, CaseIterable, Identifiable, Sendable {
    case days7 = 7
    case days14 = 14
    case days30 = 30
    case currentMonth = 0

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .days7: return "过去7天"
        case .days14: return "过去14天"
        case .days30: return "过去30天"
        case .currentMonth: return "本月"
        }
    }
}

enum RangeAnchor: Sendable {
    case start
    case end
}

struct CalendarCellItem: Hashable, Identifiable, Sendable {
    let index: Int
    let dateKey: String?
    let dayNumber: Int?

    var id: Int { index }
}

struct OverviewDayPoint: Hashable, Identifiable, Sendable {
    let dateKey: String
    let dayNumber: Int
    let weekdayLabel: String
    let isToday: Bool
    let total: Int
    let done: Int
    let overdue: Int
    let planned: Int

    var id: String { dateKey }
}

struct OverviewStats: Sendable {
    let todayTasks: [TodoSnapshot]
    let todayDone: Int
    let overdue: [TodoSnapshot]
    let maxOverdueDays: Int
    let weekStart: String
    let weekDone: Int
    let weekTotal: Int
    let weekRate: Int
    let completedThisWeek: Int
    let completedLastWeek: Int
    let weekDelta: Int
    let highlightedTodos: [TodoSnapshot]
    let chartDays: [OverviewDayPoint]
    let rangeTotal: Int
    let rangeDone: Int
    let rangeOverdue: Int
    let rangePlanned: Int
    let rangeRate: Int
}

enum DaylistLogic {
    static let maxTodoTitleLength = 200
    static let maxNoteLength = 2000
    static let maxGroupNameLength = 24
    static let rangeMaxDays = 31
    static let maxBackupBytes = 10 * 1024 * 1024

    static let weekdayLabels = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
    static let weekdayShortLabels = ["日", "一", "二", "三", "四", "五", "六"]
    static let mondayFirstHeaders = ["一", "二", "三", "四", "五", "六", "日"]

    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "zh_CN")
        cal.timeZone = .current
        cal.firstWeekday = 2 // Monday
        return cal
    }

    static func dateKey(from date: Date, in calendar: Calendar = calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    static func parseKey(_ key: String, in calendar: Calendar = calendar) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var comps = DateComponents()
        comps.calendar = calendar
        comps.timeZone = calendar.timeZone
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12 // Noon avoids DST boundary drift
        guard let date = calendar.date(from: comps) else { return nil }
        return dateKey(from: date, in: calendar) == key ? date : nil
    }

    static func validKey(_ key: String) -> Bool {
        parseKey(key) != nil
    }

    static func todayKey(reference: Date = Date()) -> String {
        dateKey(from: reference)
    }

    static func addDays(_ key: String, by amount: Int) -> String {
        guard let date = parseKey(key),
              let next = calendar.date(byAdding: .day, value: amount, to: date) else {
            return key
        }
        return dateKey(from: next)
    }

    static func daysBetween(_ from: String, to: String) -> Int {
        guard let startDate = parseKey(from),
              let endDate = parseKey(to) else {
            return 0
        }
        let startDay = calendar.startOfDay(for: startDate)
        let endDay = calendar.startOfDay(for: endDate)
        return calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0
    }

    static func startOfWeek(_ key: String) -> String {
        guard let date = parseKey(key) else { return key }
        let weekday = calendar.component(.weekday, from: date) // 1=Sun, 2=Mon...7=Sat
        let offset = (weekday + 5) % 7
        return addDays(key, by: -offset)
    }

    static func startOfMonthKey(for key: String) -> String {
        guard let date = parseKey(key) else { return key }
        let comps = calendar.dateComponents([.year, .month], from: date)
        let first = calendar.date(from: DateComponents(year: comps.year, month: comps.month, day: 1, hour: 12)) ?? date
        return dateKey(from: first)
    }

    static func endOfMonthKey(for key: String) -> String {
        guard let startDate = parseKey(startOfMonthKey(for: key)),
              let range = calendar.range(of: .day, in: .month, for: startDate),
              let last = calendar.date(byAdding: .day, value: range.count - 1, to: startDate) else {
            return key
        }
        return dateKey(from: last)
    }

    static func shiftMonth(_ monthStartKey: String, by delta: Int) -> String {
        guard let date = parseKey(startOfMonthKey(for: monthStartKey)),
              let shifted = calendar.date(byAdding: .month, value: delta, to: date) else {
            return monthStartKey
        }
        return startOfMonthKey(for: dateKey(from: shifted))
    }

    static func weekdayIndex(_ key: String) -> Int {
        guard let date = parseKey(key) else { return 0 }
        return calendar.component(.weekday, from: date) - 1 // 0=Sun...6=Sat
    }

    static func dayOfMonth(_ key: String) -> Int {
        guard let date = parseKey(key) else { return 1 }
        return calendar.component(.day, from: date)
    }

    static func yearAndMonth(_ key: String) -> (year: Int, month: Int) {
        guard let date = parseKey(key) else { return (2026, 1) }
        let comps = calendar.dateComponents([.year, .month], from: date)
        return (comps.year ?? 2026, comps.month ?? 1)
    }

    /// Always outputs 42 cells (6 weeks, Monday-first) matching the web calendar layout.
    static func monthMatrix(year: Int, month: Int) -> [CalendarCellItem] {
        var comps = DateComponents()
        comps.calendar = calendar
        comps.timeZone = calendar.timeZone
        comps.year = year
        comps.month = month
        comps.day = 1
        comps.hour = 12
        guard let first = calendar.date(from: comps),
              let dayRange = calendar.range(of: .day, in: .month, for: first) else {
            return []
        }
        let weekday = calendar.component(.weekday, from: first)
        let offset = (weekday + 5) % 7
        let totalDays = dayRange.count
        var cells: [CalendarCellItem] = []
        cells.reserveCapacity(42)

        for i in 0..<offset {
            cells.append(CalendarCellItem(index: i, dateKey: nil, dayNumber: nil))
        }
        for day in 1...totalDays {
            let key = String(format: "%04d-%02d-%02d", year, month, day)
            cells.append(CalendarCellItem(index: offset + day - 1, dateKey: key, dayNumber: day))
        }
        for i in (offset + totalDays)..<42 {
            cells.append(CalendarCellItem(index: i, dateKey: nil, dayNumber: nil))
        }
        return cells
    }

    // MARK: - Formatting

    static func formatShort(_ key: String) -> String {
        guard let date = parseKey(key) else { return key }
        let comps = calendar.dateComponents([.month, .day], from: date)
        return String(format: "%02d.%02d", comps.month ?? 1, comps.day ?? 1)
    }

    static func formatSlash(_ key: String) -> String {
        guard let date = parseKey(key) else { return key }
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d/%02d/%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    static func formatFull(_ key: String) -> String {
        guard let date = parseKey(key) else { return key }
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let w = weekdayLabels[weekdayIndex(key)]
        return "\(comps.year ?? 2026)年\(comps.month ?? 1)月\(comps.day ?? 1)日 \(w)"
    }

    static func formatMonthTitle(_ key: String) -> String {
        let ym = yearAndMonth(key)
        return "\(ym.year)年\(ym.month)月"
    }

    static func relativeLabel(_ key: String, reference: Date = Date()) -> String {
        let offset = daysBetween(todayKey(reference: reference), to: key)
        if offset == 0 { return "今天" }
        if offset == 1 { return "明天" }
        if offset == -1 { return "昨天" }
        if offset > 1 { return "还有 \(offset) 天" }
        return "已过去 \(-offset) 天"
    }

    static func formatRangeCompact(_ start: String, _ end: String) -> String {
        let head = formatShort(start)
        if start == end { return head }
        let startYM = yearAndMonth(start)
        let endYM = yearAndMonth(end)
        let tail = startYM.year == endYM.year
            ? formatShort(end)
            : "\(endYM.year).\(formatShort(end))"
        return "\(head) – \(tail)"
    }

    static func formatTime(_ date: Date, reference: Date = Date()) -> String {
        let key = dateKey(from: date)
        let today = todayKey(reference: reference)
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let time = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
        if key == today { return "今天 \(time)" }
        if key == addDays(today, by: -1) { return "昨天 \(time)" }
        if yearAndMonth(key).year == yearAndMonth(today).year {
            return String(format: "%02d.%02d %@", comps.month ?? 1, comps.day ?? 1, time)
        }
        return "\(comps.year ?? 2026)年\(comps.month ?? 1)月\(comps.day ?? 1)日 \(time)"
    }

    // MARK: - Domain Rules (1:1 Parity with app.js)

    static func isOverdue(_ todo: TodoSnapshot, today: String) -> Bool {
        todo.deletedAt == nil && !todo.done && todo.dateKey < today
    }

    static func overdueDays(_ todo: TodoSnapshot, today: String) -> Int {
        max(1, daysBetween(todo.dateKey, to: today))
    }

    static func overdueTodos(from todos: [TodoSnapshot], today: String) -> [TodoSnapshot] {
        todos.filter { isOverdue($0, today: today) }.sorted { a, b in
            if a.highlighted != b.highlighted { return a.highlighted }
            if a.dateKey != b.dateKey { return a.dateKey < b.dateKey }
            return a.createdAt < b.createdAt
        }
    }

    static func sortDayTasks(_ list: [TodoSnapshot]) -> [TodoSnapshot] {
        list.sorted { a, b in
            if a.done != b.done { return !a.done }
            if a.done {
                return (a.completedAt ?? a.updatedAt) > (b.completedAt ?? b.updatedAt)
            }
            return a.createdAt < b.createdAt
        }
    }

    static func sortGroupTasks(_ list: [TodoSnapshot]) -> [TodoSnapshot] {
        list.sorted { a, b in
            if a.done != b.done { return !a.done }
            if a.dateKey != b.dateKey { return a.dateKey < b.dateKey }
            if a.done {
                return (a.completedAt ?? a.updatedAt) > (b.completedAt ?? b.updatedAt)
            }
            return a.createdAt < b.createdAt
        }
    }

    static func groupNameKey(_ name: String) -> String {
        let collapsed = name.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func uniqueGroupName(_ rawName: String, existing: [GroupSnapshot]) -> String {
        let trimmed = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxGroupNameLength))
        let taken: (String) -> Bool = { candidate in
            let key = groupNameKey(candidate)
            return existing.contains { groupNameKey($0.name) == key }
        }
        if !taken(trimmed) { return trimmed }

        var base = trimmed
        if let range = trimmed.range(of: #"\s*\(\d+\)$"#, options: .regularExpression) {
            let stripped = String(trimmed[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !stripped.isEmpty {
                base = String(stripped.prefix(maxGroupNameLength))
            }
        }
        for index in 2...999 {
            let suffix = " (\(index))"
            let keep = max(1, maxGroupNameLength - suffix.count)
            let candidate = "\(String(base.prefix(keep)))\(suffix)"
            if !taken(candidate) { return candidate }
        }
        return trimmed
    }

    static func cloneTargetDates(
        sourceDate: String,
        start: String?,
        end: String?,
        pattern: ClonePattern
    ) -> [String] {
        guard let start, let end, validKey(start), validKey(end),
              end >= start, start > sourceDate else {
            return []
        }
        var dates: [String] = []
        var cursor = start
        while validKey(cursor) && cursor <= end {
            let weekday = weekdayIndex(cursor) // 0=Sun, 6=Sat
            let isWeekend = weekday == 0 || weekday == 6
            let include: Bool
            switch pattern {
            case .range, .daily: include = true
            case .weekdays: include = !isWeekend
            case .weekends: include = isWeekend
            }
            if include { dates.append(cursor) }
            cursor = addDays(cursor, by: 1)
        }
        return dates
    }

    static func defaultRange(today: String) -> (start: String, end: String) {
        let start = addDays(today, by: -6)
        return (start, addDays(start, by: 13))
    }

    static func clampRange(start: String, end: String, anchor: RangeAnchor) -> (start: String, end: String) {
        guard validKey(start), validKey(end) else { return (start, end) }
        var from = start
        var to = end
        if from > to {
            if anchor == .end { from = to } else { to = from }
        }
        if daysBetween(from, to: to) > rangeMaxDays - 1 {
            if anchor == .end {
                from = addDays(to, by: -(rangeMaxDays - 1))
            } else {
                to = addDays(from, by: rangeMaxDays - 1)
            }
        }
        return (from, to)
    }

    static func presetRange(_ preset: RangePreset, today: String) -> (start: String, end: String) {
        switch preset {
        case .currentMonth:
            return clampRange(start: startOfMonthKey(for: today), end: endOfMonthKey(for: today), anchor: .end)
        case .days7, .days14, .days30:
            let days = min(preset.rawValue, rangeMaxDays)
            return clampRange(start: addDays(today, by: -(days - 1)), end: today, anchor: .end)
        }
    }

    static func computeOverviewStats(
        todos activeTodos: [TodoSnapshot],
        today: String,
        rangeStart: String,
        rangeEnd: String
    ) -> OverviewStats {
        let todayTasks = activeTodos.filter { $0.dateKey == today }
        let todayDone = todayTasks.filter(\.done).count
        let overdue = overdueTodos(from: activeTodos, today: today)
        let maxOverdue = overdue.map { overdueDays($0, today: today) }.max() ?? 0

        let weekStart = startOfWeek(today)
        let weekEnd = addDays(weekStart, by: 6)
        let lastWeekStart = addDays(weekStart, by: -7)
        let lastWeekEnd = addDays(weekStart, by: -1)

        let weekTasks = activeTodos.filter { $0.dateKey >= weekStart && $0.dateKey <= weekEnd }
        let weekDone = weekTasks.filter(\.done).count
        let weekRate = weekTasks.isEmpty ? 0 : Int((Double(weekDone) / Double(weekTasks.count) * 100).rounded())

        let completedThisWeek = activeTodos.filter { todo in
            guard let completedAt = todo.completedAt else { return false }
            let key = dateKey(from: completedAt)
            return key >= weekStart && key <= weekEnd
        }.count

        let completedLastWeek = activeTodos.filter { todo in
            guard let completedAt = todo.completedAt else { return false }
            let key = dateKey(from: completedAt)
            return key >= lastWeekStart && key <= lastWeekEnd
        }.count

        let highlightedTodos = activeTodos.filter(\.highlighted).sorted { a, b in
            if a.dateKey != b.dateKey { return a.dateKey < b.dateKey }
            return a.createdAt > b.createdAt
        }

        let dayCount = max(1, daysBetween(rangeStart, to: rangeEnd) + 1)
        var points: [OverviewDayPoint] = []
        points.reserveCapacity(dayCount)
        for offset in 0..<dayCount {
            let key = addDays(rangeStart, by: offset)
            let list = activeTodos.filter { $0.dateKey == key }
            let done = list.filter(\.done).count
            let overdueCount = key < today ? list.filter { !$0.done }.count : 0
            let planned = list.count - done - overdueCount
            let isToday = key == today
            let dayText = isToday ? "今天" : "周\(weekdayShortLabels[weekdayIndex(key)])"
            points.append(OverviewDayPoint(
                dateKey: key,
                dayNumber: dayOfMonth(key),
                weekdayLabel: dayText,
                isToday: isToday,
                total: list.count,
                done: done,
                overdue: overdueCount,
                planned: planned
            ))
        }

        let rangeTotal = points.reduce(0) { $0 + $1.total }
        let rangeDone = points.reduce(0) { $0 + $1.done }
        let rangeOverdue = points.reduce(0) { $0 + $1.overdue }
        let rangePlanned = points.reduce(0) { $0 + $1.planned }
        let rangeRate = rangeTotal > 0 ? Int((Double(rangeDone) / Double(rangeTotal) * 100).rounded()) : 0

        return OverviewStats(
            todayTasks: todayTasks,
            todayDone: todayDone,
            overdue: overdue,
            maxOverdueDays: maxOverdue,
            weekStart: weekStart,
            weekDone: weekDone,
            weekTotal: weekTasks.count,
            weekRate: weekRate,
            completedThisWeek: completedThisWeek,
            completedLastWeek: completedLastWeek,
            weekDelta: completedThisWeek - completedLastWeek,
            highlightedTodos: highlightedTodos,
            chartDays: points,
            rangeTotal: rangeTotal,
            rangeDone: rangeDone,
            rangeOverdue: rangeOverdue,
            rangePlanned: rangePlanned,
            rangeRate: rangeRate
        )
    }

    static func monthProgress(todos: [TodoSnapshot], year: Int, month: Int) -> (done: Int, total: Int, rate: Int) {
        let prefix = String(format: "%04d-%02d", year, month)
        let list = todos.filter { $0.deletedAt == nil && $0.dateKey.hasPrefix(prefix) }
        let done = list.filter(\.done).count
        let rate = list.isEmpty ? 0 : Int((Double(done) / Double(list.count) * 100).rounded())
        return (done, list.count, rate)
    }
}
