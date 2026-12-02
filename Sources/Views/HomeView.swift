import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: BudgetStore
    @Environment(\.scenePhase) private var scenePhase
    @Binding var selectedMonth: Date

    @State private var showingAddSheet = false
    @State private var editingTransaction: TransactionRecord?
    @State private var selectedTypeFilter: TransactionType? = nil
    @State private var selectedCategoryFilter: String? = nil
    @State private var searchText = ""
    @State private var currentDate = Date()
    @State private var recentlyDeleted: TransactionRecord?
    @State private var undoToken = UUID()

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
        store.todayBudgetLimit(for: selectedMonth, referenceDate: currentDate)
    }

    private var todaySpent: Double {
        store.spentToday(on: currentDate)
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
            ZStack(alignment: .bottom) {
                List {
                    if store.lastAutoAppliedCount > 0 {
                        Section {
                            HStack {
                                Image(systemName: "repeat.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                                Text("已自动生成 \(store.lastAutoAppliedCount) 笔本月周期账单")
                                    .font(.caption.weight(.medium))
                                Spacer()
                                Button("知道了") {
                                    store.lastAutoAppliedCount = 0
                                }
                                .font(.caption)
                            }
                            .padding(.vertical, 2)
                        }
                    }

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
                                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                            Button(role: .destructive) {
                                                deleteWithUndo(item)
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
                                            Text(store.displayAmount(group.incomeTotal, showPositiveSign: true))
                                                .foregroundColor(.green)
                                        }
                                        if group.expenseTotal > 0 {
                                            Text(store.displayAmount(group.expenseTotal, showNegativeSign: true))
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
                        Color.clear.frame(height: 76)
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, prompt: "搜索备注或分类")
                .navigationTitle("轻记账")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        PrivacyToggleButton()
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        monthSelector
                    }
                }

                HStack {
                    if let deleted = recentlyDeleted {
                        HStack(spacing: 12) {
                            Text("已删除「\(store.category(for: deleted.categoryId, fallbackType: deleted.type).name)」")
                                .font(.caption)
                                .lineLimit(1)
                            Button("撤销") {
                                withAnimation {
                                    store.restoreTransaction(deleted)
                                    recentlyDeleted = nil
                                }
                            }
                            .font(.caption.weight(.bold))
                            .foregroundColor(.yellow)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.85), in: Capsule())
                        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 3)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    Spacer()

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
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .sheet(isPresented: $showingAddSheet) {
                AddExpenseView(defaultDate: DateHelper.isSameMonth(selectedMonth, currentDate) ? Date() : selectedMonth)
            }
            .sheet(item: $editingTransaction) { item in
                AddExpenseView(editingRecord: item)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active {
                    refreshForTimeChange()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                refreshForTimeChange()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func refreshForTimeChange() {
        currentDate = Date()
        let added = store.applyDueRecurringRules(now: currentDate)
        if added > 0 {
            store.lastAutoAppliedCount += added
        }
    }

    private func deleteWithUndo(_ item: TransactionRecord) {
        let token = UUID()
        undoToken = token
        withAnimation {
            store.deleteTransaction(item)
            recentlyDeleted = item
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            if undoToken == token {
                withAnimation {
                    recentlyDeleted = nil
                }
            }
        }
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
                let monthColor = colorForRatio(monthUsageRatio, hasBudget: true)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(remainingMonth >= 0 ? "本月剩余可用" : "本月已超支")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(store.displayAmount(remainingMonth))
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundStyle(remainingMonth >= 0 ? Color.primary : Color.red)
                        }

                        Spacer()

                        if incomeAddition > 0 {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("含入账追加")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(store.displayAmount(incomeAddition, showPositiveSign: true))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(.green)
                            }
                        }
                    }

                    progressBar(ratio: monthUsageRatio, color: monthColor, height: 10)

                    HStack {
                        Text("月已花 \(store.displayAmount(totalSpent))")
                        Spacer()
                        Text("有效预算 \(store.displayAmount(effectiveBudgetLimit)) (\(Int((monthUsageRatio * 100).rounded()))%)")
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }

                if DateHelper.isSameMonth(selectedMonth, currentDate) {
                    Divider()

                    let dayColor = colorForRatio(todayUsageRatio, hasBudget: true)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("今日进度")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if todayRemaining >= 0 {
                                Text("今日剩余 \(store.displayAmount(todayRemaining))")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(dayColor)
                            } else {
                                Text("今日已超支 \(store.displayAmount(todayRemaining))")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundColor(.red)
                            }
                        }

                        progressBar(ratio: todayUsageRatio, color: dayColor, height: 8)

                        HStack {
                            Text("今日已花 \(store.displayAmount(todaySpent))")
                            Spacer()
                            if todayLimit > 0 {
                                Text("今日可用 \(store.displayAmount(todayLimit)) (\(Int((todayUsageRatio * 100).rounded()))%)")
                            } else {
                                Text("今日可用 \(store.displayAmount(0))")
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
        let timeStr = DateHelper.timeString(for: item.date)
        return HStack(spacing: 12) {
            Image(systemName: cat.iconName)
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color(hex: cat.colorHex), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(cat.name)
                    .font(.body.weight(.medium))

                let subtitle = buildSubtitle(for: item, timeStr: timeStr)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if item.type == .income {
                Text(store.displayAmount(item.amount, showPositiveSign: true))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundColor(.green)
            } else {
                Text(store.displayAmount(item.amount, showNegativeSign: true))
                    .font(.body.weight(.semibold).monospacedDigit())
            }
        }
        .padding(.vertical, 2)
    }

    private func buildSubtitle(for item: TransactionRecord, timeStr: String) -> String {
        var parts = [timeStr]
        if !item.note.isEmpty {
            parts.append(item.note)
        }
        if item.type == .income, let ratio = item.budgetContributionRatio, ratio > 0 {
            let addedText = store.displayAmount(item.addedBudgetAmount, showPositiveSign: true)
            parts.append("\(Int((ratio * 100).rounded()))% 计入额度 (\(addedText))")
        }
        return parts.joined(separator: " · ")
    }
}
