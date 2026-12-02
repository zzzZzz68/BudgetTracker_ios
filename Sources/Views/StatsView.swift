import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var selectedType: TransactionType = .expense
    @State private var inspectedDay: Int? = nil

    private var t: ThemePalette { store.theme }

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

    private var donutSegments: [(id: String, start: CGFloat, end: CGFloat, color: Color)] {
        var cursor: CGFloat = 0
        return breakdown.enumerated().map { idx, item in
            let start = cursor
            let delta = CGFloat(item.ratio)
            cursor += delta
            let color = t.ringPalette[idx % t.ringPalette.count]
            return (id: item.category.id, start: start, end: min(1.0, cursor), color: color)
        }
    }

    var body: some View {
        NavigationView {
            List {
                // 核心收支指标卡
                Section {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("月支出")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                                Text(store.displayAmount(totalSpent))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(t.textPrimary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("月入账")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                                Text(store.displayAmount(totalIncome, showPositiveSign: true))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(t.positive)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .trailing, spacing: 4) {
                                Text("日均支出")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                                Text(store.displayAmount(avgDailyExpense))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(t.textPrimary)
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("本月净结余")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                                Text(store.displayAmount(netBalance, showPositiveSign: netBalance >= 0, showNegativeSign: netBalance < 0))
                                    .font(.subheadline.weight(.medium).monospacedDigit())
                                    .foregroundColor(netBalance >= 0 ? t.positive : t.danger)
                            }
                            Spacer()
                            if effectiveBudget > 0 {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("有效预算构成")
                                        .font(.caption2)
                                        .foregroundColor(t.textMuted)
                                    Text("基础 \(store.displayIntegerAmount(baseBudget)) + 追加 \(store.displayIntegerAmount(incomeAddition))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(t.textSecondary)
                                }
                            }
                        }

                        if let maxItem = maxExpense {
                            Divider()
                            let cat = store.category(for: maxItem.categoryId, fallbackType: .expense)
                            HStack {
                                Text("最大单笔支出")
                                    .font(.caption2)
                                    .foregroundColor(t.textMuted)
                                Spacer()
                                Text("\(cat.name) · \(store.displayAmount(maxItem.amount))")
                                    .font(.caption.weight(.medium).monospacedDigit())
                                    .foregroundColor(t.textSecondary)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(t.card)
                }

                // 分类环形占比图
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("分类占比总览")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(t.textPrimary)
                            Spacer()
                            Picker("统计类型", selection: $selectedType) {
                                ForEach(TransactionType.allCases, id: \.self) { type in
                                    Text(type.title).tag(type)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 120)
                        }

                        if breakdown.isEmpty {
                            Text("本月暂无\(selectedType.title)数据")
                                .font(.caption)
                                .foregroundColor(t.textMuted)
                                .frame(maxWidth: .infinity, minHeight: 80)
                        } else {
                            HStack(spacing: 18) {
                                ZStack {
                                    Circle()
                                        .stroke(t.inputBackground, lineWidth: 9)

                                    ForEach(donutSegments, id: \.id) { seg in
                                        let gap = breakdown.count > 1 ? 0.006 : 0.0
                                        let trimmedEnd = max(seg.start, seg.end - gap)
                                        Circle()
                                            .trim(from: seg.start, to: trimmedEnd)
                                            .stroke(seg.color, style: StrokeStyle(lineWidth: 9, lineCap: .butt))
                                            .rotationEffect(.degrees(-90))
                                    }

                                    VStack(spacing: 2) {
                                        Text("\(selectedType.title)总额")
                                            .font(.caption2)
                                            .foregroundColor(t.textMuted)
                                        Text(store.displayIntegerAmount(selectedType == .expense ? totalSpent : totalIncome))
                                            .font(.caption.weight(.semibold).monospacedDigit())
                                            .foregroundColor(t.textPrimary)
                                    }
                                }
                                .frame(width: 108, height: 108)

                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(Array(breakdown.prefix(4).enumerated()), id: \.element.category.id) { idx, item in
                                        HStack(spacing: 8) {
                                            Circle()
                                                .fill(t.ringPalette[idx % t.ringPalette.count])
                                                .frame(width: 7, height: 7)
                                            Text(item.category.name)
                                                .font(.caption)
                                                .foregroundColor(t.textSecondary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(String(format: "%.0f%%", item.ratio * 100))
                                                .font(.caption.weight(.medium).monospacedDigit())
                                                .foregroundColor(t.textPrimary)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(t.card)
                }

                // 每日支出趋势柱状图
                Section("每日支出趋势") {
                    dailyExpenseChart
                        .padding(.vertical, 6)
                        .listRowBackground(t.card)
                }

                // 分类排行下钻
                Section {
                    if breakdown.isEmpty {
                        Text("本月暂无\(selectedType.title)记录")
                            .foregroundColor(t.textMuted)
                            .padding(.vertical, 12)
                            .listRowBackground(t.card)
                    } else {
                        ForEach(Array(breakdown.enumerated()), id: \.element.category.id) { idx, item in
                            let barColor = t.ringPalette[idx % t.ringPalette.count]
                            NavigationLink {
                                CategoryDetailView(
                                    category: item.category,
                                    selectedMonth: selectedMonth,
                                    type: selectedType
                                )
                            } label: {
                                VStack(spacing: 8) {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.category.iconName)
                                            .font(.caption)
                                            .foregroundColor(t.iconForeground)
                                            .frame(width: 28, height: 28)
                                            .background(t.iconBackground, in: RoundedRectangle(cornerRadius: 8))
                                        Text(item.category.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(t.textPrimary)
                                        Spacer()
                                        Text(store.displayAmount(item.amount))
                                            .font(.subheadline.weight(.medium).monospacedDigit())
                                            .foregroundColor(t.textPrimary)
                                        Text(String(format: "%.1f%%", item.ratio * 100))
                                            .font(.caption2.monospacedDigit())
                                            .foregroundColor(t.textMuted)
                                            .frame(width: 42, alignment: .trailing)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(t.inputBackground)
                                            Capsule()
                                                .fill(barColor)
                                                .frame(width: geo.size.width * min(1.0, max(0.0, item.ratio)))
                                        }
                                    }
                                    .frame(height: 4)
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(t.card)
                        }
                    }
                } header: {
                    Text("\(selectedType.title)分类排行（点击查看明细）")
                        .foregroundColor(t.textMuted)
                }
            }
            .listStyle(.insetGrouped)
            .background(t.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedMonth) { _ in
                inspectedDay = nil
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    PrivacyToggleButton()
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 12) {
                        Button {
                            selectedMonth = DateHelper.shiftMonth(selectedMonth, by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(t.textSecondary)
                        }
                        Text(DateHelper.displayMonth(for: selectedMonth))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(t.textPrimary)
                            .monospacedDigit()
                        Button {
                            selectedMonth = DateHelper.shiftMonth(selectedMonth, by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(t.textSecondary)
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
                        .foregroundColor(t.accent)
                } else {
                    Text("点击柱条查看单日金额")
                        .font(.caption)
                        .foregroundColor(t.textMuted)
                }
                Spacer()
                if avgDailyExpense > 0 {
                    Text("日均 \(store.displayIntegerAmount(avgDailyExpense))")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(t.warning)
                }
            }

            if totalSpent <= 0 {
                Text("本月暂无支出数据")
                    .font(.caption)
                    .foregroundColor(t.textMuted)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                GeometryReader { geo in
                    let chartHeight = geo.size.height
                    ZStack(alignment: .bottomLeading) {
                        if avgDailyExpense > 0 {
                            let avgY = CGFloat(avgDailyExpense / maxVal) * chartHeight
                            Rectangle()
                                .fill(t.warning.opacity(0.45))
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
                                            ? t.positive
                                            : (item.amount == 0 ? t.inputBackground : (isAboveAvg ? t.chartBarPeak : t.chartBar))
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
                .frame(height: 105)

                HStack {
                    Text("1日")
                    Spacer()
                    Text("15日")
                    Spacer()
                    Text("\(dailyTotals.count)日")
                }
                .font(.caption2.monospacedDigit())
                .foregroundColor(t.textMuted)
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

    private var t: ThemePalette { store.theme }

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
                        .foregroundColor(t.iconForeground)
                        .frame(width: 36, height: 36)
                        .background(t.iconBackground, in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(DateHelper.displayMonth(for: selectedMonth)) · \(category.name)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(t.textPrimary)
                        Text("共 \(records.count) 笔")
                            .font(.caption)
                            .foregroundColor(t.textMuted)
                    }
                    Spacer()
                    Text(store.displayAmount(totalAmount, showPositiveSign: type == .income, showNegativeSign: type == .expense))
                        .font(.headline.monospacedDigit())
                        .foregroundColor(type == .income ? t.positive : t.textPrimary)
                }
                .padding(.vertical, 4)
                .listRowBackground(t.card)
            }

            Section("明细列表") {
                if records.isEmpty {
                    Text("暂无记录")
                        .foregroundColor(t.textMuted)
                        .listRowBackground(t.card)
                } else {
                    ForEach(records) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(DateHelper.dayHeader(for: item.date)) \(DateHelper.timeString(for: item.date))")
                                    .font(.caption)
                                    .foregroundColor(t.textMuted)
                                if !item.note.isEmpty {
                                    Text(item.note)
                                        .font(.subheadline)
                                        .foregroundColor(t.textPrimary)
                                } else {
                                    Text("无备注")
                                        .font(.subheadline)
                                        .foregroundColor(t.textMuted)
                                }
                            }
                            Spacer()
                            Text(store.displayAmount(item.amount, showPositiveSign: type == .income, showNegativeSign: type == .expense))
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundColor(type == .income ? t.positive : t.textPrimary)
                        }
                        .listRowBackground(t.card)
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
        .listStyle(.insetGrouped)
        .background(t.canvas.ignoresSafeArea())
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTransaction) { item in
            AddExpenseView(editingRecord: item)
        }
    }
}
