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

    private let columns = [
        GridItem(.adaptive(minimum: 72), spacing: 12)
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
            Form {
                Section {
                    Picker("账单类型", selection: $transactionType) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text(type.title).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: transactionType) { _ in
                        if !filteredCategories.contains(where: { $0.id == selectedCategoryId }) {
                            selectedCategoryId = filteredCategories.first?.id ?? ""
                        }
                    }
                }

                Section("金额") {
                    HStack {
                        Text("¥")
                            .font(.title.bold())
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .amount)
                    }
                    .padding(.vertical, 4)
                }

                if transactionType == .income {
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("计入月额度比例")
                                Spacer()
                                Text("\(Int((contributionRatio * 100).rounded()))%")
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(.accentColor)
                            }

                            Slider(value: $contributionRatio, in: 0...1, step: 0.05)

                            HStack(spacing: 8) {
                                ForEach(presetRatios, id: \.self) { preset in
                                    let isSelected = abs(contributionRatio - preset) < 0.01
                                    Button {
                                        contributionRatio = preset
                                    } label: {
                                        Text("\(Int(preset * 100))%")
                                            .font(.caption.weight(.medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                                            .foregroundStyle(isSelected ? .white : .primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if parsedAmount > 0 {
                                let added = (parsedAmount * contributionRatio * 100).rounded() / 100
                                Text(String(format: "将为本月额度增加 ¥%.2f（其余 ¥%.2f 不计入可花额度）", added, max(0, parsedAmount - added)))
                                    .font(.caption)
                                    .foregroundColor(added > 0 ? .green : .secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("月额度追加设置")
                    }
                }

                Section("分类") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredCategories) { cat in
                            let isSelected = activeCategoryId == cat.id
                            Button {
                                selectedCategoryId = cat.id
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: cat.iconName)
                                        .font(.title3)
                                        .foregroundStyle(isSelected ? .white : Color(hex: cat.colorHex))
                                        .frame(width: 44, height: 44)
                                        .background(
                                            isSelected ? Color(hex: cat.colorHex) : Color(hex: cat.colorHex).opacity(0.15),
                                            in: Circle()
                                        )
                                    Text(cat.name)
                                        .font(.caption)
                                        .foregroundStyle(isSelected ? .primary : .secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("时间与备注") {
                    DatePicker("时间", selection: $date, displayedComponents: [.date, .hourAndMinute])

                    HStack {
                        TextField("备注（选填）", text: $note)
                            .focused($focusedField, equals: .note)
                        if !note.isEmpty {
                            Button {
                                note = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !noteSuggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(noteSuggestions) { item in
                                    Button {
                                        note = item.text
                                    } label: {
                                        Text(item.text)
                                            .font(.caption)
                                            .lineLimit(1)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(
                                                note == item.text ? Color.accentColor : Color.secondary.opacity(0.14),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(note == item.text ? .white : .primary)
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
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle(editingRecord == nil ? "记一笔" : "编辑账单")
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
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .font(.body.weight(.semibold))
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
