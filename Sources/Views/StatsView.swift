import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var store: BudgetStore
    @Binding var selectedMonth: Date

    private var breakdown: [(category: ExpenseCategory, amount: Double, ratio: Double)] {
        store.categoryBreakdown(in: selectedMonth)
    }

    private var totalSpent: Double {
        store.totalSpent(in: selectedMonth)
    }

    private var budgetLimit: Double {
        store.budgetLimit(for: selectedMonth)
    }

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("本月总支出")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "¥%.2f", totalSpent))
                                .font(.title.bold().monospacedDigit())
                        }
                        Spacer()
                        if budgetLimit > 0 {
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("预算使用率")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1f%%", (totalSpent / budgetLimit) * 100))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(totalSpent > budgetLimit ? .red : .primary)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("分类支出排行") {
                    if breakdown.isEmpty {
                        Text("本月暂无消费记录")
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    } else {
                        ForEach(breakdown, id: \.category.id) { item in
                            VStack(spacing: 8) {
                                HStack {
                                    Image(systemName: item.category.iconName)
                                        .foregroundStyle(Color(hex: item.category.colorHex))
                                    Text(item.category.name)
                                        .font(.body.weight(.medium))
                                    Spacer()
                                    Text(String(format: "¥%.2f", item.amount))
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
            }
            .navigationTitle("统计")
            .toolbar {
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
}
