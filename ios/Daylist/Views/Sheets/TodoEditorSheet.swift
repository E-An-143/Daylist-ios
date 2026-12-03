import SwiftUI

struct TodoEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore

    let editingTodoId: String?
    let targetDateKey: String

    @State private var title: String = ""
    @State private var selectedGroupId: String = ""
    @State private var errorMessage: String?
    @FocusState private var titleFocused: Bool

    private var isEditing: Bool { editingTodoId != nil }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("待办内容")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.ink2)

                    TextField("例如：整理本周会议纪要", text: $title)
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
                                .strokeBorder(titleFocused ? Theme.accent : Theme.line, lineWidth: 1)
                        )
                        .focused($titleFocused)
                        .submitLabel(.done)
                        .onChange(of: title) { _, newValue in
                            if newValue.count > DaylistLogic.maxTodoTitleLength {
                                title = String(newValue.prefix(DaylistLogic.maxTodoTitleLength))
                            }
                            if errorMessage != nil { errorMessage = nil }
                        }
                        .onSubmit { save() }
                }

                if !store.activeGroups.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("分组")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.ink2)

                        Picker("分组", selection: $selectedGroupId) {
                            Text("未分组").tag("")
                            ForEach(store.activeGroups) { group in
                                Text(group.name).tag(group.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 44)
                        .padding(.horizontal, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Theme.surface2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Theme.line, lineWidth: 1)
                        )
                    }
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
            .navigationTitle(isEditing ? "修改待办" : "添加一条待办")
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.surface)
        .onAppear {
            if let editingTodoId,
               let todo = store.activeTodos.first(where: { $0.id == editingTodoId }) {
                title = todo.title
                selectedGroupId = todo.groupId ?? ""
            }
            titleFocused = true
        }
    }

    private func save() {
        let trimmed = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(DaylistLogic.maxTodoTitleLength))
        guard !trimmed.isEmpty else {
            errorMessage = "先写下要做的事"
            titleFocused = true
            return
        }
        let groupId = selectedGroupId.isEmpty ? nil : selectedGroupId
        if let editingTodoId {
            store.updateTodo(id: editingTodoId, title: trimmed, groupId: groupId)
        } else {
            store.createTodo(title: trimmed, dateKey: targetDateKey, groupId: groupId)
            if store.activeTab != .groups {
                store.goDay(targetDateKey)
            }
        }
        dismiss()
    }
}
