import SwiftUI

struct TaskCardView: View {
    let todo: TodoSnapshot
    let todayKey: String
    let showDate: Bool
    let isExpanded: Bool
    let isFlashing: Bool

    let onToggleDone: () -> Void
    let onToggleHighlight: () -> Void
    let onToggleExpand: () -> Void
    let onAddNote: (String) -> Void
    let onDeleteNote: (String) -> Void
    let onClone: () -> Void
    let onEdit: () -> Void
    let onMoveDay: () -> Void
    let onMoveGroup: () -> Void
    let onDelete: () -> Void

    @State private var noteDraft: String = ""

    private var isOverdue: Bool {
        DaylistLogic.isOverdue(todo, today: todayKey)
    }

    private var overdueDays: Int {
        DaylistLogic.overdueDays(todo, today: todayKey)
    }

    private var cardBackground: Color {
        if isOverdue { return Theme.overdueCardBg }
        if todo.highlighted && todo.done { return Theme.markDoneBg }
        if todo.highlighted { return Theme.markBg }
        return Theme.surface
    }

    private var cardBorder: Color {
        if isFlashing { return Theme.mark }
        if isOverdue { return Theme.dangerLine }
        if todo.highlighted && !todo.done { return Theme.markBgLine }
        return Theme.line
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                checkButton

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 6) {
                        titleView
                        if isOverdue {
                            Text("超期 \(overdueDays) 天")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.danger2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(Theme.overdueBadgeBg)
                                )
                                .fixedSize()
                        }
                    }

                    if isOverdue || showDate {
                        HStack(spacing: 10) {
                            if isOverdue {
                                Text("原定 \(DaylistLogic.formatShort(todo.dateKey))")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.danger.opacity(0.85))
                            } else if showDate {
                                let label = todo.dateKey == todayKey
                                    ? "今天"
                                    : (DaylistLogic.yearAndMonth(todo.dateKey).year == DaylistLogic.yearAndMonth(todayKey).year
                                        ? DaylistLogic.formatShort(todo.dateKey)
                                        : "\(DaylistLogic.yearAndMonth(todo.dateKey).year).\(DaylistLogic.formatShort(todo.dateKey))")
                                Text(label)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .opacity(todo.done ? 0.65 : 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(Theme.collapseAnimation) {
                        onToggleExpand()
                    }
                }

                toolsBar
            }

            if isExpanded {
                notesPanel
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .paperCard(
            background: cardBackground,
            borderColor: cardBorder,
            cornerRadius: 12
        )
        .animation(.easeInOut(duration: 0.25), value: todo.done)
        .animation(.easeInOut(duration: 0.25), value: todo.highlighted)
        .contextMenu {
            Button {
                onEdit()
            } label: {
                Label("重命名该待办", systemImage: "pencil")
            }
            Button {
                onToggleHighlight()
            } label: {
                Label(todo.highlighted ? "取消重点标记" : "标为重点", systemImage: todo.highlighted ? "star.slash" : "star")
            }
            Button {
                onClone()
            } label: {
                Label("克隆", systemImage: "doc.on.doc")
            }
            Button {
                onMoveDay()
            } label: {
                Label("移动到某一天", systemImage: "calendar")
            }
            Button {
                onMoveGroup()
            } label: {
                Label("移动到分组", systemImage: "folder")
            }
            Divider()
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var checkButton: some View {
        Button {
            onToggleDone()
        } label: {
            ZStack {
                Circle()
                    .fill(todo.done ? Theme.accent : Color.clear)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Circle()
                            .strokeBorder(todo.done ? Theme.accent : Theme.lineStrong, lineWidth: 1.7)
                    )

                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(todo.done ? 1 : 0.3)
                    .opacity(todo.done ? 1 : 0)
            }
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: todo.done)
        .accessibilityLabel(todo.done ? "标记为未完成" : "标记为完成")
    }

    private var titleView: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(todo.title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isOverdue ? Theme.danger2 : (todo.done ? Theme.muted : Theme.ink))
                .strikethrough(todo.done, color: Theme.muted)
                .opacity(todo.done ? 0.65 : 1)
                .multilineTextAlignment(.leading)

            if !todo.notes.isEmpty {
                Text("有备注")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.muted)
                    .fixedSize()
            }
        }
    }

    private var toolsBar: some View {
        HStack(spacing: 2) {
            Button {
                onToggleHighlight()
            } label: {
                Image(systemName: todo.highlighted ? "star.fill" : "star")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(todo.highlighted ? Color.white : Theme.muted)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(todo.highlighted ? Theme.mark : Color.clear)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: todo.highlighted)
            .accessibilityLabel(todo.highlighted ? "取消重点" : "标为重点")

            Button {
                withAnimation(Theme.collapseAnimation) {
                    onToggleExpand()
                }
            } label: {
                Image(systemName: "doc.text")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(todo.notes.isEmpty ? Theme.muted : Theme.accent)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(todo.notes.isEmpty ? "添加备注" : "查看 \(todo.notes.count) 条备注")

            Menu {
                Button {
                    onClone()
                } label: {
                    Label("克隆", systemImage: "doc.on.doc")
                }
                Button {
                    onEdit()
                } label: {
                    Label("重命名该待办", systemImage: "pencil")
                }
                Button {
                    onMoveDay()
                } label: {
                    Label("移动到某一天", systemImage: "calendar")
                }
                Button {
                    onMoveGroup()
                } label: {
                    Label("移动到分组", systemImage: "folder")
                }
                Divider()
                Button(role: .destructive) {
                    onDelete()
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
            .accessibilityLabel("更多操作")
        }
    }

    private var notesPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle()
                .fill(Theme.line)
                .frame(height: 1)
                .padding(.top, 10)

            if todo.notes.isEmpty {
                Text("还没有备注，写下进展或提醒")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 2)
            } else {
                VStack(spacing: 7) {
                    ForEach(todo.notes) { note in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(note.text)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.ink2)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            HStack {
                                Text(DaylistLogic.formatTime(note.createdAt))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.muted)
                                Spacer()
                                Button {
                                    onDeleteNote(note.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.muted)
                                        .frame(width: 28, height: 24)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("删除这条备注")
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .paperCard(background: Theme.surface2, borderColor: Theme.line, cornerRadius: 8)
                    }
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField("追加备注", text: $noteDraft, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(1...5)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Theme.line, lineWidth: 1)
                    )

                Button {
                    submitNote()
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Theme.lineStrong : Theme.accent)
                        )
                }
                .buttonStyle(.plain)
                .disabled(noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("添加备注")
            }
            .padding(.top, 2)
        }
        .padding(.leading, 32)
    }

    private func submitNote() {
        let trimmed = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onAddNote(trimmed)
        noteDraft = ""
    }
}
