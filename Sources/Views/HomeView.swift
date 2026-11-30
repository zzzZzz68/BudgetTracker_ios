import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    @State private var showingAddSheet = false
    @State private var editingExpense: ExpenseRecord?
    @State private var selectedCategoryFilter: String? = nil
    @State private var searchText = ""

    private var budgetLimit: Double {
        store.budgetLimit(for: selectedMonth)
    }

    private var totalSpent: Double {
        store.totalSpent(in: selectedMonth)
    }

    private var remaining: Double {
        budgetLimit - totalSpent
    }

    private var usageRatio: Double {
        guard budgetLimit > 0 else { return 0 }
        return totalSpent / budgetLimit
    }

    private var progressColor: Color {
        if budgetLimit <= 0 { return .gray }
        if usageRatio >= 1.0 { return .red }
        if usageRatio >= store.settings.warningRatio { return .orange }
        return .green
    }

    private var dailyAllowanceText: String? {
        guard DateHelper.isSameMonth(selectedMonth, Date()), budgetLimit > 0 else { return nil }
        let daysLeft = DateHelper.remainingDaysInMonth(containing: Date())
        let perDay = max(0, remaining) / Double(daysLeft)
        return String(format: "¥%.2f", perDay)
    }

    private var groupedDays: [(day: Date, items: [ExpenseRecord], total: Double)] {
        store.groupedByDay(in: selectedMonth, categoryId: selectedCategoryFilter, searchText: searchText)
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
                        categoryFilterBar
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
                                    expenseRow(item)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            editingExpense = item
                                        }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                            Button(role: .destructive) {
                                                store.deleteExpense(item)
                                            } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            } header: {
                                HStack {
                                    Text(DateHelper.dayHeader(for: group.day))
                                    Spacer()
                                    Text(String(format: "-¥%.2f", group.total))
                                        .font(.caption.weight(.medium))
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Bottom spacer so floating button does not cover the last row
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
            .sheet(item: $editingExpense) { item in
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
        VStack(alignment: .leading, spacing: 14) {
            if budgetLimit <= 0 {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("尚未设置本月预算，请前往「设置」页面配置每月花费上限。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(remaining >= 0 ? "本月剩余可用" : "本月已超支")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "¥%.2f", abs(remaining)))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(remaining >= 0 ? Color.primary : Color.red)
                    }

                    Spacer()

                    if let dailyText = dailyAllowanceText {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("今日建议可用")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(dailyText)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(progressColor)
                        }
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.secondary.opacity(0.18))
                        RoundedRectangle(cornerRadius: 6)
                            .fill(progressColor)
                            .frame(width: geo.size.width * min(1.0, max(0.0, usageRatio)))
                    }
                }
                .frame(height: 10)

                HStack {
                    Text(String(format: "已花 ¥%.2f", totalSpent))
                    Spacer()
                    Text(String(format: "预算 ¥%.2f (%.0f%%)", budgetLimit, usageRatio * 100))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "全部", isSelected: selectedCategoryFilter == nil) {
                    selectedCategoryFilter = nil
                }
                ForEach(store.categories) { cat in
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

    private func expenseRow(_ item: ExpenseRecord) -> some View {
        let cat = store.category(for: item.categoryId)
        return HStack(spacing: 12) {
            Image(systemName: cat.iconName)
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color(hex: cat.colorHex), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(cat.name)
                    .font(.body.weight(.medium))
                if !item.note.isEmpty {
                    Text(item.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(String(format: "-¥%.2f", item.amount))
                .font(.body.weight(.semibold).monospacedDigit())
        }
        .padding(.vertical, 2)
    }
}
