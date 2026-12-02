import SwiftUI

struct RecurringRulesView: View {
    @EnvironmentObject private var store: BudgetStore

    @State private var showingAddRule = false
    @State private var editingRule: RecurringRule?

    private var t: ThemePalette { store.theme }

    var body: some View {
        List {
            if store.recurringRules.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "repeat.circle")
                            .font(.system(size: 36, weight: .light))
                            .foregroundColor(t.textMuted)
                        Text("暂无周期固定账单")
                            .font(.subheadline)
                            .foregroundColor(t.textSecondary)
                        Text("可添加每月固定房租、话费、会员或固定工资，到期后打开 App 自动记账。")
                            .font(.caption)
                            .foregroundColor(t.textMuted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .listRowBackground(t.card)
                }
            } else {
                Section {
                    ForEach(store.recurringRules) { rule in
                        let cat = store.category(for: rule.categoryId, fallbackType: rule.type)
                        HStack(spacing: 12) {
                            Image(systemName: cat.iconName)
                                .font(.subheadline)
                                .foregroundColor(t.iconForeground)
                                .frame(width: 34, height: 34)
                                .background(t.iconBackground, in: RoundedRectangle(cornerRadius: 10))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(cat.name)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(t.textPrimary)
                                    Text("每月\(rule.dayOfMonth)日")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(t.inputBackground, in: Capsule())
                                        .foregroundColor(t.textSecondary)
                                }
                                if !rule.note.isEmpty {
                                    Text(rule.note)
                                        .font(.caption)
                                        .foregroundColor(t.textMuted)
                                        .lineLimit(1)
                                }
                            }

                            Spacer()

                            Text(store.displayAmount(rule.amount, showPositiveSign: rule.type == .income, showNegativeSign: rule.type == .expense))
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundColor(rule.type == .income ? t.positive : t.textPrimary)

                            Toggle("", isOn: Binding(
                                get: { rule.isEnabled },
                                set: { enabled in
                                    var updated = rule
                                    updated.isEnabled = enabled
                                    store.updateRecurringRule(updated)
                                }
                            ))
                            .labelsHidden()
                        }
                        .listRowBackground(t.card)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            editingRule = rule
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                store.deleteRecurringRule(rule)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("每月固定规则（点击编辑）")
                } footer: {
                    Text("每月到达设定日期后，打开 App 时会自动生成对应账单（若当月天数不足会自动顺延至月末）。")
                }
            }
        }
        .listStyle(.insetGrouped)
        .background(t.canvas.ignoresSafeArea())
        .navigationTitle("周期固定账单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingAddRule = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddRule) {
            EditRecurringRuleView()
        }
        .sheet(item: $editingRule) { rule in
            EditRecurringRuleView(editingRule: rule)
        }
    }
}

private struct EditRecurringRuleView: View {
    @EnvironmentObject private var store: BudgetStore
    @Environment(\.dismiss) private var dismiss

    let editingRule: RecurringRule?

    @State private var type: TransactionType = .expense
    @State private var amountText: String = ""
    @State private var categoryId: String = ""
    @State private var dayOfMonth: Int = 1
    @State private var contributionRatio: Double = 0.0
    @State private var note: String = ""
    @State private var showValidationError = false
    @FocusState private var isInputFocused: Bool

    init(editingRule: RecurringRule? = nil) {
        self.editingRule = editingRule
        if let rule = editingRule {
            _type = State(initialValue: rule.type)
            _amountText = State(initialValue: String(format: "%.2f", rule.amount))
            _categoryId = State(initialValue: rule.categoryId)
            _dayOfMonth = State(initialValue: rule.dayOfMonth)
            _contributionRatio = State(initialValue: rule.budgetContributionRatio ?? 0.0)
            _note = State(initialValue: rule.note)
        }
    }

    private var filteredCategories: [ExpenseCategory] {
        store.categories(for: type)
    }

    private var activeCategoryId: String {
        if filteredCategories.contains(where: { $0.id == categoryId }) {
            return categoryId
        }
        return filteredCategories.first?.id ?? (type == .income ? "income_other" : "other")
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Picker("类型", selection: $type) {
                        ForEach(TransactionType.allCases, id: \.self) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _ in
                        if !filteredCategories.contains(where: { $0.id == categoryId }) {
                            categoryId = filteredCategories.first?.id ?? ""
                        }
                    }
                }

                Section("金额与触发日期") {
                    HStack {
                        Text("金额 (¥)")
                        Spacer()
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 140)
                            .focused($isInputFocused)
                    }

                    Picker("每月扣/入账日", selection: $dayOfMonth) {
                        ForEach(1...31, id: \.self) { day in
                            Text("每月 \(day) 日").tag(day)
                        }
                    }
                }

                if type == .income {
                    Section("入账计入月额度比例") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("计入比例")
                                Spacer()
                                Text("\(Int((contributionRatio * 100).rounded()))%")
                                    .monospacedDigit()
                            }
                            Slider(value: $contributionRatio, in: 0...1, step: 0.05)
                        }
                    }
                }

                Section("分类与备注") {
                    Picker("分类", selection: Binding(
                        get: { activeCategoryId },
                        set: { categoryId = $0 }
                    )) {
                        ForEach(filteredCategories) { cat in
                            Text(cat.name).tag(cat.id)
                        }
                    }

                    TextField("备注（如：房租、宽带费、月薪）", text: $note)
                        .focused($isInputFocused)
                }
            }
            .navigationTitle(editingRule == nil ? "新增周期账单" : "编辑周期账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .font(.body.weight(.semibold))
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { isInputFocused = false }
                }
            }
            .alert("请输入有效金额", isPresented: $showValidationError) {
                Button("好的", role: .cancel) {}
            } message: {
                Text("金额必须大于 0。")
            }
        }
        .navigationViewStyle(.stack)
    }

    private func save() {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let val = Double(normalized), val > 0 else {
            showValidationError = true
            return
        }
        let rounded = (val * 100).rounded() / 100
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let ratioToSave: Double? = (type == .income) ? contributionRatio : nil

        if var existing = editingRule {
            existing.type = type
            existing.amount = rounded
            existing.categoryId = activeCategoryId
            existing.budgetContributionRatio = ratioToSave
            existing.dayOfMonth = dayOfMonth
            existing.note = trimmedNote
            store.updateRecurringRule(existing)
        } else {
            let newRule = RecurringRule(
                type: type,
                amount: rounded,
                categoryId: activeCategoryId,
                budgetContributionRatio: ratioToSave,
                dayOfMonth: dayOfMonth,
                note: trimmedNote
            )
            store.addRecurringRule(newRule)
        }
        dismiss()
    }
}
