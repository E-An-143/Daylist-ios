import SwiftUI

struct TrashScreen: View {
    @Bindable var store: DaylistStore
    let onOpenSettings: () -> Void

    enum PendingPurge: Identifiable {
        case todo(TodoSnapshot)
        case group(GroupSnapshot, todoCount: Int)
        case clearTodos(count: Int)
        case clearGroups(groupCount: Int, todoCount: Int)

        var id: String {
            switch self {
            case .todo(let t): return "todo-\(t.id)"
            case .group(let g, _): return "group-\(g.id)"
            case .clearTodos: return "clearTodos"
            case .clearGroups: return "clearGroups"
            }
        }

        var message: String {
            switch self {
            case .todo(let t):
                return "彻底删除「\(t.title)」后无法恢复，确定删除吗？"
            case .group(let g, let count):
                let suffix = count > 0 ? "及其 \(count) 项待办" : ""
                return "彻底删除分组「\(g.name)」\(suffix)后无法恢复，确定删除吗？"
            case .clearTodos(let count):
                return "将彻底删除回收站里的 \(count) 项待办，无法恢复，继续吗？"
            case .clearGroups(let gCount, let tCount):
                let suffix = tCount > 0 ? "（连同其下 \(tCount) 项待办）" : ""
                return "将彻底删除回收站里的 \(gCount) 个分组\(suffix)，无法恢复，继续吗？"
            }
        }
    }

    @State private var pendingPurge: PendingPurge?

    private var trashTodos: [TodoSnapshot] { store.trashTodos }
    private var trashGroups: [GroupSnapshot] { store.trashGroups }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerBar

                todoTrashPanel
                groupTrashPanel
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .background(Theme.bg.ignoresSafeArea())
        .confirmationDialog(
            "确认彻底删除",
            isPresented: Binding(
                get: { pendingPurge != nil },
                set: { if !$0 { pendingPurge = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("彻底删除", role: .destructive) {
                executePendingPurge()
            }
            Button("取消", role: .cancel) {
                pendingPurge = nil
            }
        } message: {
            if let pendingPurge {
                Text(pendingPurge.message)
            }
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("回收站")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("\(trashTodos.count) 项待办 · \(trashGroups.count) 个分组")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }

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

    private var todoTrashPanel: some View {
        VStack(alignment: .leading, spacing: trashTodos.isEmpty ? 0 : 12) {
            HStack {
                HStack(spacing: 6) {
                    Text("待办")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("\(trashTodos.count) 项")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                if !trashTodos.isEmpty {
                    Button {
                        pendingPurge = .clearTodos(count: trashTodos.count)
                    } label: {
                        Text("清空")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.ink2)
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Theme.line, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            if !trashTodos.isEmpty {
                VStack(spacing: 8) {
                    ForEach(trashTodos) { todo in
                        trashRow(
                            title: todo.title,
                            deletedAt: todo.deletedAt,
                            onRestore: {
                                withAnimation(Theme.collapseAnimation) {
                                    store.restoreTodo(id: todo.id)
                                }
                            },
                            onPurge: {
                                pendingPurge = .todo(todo)
                            }
                        )
                    }
                }
            }
        }
        .padding(13)
        .paperCard(cornerRadius: 12)
    }

    private var groupTrashPanel: some View {
        VStack(alignment: .leading, spacing: trashGroups.isEmpty ? 0 : 12) {
            HStack {
                HStack(spacing: 6) {
                    Text("分组")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("\(trashGroups.count) 个")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                if !trashGroups.isEmpty {
                    Button {
                        let groupIds = Set(trashGroups.map(\.id))
                        let memberIds = Set(trashGroups.flatMap(\.memberIds))
                        let ownCount = trashTodos.filter {
                            if let gid = $0.groupId, groupIds.contains(gid) { return true }
                            return memberIds.contains($0.id)
                        }.count
                        pendingPurge = .clearGroups(groupCount: trashGroups.count, todoCount: ownCount)
                    } label: {
                        Text("清空")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.ink2)
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Theme.line, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            if !trashGroups.isEmpty {
                VStack(spacing: 8) {
                    ForEach(trashGroups) { group in
                        trashRow(
                            title: group.name,
                            deletedAt: group.deletedAt,
                            onRestore: {
                                withAnimation(Theme.collapseAnimation) {
                                    store.restoreGroup(id: group.id)
                                }
                            },
                            onPurge: {
                                let count = store.associatedTrashTodoCount(forGroup: group)
                                pendingPurge = .group(group, todoCount: count)
                            }
                        )
                    }
                }
            }
        }
        .padding(13)
        .paperCard(cornerRadius: 12)
    }

    private func trashRow(
        title: String,
        deletedAt: Date?,
        onRestore: @escaping () -> Void,
        onPurge: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)

                if let deletedAt {
                    Text("删除于 \(DaylistLogic.formatTime(deletedAt))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Button(action: onRestore) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .semibold))
                        Text("恢复")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.accent)
                    )
                }
                .buttonStyle(.plain)

                Button(action: onPurge) {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.danger)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.dangerSoft)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("彻底删除 \(title)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 10)
    }

    private func executePendingPurge() {
        guard let action = pendingPurge else { return }
        pendingPurge = nil
        withAnimation(Theme.collapseAnimation) {
            switch action {
            case .todo(let todo):
                store.purgeTodo(id: todo.id)
            case .group(let group, _):
                store.purgeGroup(id: group.id)
            case .clearTodos:
                store.clearTrash(kind: .todos)
            case .clearGroups:
                store.clearTrash(kind: .groups)
            }
        }
    }
}
