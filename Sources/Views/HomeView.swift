import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var showingAddSheet = false
    @State private var editingTransaction: TransactionRecord?
    @State private var selectedTypeFilter: TransactionType? = nil
    @State private var selectedCategoryFilter: String? = nil
    @State private var searchText = ""

    private var effectiveBudgetLimit: Double {
        store.budgetLimit(for: selectedMonth)
    }

    private var incomeAddition: Double {
        store.incomeBudgetAddition(for: selectedMonth)
    }

    private var totalSpent: Double {
        store.totalSpent(in: selectedMonth)
    }

    private var remainingMonth: Double {
        effectiveBudgetLimit - totalSpent
    }

    private var monthUsageRatio: Double {
        guard effectiveBudgetLimit > 0 else { return 0 }
        return totalSpent / effectiveBudgetLimit
    }

    private var todayLimit: Double {
        store.todayBudgetLimit(for: selectedMonth)
    }

    private var todaySpent: Double {
        store.spentToday()
    }

    private var todayRemaining: Double {
        todayLimit - todaySpent
    }

    private var todayUsageRatio: Double {
        if todayLimit <= 0 {
            return todaySpent > 0 ? 1.0 : 0.0
        }
        return todaySpent / todayLimit
    }

    private func colorForRatio(_ ratio: Double, hasBudget: Bool) -> Color {
        if !hasBudget { return .gray }
        if ratio >= 1.0 { return .red }
        if ratio >= store.settings.warningRatio { return .orange }
        return .green
    }

    private var visibleCategories: [ExpenseCategory] {
        if let selectedTypeFilter {
            return store.categories(for: selectedTypeFilter)
        }
        return store.categories
    }

    private var groupedDays: [(day: Date, items: [TransactionRecord], expenseTotal: Double, incomeTotal: Double)] {
        store.groupedByDay(
            in: selectedMonth,
            typeFilter: selectedTypeFilter,
            categoryId: selectedCategoryFilter,
            searchText: searchText
        )
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                List {
                    Section {
                        budgetSummaryCard
                            .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                            .listRowBackground(Color.clear)
                    }

                    Section {
                        filterBar
                            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                            .listRowBackground(Color.clear)
                    }

                    if groupedDays.isEmpty {
                        Section {
                            VStack(spacing: 10) {
                                Image(systemName: "tray")
                                    .font(.system(size: 36))
                                    .foregroundStyle(.secondary)
                                Text("本月暂无符合条件的账单")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 36)
                        }
                    } else {
                        ForEach(groupedDays, id: \.day) { group in
                            Section {
                                ForEach(group.items) { item in
                                    transactionRow(item)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            editingTransaction = item
                                        }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                store.deleteTransaction(item)
                                            } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            } header: {
                                HStack {
                                    Text(DateHelper.dayHeader(for: group.day))
                                    Spacer()
                                    HStack(spacing: 8) {
                                        if group.incomeTotal > 0 {
                                            Text(String(format: "+¥%.2f", group.incomeTotal))
                                                .foregroundColor(.green)
                                        }
                                        if group.expenseTotal > 0 {
                                            Text(String(format: "-¥%.2f", group.expenseTotal))
                                        }
                                    }
                                    .font(.caption.weight(.medium))
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section {
                        Color.clear.frame(height: 64)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, prompt: "搜索备注或分类")
                .navigationTitle("轻记账")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        monthSelector
                    }
                }

                Button {
                    showingAddSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.headline)
                        Text("记一笔")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 13)
                    .background(Color.accentColor, in: Capsule())
                    .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 16)
            }
            .sheet(isPresented: $showingAddSheet) {
                AddExpenseView(defaultDate: DateHelper.isSameMonth(selectedMonth, Date()) ? Date() : selectedMonth)
            }
            .sheet(item: $editingTransaction) { item in
                AddExpenseView(editingRecord: item)
            }
        }
        .navigationViewStyle(.stack)
    }

    private var monthSelector: some View {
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

    private var budgetSummaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            if effectiveBudgetLimit <= 0 {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("尚未设置本月预算，请前往「设置」页面配置每月花费上限。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                // 月进度模块
                let monthColor = colorForRatio(monthUsageRatio, hasBudget: true)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(remainingMonth >= 0 ? "本月剩余可用" : "本月已超支")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "¥%.2f", abs(remainingMonth)))
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(remainingMonth >= 0 ? Color.primary : Color.red)
                        }

                        Spacer()

                        if incomeAddition > 0 {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("含入账追加")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(String(format: "+¥%.2f", incomeAddition))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(.green)
                            }
                        }
                    }

                    progressBar(ratio: monthUsageRatio, color: monthColor, height: 10)

                    HStack {
                        Text(String(format: "月已花 ¥%.2f", totalSpent))
                        Spacer()
                        Text(String(format: "有效预算 ¥%.2f (%.0f%%)", effectiveBudgetLimit, monthUsageRatio * 100))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }

                // 日进度模块（仅当前自然月展示）
                if DateHelper.isSameMonth(selectedMonth, Date()) {
                    Divider()

                    let dayColor = colorForRatio(todayUsageRatio, hasBudget: true)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("今日进度")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if todayRemaining >= 0 {
                                Text(String(format: "今日剩余 ¥%.2f", todayRemaining))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(dayColor)
                            } else {
                                Text(String(format: "今日已超支 ¥%.2f", abs(todayRemaining)))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(.red)
                            }
                        }

                        progressBar(ratio: todayUsageRatio, color: dayColor, height: 8)

                        HStack {
                            Text(String(format: "今日已花 ¥%.2f", todaySpent))
                            Spacer()
                            if todayLimit > 0 {
                                Text(String(format: "今日可用 ¥%.2f (%.0f%%)", todayLimit, todayUsageRatio * 100))
                            } else {
                                Text("今日可用 ¥0.00")
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func progressBar(ratio: Double, color: Color, height: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(Color.secondary.opacity(0.18))
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(color)
                    .frame(width: geo.size.width * min(1.0, max(0.0, ratio)))
            }
        }
        .frame(height: height)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "全部", isSelected: selectedTypeFilter == nil && selectedCategoryFilter == nil) {
                    selectedTypeFilter = nil
                    selectedCategoryFilter = nil
                }
                filterChip(title: "仅支出", isSelected: selectedTypeFilter == .expense && selectedCategoryFilter == nil) {
                    selectedTypeFilter = (selectedTypeFilter == .expense) ? nil : .expense
                    selectedCategoryFilter = nil
                }
                filterChip(title: "仅收入", isSelected: selectedTypeFilter == .income && selectedCategoryFilter == nil) {
                    selectedTypeFilter = (selectedTypeFilter == .income) ? nil : .income
                    selectedCategoryFilter = nil
                }

                Divider()
                    .frame(height: 16)

                ForEach(visibleCategories) { cat in
                    filterChip(title: cat.name, isSelected: selectedCategoryFilter == cat.id) {
                        selectedCategoryFilter = (selectedCategoryFilter == cat.id) ? nil : cat.id
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground), in: Capsule())
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func transactionRow(_ item: TransactionRecord) -> some View {
        let cat = store.category(for: item.categoryId, fallbackType: item.type)
        return HStack(spacing: 12) {
            Image(systemName: cat.iconName)
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color(hex: cat.colorHex), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(cat.name)
                    .font(.body.weight(.medium))

                if item.type == .income, let ratio = item.budgetContributionRatio, ratio > 0 {
                    let ratioText = "\(Int((ratio * 100).rounded()))% 计入额度 (+\(String(format: "¥%.2f", item.addedBudgetAmount)))"
                    let subtext = item.note.isEmpty ? ratioText : "\(item.note) · \(ratioText)"
                    Text(subtext)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if !item.note.isEmpty {
                    Text(item.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if item.type == .income {
                Text(String(format: "+¥%.2f", item.amount))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundColor(.green)
            } else {
                Text(String(format: "-¥%.2f", item.amount))
                    .font(.body.weight(.semibold).monospacedDigit())
            }
        }
        .padding(.vertical, 2)
    }
}
