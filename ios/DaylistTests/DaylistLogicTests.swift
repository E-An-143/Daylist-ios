import Foundation
import SwiftData
import Testing
@testable import Daylist

@Suite("Daylist Logic & Backup Parity Tests")
struct DaylistLogicTests {

    @Test("Date key parsing rejects invalid calendar dates and preserves valid keys")
    func dateValidation() {
        #expect(DaylistLogic.validKey("2026-12-03"))
        #expect(!DaylistLogic.validKey("2026-02-30"))
        #expect(!DaylistLogic.validKey("2026-13-01"))
        #expect(!DaylistLogic.validKey("26-12-03"))

        #expect(DaylistLogic.addDays("2026-12-30", by: 3) == "2027-01-02")
        #expect(DaylistLogic.daysBetween("2026-12-01", to: "2026-12-05") == 4)
        // 2026-12-03 is Thursday -> week starts on Monday 2026-11-30
        #expect(DaylistLogic.startOfWeek("2026-12-03") == "2026-11-30")
        #expect(DaylistLogic.monthMatrix(year: 2026, month: 12).count == 42)
    }

    @Test("Overdue sorting puts highlighted tasks first, then earliest date")
    func overdueSorting() {
        let t0 = Date(timeIntervalSince1970: 1000)
        let t1 = Date(timeIntervalSince1970: 2000)
        let items = [
            TodoSnapshot(id: "a", dateKey: "2026-12-01", title: "Normal Old", done: false, highlighted: false, groupId: nil, createdAt: t0, updatedAt: t0, completedAt: nil, deletedAt: nil, notes: []),
            TodoSnapshot(id: "b", dateKey: "2026-12-02", title: "Starred Newer", done: false, highlighted: true, groupId: nil, createdAt: t1, updatedAt: t1, completedAt: nil, deletedAt: nil, notes: []),
            TodoSnapshot(id: "c", dateKey: "2026-12-01", title: "Done Old", done: true, highlighted: true, groupId: nil, createdAt: t0, updatedAt: t0, completedAt: t1, deletedAt: nil, notes: [])
        ]
        let overdue = DaylistLogic.overdueTodos(from: items, today: "2026-12-03")
        #expect(overdue.map(\.id) == ["b", "a"])
    }

    @Test("Clone target dates forbid source date and filter weekdays/weekends")
    func cloneTargetRules() {
        // 2026-12-04 Fri, 12-05 Sat, 12-06 Sun, 12-07 Mon
        #expect(DaylistLogic.cloneTargetDates(sourceDate: "2026-12-04", start: "2026-12-04", end: "2026-12-06", pattern: .daily).isEmpty)

        let weekdays = DaylistLogic.cloneTargetDates(sourceDate: "2026-12-03", start: "2026-12-04", end: "2026-12-08", pattern: .weekdays)
        #expect(weekdays == ["2026-12-04", "2026-12-07", "2026-12-08"])

        let weekends = DaylistLogic.cloneTargetDates(sourceDate: "2026-12-03", start: "2026-12-04", end: "2026-12-08", pattern: .weekends)
        #expect(weekends == ["2026-12-05", "2026-12-06"])
    }

    @Test("Overview range clamps to max 31 days")
    func rangeClamp() {
        let clamped = DaylistLogic.clampRange(start: "2026-11-01", end: "2026-12-20", anchor: .end)
        #expect(DaylistLogic.daysBetween(clamped.start, to: clamped.end) == DaylistLogic.rangeMaxDays - 1)
        #expect(clamped.end == "2026-12-20")
        #expect(clamped.start == "2026-11-20")
    }

    @Test("Unique group naming appends incrementing suffixes and avoids double suffixes")
    func uniqueGroupNaming() {
        let existing = [
            GroupSnapshot(id: "g1", name: "工作", createdAt: Date(), deletedAt: nil, memberIds: []),
            GroupSnapshot(id: "g2", name: "会议 (2)", createdAt: Date(), deletedAt: nil, memberIds: [])
        ]
        #expect(DaylistLogic.uniqueGroupName("工作", existing: existing) == "工作 (2)")
        #expect(DaylistLogic.uniqueGroupName("会议 (2)", existing: existing) == "会议 (3)")
        #expect(DaylistLogic.uniqueGroupName("生活", existing: existing) == "生活")
    }

    @MainActor
    @Test("Deleting and restoring groups follows web trash semantics")
    func groupTrashSemantics() {
        let container = SharedModelContainer.makeContainer(inMemory: true)
        let store = DaylistStore(modelContext: container.mainContext)

        let group = store.createGroup(name: "工作")!
        let t1 = store.createTodo(title: "写周报", dateKey: "2026-12-03", groupId: group.id)!
        let t2 = store.createTodo(title: "独立待办", dateKey: "2026-12-03", groupId: nil)!

        store.deleteTodoToTrash(id: t2.id)
        store.deleteGroupToTrash(id: group.id)

        #expect(store.activeGroups.isEmpty)
        #expect(store.activeTodos.isEmpty)
        #expect(store.trashGroups.count == 1)
        #expect(store.trashTodos.count == 2)
        #expect(store.trashGroups.first?.memberIds == [t1.id])

        // Restore group: restores empty skeleton only; t1 stays in trash ungrouped
        store.restoreGroup(id: group.id)
        #expect(store.activeGroups.count == 1)
        #expect(store.activeTodos.isEmpty)
        #expect(store.trashTodos.count == 2)

        // Restore t1: stays ungrouped because group was decoupled on deletion
        store.restoreTodo(id: t1.id)
        #expect(store.activeTodos.first?.id == t1.id)
        #expect(store.activeTodos.first?.groupId == nil)
    }

    @MainActor
    @Test("Purging group in trash clears only its batch members")
    func purgeGroupCascade() {
        let container = SharedModelContainer.makeContainer(inMemory: true)
        let store = DaylistStore(modelContext: container.mainContext)

        let group = store.createGroup(name: "项目A")!
        let gTodo = store.createTodo(title: "组内任务", dateKey: "2026-12-03", groupId: group.id)!
        let standalone = store.createTodo(title: "散装任务", dateKey: "2026-12-03", groupId: nil)!

        store.deleteTodoToTrash(id: standalone.id)
        store.deleteGroupToTrash(id: group.id)
        #expect(store.associatedTrashTodoCount(forGroup: store.trashGroups[0]) == 1)

        store.purgeGroup(id: group.id)
        #expect(store.trashGroups.isEmpty)
        #expect(store.trashTodos.map(\.id) == [standalone.id])
        #expect(!store.trashTodos.contains(where: { $0.id == gTodo.id }))
    }

    @Test("Web JSON v3 backup round-trip and validation parity")
    func backupCodecRoundTrip() throws {
        let webJson = """
        {
          "app": "daylist",
          "version": 3,
          "exportedAt": "2026-12-03T08:00:00.000Z",
          "todos": [
            {
              "id": "todo-1",
              "date": "2026-12-03",
              "title": "完成迁移计划",
              "done": false,
              "highlighted": true,
              "groupId": "grp-1",
              "createdAt": "2026-12-03T07:00:00.000Z",
              "updatedAt": "2026-12-03T07:30:00.000Z",
              "completedAt": null,
              "notes": [
                { "id": "n-1", "text": "保留纯色主题", "createdAt": "2026-12-03T07:10:00.000Z" }
              ]
            },
            {
              "id": "todo-orphan",
              "date": "2026-12-03",
              "title": "无效分组引用",
              "done": true,
              "highlighted": false,
              "groupId": "missing-group",
              "createdAt": "2026-12-03T06:00:00.000Z",
              "updatedAt": "2026-12-03T06:30:00.000Z",
              "completedAt": "2026-12-03T06:30:00.000Z",
              "notes": []
            }
          ],
          "groups": [
            { "id": "grp-1", "name": "工作", "createdAt": "2026-12-01T00:00:00.000Z" }
          ],
          "trash": {
            "todos": [],
            "groups": []
          }
        }
        """.data(using: .utf8)!

        let decoded = try BackupCodec.decode(webJson)
        #expect(decoded.todos.count == 2)
        #expect(decoded.groups.count == 1)
        #expect(decoded.todos[0].notes.first?.text == "保留纯色主题")
        // Orphan groupId normalized to nil
        #expect(decoded.todos[1].groupId == nil)

        let reencoded = try BackupCodec.encode(
            todos: decoded.todos,
            groups: decoded.groups,
            trashTodos: decoded.trashTodos,
            trashGroups: decoded.trashGroups
        )
        let redecoded = try BackupCodec.decode(reencoded)
        #expect(redecoded.todos.count == 2)
        #expect(redecoded.todos[0].highlighted == true)
    }

    @Test("Overview stats compute weekly delta, chart breakdown, and legacy array import")
    func overviewAndLegacyImport() throws {
        let now = DaylistLogic.parseKey("2026-12-03")!
        let earlier = DaylistLogic.parseKey("2026-11-26")!
        let todos = [
            TodoSnapshot(id: "1", dateKey: "2026-12-03", title: "Today Done", done: true, highlighted: true, groupId: nil, createdAt: now, updatedAt: now, completedAt: now, deletedAt: nil, notes: []),
            TodoSnapshot(id: "2", dateKey: "2026-12-03", title: "Today Open", done: false, highlighted: false, groupId: nil, createdAt: now, updatedAt: now, completedAt: nil, deletedAt: nil, notes: []),
            TodoSnapshot(id: "3", dateKey: "2026-12-01", title: "Overdue Item", done: false, highlighted: false, groupId: nil, createdAt: now, updatedAt: now, completedAt: nil, deletedAt: nil, notes: []),
            TodoSnapshot(id: "4", dateKey: "2026-11-26", title: "Last Week Done", done: true, highlighted: false, groupId: nil, createdAt: earlier, updatedAt: earlier, completedAt: earlier, deletedAt: nil, notes: [])
        ]
        let stats = DaylistLogic.computeOverviewStats(
            todos: todos,
            today: "2026-12-03",
            rangeStart: "2026-12-01",
            rangeEnd: "2026-12-03"
        )
        #expect(stats.todayDone == 1)
        #expect(stats.todayTasks.count == 2)
        #expect(stats.overdue.count == 1)
        #expect(stats.maxOverdueDays == 2)
        #expect(stats.completedThisWeek == 1)
        #expect(stats.completedLastWeek == 1)
        #expect(stats.weekDelta == 0)
        #expect(stats.rangeTotal == 3)
        #expect(stats.rangeDone == 1)
        #expect(stats.rangeOverdue == 1)
        #expect(stats.rangePlanned == 1)

        let legacyJson = """
        [
          { "id": "legacy-1", "date": "2026-12-03", "title": "旧版数组备份", "done": false }
        ]
        """.data(using: .utf8)!
        let decodedLegacy = try BackupCodec.decode(legacyJson)
        #expect(decodedLegacy.todos.count == 1)
        #expect(decodedLegacy.todos[0].title == "旧版数组备份")
    }
}
