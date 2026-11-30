import SwiftUI

struct AddExpenseView: View {
    @EnvironmentObject private var store: BudgetStore
    @Environment(\.dismiss) private var dismiss

    let editingRecord: ExpenseRecord?

    @State private var amountText: String = ""
    @State private var selectedCategoryId: String = ""
    @State private var date: Date = Date()
    @State private var note: String = ""
    @State private var showValidationError = false

    init(editingRecord: ExpenseRecord? = nil, defaultDate: Date = Date()) {
        self.editingRecord = editingRecord
        if let record = editingRecord {
            _amountText = State(initialValue: String(format: "%.2f", record.amount))
            _selectedCategoryId = State(initialValue: record.categoryId)
            _date = State(initialValue: record.date)
            _note = State(initialValue: record.note)
        } else {
            _date = State(initialValue: defaultDate)
        }
    }

    private let columns = [
        GridItem(.adaptive(minimum: 72), spacing: 12)
    ]

    var body: some View {
        NavigationView {
            Form {
                Section("金额") {
                    HStack {
                        Text("¥")
                            .font(.title.bold())
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .keyboardType(.decimalPad)
                    }
                    .padding(.vertical, 4)
                }

                Section("分类") {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.categories) { cat in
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
                    DatePicker("消费时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField("备注（选填，如：午饭、地铁）", text: $note)
                }
            }
            .navigationTitle(editingRecord == nil ? "记一笔" : "编辑账单")
            .navigationBarTitleDisplayMode(.inline)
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
        if !selectedCategoryId.isEmpty {
            return selectedCategoryId
        }
        return store.categories.first?.id ?? "other"
    }

    private func save() {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else {
            showValidationError = true
            return
        }
        let rounded = (value * 100).rounded() / 100

        if var existing = editingRecord {
            existing.amount = rounded
            existing.categoryId = activeCategoryId
            existing.date = date
            existing.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            store.updateExpense(existing)
        } else {
            store.addExpense(
                amount: rounded,
                categoryId: activeCategoryId,
                date: date,
                note: note
            )
        }
        dismiss()
    }
}
