import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var defaultBudgetText: String = ""
    @State private var customMonthBudgetText: String = ""
    @State private var categoryManageType: TransactionType = .expense
    @State private var newCategoryName: String = ""
    @State private var selectedIcon: String = "tag.fill"
    @State private var selectedColor: String = "#007AFF"
    @State private var reminderTime: Date = Date()

    @State private var bannerMessage: String?
    @State private var exportItem: ExportFileItem?
    @State private var activeAlert: SettingsAlert?

    @State private var showingBackupImporter = false
    @State private var pendingImportURL: URL?
    @State private var showingImportModeDialog = false

    @FocusState private var isInputFocused: Bool

    private let availableIcons = [
        "tag.fill", "cup.and.saucer.fill", "car.fill", "gift.fill",
        "book.fill", "airplane", "pawprint.fill", "wrench.and.screwdriver.fill",
        "briefcase.fill", "banknote.fill"
    ]

    private var t: ThemePalette { store.theme }

    private var managedCategories: [ExpenseCategory] {
        store.categories(for: categoryManageType)
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Picker("外观风格", selection: Binding(
                        get: { store.settings.appTheme },
                        set: { store.setAppTheme($0) }
                    )) {
                        ForEach(AppTheme.allCases, id: \.self) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(t.card)
                } header: {
                    Text("外观主题")
                } footer: {
                    Text("极简白金会自动跟随系统浅色/深色模式切换。")
                }

                Section {
                    HStack {
                        Text("默认月度基础预算 (¥)")
                        Spacer()
                        if store.isAmountHidden {
                            Text("¥••••")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            TextField("3000", text: $defaultBudgetText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 120)
                                .focused($isInputFocused)
                        }
                    }
                    .listRowBackground(t.card)

                    if !store.isAmountHidden {
                        Button("保存默认预算") {
                            isInputFocused = false
                            if let val = parseNonNegativeAmount(defaultBudgetText) {
                                store.setDefaultMonthlyLimit(val)
                                defaultBudgetText = String(format: "%.0f", val)
                                showBanner("已保存默认预算")
                            } else {
                                activeAlert = .info(title: "输入有误", message: "请输入大于或等于 0 的有效数字金额。")
                            }
                        }
                        .listRowBackground(t.card)
                    }
                } header: {
                    Text("全局预算设置")
                } footer: {
                    Text(store.isAmountHidden ? "隐私模式下已隐藏预算金额，点击左上角图标解锁后可修改。" : "每个自然月默认使用的基础花费上限（入账追加额度会在此基础上累加）。")
                }

                Section {
                    HStack {
                        Text("\(DateHelper.displayMonth(for: selectedMonth)) 基础预算")
                        Spacer()
                        if store.isAmountHidden {
                            Text(store.hasCustomBudget(for: selectedMonth) ? "¥••••" : "跟随默认")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            TextField("跟随默认", text: $customMonthBudgetText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 120)
                                .focused($isInputFocused)
                        }
                    }
                    .listRowBackground(t.card)

                    if !store.isAmountHidden {
                        HStack {
                            Button("应用本月预算") {
                                isInputFocused = false
                                if let val = parseNonNegativeAmount(customMonthBudgetText) {
                                    store.setCustomMonthlyLimit(val, for: selectedMonth)
                                    customMonthBudgetText = String(format: "%.0f", val)
                                    showBanner("已更新本月预算")
                                } else {
                                    activeAlert = .info(title: "输入有误", message: "请输入大于或等于 0 的有效数字金额。")
                                }
                            }
                            Spacer()
                            if store.hasCustomBudget(for: selectedMonth) {
                                Button("恢复默认", role: .destructive) {
                                    isInputFocused = false
                                    store.setCustomMonthlyLimit(nil, for: selectedMonth)
                                    customMonthBudgetText = ""
                                    showBanner("已恢复默认预算")
                                }
                            }
                        }
                        .listRowBackground(t.card)
                    }
                } header: {
                    Text("单月预算覆盖")
                } footer: {
                    Text("仅调整当前选中月份的基础预算，不影响其他月份。")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("超支预警线")
                            Spacer()
                            Text("\(Int(store.settings.warningRatio * 100))%")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Slider(
                            value: Binding(
                                get: { store.settings.warningRatio },
                                set: { store.setWarningRatio($0) }
                            ),
                            in: 0.5...0.95,
                            step: 0.05
                        )
                    }
                    .listRowBackground(t.card)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("默认入账计入月额度比例")
                            Spacer()
                            Text("\(Int((store.settings.defaultIncomeContributionRatio * 100).rounded()))%")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Slider(
                            value: Binding(
                                get: { store.settings.defaultIncomeContributionRatio },
                                set: { store.setDefaultIncomeContributionRatio($0) }
                            ),
                            in: 0.0...1.0,
                            step: 0.05
                        )
                    }
                    .listRowBackground(t.card)
                } header: {
                    Text("预警与入账默认设置")
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { store.settings.privacyModeDefaultOn },
                        set: { store.setPrivacyModeDefaultOn($0) }
                    )) {
                        Label("启动时默认隐藏金额", systemImage: "eye.slash")
                    }
                    .listRowBackground(t.card)

                    Toggle(isOn: Binding(
                        get: { store.settings.privacyAutoLockOnBackground },
                        set: { store.setPrivacyAutoLockOnBackground($0) }
                    )) {
                        Label("切后台自动重新隐藏", systemImage: "lock.rotation")
                    }
                    .listRowBackground(t.card)
                } header: {
                    Text("隐私保护")
                } footer: {
                    Text("开启后，进入应用时所有金额将以 ¥•••• 脱敏显示，点击左上角眼睛图标可随时切换。")
                }

                Section("自动化与提醒") {
                    NavigationLink {
                        RecurringRulesView()
                    } label: {
                        HStack {
                            Label("周期固定账单", systemImage: "repeat.circle")
                            Spacer()
                            Text("\(store.recurringRules.filter { $0.isEnabled }.count) 条启用")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(t.card)

                    Toggle(isOn: Binding(
                        get: { store.settings.dailyReminderEnabled },
                        set: { enabled in
                            handleReminderToggle(enabled)
                        }
                    )) {
                        Label("每日记账提醒", systemImage: "bell.badge")
                    }
                    .listRowBackground(t.card)

                    if store.settings.dailyReminderEnabled {
                        DatePicker(
                            "提醒时间",
                            selection: $reminderTime,
                            displayedComponents: .hourAndMinute
                        )
                        .listRowBackground(t.card)
                        .onChange(of: reminderTime) { newDate in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                            store.setDailyReminder(
                                enabled: true,
                                hour: comps.hour ?? 21,
                                minute: comps.minute ?? 0
                            )
                        }
                    }
                }

                Section("收支分类管理") {
                    Picker("分类类型", selection: $categoryManageType) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text("\(type.title)分类").tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(t.card)

                    ForEach(managedCategories) { cat in
                        HStack(spacing: 10) {
                            Image(systemName: cat.iconName)
                                .font(.caption)
                                .foregroundColor(t.iconForeground)
                                .frame(width: 28, height: 28)
                                .background(t.iconBackground, in: RoundedRectangle(cornerRadius: 8))
                            Text(cat.name)
                        }
                        .listRowBackground(t.card)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if managedCategories.count > 1 {
                                Button(role: .destructive) {
                                    requestDeleteCategory(cat)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        TextField("新增\(categoryManageType.title)分类名称", text: $newCategoryName)
                            .focused($isInputFocused)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(availableIcons, id: \.self) { icon in
                                    Image(systemName: icon)
                                        .font(.body)
                                        .foregroundColor(selectedIcon == icon ? t.accentText : t.iconForeground)
                                        .frame(width: 32, height: 32)
                                        .background(selectedIcon == icon ? t.accent : t.iconBackground, in: RoundedRectangle(cornerRadius: 9))
                                        .onTapGesture {
                                            selectedIcon = icon
                                        }
                                }
                            }
                        }

                        Button("添加分类") {
                            isInputFocused = false
                            store.addCategory(
                                name: newCategoryName,
                                iconName: selectedIcon,
                                colorHex: selectedColor,
                                type: categoryManageType
                            )
                            newCategoryName = ""
                            showBanner("已添加分类")
                        }
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(t.card)
                }

                Section {
                    Button {
                        if let backupURL = store.exportFullBackupJSON() {
                            exportItem = ExportFileItem(url: backupURL)
                        }
                    } label: {
                        Label("导出完整 JSON 备份", systemImage: "externaldrive.badge.icloud")
                    }
                    .listRowBackground(t.card)

                    Button {
                        showingBackupImporter = true
                    } label: {
                        Label("从 JSON 备份恢复", systemImage: "arrow.down.doc")
                    }
                    .listRowBackground(t.card)

                    Button {
                        if let csvURL = store.exportCSV() {
                            exportItem = ExportFileItem(url: csvURL)
                        }
                    } label: {
                        Label("导出全部账单为 CSV", systemImage: "square.and.arrow.up")
                    }
                    .listRowBackground(t.card)

                    if !store.noteHistory.isEmpty {
                        Button(role: .destructive) {
                            activeAlert = .clearNoteHistory
                        } label: {
                            Label("清空历史备注 (\(store.noteHistory.count))", systemImage: "trash")
                        }
                        .listRowBackground(t.card)
                    }
                } header: {
                    Text("数据备份与清理")
                } footer: {
                    Text("JSON 备份包含全部账单、分类、预算、周期规则与历史备注，可用于换机恢复；CSV 可用 Excel 直接打开。\n当前版本：V1.3.2")
                }
            }
            .background(t.canvas.ignoresSafeArea())
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: store.isAmountHidden) { hidden in
                if hidden {
                    isInputFocused = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    PrivacyToggleButton()
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        isInputFocused = false
                    }
                }
            }
            .alert(item: $activeAlert) { alert in
                switch alert {
                case .info(let title, let message):
                    return Alert(
                        title: Text(title),
                        message: Text(message),
                        dismissButton: .cancel(Text("好的"))
                    )
                case .deleteCategory(let cat, let count):
                    return Alert(
                        title: Text("删除分类「\(cat.name)」？"),
                        message: Text("该分类下已有 \(count) 条历史账单，删除后这些账单将显示为「其他」。"),
                        primaryButton: .destructive(Text("确认删除")) {
                            store.deleteCategory(cat)
                        },
                        secondaryButton: .cancel(Text("取消"))
                    )
                case .clearNoteHistory:
                    return Alert(
                        title: Text("清空历史备注？"),
                        message: Text("仅清除记账时的备注联想记录，不会影响已保存的账单。"),
                        primaryButton: .destructive(Text("清空")) {
                            store.clearNoteHistory()
                            showBanner("已清空历史备注")
                        },
                        secondaryButton: .cancel(Text("取消"))
                    )
                case .permissionDenied:
                    return Alert(
                        title: Text("未开启通知权限"),
                        message: Text("请在系统设置中允许「轻记账」发送通知，以开启每日记账提醒。"),
                        primaryButton: .default(Text("前往设置")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        },
                        secondaryButton: .cancel(Text("取消"))
                    )
                }
            }
            .fileImporter(
                isPresented: $showingBackupImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        pendingImportURL = url
                        showingImportModeDialog = true
                    }
                case .failure(let error):
                    activeAlert = .info(title: "读取文件失败", message: error.localizedDescription)
                }
            }
            .confirmationDialog(
                "选择备份恢复方式",
                isPresented: $showingImportModeDialog,
                titleVisibility: .visible
            ) {
                Button("增量合并（保留现有并导入新记录）") {
                    performImport(mode: .merge)
                }
                Button("完全覆盖恢复（替换当前所有数据）", role: .destructive) {
                    performImport(mode: .overwrite)
                }
                Button("取消", role: .cancel) {
                    pendingImportURL = nil
                }
            } message: {
                Text("增量合并适合多设备之间互相导入；完全覆盖适合换新设备完整还原。")
            }
            .onAppear {
                syncFields()
            }
            .onChange(of: selectedMonth) { _ in
                syncFields()
            }
            .sheet(item: $exportItem) { item in
                ShareSheet(activityItems: [item.url])
            }
            .overlay(alignment: .top) {
                if let msg = bannerMessage {
                    Text(msg)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green, in: Capsule())
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func parseNonNegativeAmount(_ text: String) -> Double? {
        let normalized = text
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, let value = Double(normalized), value >= 0 else {
            return nil
        }
        return (value * 100).rounded() / 100
    }

    private func requestDeleteCategory(_ cat: ExpenseCategory) {
        let count = store.transactionCount(forCategoryId: cat.id)
        if count > 0 {
            activeAlert = .deleteCategory(cat, count: count)
        } else {
            store.deleteCategory(cat)
        }
    }

    private func handleReminderToggle(_ enabled: Bool) {
        if enabled {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            let hour = comps.hour ?? store.settings.dailyReminderHour
            let minute = comps.minute ?? store.settings.dailyReminderMinute
            NotificationManager.requestPermissionAndSchedule(hour: hour, minute: minute) { granted in
                if granted {
                    store.setDailyReminder(enabled: true, hour: hour, minute: minute)
                    showBanner("已开启每日提醒")
                } else {
                    store.setDailyReminder(enabled: false, hour: hour, minute: minute)
                    activeAlert = .permissionDenied
                }
            }
        } else {
            store.setDailyReminder(
                enabled: false,
                hour: store.settings.dailyReminderHour,
                minute: store.settings.dailyReminderMinute
            )
        }
    }

    private func performImport(mode: BackupImportMode) {
        guard let url = pendingImportURL else { return }
        defer { pendingImportURL = nil }
        do {
            let summary = try store.importBackupJSON(from: url, mode: mode)
            syncFields()
            activeAlert = .info(title: "恢复成功", message: summary)
        } catch {
            activeAlert = .info(title: "导入失败", message: "备份文件格式不正确或已损坏（\(error.localizedDescription)）。")
        }
    }

    private func syncFields() {
        defaultBudgetText = String(format: "%.0f", store.settings.defaultMonthlyLimit)
        if store.hasCustomBudget(for: selectedMonth) {
            customMonthBudgetText = String(format: "%.0f", store.baseBudgetLimit(for: selectedMonth))
        } else {
            customMonthBudgetText = ""
        }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = store.settings.dailyReminderHour
        comps.minute = store.settings.dailyReminderMinute
        reminderTime = Calendar.current.date(from: comps) ?? Date()
    }

    private func showBanner(_ message: String) {
        withAnimation {
            bannerMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation {
                bannerMessage = nil
            }
        }
    }
}

private struct ExportFileItem: Identifiable {
    let id = UUID()
    let url: URL
}

private enum SettingsAlert: Identifiable {
    case info(title: String, message: String)
    case deleteCategory(ExpenseCategory, count: Int)
    case clearNoteHistory
    case permissionDenied

    var id: String {
        switch self {
        case .info(let title, let message): return "info-\(title)-\(message)"
        case .deleteCategory(let cat, _): return "deleteCategory-\(cat.id)"
        case .clearNoteHistory: return "clearNoteHistory"
        case .permissionDenied: return "permissionDenied"
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
