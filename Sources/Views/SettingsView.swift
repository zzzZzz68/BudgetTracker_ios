import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var defaultBudgetText: String = ""
    @State private var customMonthBudgetText: String = ""
    @State private var categoryManageType: TransactionType = .expense
    @State private var newCategoryName: String = ""
    @State private var selectedIcon: String = "tag.fill"
    @State private var selectedColor: String = "#007AFF"
    @State private var showingSavedBanner = false
    @State private var exportFileURL: URL?
    @State private var showingShareSheet = false
    @State private var showingClearNoteAlert = false

    private let availableIcons = [
        "tag.fill", "cup.and.saucer.fill", "car.fill", "gift.fill",
        "book.fill", "airplane", "pawprint.fill", "wrench.and.screwdriver.fill",
        "briefcase.fill", "banknote.fill"
    ]

    private let availableColors = [
        "#007AFF", "#FF9500", "#34C759", "#AF52DE", "#FF2D55", "#5856D6", "#FF3B30", "#8E8E93"
    ]

    private var managedCategories: [ExpenseCategory] {
        store.categories(for: categoryManageType)
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    HStack {
                        Text("默认月度基础预算 (¥)")
                        Spacer()
                        TextField("3000", text: $defaultBudgetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                    }

                    Button("保存默认预算") {
                        if let val = Double(defaultBudgetText), val >= 0 {
                            store.setDefaultMonthlyLimit(val)
                            showSavedFeedback()
                        }
                    }
                } header: {
                    Text("全局预算设置")
                } footer: {
                    Text("每个自然月默认使用的基础花费上限（入账追加额度会在此基础上累加）。")
                }

                Section {
                    HStack {
                        Text("\(DateHelper.displayMonth(for: selectedMonth)) 基础预算")
                        Spacer()
                        TextField("跟随默认", text: $customMonthBudgetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                    }

                    HStack {
                        Button("应用本月预算") {
                            if let val = Double(customMonthBudgetText), val >= 0 {
                                store.setCustomMonthlyLimit(val, for: selectedMonth)
                                showSavedFeedback()
                            }
                        }
                        Spacer()
                        if store.hasCustomBudget(for: selectedMonth) {
                            Button("恢复默认", role: .destructive) {
                                store.setCustomMonthlyLimit(nil, for: selectedMonth)
                                customMonthBudgetText = ""
                                showSavedFeedback()
                            }
                        }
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
                } header: {
                    Text("预警与入账默认设置")
                }

                Section("收支分类管理") {
                    Picker("分类类型", selection: $categoryManageType) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text("\(type.title)分类").tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    ForEach(managedCategories) { cat in
                        HStack {
                            Image(systemName: cat.iconName)
                                .foregroundStyle(Color(hex: cat.colorHex))
                                .frame(width: 24)
                            Text(cat.name)
                        }
                        .swipeActions(edge: .trailing) {
                            if managedCategories.count > 1 {
                                Button(role: .destructive) {
                                    store.deleteCategory(cat)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        TextField("新增\(categoryManageType.title)分类名称", text: $newCategoryName)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(availableIcons, id: \.self) { icon in
                                    Image(systemName: icon)
                                        .font(.body)
                                        .foregroundStyle(selectedIcon == icon ? .white : .primary)
                                        .frame(width: 32, height: 32)
                                        .background(selectedIcon == icon ? Color(hex: selectedColor) : Color.secondary.opacity(0.15), in: Circle())
                                        .onTapGesture {
                                            selectedIcon = icon
                                        }
                                }
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(availableColors, id: \.self) { hex in
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 24, height: 24)
                                        .overlay(
                                            Circle().stroke(Color.primary, lineWidth: selectedColor == hex ? 2 : 0)
                                        )
                                        .onTapGesture {
                                            selectedColor = hex
                                        }
                                }
                            }
                        }

                        Button("添加分类") {
                            store.addCategory(
                                name: newCategoryName,
                                iconName: selectedIcon,
                                colorHex: selectedColor,
                                type: categoryManageType
                            )
                            newCategoryName = ""
                        }
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.vertical, 4)
                }

                Section("数据导出与清理") {
                    Button {
                        if let csvURL = store.exportCSV() {
                            exportFileURL = csvURL
                            showingShareSheet = true
                        }
                    } label: {
                        Label("导出全部账单为 CSV", systemImage: "square.and.arrow.up")
                    }

                    if !store.noteHistory.isEmpty {
                        Button(role: .destructive) {
                            showingClearNoteAlert = true
                        } label: {
                            Label("清空历史备注 (\(store.noteHistory.count))", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle("设置")
            .alert("清空历史备注？", isPresented: $showingClearNoteAlert) {
                Button("取消", role: .cancel) {}
                Button("清空", role: .destructive) {
                    store.clearNoteHistory()
                    showSavedFeedback()
                }
            } message: {
                Text("仅清除记账时的备注联想记录，不会影响已保存的账单。")
            }
            .onAppear {
                syncFields()
            }
            .onChange(of: selectedMonth) { _ in
                syncFields()
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = exportFileURL {
                    ShareSheet(activityItems: [url])
                }
            }
            .overlay(alignment: .top) {
                if showingSavedBanner {
                    Text("已保存")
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

    private func syncFields() {
        defaultBudgetText = String(format: "%.0f", store.settings.defaultMonthlyLimit)
        if store.hasCustomBudget(for: selectedMonth) {
            customMonthBudgetText = String(format: "%.0f", store.baseBudgetLimit(for: selectedMonth))
        } else {
            customMonthBudgetText = ""
        }
    }

    private func showSavedFeedback() {
        withAnimation {
            showingSavedBanner = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                showingSavedBanner = false
            }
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
