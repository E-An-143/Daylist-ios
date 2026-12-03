import SwiftUI

enum ActiveSheet: Identifiable {
    case createTodo(dateKey: String)
    case editTodo(todoId: String)
    case createGroup(assignTodoId: String?, pendingCreate: PendingQuickCreate?)
    case renameGroup(groupId: String)
    case moveGroup(todoId: String)
    case pickGroupForCreate(title: String, dateKey: String)
    case moveDay(todoId: String)
    case cloneTodo(todoId: String)
    case monthCalendar
    case rangePicker
    case backupSettings

    var id: String {
        switch self {
        case .createTodo(let d): return "createTodo-\(d)"
        case .editTodo(let id): return "editTodo-\(id)"
        case .createGroup: return "createGroup"
        case .renameGroup(let id): return "renameGroup-\(id)"
        case .moveGroup(let id): return "moveGroup-\(id)"
        case .pickGroupForCreate(let t, let d): return "pickGroup-\(d)-\(t)"
        case .moveDay(let id): return "moveDay-\(id)"
        case .cloneTodo(let id): return "cloneTodo-\(id)"
        case .monthCalendar: return "monthCalendar"
        case .rangePicker: return "rangePicker"
        case .backupSettings: return "backupSettings"
        }
    }
}

struct PendingQuickCreate: Sendable {
    let title: String
    let dateKey: String
}

struct RootTabView: View {
    @Bindable var store: DaylistStore
    var reminderManager: ReminderManager

    @State private var activeSheet: ActiveSheet?
    @State private var quickInputText: String = ""

    private var overdueCount: Int {
        DaylistLogic.overdueTodos(from: store.activeTodos, today: DaylistLogic.todayKey()).count
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $store.activeTab) {
                Tab("总览", systemImage: "square.grid.2x2", value: AppTab.overview) {
                    OverviewScreen(
                        store: store,
                        onOpenCreate: { activeSheet = .createTodo(dateKey: DaylistLogic.todayKey()) },
                        onOpenRangePicker: { activeSheet = .rangePicker },
                        onOpenSettings: { activeSheet = .backupSettings }
                    )
                }
                .badge(overdueCount > 0 ? overdueCount : 0)

                Tab("今天", systemImage: "sun.max", value: AppTab.day) {
                    DayScreen(
                        store: store,
                        quickInputText: $quickInputText,
                        onOpenCalendar: { activeSheet = .monthCalendar },
                        onOpenCreateGroup: { activeSheet = .createGroup(assignTodoId: nil, pendingCreate: nil) },
                        onPickGroupForQuickCreate: { title, date in
                            activeSheet = .pickGroupForCreate(title: title, dateKey: date)
                        },
                        onEditTodo: { activeSheet = .editTodo(todoId: $0) },
                        onMoveGroup: { activeSheet = .moveGroup(todoId: $0) },
                        onMoveDay: { activeSheet = .moveDay(todoId: $0) },
                        onCloneTodo: { activeSheet = .cloneTodo(todoId: $0) },
                        onOpenSettings: { activeSheet = .backupSettings }
                    )
                }

                Tab("分组", systemImage: "rectangle.stack", value: AppTab.groups) {
                    GroupsScreen(
                        store: store,
                        onCreateGroup: { activeSheet = .createGroup(assignTodoId: nil, pendingCreate: nil) },
                        onRenameGroup: { activeSheet = .renameGroup(groupId: $0) },
                        onEditTodo: { activeSheet = .editTodo(todoId: $0) },
                        onMoveGroup: { activeSheet = .moveGroup(todoId: $0) },
                        onMoveDay: { activeSheet = .moveDay(todoId: $0) },
                        onCloneTodo: { activeSheet = .cloneTodo(todoId: $0) },
                        onOpenSettings: { activeSheet = .backupSettings }
                    )
                }

                Tab("回收站", systemImage: "trash", value: AppTab.trash) {
                    TrashScreen(
                        store: store,
                        onOpenSettings: { activeSheet = .backupSettings }
                    )
                }
            }
            .tint(Theme.accent)

            if store.activeTab != .trash {
                fabButton
                    .padding(.trailing, 18)
                    .padding(.bottom, 68)
            }
        }
        .overlay(alignment: .top) {
            if let message = store.toastMessage {
                toastBanner(message)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(Theme.sheetSpring, value: store.toastMessage)
        .task(id: store.toastMessage) {
            guard store.toastMessage != nil else { return }
            try? await Task.sleep(for: .seconds(2.4))
            store.toastMessage = nil
        }
        .onChange(of: store.activeTab) { _, _ in
            store.resetPinnedOrder()
            store.expandedTodoID = nil
        }
        .sheet(item: $activeSheet) { sheet in
            sheetView(for: sheet)
        }
    }

    private var fabButton: some View {
        Button {
            let targetDate = store.activeTab == .day ? store.selectedDate : DaylistLogic.todayKey()
            activeSheet = .createTodo(dateKey: targetDate)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(
                    Circle()
                        .fill(Theme.accent)
                )
                .shadow(color: Theme.accent.opacity(0.28), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(ScalePressButtonStyle())
        .accessibilityLabel("新建待办")
    }

    private func toastBanner(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Theme.surface)
                    .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 4)
            )
            .overlay(
                Capsule()
                    .strokeBorder(Theme.lineStrong, lineWidth: 1)
            )
            .padding(.horizontal, 20)
    }

    @ViewBuilder
    private func sheetView(for sheet: ActiveSheet) -> some View {
        switch sheet {
        case .createTodo(let dateKey):
            TodoEditorSheet(store: store, editingTodoId: nil, targetDateKey: dateKey)
        case .editTodo(let todoId):
            TodoEditorSheet(store: store, editingTodoId: todoId, targetDateKey: store.selectedDate)
        case .createGroup(let assignTodoId, let pendingCreate):
            GroupEditorSheet(
                store: store,
                editingGroupId: nil,
                assignTodoId: assignTodoId,
                pendingCreate: pendingCreate,
                onCreatedQuickTodo: { quickInputText = "" }
            )
        case .renameGroup(let groupId):
            GroupEditorSheet(
                store: store,
                editingGroupId: groupId,
                assignTodoId: nil,
                pendingCreate: nil,
                onCreatedQuickTodo: nil
            )
        case .moveGroup(let todoId):
            MoveGroupSheet(
                store: store,
                todoId: todoId,
                pickContext: nil,
                onRequestNewGroup: {
                    activeSheet = .createGroup(assignTodoId: todoId, pendingCreate: nil)
                },
                onCreatedQuickTodo: nil
            )
        case .pickGroupForCreate(let title, let dateKey):
            MoveGroupSheet(
                store: store,
                todoId: nil,
                pickContext: PendingQuickCreate(title: title, dateKey: dateKey),
                onRequestNewGroup: {
                    activeSheet = .createGroup(
                        assignTodoId: nil,
                        pendingCreate: PendingQuickCreate(title: title, dateKey: dateKey)
                    )
                },
                onCreatedQuickTodo: { quickInputText = "" }
            )
        case .moveDay(let todoId):
            MoveDaySheet(store: store, todoId: todoId)
        case .cloneTodo(let todoId):
            CloneSheet(store: store, todoId: todoId)
        case .monthCalendar:
            MonthCalendarSheet(store: store)
        case .rangePicker:
            RangePickerSheet(store: store)
        case .backupSettings:
            BackupSettingsSheet(store: store, reminderManager: reminderManager)
        }
    }
}

struct ScalePressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}
