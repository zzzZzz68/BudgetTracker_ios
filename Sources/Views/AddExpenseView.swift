import SwiftUI

struct AddExpenseView: View {
    @EnvironmentObject private var store: BudgetStore
    @Environment(\.dismiss) private var dismiss

    let editingRecord: TransactionRecord?

    @State private var transactionType: TransactionType = .expense
    @State private var amountText: String = ""
    @State private var selectedCategoryId: String = ""
    @State private var contributionRatio: Double = 0.0
    @State private var date: Date = Date()
    @State private var note: String = ""
    @State private var showValidationError = false
    @State private var didApplyDefaultRatio = false

    private enum FocusField {
        case amount
        case note
    }
    @FocusState private var focusedField: FocusField?

    init(editingRecord: TransactionRecord? = nil, defaultDate: Date = Date()) {
        self.editingRecord = editingRecord
        if let record = editingRecord {
            _transactionType = State(initialValue: record.type)
            _amountText = State(initialValue: String(format: "%.2f", record.amount))
            _selectedCategoryId = State(initialValue: record.categoryId)
            _contributionRatio = State(initialValue: record.budgetContributionRatio ?? 0.0)
            _date = State(initialValue: record.date)
            _note = State(initialValue: record.note)
        } else {
            _date = State(initialValue: defaultDate)
        }
    }

    private var t: ThemePalette { store.theme }

    private let categoryRows = [
        GridItem(.fixed(66), spacing: 8),
        GridItem(.fixed(66), spacing: 8)
    ]

    private let presetRatios: [Double] = [0.0, 0.2, 0.5, 1.0]

    private var filteredCategories: [ExpenseCategory] {
        store.categories(for: transactionType)
    }

    private var parsedAmount: Double {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".")
        return max(0, Double(normalized) ?? 0)
    }

    private var noteSuggestions: [NoteHistoryItem] {
        store.suggestedNotes(
            for: transactionType,
            categoryId: activeCategoryId,
            query: note,
            limit: 12
        )
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // 居中大号金额输入区
                    VStack(spacing: 6) {
                        Text(transactionType == .income ? "入账金额" : "支出金额")
                            .font(.caption)
                            .foregroundColor(t.textMuted)

                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Spacer()
                            Text(transactionType == .income ? "+¥" : "¥")
                                .font(.title2.weight(.medium))
                                .foregroundColor(transactionType == .income ? t.positive : t.textSecondary)
                            TextField("0.00", text: $amountText)
                                .font(.system(size: 38, weight: .light, design: .rounded))
                                .foregroundColor(transactionType == .income ? t.positive : t.textPrimary)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .fixedSize()
                                .focused($focusedField, equals: .amount)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            focusedField = .amount
                        }
                    }
                    .padding(.vertical, 14)

                    // 收入按比例计入月额度卡片
                    if transactionType == .income {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("计入本月消费额度")
                                    .font(.caption)
                                    .foregroundColor(t.textSecondary)
                                Spacer()
                                let added = (parsedAmount * contributionRatio * 100).rounded() / 100
                                Text("\(Int((contributionRatio * 100).rounded()))% (+\(String(format: "¥%.2f", added)))")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundColor(t.positive)
                            }

                            HStack(spacing: 8) {
                                ForEach(presetRatios, id: \.self) { preset in
                                    let isSelected = abs(contributionRatio - preset) < 0.01
                                    Button {
                                        contributionRatio = preset
                                    } label: {
                                        Text("\(Int(preset * 100))%")
                                            .font(.caption.weight(.medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 7)
                                            .background(isSelected ? t.accent : t.inputBackground, in: RoundedRectangle(cornerRadius: 8))
                                            .foregroundColor(isSelected ? t.accentText : t.textSecondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Slider(value: $contributionRatio, in: 0...1, step: 0.05)
                                .accentColor(t.positive)
                        }
                        .padding(14)
                        .background(t.card, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(t.cardBorder, lineWidth: 1))
                    }

                    // 两行横向滚动单色线性分类网格（一屏不折叠）
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("分类")
                                .font(.caption)
                                .foregroundColor(t.textMuted)
                            Spacer()
                            if filteredCategories.count > 10 {
                                Text("左右滑动更多")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHGrid(rows: categoryRows, spacing: 10) {
                                ForEach(filteredCategories) { cat in
                                    let isSelected = activeCategoryId == cat.id
                                    Button {
                                        selectedCategoryId = cat.id
                                    } label: {
                                        VStack(spacing: 5) {
                                            Image(systemName: cat.iconName)
                                                .font(.subheadline)
                                                .foregroundColor(isSelected ? t.accentText : t.iconForeground)
                                                .frame(width: 40, height: 40)
                                                .background(
                                                    isSelected ? t.accent : t.iconBackground,
                                                    in: RoundedRectangle(cornerRadius: 12)
                                                )
                                            Text(cat.name)
                                                .font(.caption2)
                                                .foregroundColor(isSelected ? t.textPrimary : t.textMuted)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 58)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .padding(14)
                    .background(t.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(t.cardBorder, lineWidth: 1))

                    // 时间、备注与历史快捷词（同屏直达）
                    VStack(alignment: .leading, spacing: 12) {
                        DatePicker("时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
                            .font(.subheadline)

                        Divider()

                        HStack(spacing: 8) {
                            TextField("添加备注（选填）", text: $note)
                                .font(.subheadline)
                                .focused($focusedField, equals: .note)
                            if !note.isEmpty {
                                Button {
                                    note = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(t.textMuted)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(t.inputBackground, in: RoundedRectangle(cornerRadius: 10))

                        if !noteSuggestions.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(noteSuggestions) { item in
                                        let isCurrent = note == item.text
                                        Button {
                                            note = item.text
                                        } label: {
                                            Text(item.text)
                                                .font(.caption)
                                                .lineLimit(1)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(
                                                    isCurrent ? t.accent : t.inputBackground,
                                                    in: RoundedRectangle(cornerRadius: 8)
                                                )
                                                .foregroundColor(isCurrent ? t.accentText : t.textSecondary)
                                        }
                                        .buttonStyle(.plain)
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                store.deleteNoteHistory(item)
                                            } label: {
                                                Label("删除此历史备注", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(t.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(t.cardBorder, lineWidth: 1))
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(t.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if editingRecord == nil && !didApplyDefaultRatio {
                    contributionRatio = store.settings.defaultIncomeContributionRatio
                    didApplyDefaultRatio = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        focusedField = .amount
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .foregroundColor(t.textSecondary)
                }
                ToolbarItem(placement: .principal) {
                    Picker("账单类型", selection: $transactionType) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.title).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 140)
                    .onChange(of: transactionType) { _ in
                        if !filteredCategories.contains(where: { $0.id == selectedCategoryId }) {
                            selectedCategoryId = filteredCategories.first?.id ?? ""
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundColor(t.positive)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        focusedField = nil
                    }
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

    private var activeCategoryId: String {
        if filteredCategories.contains(where: { $0.id == selectedCategoryId }) {
            return selectedCategoryId
        }
        return filteredCategories.first?.id ?? (transactionType == .income ? "income_other" : "other")
    }

    private func save() {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else {
            showValidationError = true
            return
        }
        let rounded = (value * 100).rounded() / 100
        let ratioToSave: Double? = transactionType == .income ? contributionRatio : nil

        if var existing = editingRecord {
            existing.type = transactionType
            existing.amount = rounded
            existing.categoryId = activeCategoryId
            existing.budgetContributionRatio = ratioToSave
            existing.date = date
            existing.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            store.updateTransaction(existing)
        } else {
            store.addTransaction(
                type: transactionType,
                amount: rounded,
                categoryId: activeCategoryId,
                budgetContributionRatio: ratioToSave,
                date: date,
                note: note
            )
        }
        dismiss()
    }
}
