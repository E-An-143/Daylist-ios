import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum BackupCodecError: LocalizedError {
    case fileTooLarge
    case invalidFormat
    case emptyTodos

    var errorDescription: String? {
        switch self {
        case .fileTooLarge:
            return "导入失败：备份文件不能超过 10MB。"
        case .invalidFormat:
            return "导入失败：请选择本应用「导出」生成的 JSON 备份文件。"
        case .emptyTodos:
            return "导入失败：备份文件中没有有效的待办记录。"
        }
    }
}

struct DaylistBackupPayload: Codable, Sendable {
    var app: String
    var version: Int
    var exportedAt: String
    var todos: [RawTodo]
    var groups: [RawGroup]
    var trash: RawTrash

    struct RawTrash: Codable, Sendable {
        var todos: [RawTodo]
        var groups: [RawGroup]
    }

    struct RawNote: Codable, Sendable {
        var id: String?
        var text: String?
        var createdAt: String?
    }

    struct RawTodo: Codable, Sendable {
        var id: String?
        var date: String?
        var title: String?
        var done: Bool?
        var highlighted: Bool?
        var groupId: String?
        var createdAt: String?
        var updatedAt: String?
        var completedAt: String?
        var deletedAt: String?
        var notes: [RawNote]?
    }

    struct RawGroup: Codable, Sendable {
        var id: String?
        var name: String?
        var createdAt: String?
        var deletedAt: String?
        var memberIds: [String]?
    }
}

struct SanitizedBackupData: Sendable {
    let todos: [TodoSnapshot]
    let groups: [GroupSnapshot]
    let trashTodos: [TodoSnapshot]
    let trashGroups: [GroupSnapshot]
}

struct BackupJSONDocument: FileDocument, Sendable {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw BackupCodecError.invalidFormat
        }
        self.data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupCodec {
    private static func makeISOFormatter(fractional: Bool) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fractional
            ? [.withInternetDateTime, .withFractionalSeconds]
            : [.withInternetDateTime]
        return formatter
    }

    static func isoString(from date: Date) -> String {
        makeISOFormatter(fractional: true).string(from: date)
    }

    static func parseISO(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        if let d = makeISOFormatter(fractional: true).date(from: raw) { return d }
        if let d = makeISOFormatter(fractional: false).date(from: raw) { return d }
        return nil
    }

    private static func cleanId(_ value: String?) -> String {
        if let value,
           !value.isEmpty,
           value.count <= 80,
           value.range(of: "^[A-Za-z0-9_-]{1,80}$", options: .regularExpression) != nil {
            return value
        }
        return UUID().uuidString.lowercased()
    }

    private static func sanitizeTodo(_ raw: DaylistBackupPayload.RawTodo, fallbackDate: String) -> TodoSnapshot? {
        let rawTitle = (raw.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let title = String(rawTitle.prefix(DaylistLogic.maxTodoTitleLength))
        guard !title.isEmpty else { return nil }

        var seenNotes = Set<String>()
        var cleanNotes: [TodoNoteItem] = []
        for rawNote in raw.notes ?? [] {
            let trimmedText = (rawNote.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let text = String(trimmedText.prefix(DaylistLogic.maxNoteLength))
            guard !text.isEmpty else { continue }
            var noteId = cleanId(rawNote.id)
            if seenNotes.contains(noteId) {
                noteId = UUID().uuidString.lowercased()
            }
            seenNotes.insert(noteId)
            cleanNotes.append(TodoNoteItem(
                id: noteId,
                text: text,
                createdAt: parseISO(rawNote.createdAt) ?? Date()
            ))
        }

        let rawDate = raw.date ?? ""
        let dateKey = DaylistLogic.validKey(rawDate) ? rawDate : fallbackDate
        let groupId = (raw.groupId?.isEmpty == false) ? raw.groupId : nil

        return TodoSnapshot(
            id: cleanId(raw.id),
            dateKey: dateKey,
            title: title,
            done: raw.done ?? false,
            highlighted: raw.highlighted ?? false,
            groupId: groupId,
            createdAt: parseISO(raw.createdAt) ?? Date(),
            updatedAt: parseISO(raw.updatedAt) ?? Date(),
            completedAt: parseISO(raw.completedAt),
            deletedAt: parseISO(raw.deletedAt),
            notes: cleanNotes
        )
    }

    private static func sanitizeGroup(_ raw: DaylistBackupPayload.RawGroup) -> GroupSnapshot? {
        let trimmed = (raw.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let name = String(trimmed.prefix(DaylistLogic.maxGroupNameLength))
        guard !name.isEmpty else { return nil }
        let memberIds = (raw.memberIds ?? []).filter { !$0.isEmpty && $0.count <= 80 }
        return GroupSnapshot(
            id: cleanId(raw.id),
            name: name,
            createdAt: parseISO(raw.createdAt) ?? Date(),
            deletedAt: parseISO(raw.deletedAt),
            memberIds: memberIds
        )
    }

    private static func dedupeTodos(_ rawList: [DaylistBackupPayload.RawTodo], fallbackDate: String) -> [TodoSnapshot] {
        var seen = Set<String>()
        var result: [TodoSnapshot] = []
        for raw in rawList {
            guard var item = sanitizeTodo(raw, fallbackDate: fallbackDate) else { continue }
            if seen.contains(item.id) {
                item.id = UUID().uuidString.lowercased()
            }
            seen.insert(item.id)
            result.append(item)
        }
        return result
    }

    private static func dedupeGroups(_ rawList: [DaylistBackupPayload.RawGroup]) -> [GroupSnapshot] {
        var seen = Set<String>()
        var result: [GroupSnapshot] = []
        for raw in rawList {
            guard var item = sanitizeGroup(raw) else { continue }
            if seen.contains(item.id) {
                item.id = UUID().uuidString.lowercased()
            }
            seen.insert(item.id)
            result.append(item)
        }
        return result
    }

    static func encode(
        todos: [TodoSnapshot],
        groups: [GroupSnapshot],
        trashTodos: [TodoSnapshot],
        trashGroups: [GroupSnapshot],
        exportedAt: Date = Date()
    ) throws -> Data {
        let toRawTodo: (TodoSnapshot) -> DaylistBackupPayload.RawTodo = { item in
            DaylistBackupPayload.RawTodo(
                id: item.id,
                date: item.dateKey,
                title: item.title,
                done: item.done,
                highlighted: item.highlighted,
                groupId: item.groupId,
                createdAt: isoString(from: item.createdAt),
                updatedAt: isoString(from: item.updatedAt),
                completedAt: item.completedAt.map(isoString(from:)),
                deletedAt: item.deletedAt.map(isoString(from:)),
                notes: item.notes.map { note in
                    DaylistBackupPayload.RawNote(
                        id: note.id,
                        text: note.text,
                        createdAt: isoString(from: note.createdAt)
                    )
                }
            )
        }
        let toRawGroup: (GroupSnapshot) -> DaylistBackupPayload.RawGroup = { group in
            DaylistBackupPayload.RawGroup(
                id: group.id,
                name: group.name,
                createdAt: isoString(from: group.createdAt),
                deletedAt: group.deletedAt.map(isoString(from:)),
                memberIds: group.memberIds
            )
        }

        let payload = DaylistBackupPayload(
            app: "daylist",
            version: 3,
            exportedAt: isoString(from: exportedAt),
            todos: todos.map(toRawTodo),
            groups: groups.map(toRawGroup),
            trash: DaylistBackupPayload.RawTrash(
                todos: trashTodos.map(toRawTodo),
                groups: trashGroups.map(toRawGroup)
            )
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(payload)
    }

    static func decode(_ data: Data, fallbackDate: String = DaylistLogic.todayKey()) throws -> SanitizedBackupData {
        guard data.count <= DaylistLogic.maxBackupBytes else {
            throw BackupCodecError.fileTooLarge
        }

        let decoder = JSONDecoder()

        if let payload = try? decoder.decode(DaylistBackupPayload.self, from: data) {
            let cleanGroups = dedupeGroups(payload.groups)
            let validGroupIds = Set(cleanGroups.map(\.id))
            var cleanTodos = dedupeTodos(payload.todos, fallbackDate: fallbackDate)
            guard !cleanTodos.isEmpty else {
                throw BackupCodecError.emptyTodos
            }
            for idx in cleanTodos.indices {
                if let gid = cleanTodos[idx].groupId, !validGroupIds.contains(gid) {
                    cleanTodos[idx].groupId = nil
                }
            }
            let cleanTrashTodos = dedupeTodos(payload.trash.todos, fallbackDate: fallbackDate)
            let cleanTrashGroups = dedupeGroups(payload.trash.groups)
            return SanitizedBackupData(
                todos: cleanTodos,
                groups: cleanGroups,
                trashTodos: cleanTrashTodos,
                trashGroups: cleanTrashGroups
            )
        }

        // Fallback: legacy partial object { todos: [...] } or raw array [RawTodo]
        struct PartialPayload: Codable {
            var todos: [DaylistBackupPayload.RawTodo]
            var groups: [DaylistBackupPayload.RawGroup]?
            var trash: DaylistBackupPayload.RawTrash?
        }

        if let partial = try? decoder.decode(PartialPayload.self, from: data) {
            let cleanGroups = dedupeGroups(partial.groups ?? [])
            let validGroupIds = Set(cleanGroups.map(\.id))
            var cleanTodos = dedupeTodos(partial.todos, fallbackDate: fallbackDate)
            guard !cleanTodos.isEmpty else {
                throw BackupCodecError.emptyTodos
            }
            for idx in cleanTodos.indices {
                if let gid = cleanTodos[idx].groupId, !validGroupIds.contains(gid) {
                    cleanTodos[idx].groupId = nil
                }
            }
            let cleanTrashTodos = dedupeTodos(partial.trash?.todos ?? [], fallbackDate: fallbackDate)
            let cleanTrashGroups = dedupeGroups(partial.trash?.groups ?? [])
            return SanitizedBackupData(
                todos: cleanTodos,
                groups: cleanGroups,
                trashTodos: cleanTrashTodos,
                trashGroups: cleanTrashGroups
            )
        }

        if let rawArray = try? decoder.decode([DaylistBackupPayload.RawTodo].self, from: data) {
            var cleanTodos = dedupeTodos(rawArray, fallbackDate: fallbackDate)
            guard !cleanTodos.isEmpty else {
                throw BackupCodecError.emptyTodos
            }
            for idx in cleanTodos.indices {
                cleanTodos[idx].groupId = nil
            }
            return SanitizedBackupData(todos: cleanTodos, groups: [], trashTodos: [], trashGroups: [])
        }

        throw BackupCodecError.invalidFormat
    }
}
