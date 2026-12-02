import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: BudgetStore
    @Environment(\.scenePhase) private var scenePhase
    @Binding var selectedMonth: Date

    @State private var showingAddSheet = false
    @State private var editingTransaction: TransactionRecord?
    @State private var selectedTypeFilter: TransactionType? = nil
    @State private var selectedCategoryFilter: String? = nil
    @State private var showSearchBar = false
    @State private var searchText = ""
    @State private var currentDate = Date()
    @State private var recentlyDeleted: TransactionRecord?
    @State private var undoToken = UUID()

    private var t: ThemePalette { store.theme }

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

    private func heroProgressColor(for ratio: Double) -> Color {
        if ratio >= 1.0 { return t.danger }
        if ratio >= store.settings.warningRatio { return t.warning }
        return t.heroFill
    }

    private var visibleCategories: [ExpenseCategory] {
        if let selectedTypeFilter {
            return store.categories(for: selectedTypeFilter)
        }
        return store.categories
    }

    private var monthCount: Int {
        store.transactions(
            in: selectedMonth,
            typeFilter: selectedTypeFilter,
            categoryId: selectedCategoryFilter,
            searchText: searchText
        ).count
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
            List {
                if store.lastAutoAppliedCount > 0 {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "repeat")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(t.positive)
                            Text("已自动生成 \(store.lastAutoAppliedCount) 笔本月周期账单")
                                .font(.caption.weight(.medium))
                                .foregroundColor(t.textPrimary)
                            Spacer()
                            Button("关闭") {
                                store.lastAutoAppliedCount = 0
                            }
                            .font(.caption)
                            .foregroundColor(t.textSecondary)
                        }
                        .listRowBackground(t.card)
                    }
                }

                if showSearchBar {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundColor(t.textMuted)
                            TextField("搜索备注或分类", text: $searchText)
                                .font(.subheadline)
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(t.textMuted)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .listRowBackground(t.card)
                    }
                }

                Section {
                    VStack(spacing: 14) {
                        heroBudgetCard
                        minimalFilterBar
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                if groupedDays.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "tray")
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(t.textMuted)
                            Text("本月暂无账单记录")
                                .font(.subheadline)
                                .foregroundColor(t.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                        .listRowBackground(t.card)
                    }
                } else {
                    ForEach(groupedDays, id: \.day) { group in
                        Section {
                            ForEach(group.items) { item in
                                transactionRow(item)
                                    .listRowBackground(t.card)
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
                                            .foregroundColor(t.positive)
                                    }
                                    if group.expenseTotal > 0 {
                                        Text(store.displayAmount(group.expenseTotal, showNegativeSign: true))
                                    }
                                }
                                .font(.caption.weight(.medium).monospacedDigit())
                            }
                            .font(.caption)
                            .foregroundColor(t.textMuted)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .background(t.canvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    PrivacyToggleButton()
                }
                ToolbarItem(placement: .principal) {
                    monthSelector
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showSearchBar.toggle()
                            if !showSearchBar {
                                searchText = ""
                            }
                        }
                    } label: {
                        Image(systemName: showSearchBar ? "xmark" : "magnifyingglass")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(t.textSecondary)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(alignment: .center) {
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
                            .font(.caption.weight(.semibold))
                            .foregroundColor(t.heroFill)
                        }
                        .foregroundColor(t.heroText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(t.heroBackground, in: Capsule())
                        .shadow(color: .black.opacity(0.16), radius: 8, x: 0, y: 4)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    Spacer()

                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.title3.weight(.medium))
                            .foregroundColor(t.accentText)
                            .frame(width: 52, height: 52)
                            .background(t.accent, in: Circle())
                            .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 5)
                    }
                    .accessibilityLabel("记一笔")
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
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

    private var heroBudgetCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if effectiveBudgetLimit <= 0 {
                HStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundColor(t.heroFill)
                    Text("尚未设置本月预算，请前往「设置」配置每月花费上限。")
                        .font(.subheadline)
                        .foregroundColor(t.heroSubtext)
                }
            } else {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(remainingMonth >= 0 ? "本月剩余可用额度" : "本月已超支")
                            .font(.caption)
                            .foregroundColor(t.heroSubtext)
                        Text(store.displayAmount(remainingMonth))
                            .font(.system(size: 32, weight: .light, design: .rounded))
                            .foregroundColor(remainingMonth >= 0 ? t.heroText : t.danger)
                            .monospacedDigit()
                    }

                    Spacer()

                    if incomeAddition > 0 {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("入账追加")
                                .font(.caption2)
                                .foregroundColor(t.heroSubtext)
                            Text(store.displayAmount(incomeAddition, showPositiveSign: true))
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundColor(t.heroFill)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    thinProgressBar(
                        ratio: monthUsageRatio,
                        trackColor: t.heroTrack,
                        fillColor: heroProgressColor(for: monthUsageRatio),
                        height: 4
                    )

                    HStack {
                        Text("已支 \(store.displayAmount(totalSpent))")
                        Spacer()
                        Text("预算 \(store.displayAmount(effectiveBudgetLimit)) · \(Int((monthUsageRatio * 100).rounded()))%")
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(t.heroSubtext)
                }

                if DateHelper.isSameMonth(selectedMonth, currentDate) {
                    Rectangle()
                        .fill(t.heroTrack)
                        .frame(height: 1)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("今日可用 \(store.displayAmount(max(0, todayLimit)))")
                                .foregroundColor(t.heroSubtext)
                            Spacer()
                            if todayRemaining >= 0 {
                                Text("余 \(store.displayAmount(todayRemaining)) · \(Int((todayUsageRatio * 100).rounded()))%")
                                    .foregroundColor(t.heroText)
                            } else {
                                Text("超支 \(store.displayAmount(todayRemaining))")
                                    .foregroundColor(t.danger)
                            }
                        }
                        .font(.caption2.weight(.medium).monospacedDigit())

                        thinProgressBar(
                            ratio: todayUsageRatio,
                            trackColor: t.heroTrack,
                            fillColor: heroProgressColor(for: todayUsageRatio),
                            height: 4
                        )
                    }
                }
            }
        }
        .padding(18)
        .background(t.heroBackground, in: RoundedRectangle(cornerRadius: 22))
    }

    private func thinProgressBar(ratio: Double, trackColor: Color, fillColor: Color, height: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)
                Capsule()
                    .fill(fillColor)
                    .frame(width: geo.size.width * min(1.0, max(0.0, ratio)))
            }
        }
        .frame(height: height)
    }

    private var minimalFilterBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                underlineTab(title: "全部", isSelected: selectedTypeFilter == nil) {
                    selectedTypeFilter = nil
                    selectedCategoryFilter = nil
                }
                underlineTab(title: "支出", isSelected: selectedTypeFilter == .expense) {
                    selectedTypeFilter = (selectedTypeFilter == .expense) ? nil : .expense
                    selectedCategoryFilter = nil
                }
                underlineTab(title: "收入", isSelected: selectedTypeFilter == .income) {
                    selectedTypeFilter = (selectedTypeFilter == .income) ? nil : .income
                    selectedCategoryFilter = nil
                }

                Spacer()

                Text("本月 \(monthCount) 笔")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(t.textMuted)
            }
            .padding(.horizontal, 4)

            if selectedTypeFilter != nil || selectedCategoryFilter != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(visibleCategories) { cat in
                            let isSelected = selectedCategoryFilter == cat.id
                            Button {
                                selectedCategoryFilter = isSelected ? nil : cat.id
                            } label: {
                                Text(cat.name)
                                    .font(.caption2.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(isSelected ? t.accent : t.card, in: Capsule())
                                    .foregroundColor(isSelected ? t.accentText : t.textSecondary)
                                    .overlay(
                                        Capsule().stroke(t.cardBorder, lineWidth: isSelected ? 0 : 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }

    private func underlineTab(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? t.textPrimary : t.textMuted)
                Rectangle()
                    .fill(isSelected ? t.textPrimary : Color.clear)
                    .frame(height: 1.5)
            }
        }
        .buttonStyle(.plain)
    }

    private func transactionRow(_ item: TransactionRecord) -> some View {
        let cat = store.category(for: item.categoryId, fallbackType: item.type)
        let timeStr = DateHelper.timeString(for: item.date)
        return HStack(spacing: 12) {
            Image(systemName: cat.iconName)
                .font(.subheadline)
                .foregroundColor(t.iconForeground)
                .frame(width: 36, height: 36)
                .background(t.iconBackground, in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.note.isEmpty ? cat.name : item.note)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(t.textPrimary)
                        .lineLimit(1)

                    if item.type == .income, let ratio = item.budgetContributionRatio, ratio > 0 {
                        Text("+\(Int((ratio * 100).rounded()))%额度")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(t.positive)
                    }
                }

                Text("\(cat.name) · \(timeStr)")
                    .font(.caption2)
                    .foregroundColor(t.textMuted)
            }

            Spacer()

            if item.type == .income {
                Text(store.displayAmount(item.amount, showPositiveSign: true))
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundColor(t.positive)
            } else {
                Text(store.displayAmount(item.amount, showNegativeSign: true))
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundColor(t.textPrimary)
            }
        }
        .padding(.vertical, 2)
    }
}
