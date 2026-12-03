import SwiftUI
import UniformTypeIdentifiers

struct BackupSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: DaylistStore
    @Bindable var reminderManager: ReminderManager

    @State private var showingImporter = false
    @State private var showingExporter = false
    @State private var exportDocument: BackupJSONDocument?
    @State private var shareFileURL: URL?

    @State private var pendingImport: SanitizedBackupData?
    @State private var alertMessage: String?

    private var todayKey: String { DaylistLogic.todayKey() }

    private var backupFilename: String {
        "待办备份-\(todayKey)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    backupSection
                    reminderSection
                    storageStatusSection
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle("备份与设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.bg)
        .onAppear {
            prepareShareFile()
        }
        .fileExporter(
            isPresented: $showingExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: backupFilename
        ) { result in
            if case .failure(let error) = result {
                alertMessage = "导出失败：\(error.localizedDescription)"
            } else {
                store.showToast("已保存备份文件")
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImportSelection(result)
        }
        .confirmationDialog(
            "确认导入备份",
            isPresented: Binding(
                get: { pendingImport != nil },
                set: { if !$0 { pendingImport = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("替换当前数据", role: .destructive) {
                if let data = pendingImport {
                    pendingImport = nil
                    store.applyImportedBackup(data)
                    prepareShareFile()
                }
            }
            Button("取消", role: .cancel) {
                pendingImport = nil
            }
        } message: {
            if let data = pendingImport {
                Text("将用导入的 \(data.todos.count) 条待办替换当前 \(store.activeTodos.count) 条记录，继续吗？")
            }
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )
        ) {
            Button("知道了", role: .cancel) { alertMessage = nil }
        } message: {
            if let alertMessage {
                Text(alertMessage)
            }
        }
    }

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("数据备份（兼容网页版 JSON v3）")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Text("当前共有 \(store.activeTodos.count) 条待办、\(store.activeGroups.count) 个分组、回收站 \(store.trashTodos.count + store.trashGroups.count) 项。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)

            HStack(spacing: 10) {
                if let shareFileURL {
                    ShareLink(item: shareFileURL) {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                            Text("分享导出")
                        }
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.accent)
                        )
                    }
                }

                Button {
                    do {
                        let data = try store.exportBackupData()
                        exportDocument = BackupJSONDocument(data: data)
                        showingExporter = true
                    } catch {
                        alertMessage = "生成备份失败：\(error.localizedDescription)"
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder")
                        Text("存到文件")
                    }
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.ink2)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .paperCard(background: Theme.surface2, borderColor: Theme.lineStrong, cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }

            Button {
                showingImporter = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.down")
                    Text("从 JSON 备份文件导入恢复")
                }
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .paperCard(background: Theme.accentSoft.opacity(0.6), borderColor: Theme.accent.opacity(0.45), cornerRadius: 10)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .paperCard()
    }

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("本地提醒")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Toggle(isOn: $reminderManager.isEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("每日待办与超期提醒")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.ink)
                    Text("纯本地通知，不依赖任何线上服务")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.muted)
                }
            }
            .tint(Theme.accent)
            .onChange(of: reminderManager.isEnabled) { _, _ in
                resyncReminder()
            }

            if reminderManager.isEnabled {
                DatePicker(
                    "提醒时间",
                    selection: Binding(
                        get: { reminderManager.reminderTime },
                        set: { newDate in
                            reminderManager.reminderTime = newDate
                            resyncReminder()
                        }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink2)
                .tint(Theme.accent)
            }

            if reminderManager.authorizationDenied {
                Text("系统通知权限未开启，请前往 iPhone「设置 → 通知 → 待办」开启权限。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.danger)
            }
        }
        .padding(14)
        .paperCard()
    }

    private var storageStatusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("存储状态")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)

            Text(SharedModelContainer.isAppGroupAvailable
                 ? "纯本地 SwiftData 存储（App Group 共享已激活，支持桌面小组件同步）。"
                 : "纯本地 SwiftData 沙盒存储（当前构建未激活 App Group 共享容器）。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .paperCard()
    }

    private func prepareShareFile() {
        guard let data = try? store.exportBackupData() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(backupFilename).json")
        do {
            try data.write(to: url, options: .atomic)
            shareFileURL = url
        } catch {
            shareFileURL = nil
        }
    }

    private func handleImportSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            alertMessage = "读取文件失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
                if let fileSize = attrs[.size] as? NSNumber, fileSize.intValue > DaylistLogic.maxBackupBytes {
                    throw BackupCodecError.fileTooLarge
                }
                let data = try Data(contentsOf: url)
                let decoded = try BackupCodec.decode(data, fallbackDate: todayKey)
                pendingImport = decoded
            } catch let error as BackupCodecError {
                alertMessage = error.errorDescription
            } catch {
                alertMessage = "导入失败：请选择本应用「导出」生成的 JSON 备份文件（10MB 以内）。"
            }
        }
    }

    private func resyncReminder() {
        let active = store.activeTodos
        let todayPending = active.filter { $0.dateKey == todayKey && !$0.done }.count
        let overdueCount = DaylistLogic.overdueTodos(from: active, today: todayKey).count
        Task {
            await reminderManager.syncSchedule(todayPendingCount: todayPending, overdueCount: overdueCount)
        }
    }
}
