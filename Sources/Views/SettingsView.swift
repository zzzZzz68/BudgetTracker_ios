import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var defaultBudgetText: String = ""
    @State private var customMonthBudgetText: String = ""
    @State private var newCategoryName: String = ""
    @State private var selectedIcon: String = "tag.fill"
    @State private var selectedColor: String = "#007AFF"
    @State private var showingSavedBanner = false
    @State private var exportFileURL: URL?
    @State private var showingShareSheet = false

    private let availableIcons = [
        "tag.fill", "cup.and.saucer.fill", "car.fill", "gift.fill",
        "book.fill", "airplane", "pawprint.fill", "wrench.and.screwdriver.fill"
    ]

    private let availableColors = [
        "#007AFF", "#FF9500", "#34C759", "#AF52DE", "#FF2D55", "#5856D6", "#FF3B30", "#8E8E93"
    ]

    var body: some View {
        NavigationView {
            Form {
                Section {
                    HStack {
                        Text("默认月度预算 (¥)")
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
                    Text("每个自然月默认使用的花费上限。")
                }

                Section {
                    HStack {
                        Text("\(DateHelper.displayMonth(for: selectedMonth)) 专属预算")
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
                    Text("仅调整当前选中月份的预算，不影响其他月份。")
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
                } header: {
                    Text("预警设置")
                }

                Section("消费分类管理") {
                    ForEach(store.categories) { cat in
                        HStack {
                            Image(systemName: cat.iconName)
                                .foregroundStyle(Color(hex: cat.colorHex))
                                .frame(width: 24)
                            Text(cat.name)
                        }
                        .swipeActions(edge: .trailing) {
                            if store.categories.count > 1 {
                                Button(role: .destructive) {
                                    store.deleteCategory(cat)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        TextField("新增分类名称", text: $newCategoryName)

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
                            store.addCategory(name: newCategoryName, iconName: selectedIcon, colorHex: selectedColor)
                            newCategoryName = ""
                        }
                        .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.vertical, 4)
                }

                Section("数据导出") {
                    Button {
                        if let csvURL = store.exportCSV() {
                            exportFileURL = csvURL
                            showingShareSheet = true
                        }
                    } label: {
                        Label("导出全部账单为 CSV", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle("设置")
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
            customMonthBudgetText = String(format: "%.0f", store.budgetLimit(for: selectedMonth))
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
