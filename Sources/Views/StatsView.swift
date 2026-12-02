import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var selectedType: TransactionType = .expense
    @State private var inspectedDay: Int? = nil

    private var breakdown: [(category: ExpenseCategory, amount: Double, ratio: Double)] {
        store.categoryBreakdown(in: selectedMonth, type: selectedType)
    }

    private var totalSpent: Double {
        store.totalSpent(in: selectedMonth)
    }

    private var totalIncome: Double {
        store.totalIncome(in: selectedMonth)
    }

    private var netBalance: Double {
        totalIncome - totalSpent
    }

    private var baseBudget: Double {
        store.baseBudgetLimit(for: selectedMonth)
    }

    private var incomeAddition: Double {
        store.incomeBudgetAddition(for: selectedMonth)
    }

    private var effectiveBudget: Double {
        store.budgetLimit(for: selectedMonth)
    }

    private var avgDailyExpense: Double {
        store.averageDailyExpense(in: selectedMonth)
    }

    private var maxExpense: TransactionRecord? {
        store.maxSingleExpense(in: selectedMonth)
    }

    private var dailyTotals: [(day: Int, amount: Double)] {
        store.dailyExpenseTotals(in: selectedMonth)
    }

    var body: some View {
        NavigationView {
            List {
                Section {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("本月总支出")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(store.displayAmount(totalSpent))
                                    .font(.title2.bold().monospacedDigit())
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("本月总入账")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(store.displayAmount(totalIncome, showPositiveSign: true))
                                    .font(.title2.bold().monospacedDigit())
                                    .foregroundColor(.green)
                            }
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("本月净结余")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(store.displayAmount(netBalance, showPositiveSign: netBalance >= 0, showNegativeSign: netBalance < 0))
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(netBalance >= 0 ? .green : .red)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("日均支出")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(store.displayAmount(avgDailyExpense))
                                    .font(.headline.monospacedDigit())
                            }
                        }

                        if effectiveBudget > 0 || maxExpense != nil {
                            Divider()

                            HStack {
                                if effectiveBudget > 0 {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("有效预算构成")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("基础 \(store.displayIntegerAmount(baseBudget)) + 追加 \(store.displayIntegerAmount(incomeAddition))")
                                            .font(.caption.weight(.medium).monospacedDigit())
                                    }
                                }
                                Spacer()
                                if let maxItem = maxExpense {
                                    let cat = store.category(for: maxItem.categoryId, fallbackType: .expense)
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("最大单笔")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("\(cat.name) \(store.displayAmount(maxItem.amount))")
                                            .font(.caption.weight(.medium).monospacedDigit())
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("每日支出趋势") {
                    dailyExpenseChart
                        .padding(.vertical, 6)
                }

                Section {
                    Picker("统计类型", selection: $selectedType) {
                        ForEach(TransactionType.allCases, id: \.self) { type in
                            Text("\(type.title)排行").tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }

                Section {
                    if breakdown.isEmpty {
                        Text("本月暂无\(selectedType.title)记录")
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    } else {
                        ForEach(breakdown, id: \.category.id) { item in
                            NavigationLink {
                                CategoryDetailView(
                                    category: item.category,
                                    selectedMonth: selectedMonth,
                                    type: selectedType
                                )
                            } label: {
                                VStack(spacing: 8) {
                                    HStack {
                                        Image(systemName: item.category.iconName)
                                            .foregroundStyle(Color(hex: item.category.colorHex))
                                        Text(item.category.name)
                                            .font(.body.weight(.medium))
                                        Spacer()
                                        Text(store.displayAmount(item.amount))
                                            .font(.body.weight(.semibold).monospacedDigit())
                                        Text(String(format: "(%.1f%%)", item.ratio * 100))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(Color.secondary.opacity(0.15))
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(Color(hex: item.category.colorHex))
                                                .frame(width: geo.size.width * min(1.0, max(0.0, item.ratio)))
                                        }
                                    }
                                    .frame(height: 8)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                } header: {
                    Text("\(selectedType.title)分类排行（点击看明细）")
                }
            }
            .navigationTitle("统计")
            .onChange(of: selectedMonth) { _ in
                inspectedDay = nil
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    PrivacyToggleButton()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 8) {
                        Button {
                            selectedMonth = DateHelper.shiftMonth(selectedMonth, by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        Text(DateHelper.displayMonth(for: selectedMonth))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                        Button {
                            selectedMonth = DateHelper.shiftMonth(selectedMonth, by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private var dailyExpenseChart: some View {
        let maxVal = max(dailyTotals.map { $0.amount }.max() ?? 0, avgDailyExpense, 1)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let day = inspectedDay,
                   let match = dailyTotals.first(where: { $0.day == day }) {
                    Text("\(day)日支出：\(store.displayAmount(match.amount))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundColor(.accentColor)
                } else {
                    Text("点击柱条查看单日金额")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if avgDailyExpense > 0 {
                    Text("日均 \(store.displayIntegerAmount(avgDailyExpense))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.orange)
                }
            }

            if totalSpent <= 0 {
                Text("本月暂无支出数据")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                GeometryReader { geo in
                    let chartHeight = geo.size.height
                    ZStack(alignment: .bottomLeading) {
                        if avgDailyExpense > 0 {
                            let avgY = CGFloat(avgDailyExpense / maxVal) * chartHeight
                            Rectangle()
                                .fill(Color.orange.opacity(0.45))
                                .frame(height: 1)
                                .offset(y: -avgY)
                        }

                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(dailyTotals, id: \.day) { item in
                                let ratio = item.amount / maxVal
                                let barHeight = max(item.amount > 0 ? 4 : 2, CGFloat(ratio) * chartHeight)
                                let isSelected = inspectedDay == item.day
                                let isAboveAvg = item.amount > avgDailyExpense && avgDailyExpense > 0

                                VStack {
                                    Spacer(minLength: 0)
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(
                                            isSelected
                                            ? Color.accentColor
                                            : (item.amount == 0 ? Color.secondary.opacity(0.15) : (isAboveAvg ? Color.orange : Color.accentColor.opacity(0.7)))
                                        )
                                        .frame(height: barHeight)
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    inspectedDay = (inspectedDay == item.day) ? nil : item.day
                                }
                            }
                        }
                    }
                }
                .frame(height: 110)

                HStack {
                    Text("1日")
                    Spacer()
                    Text("15日")
                    Spacer()
                    Text("\(dailyTotals.count)日")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
    }
}

private struct CategoryDetailView: View {
    @EnvironmentObject private var store: BudgetStore
    let category: ExpenseCategory
    let selectedMonth: Date
    let type: TransactionType

    @State private var editingTransaction: TransactionRecord?

    private var records: [TransactionRecord] {
        store.transactions(in: selectedMonth, typeFilter: type, categoryId: category.id)
    }

    private var totalAmount: Double {
        records.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: category.iconName)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color(hex: category.colorHex), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(DateHelper.displayMonth(for: selectedMonth)) · \(category.name)")
                            .font(.subheadline.weight(.semibold))
                        Text("共 \(records.count) 笔")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(store.displayAmount(totalAmount, showPositiveSign: type == .income, showNegativeSign: type == .expense))
                        .font(.headline.monospacedDigit())
                        .foregroundColor(type == .income ? .green : .primary)
                }
                .padding(.vertical, 4)
            }

            Section("明细列表") {
                if records.isEmpty {
                    Text("暂无记录")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(records) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(DateHelper.dayHeader(for: item.date)) \(DateHelper.timeString(for: item.date))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if !item.note.isEmpty {
                                    Text(item.note)
                                        .font(.body)
                                } else {
                                    Text("无备注")
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(store.displayAmount(item.amount, showPositiveSign: type == .income, showNegativeSign: type == .expense))
                                .font(.body.weight(.semibold).monospacedDigit())
                                .foregroundColor(type == .income ? .green : .primary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            editingTransaction = item
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                store.deleteTransaction(item)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTransaction) { item in
            AddExpenseView(editingRecord: item)
        }
    }
}
