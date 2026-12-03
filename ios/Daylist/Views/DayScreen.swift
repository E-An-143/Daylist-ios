import SwiftUI

struct DayScreen: View {
    @Bindable var store: DaylistStore
    @Binding var quickInputText: String

    let onOpenCalendar: () -> Void
    let onOpenCreateGroup: () -> Void
    let onPickGroupForQuickCreate: (String, String) -> Void
    let onEditTodo: (String) -> Void
    let onMoveGroup: (String) -> Void
    let onMoveDay: (String) -> Void
    let onCloneTodo: (String) -> Void
    let onOpenSettings: () -> Void

    @FocusState private var quickInputFocused: Bool

    private var todayKey: String {
        DaylistLogic.todayKey()
    }

    private var dayTasks: [TodoSnapshot] {
        store.tasksForSelectedDay()
    }

    private var overdueList: [TodoSnapshot] {
        guard store.selectedDate == todayKey else { return [] }
        return DaylistLogic.overdueTodos(from: store.activeTodos, today: todayKey)
    }

    private var dayDoneCount: Int {
        dayTasks.filter(\.done).count
    }

    private var dayNote: (text: String, isDanger: Bool) {
        let total = dayTasks.count
        let done = dayDoneCount
        let allDone = total > 0 && done == total
        let overdue = overdueList
        let overdueOnDay = dayTasks.filter { DaylistLogic.isOverdue($0, today: todayKey) }.count

        var text = total > 0
            ? (allDone ? "全部完成" : "还有 \(total - done) 项未完成")
            : "还没有待办"
        if !overdue.isEmpty {
            if total == 0 {
                text = "今天还没有安排 · \(overdue.count) 项超期"
            } else if allDone {
                text = "今天的安排已完成 · 仍有 \(overdue.count) 项超期"
            } else {
                text = "还有 \(total - done) 项未完成 · \(overdue.count) 项超期"
            }
        }
        let isDanger = (store.selectedDate < todayKey && overdueOnDay > 0) || !overdue.isEmpty
        return (text, isDanger)
    }

    private struct TaskSection: Identifiable {
        let groupId: String?
        let name: String
        let tasks: [TodoSnapshot]
        var id: String { groupId ?? "__ungrouped__" }
    }

    private var sections: [TaskSection] {
        let ungrouped = dayTasks.filter { $0.groupId == nil }
        let groupSections = store.activeGroups.compactMap { group -> TaskSection? in
            let items = dayTasks.filter { $0.groupId == group.id }
            return items.isEmpty ? nil : TaskSection(groupId: group.id, name: group.name, tasks: items)
        }
        if ungrouped.isEmpty {
            return groupSections
        }
        return [TaskSection(groupId: nil, name: "未分组", tasks: ungrouped)] + groupSections
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerBar

                WeekStripView(
                    selectedDate: store.selectedDate,
                    todayKey: todayKey,
                    onSelectDate: { key in
                        withAnimation(Theme.sheetSpring) {
                            store.goDay(key)
                        }
                    }
                )

                summaryCard

                addStack

                if !overdueList.isEmpty {
                    overdueSection
                }

                if sections.isEmpty {
                    emptyStateCard
                } else {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(sections) { section in
                            groupBlock(id: section.groupId, name: section.name, tasks: section.tasks)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .simultaneousGesture(
            DragGesture(minimumDistance: 44)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > 56, abs(dx) > abs(dy) * 1.8 else { return }
                    let delta = dx < 0 ? 1 : -1
                    withAnimation(Theme.sheetSpring) {
                        store.goDay(DaylistLogic.addDays(store.selectedDate, by: delta))
                    }
                }
        )
        .onChange(of: store.highlightedFlashTodoID) { _, newValue in
            guard newValue != nil else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                store.highlightedFlashTodoID = nil
            }
        }
    }

    private var headerBar: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    onOpenCalendar()
                } label: {
                    HStack(spacing: 6) {
                        Text(DaylistLogic.formatFull(store.selectedDate))
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Image(systemName: "calendar")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .buttonStyle(.plain)

                HStack(spacing: 4) {
                    Text("\(DaylistLogic.relativeLabel(store.selectedDate)) · \(dayDoneCount) / \(dayTasks.count) 已完成")
                        .foregroundStyle(Theme.muted)

                    let overdueOnSelected = dayTasks.filter { DaylistLogic.isOverdue($0, today: todayKey) }.count
                    if store.selectedDate == todayKey && !overdueList.isEmpty {
                        Text("· \(overdueList.count) 项超期")
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.danger)
                    } else if store.selectedDate < todayKey && overdueOnSelected > 0 {
                        Text("· \(overdueOnSelected) 项未完成")
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.danger)
                    }
                }
                .font(.system(size: 12))
                .monospacedDigit()
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                if store.selectedDate != todayKey {
                    Button {
                        withAnimation(Theme.sheetSpring) {
                            store.goDay(todayKey)
                        }
                    } label: {
                        Text("回到今天")
                            .font(.system(size: 12, weight: .medium))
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
                }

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

    private var summaryCard: some View {
        let total = dayTasks.count
        let progress = total > 0 ? Double(dayDoneCount) / Double(total) : 0
        let note = dayNote

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(dayDoneCount)")
                        .font(.system(size: 24, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Text("/ \(total) 已完成")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 8)

                Text(note.text)
                    .font(.system(size: 12, weight: note.isDanger ? .semibold : .regular))
                    .foregroundStyle(note.isDanger ? Theme.danger : Theme.muted)
                    .multilineTextAlignment(.trailing)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.surface3)
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(0, proxy.size.width * progress))
                        .animation(Theme.sheetSpring, value: progress)
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .paperCard()
    }

    private var addStack: some View {
        VStack(spacing: 8) {
            Button {
                onOpenCreateGroup()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.accent)
                    Text("新建分组")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                }
                .padding(.horizontal, 13)
                .frame(height: 46)
                .paperCard(background: Theme.surface, borderColor: Theme.lineStrong, cornerRadius: 10)
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.accent)

                TextField("在这里输入以添加待办", text: $quickInputText)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink)
                    .focused($quickInputFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        submitQuickAdd()
                    }

                Button {
                    submitQuickAdd()
                } label: {
                    Text("添加")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.accent)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 13)
            .padding(.trailing, 8)
            .frame(height: 48)
            .paperCard(background: Theme.surface, borderColor: quickInputFocused ? Theme.accent : Theme.lineStrong, cornerRadius: 10)
        }
    }

    private var overdueSection: some View {
        VStack(alignment: .leading, spacing: store.overdueOpen ? 10 : 0) {
            HStack(spacing: 7) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.danger2)

                Text("超期未完成")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.danger2)

                Text("\(overdueList.count)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.danger2)

                Spacer()

                Button {
                    withAnimation(Theme.collapseAnimation) {
                        store.overdueOpen.toggle()
                    }
                } label: {
                    Image(systemName: store.overdueOpen ? "eye.slash" : "eye")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.danger2)
                        .frame(width: 36, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.overdueOpen ? "收起超期列表" : "展开超期列表")
            }

            if store.overdueOpen {
                VStack(spacing: 8) {
                    ForEach(overdueList) { todo in
                        makeTaskCard(todo, showDate: false)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .paperCard(background: Theme.dangerSoft, borderColor: Theme.dangerLine, cornerRadius: 14)
    }

    private func groupBlock(id: String?, name: String, tasks: [TodoSnapshot]) -> some View {
        let doneCount = tasks.filter(\.done).count
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(name)
                    .font(.system(size: 13, weight: id == nil ? .medium : .semibold))
                    .foregroundStyle(id == nil ? Theme.muted : Theme.ink2)

                Text("\(doneCount) / \(tasks.count)")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)

                Spacer()
            }
            .padding(.horizontal, 3)

            VStack(spacing: 9) {
                ForEach(tasks) { todo in
                    makeTaskCard(todo, showDate: false)
                }
            }
        }
    }

    private func makeTaskCard(_ todo: TodoSnapshot, showDate: Bool) -> some View {
        TaskCardView(
            todo: todo,
            todayKey: todayKey,
            showDate: showDate,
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

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.accentSoft)
                    .frame(width: 46, height: 46)
                Image(systemName: "doc.text")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.accent)
            }
            Text("这一天还没有安排")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.lineStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
    }

    private func submitQuickAdd() {
        let trimmed = String(quickInputText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxTodoTitleLength))
        guard !trimmed.isEmpty else {
            quickInputFocused = true
            return
        }
        if !store.activeGroups.isEmpty {
            onPickGroupForQuickCreate(trimmed, store.selectedDate)
            return
        }
        store.createTodo(title: trimmed, dateKey: store.selectedDate, groupId: nil)
        quickInputText = ""
    }
}
