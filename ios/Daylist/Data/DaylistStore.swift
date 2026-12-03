import Foundation
import Observation
import SwiftData
import WidgetKit

enum AppTab: String, Hashable, CaseIterable {
    case overview
    case day
    case groups
    case trash
}

@Observable
@MainActor
final class DaylistStore {
    private let modelContext: ModelContext

    private(set) var todoRecords: [TodoRecord] = []
    private(set) var groupRecords: [GroupRecord] = []

    var activeTab: AppTab = .day
    var selectedDate: String = DaylistLogic.todayKey()
    var lastKnownDay: String = DaylistLogic.todayKey()

    var rangeStart: String
    var rangeEnd: String

    var expandedTodoID: String?
    var overdueOpen: Bool = false
    var highlightedFlashTodoID: String?

    /// Preserves card positions during in-place toggleDone animations until view/date/structural change.
    private var pinnedOrderIDs: [String] = []

    var toastMessage: String?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        let today = DaylistLogic.todayKey()
        let def = DaylistLogic.defaultRange(today: today)
        self.rangeStart = def.start
        self.rangeEnd = def.end
        reload()
    }

    var activeTodos: [TodoSnapshot] {
        todoRecords.filter { $0.deletedAt == nil }.map(\.snapshot)
    }

    var activeGroups: [GroupSnapshot] {
        groupRecords
            .filter { $0.deletedAt == nil }
            .sorted { $0.createdAt < $1.createdAt }
            .map(\.snapshot)
    }

    var trashTodos: [TodoSnapshot] {
        todoRecords
            .filter { $0.deletedAt != nil }
            .sorted { ($0.deletedAt ?? $0.updatedAt) > ($1.deletedAt ?? $1.updatedAt) }
            .map(\.snapshot)
    }

    var trashGroups: [GroupSnapshot] {
        groupRecords
            .filter { $0.deletedAt != nil }
            .sorted { ($0.deletedAt ?? $0.createdAt) > ($1.deletedAt ?? $1.createdAt) }
            .map(\.snapshot)
    }

    func reload() {
        let todoDesc = FetchDescriptor<TodoRecord>(sortBy: [SortDescriptor(\.createdAt)])
        let groupDesc = FetchDescriptor<GroupRecord>(sortBy: [SortDescriptor(\.createdAt)])
        todoRecords = (try? modelContext.fetch(todoDesc)) ?? []
        groupRecords = (try? modelContext.fetch(groupDesc)) ?? []
        normalizeGroupReferences()
    }

    private func saveAndRefresh(resyncOrder: Bool = true) {
        try? modelContext.save()
        reload()
        if resyncOrder {
            pinnedOrderIDs = []
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func normalizeGroupReferences() {
        let validIds = Set(groupRecords.filter { $0.deletedAt == nil }.map(\.id))
        var touched = false
        for record in todoRecords where record.deletedAt == nil {
            if let gid = record.groupId, !validIds.contains(gid) {
                record.groupId = nil
                touched = true
            }
        }
        if touched {
            try? modelContext.save()
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
    }

    // MARK: - Navigation & Day Rollover

    func goDay(_ key: String) {
        guard DaylistLogic.validKey(key) else { return }
        selectedDate = key
        activeTab = .day
        expandedTodoID = nil
        pinnedOrderIDs = []
    }

    func openTodoFromOverview(id: String) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        selectedDate = record.dateKey
        activeTab = .day
        expandedTodoID = id
        highlightedFlashTodoID = id
        pinnedOrderIDs = []
    }

    func checkDayChange(reference: Date = Date()) {
        let current = DaylistLogic.todayKey(reference: reference)
        guard current != lastKnownDay else { return }
        let wasToday = activeTab == .day && selectedDate == lastKnownDay
        lastKnownDay = current
        overdueOpen = false
        expandedTodoID = nil
        if wasToday {
            selectedDate = current
        }
        pinnedOrderIDs = []
    }

    // MARK: - Ordering Helpers

    func tasksForSelectedDay() -> [TodoSnapshot] {
        let list = activeTodos.filter { $0.dateKey == selectedDate }
        if pinnedOrderIDs.isEmpty {
            let sorted = DaylistLogic.sortDayTasks(list)
            return sorted
        }
        let orderMap = Dictionary(uniqueKeysWithValues: pinnedOrderIDs.enumerated().map { ($1, $0) })
        return list.sorted { a, b in
            let ia = orderMap[a.id] ?? Int.max
            let ib = orderMap[b.id] ?? Int.max
            if ia != ib { return ia < ib }
            return a.createdAt < b.createdAt
        }
    }

    private func captureOrderIfNeeded(for todos: [TodoSnapshot]) {
        if pinnedOrderIDs.isEmpty {
            pinnedOrderIDs = DaylistLogic.sortDayTasks(todos).map(\.id)
        }
    }

    func resetPinnedOrder() {
        pinnedOrderIDs = []
    }

    // MARK: - Todo Mutations

    @discardableResult
    func createTodo(title: String, dateKey: String, groupId: String?) -> TodoSnapshot? {
        let cleanTitle = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxTodoTitleLength))
        guard !cleanTitle.isEmpty else { return nil }
        let validDate = DaylistLogic.validKey(dateKey) ? dateKey : DaylistLogic.todayKey()
        let validGroupId: String? = {
            guard let gid = groupId,
                  groupRecords.contains(where: { $0.id == gid && $0.deletedAt == nil }) else {
                return nil
            }
            return gid
        }()
        let now = Date()
        let record = TodoRecord(
            dateKey: validDate,
            title: cleanTitle,
            done: false,
            highlighted: false,
            groupId: validGroupId,
            createdAt: now,
            updatedAt: now,
            completedAt: nil,
            deletedAt: nil,
            notes: []
        )
        modelContext.insert(record)
        saveAndRefresh()
        return record.snapshot
    }

    func updateTodo(id: String, title: String, groupId: String?) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        let cleanTitle = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxTodoTitleLength))
        guard !cleanTitle.isEmpty else { return }
        record.title = cleanTitle
        if let gid = groupId, groupRecords.contains(where: { $0.id == gid && $0.deletedAt == nil }) {
            record.groupId = gid
        } else {
            record.groupId = nil
        }
        record.updatedAt = Date()
        saveAndRefresh()
    }

    func toggleDone(id: String) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        // Lock current day ordering so card stays in place during checkmark animation
        let dayTasks = activeTodos.filter { $0.dateKey == record.dateKey }
        captureOrderIfNeeded(for: dayTasks)
        record.done.toggle()
        let now = Date()
        record.completedAt = record.done ? now : nil
        record.updatedAt = now
        saveAndRefresh(resyncOrder: false)
    }

    func toggleHighlight(id: String) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        record.highlighted.toggle()
        record.updatedAt = Date()
        saveAndRefresh(resyncOrder: false)
    }

    func moveTodoToGroup(id: String, groupId: String?) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        if let gid = groupId, groupRecords.contains(where: { $0.id == gid && $0.deletedAt == nil }) {
            record.groupId = gid
        } else {
            record.groupId = nil
        }
        record.updatedAt = Date()
        saveAndRefresh()
    }

    func moveTodoToDate(id: String, dateKey: String) {
        guard DaylistLogic.validKey(dateKey),
              let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        guard record.dateKey != dateKey else { return }
        record.dateKey = dateKey
        record.updatedAt = Date()
        saveAndRefresh()
        showToast("已移动到 \(DaylistLogic.formatShort(dateKey))")
    }

    func deleteTodoToTrash(id: String) {
        guard let record = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        let now = Date()
        record.deletedAt = now
        record.updatedAt = now
        if expandedTodoID == id { expandedTodoID = nil }
        saveAndRefresh()
    }

    func addNote(todoId: String, text: String) {
        guard let record = todoRecords.first(where: { $0.id == todoId && $0.deletedAt == nil }) else { return }
        let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxNoteLength))
        guard !clean.isEmpty else { return }
        var notes = record.notes
        let now = Date()
        notes.append(TodoNoteItem(id: UUID().uuidString.lowercased(), text: clean, createdAt: now))
        record.notes = notes
        record.updatedAt = now
        expandedTodoID = todoId
        saveAndRefresh(resyncOrder: false)
    }

    func deleteNote(todoId: String, noteId: String) {
        guard let record = todoRecords.first(where: { $0.id == todoId && $0.deletedAt == nil }) else { return }
        var notes = record.notes
        notes.removeAll { $0.id == noteId }
        record.notes = notes
        record.updatedAt = Date()
        saveAndRefresh(resyncOrder: false)
    }

    @discardableResult
    func cloneTodo(id: String, dates: [String]) -> Int {
        guard let source = todoRecords.first(where: { $0.id == id && $0.deletedAt == nil }),
              !dates.isEmpty else { return 0 }
        let now = Date()
        let validGroupId: String? = {
            guard let gid = source.groupId,
                  groupRecords.contains(where: { $0.id == gid && $0.deletedAt == nil }) else {
                return nil
            }
            return gid
        }()
        let sourceNotes = source.notes
        for date in dates {
            let copiedNotes = sourceNotes.map {
                TodoNoteItem(id: UUID().uuidString.lowercased(), text: $0.text, createdAt: now)
            }
            let clone = TodoRecord(
                dateKey: date,
                title: source.title,
                done: false,
                highlighted: source.highlighted,
                groupId: validGroupId,
                createdAt: now,
                updatedAt: now,
                completedAt: nil,
                deletedAt: nil,
                notes: copiedNotes
            )
            modelContext.insert(clone)
        }
        saveAndRefresh()
        return dates.count
    }

    // MARK: - Group Mutations

    func hasGroupNameConflict(_ name: String, excludingGroupId: String? = nil) -> GroupSnapshot? {
        let key = DaylistLogic.groupNameKey(name)
        return activeGroups.first { $0.id != excludingGroupId && DaylistLogic.groupNameKey($0.name) == key }
    }

    @discardableResult
    func createGroup(name: String, assignTodoId: String? = nil) -> GroupSnapshot? {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxGroupNameLength))
        guard !clean.isEmpty, hasGroupNameConflict(clean) == nil else { return nil }
        let group = GroupRecord(name: clean, createdAt: Date())
        modelContext.insert(group)
        if let todoId = assignTodoId,
           let todo = todoRecords.first(where: { $0.id == todoId && $0.deletedAt == nil }) {
            todo.groupId = group.id
            todo.updatedAt = Date()
        }
        saveAndRefresh()
        return group.snapshot
    }

    func renameGroup(id: String, name: String) -> Bool {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxGroupNameLength))
        guard !clean.isEmpty,
              hasGroupNameConflict(clean, excludingGroupId: id) == nil,
              let group = groupRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else {
            return false
        }
        group.name = clean
        saveAndRefresh()
        return true
    }

    /// Moves group + its todos into trash (decoupling todos' groupId, storing memberIds on group).
    func deleteGroupToTrash(id: String) {
        guard let group = groupRecords.first(where: { $0.id == id && $0.deletedAt == nil }) else { return }
        let now = Date()
        let members = todoRecords.filter { $0.deletedAt == nil && $0.groupId == id }
        for todo in members {
            todo.deletedAt = now
            todo.updatedAt = now
            todo.groupId = nil
            if expandedTodoID == todo.id { expandedTodoID = nil }
        }
        group.memberIds = members.map(\.id)
        group.deletedAt = now
        saveAndRefresh()
    }

    // MARK: - Trash Operations

    func restoreTodo(id: String) {
        guard let todo = todoRecords.first(where: { $0.id == id && $0.deletedAt != nil }) else { return }
        todo.deletedAt = nil
        if let gid = todo.groupId,
           !groupRecords.contains(where: { $0.id == gid && $0.deletedAt == nil }) {
            todo.groupId = nil
        }
        todo.updatedAt = Date()
        saveAndRefresh()
    }

    func restoreGroup(id: String) {
        guard let group = groupRecords.first(where: { $0.id == id && $0.deletedAt != nil }) else { return }
        let memberIdSet = Set(group.memberIds)
        for todo in todoRecords where todo.deletedAt != nil && memberIdSet.contains(todo.id) {
            todo.groupId = nil
        }
        group.deletedAt = nil
        group.memberIds = []
        group.name = DaylistLogic.uniqueGroupName(group.name, existing: activeGroups)
        saveAndRefresh()
    }

    func purgeTodo(id: String) {
        guard let todo = todoRecords.first(where: { $0.id == id && $0.deletedAt != nil }) else { return }
        modelContext.delete(todo)
        saveAndRefresh()
    }

    func associatedTrashTodoCount(forGroup group: GroupSnapshot) -> Int {
        let memberIdSet = Set(group.memberIds)
        return trashTodos.filter { $0.groupId == group.id || memberIdSet.contains($0.id) }.count
    }

    func purgeGroup(id: String) {
        guard let group = groupRecords.first(where: { $0.id == id && $0.deletedAt != nil }) else { return }
        let memberIdSet = Set(group.memberIds)
        let ownTodos = todoRecords.filter { $0.deletedAt != nil && ($0.groupId == id || memberIdSet.contains($0.id)) }
        for todo in ownTodos {
            modelContext.delete(todo)
        }
        modelContext.delete(group)
        saveAndRefresh()
    }

    enum TrashClearKind {
        case todos
        case groups
    }

    func clearTrash(kind: TrashClearKind) {
        switch kind {
        case .todos:
            for todo in todoRecords where todo.deletedAt != nil {
                modelContext.delete(todo)
            }
        case .groups:
            let trashedGroups = groupRecords.filter { $0.deletedAt != nil }
            let groupIds = Set(trashedGroups.map(\.id))
            let memberIds = Set(trashedGroups.flatMap(\.memberIds))
            for todo in todoRecords where todo.deletedAt != nil {
                if let gid = todo.groupId, groupIds.contains(gid) {
                    modelContext.delete(todo)
                } else if memberIds.contains(todo.id) {
                    modelContext.delete(todo)
                }
            }
            for group in trashedGroups {
                modelContext.delete(group)
            }
        }
        saveAndRefresh()
    }

    // MARK: - Backup Import / Export

    func exportBackupData() throws -> Data {
        try BackupCodec.encode(
            todos: activeTodos,
            groups: activeGroups,
            trashTodos: trashTodos,
            trashGroups: trashGroups
        )
    }

    func applyImportedBackup(_ sanitized: SanitizedBackupData) {
        for item in todoRecords { modelContext.delete(item) }
        for group in groupRecords { modelContext.delete(group) }
        try? modelContext.save()

        for g in sanitized.groups {
            modelContext.insert(GroupRecord(
                id: g.id, name: g.name, createdAt: g.createdAt, deletedAt: nil, memberIds: g.memberIds
            ))
        }
        for g in sanitized.trashGroups {
            modelContext.insert(GroupRecord(
                id: g.id, name: g.name, createdAt: g.createdAt, deletedAt: g.deletedAt ?? Date(), memberIds: g.memberIds
            ))
        }
        for t in sanitized.todos {
            modelContext.insert(TodoRecord(
                id: t.id, dateKey: t.dateKey, title: t.title, done: t.done, highlighted: t.highlighted,
                groupId: t.groupId, createdAt: t.createdAt, updatedAt: t.updatedAt,
                completedAt: t.completedAt, deletedAt: nil, notes: t.notes
            ))
        }
        for t in sanitized.trashTodos {
            modelContext.insert(TodoRecord(
                id: t.id, dateKey: t.dateKey, title: t.title, done: t.done, highlighted: t.highlighted,
                groupId: t.groupId, createdAt: t.createdAt, updatedAt: t.updatedAt,
                completedAt: t.completedAt, deletedAt: t.deletedAt ?? Date(), notes: t.notes
            ))
        }

        expandedTodoID = nil
        overdueOpen = false
        saveAndRefresh()
        showToast("已导入 \(sanitized.todos.count) 条待办")
    }
}
