import SwiftUI

struct GroupEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    let editingGroupId: String?
    let assignTodoId: String?
    let pendingCreate: PendingQuickCreate?
    let onCreatedQuickTodo: (() -> Void)?

    @State private var name: String = ""
    @State private var errorMessage: String?
    @FocusState private var nameFocused: Bool

    private var isRenaming: Bool { editingGroupId != nil }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("分组名称")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.ink2)

                    TextField("最多 24 个字", text: $name)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Theme.surface2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(nameFocused ? Theme.accent : Theme.line, lineWidth: 1)
                        )
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onChange(of: name) { _, newValue in
                            if newValue.count > DaylistLogic.maxGroupNameLength {
                                name = String(newValue.prefix(DaylistLogic.maxGroupNameLength))
                            }
                            if errorMessage != nil { errorMessage = nil }
                        }
                        .onSubmit { save() }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.danger)
                }

                Spacer(minLength: 0)
            }
            .padding(18)
            .background(Theme.surface)
            .navigationTitle(isRenaming ? "重命名分组" : "新建分组")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Theme.ink2)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.height(290), .medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .onAppear {
            if let editingGroupId,
               let group = store.activeGroups.first(where: { $0.id == editingGroupId }) {
                name = group.name
            }
            nameFocused = true
        }
    }

    private func save() {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxGroupNameLength))
        guard !trimmed.isEmpty else {
            errorMessage = "先写个分组名"
            nameFocused = true
            return
        }
        if let clash = store.hasGroupNameConflict(trimmed, excludingGroupId: editingGroupId) {
            errorMessage = "已经有同名分组「\(clash.name)」了，换一个名字"
            nameFocused = true
            return
        }

        if let editingGroupId {
            _ = store.renameGroup(id: editingGroupId, name: trimmed)
        } else if let group = store.createGroup(name: trimmed, assignTodoId: assignTodoId) {
            if let pendingCreate {
                store.createTodo(title: pendingCreate.title, dateKey: pendingCreate.dateKey, groupId: group.id)
                onCreatedQuickTodo?()
            } else if assignTodoId == nil {
                store.showToast("已创建分组「\(group.name)」")
            }
        }
        dismiss()
    }
}
