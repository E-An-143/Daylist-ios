import SwiftUI

struct GroupsScreen: View {
    @Bindable var store: DaylistStore

    let onCreateGroup: () -> Void
    let onRenameGroup: (String) -> Void
    let onEditTodo: (String) -> Void
    let onMoveGroup: (String) -> Void
    let onMoveDay: (String) -> Void
    let onCloneTodo: (String) -> Void
    let onOpenSettings: () -> Void

    private var todayKey: String {
        DaylistLogic.todayKey()
    }

    private struct GroupSection: Identifiable {
        let groupId: String?
        let name: String
        let tasks: [TodoSnapshot]
        var id: String { groupId ?? "__ungrouped__" }
    }

    private var groupSections: [GroupSection] {
        let active = store.activeTodos
        var result: [GroupSection] = store.activeGroups.map { group in
            let tasks = DaylistLogic.sortGroupTasks(active.filter { $0.groupId == group.id })
            return GroupSection(groupId: group.id, name: group.name, tasks: tasks)
        }
        let ungrouped = DaylistLogic.sortGroupTasks(active.filter { $0.groupId == nil })
        result.append(GroupSection(groupId: nil, name: "未分组", tasks: ungrouped))
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerBar

                VStack(spacing: 12) {
                    ForEach(groupSections) { section in
                        groupPanel(id: section.groupId, name: section.name, tasks: section.tasks)
                    }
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
            VStack(alignment: .leading, spacing: 2) {
                Text("分组")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("\(store.activeGroups.count) 个分组")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    onCreateGroup()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                        Text("新建分组")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(Theme.ink2)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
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
    }

    private func groupPanel(id: String?, name: String, tasks: [TodoSnapshot]) -> some View {
        let doneCount = tasks.filter(\.done).count

        return VStack(alignment: .leading, spacing: tasks.isEmpty ? 0 : 10) {
            HStack(spacing: 8) {
                if let id {
                    Button {
                        onRenameGroup(id)
                    } label: {
                        Text(name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }

                Text("\(doneCount) / \(tasks.count)")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(Theme.surface2)
                    )

                Spacer()

                if let id {
                    Menu {
                        Button {
                            onRenameGroup(id)
                        } label: {
                            Label("重命名分组", systemImage: "pencil")
                        }
                        Divider()
                        Button(role: .destructive) {
                            withAnimation(Theme.collapseAnimation) {
                                store.deleteGroupToTrash(id: id)
                            }
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(width: 34, height: 34)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("更多操作 \(name)")
                }
            }

            if !tasks.isEmpty {
                VStack(spacing: 8) {
                    ForEach(tasks) { todo in
                        TaskCardView(
                            todo: todo,
                            todayKey: todayKey,
                            showDate: true,
                            isExpanded: store.expandedTodoID == todo.id,
                            isFlashing: store.highlightedFlashTodoID == todo.id,
                            onToggleDone: { store.toggleDone(id: todo.id) },
                            onToggleHighlight: { store.toggleHighlight(id: todo.id) },
                            onToggleExpand: {
                                store.expandedTodoID = (store.expandedTodoID == todo.id) ? nil : todo.id
                            },
                            onAddNote: { store.addNote(todoId: todo.id, text: $0) },
                            onDeleteNote: { store.deleteNote(todoId: todo.id, noteId: $0) },
                            onClone: { onCloneTodo(todo.id) },
                            onEdit: { onEditTodo(todo.id) },
                            onMoveDay: { onMoveDay(todo.id) },
                            onMoveGroup: { onMoveGroup(todo.id) },
                            onDelete: { store.deleteTodoToTrash(id: todo.id) }
                        )
                    }
                }
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 13)
        .paperCard(cornerRadius: 12)
    }
}
