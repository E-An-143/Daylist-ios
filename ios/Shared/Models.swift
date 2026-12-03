import Foundation
import SwiftData

struct TodoNoteItem: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var text: String
    var createdAt: Date
}

@Model
final class TodoRecord {
    @Attribute(.unique) var id: String
    var dateKey: String
    var title: String
    var done: Bool
    var highlighted: Bool
    var groupId: String?
    var createdAt: Date
    var updatedAt: Date
    var completedAt: Date?
    var deletedAt: Date?
    var notesData: Data

    init(
        id: String = UUID().uuidString.lowercased(),
        dateKey: String,
        title: String,
        done: Bool = false,
        highlighted: Bool = false,
        groupId: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil,
        deletedAt: Date? = nil,
        notes: [TodoNoteItem] = []
    ) {
        self.id = id
        self.dateKey = dateKey
        self.title = title
        self.done = done
        self.highlighted = highlighted
        self.groupId = groupId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.deletedAt = deletedAt
        self.notesData = (try? JSONEncoder().encode(notes)) ?? Data("[]".utf8)
    }

    var notes: [TodoNoteItem] {
        get {
            guard !notesData.isEmpty else { return [] }
            return (try? JSONDecoder().decode([TodoNoteItem].self, from: notesData)) ?? []
        }
        set {
            notesData = (try? JSONEncoder().encode(newValue)) ?? Data("[]".utf8)
        }
    }

    var snapshot: TodoSnapshot {
        TodoSnapshot(
            id: id,
            dateKey: dateKey,
            title: title,
            done: done,
            highlighted: highlighted,
            groupId: groupId,
            createdAt: createdAt,
            updatedAt: updatedAt,
            completedAt: completedAt,
            deletedAt: deletedAt,
            notes: notes
        )
    }
}

@Model
final class GroupRecord {
    @Attribute(.unique) var id: String
    var name: String
    var createdAt: Date
    var deletedAt: Date?
    var memberIdsData: Data

    init(
        id: String = UUID().uuidString.lowercased(),
        name: String,
        createdAt: Date = Date(),
        deletedAt: Date? = nil,
        memberIds: [String] = []
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.deletedAt = deletedAt
        self.memberIdsData = (try? JSONEncoder().encode(memberIds)) ?? Data("[]".utf8)
    }

    var memberIds: [String] {
        get {
            guard !memberIdsData.isEmpty else { return [] }
            return (try? JSONDecoder().decode([String].self, from: memberIdsData)) ?? []
        }
        set {
            memberIdsData = (try? JSONEncoder().encode(newValue)) ?? Data("[]".utf8)
        }
    }

    var snapshot: GroupSnapshot {
        GroupSnapshot(
            id: id,
            name: name,
            createdAt: createdAt,
            deletedAt: deletedAt,
            memberIds: memberIds
        )
    }
}

struct TodoSnapshot: Hashable, Identifiable, Sendable {
    var id: String
    var dateKey: String
    var title: String
    var done: Bool
    var highlighted: Bool
    var groupId: String?
    var createdAt: Date
    var updatedAt: Date
    var completedAt: Date?
    var deletedAt: Date?
    var notes: [TodoNoteItem]
}

struct GroupSnapshot: Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var createdAt: Date
    var deletedAt: Date?
    var memberIds: [String]
}
