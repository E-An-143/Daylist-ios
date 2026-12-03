import SwiftUI

struct MoveGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    let todoId: String?
    let pickContext: PendingQuickCreate?
    let onRequestNewGroup: () -> Void
    let onCreatedQuickTodo: (() -> Void)?

    private var currentGroupId: String? {
        guard let todoId else { return nil }
        return store.activeTodos.first(where: { $0.id == todoId })?.groupId
    }

    private var titleText: String {
        pickContext != nil ? "加入哪个分组？" : "移动分组"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    groupRow(id: nil, name: pickContext != nil ? "不加入分组" : "未分组", isCurrent: pickContext == nil && currentGroupId == nil)

                    ForEach(store.activeGroups) { group in
                        groupRow(id: group.id, name: group.name, isCurrent: pickContext == nil && currentGroupId == group.id)
                    }
                }
                .padding(16)
            }
            .background(Theme.surface)
            .navigationTitle(titleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("新建分组") {
                        onRequestNewGroup()
                    }
                    .foregroundStyle(Theme.accent)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
    }

    private func groupRow(id: String?, name: String, isCurrent: Bool) -> some View {
        Button {
            if let pickContext {
                store.createTodo(title: pickContext.title, dateKey: pickContext.dateKey, groupId: id)
                onCreatedQuickTodo?()
            } else if let todoId {
                store.moveTodoToGroup(id: todoId, groupId: id)
            }
            dismiss()
        } label: {
            HStack {
                Text(name)
                    .font(.system(size: 14.5, weight: isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.ink2)
                    .lineLimit(1)

                Spacer()

                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .paperCard(
                background: isCurrent ? Theme.accentSoft : Theme.surface,
                borderColor: isCurrent ? Theme.accent : Theme.lineStrong,
                cornerRadius: 10
            )
        }
        .buttonStyle(.plain)
    }
}
