import Foundation
import SwiftUI

@MainActor
final class BudgetStore: ObservableObject {
    @Published var expenses: [ExpenseRecord] = []
    @Published var categories: [ExpenseCategory] = ExpenseCategory.defaults
    @Published var settings: BudgetSettings = BudgetSettings()

    private let fileManager = FileManager.default

    private var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var expensesURL: URL { documentsDirectory.appendingPathComponent("expenses.json") }
    private var categoriesURL: URL { documentsDirectory.appendingPathComponent("categories.json") }
    private var settingsURL: URL { documentsDirectory.appendingPathComponent("budget_settings.json") }

    init() {
        loadAll()
    }

    // MARK: - Persistence

    func loadAll() {
        if let loadedExpenses: [ExpenseRecord] = loadJSON(from: expensesURL) {
            expenses = loadedExpenses.sorted { $0.date > $1.date }
        }
        if let loadedCategories: [ExpenseCategory] = loadJSON(from: categoriesURL), !loadedCategories.isEmpty {
            categories = loadedCategories
        }
        if let loadedSettings: BudgetSettings = loadJSON(from: settingsURL) {
            settings = loadedSettings
        }
    }

    private func loadJSON<T: Decodable>(from url: URL) -> T? {
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(T.self, from: data)
        } catch {
            print("Failed to load \(url.lastPathComponent): \(error)")
            return nil
        }
    }

    private func saveJSON<T: Encodable>(_ value: T, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            print("Failed to save \(url.lastPathComponent): \(error)")
        }
    }

    // MARK: - Expense Operations

    func addExpense(amount: Double, categoryId: String, date: Date, note: String) {
        let record = ExpenseRecord(
            amount: amount,
            categoryId: categoryId,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        expenses.append(record)
        expenses.sort { $0.date > $1.date }
        saveJSON(expenses, to: expensesURL)
    }

    func updateExpense(_ updated: ExpenseRecord) {
        guard let index = expenses.firstIndex(where: { $0.id == updated.id }) else { return }
        expenses[index] = updated
        expenses.sort { $0.date > $1.date }
        saveJSON(expenses, to: expensesURL)
    }

    func deleteExpense(_ record: ExpenseRecord) {
        expenses.removeAll { $0.id == record.id }
        saveJSON(expenses, to: expensesURL)
    }

    // MARK: - Budget Operations

    func budgetLimit(for month: Date) -> Double {
        let key = DateHelper.yearMonthKey(for: month)
        return settings.monthlyOverrides[key] ?? settings.defaultMonthlyLimit
    }

    func hasCustomBudget(for month: Date) -> Bool {
        let key = DateHelper.yearMonthKey(for: month)
        return settings.monthlyOverrides[key] != nil
    }

    func setDefaultMonthlyLimit(_ limit: Double) {
        settings.defaultMonthlyLimit = max(0, limit)
        saveJSON(settings, to: settingsURL)
    }

    func setCustomMonthlyLimit(_ limit: Double?, for month: Date) {
        let key = DateHelper.yearMonthKey(for: month)
        if let limit {
            settings.monthlyOverrides[key] = max(0, limit)
        } else {
            settings.monthlyOverrides.removeValue(forKey: key)
        }
        saveJSON(settings, to: settingsURL)
    }

    func setWarningRatio(_ ratio: Double) {
        settings.warningRatio = min(max(ratio, 0.5), 0.99)
        saveJSON(settings, to: settingsURL)
    }

    // MARK: - Category Operations

    func category(for id: String) -> ExpenseCategory {
        categories.first { $0.id == id } ?? ExpenseCategory(id: "other", name: "其他", iconName: "ellipsis.circle.fill", colorHex: "#8E8E93")
    }

    func addCategory(name: String, iconName: String, colorHex: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newCategory = ExpenseCategory(
            id: UUID().uuidString,
            name: trimmed,
            iconName: iconName,
            colorHex: colorHex
        )
        categories.append(newCategory)
        saveJSON(categories, to: categoriesURL)
    }

    func deleteCategory(_ category: ExpenseCategory) {
        guard categories.count > 1 else { return }
        categories.removeAll { $0.id == category.id }
        saveJSON(categories, to: categoriesURL)
    }

    // MARK: - Queries & Aggregations

    func expenses(in month: Date, categoryId: String? = nil, searchText: String = "") -> [ExpenseRecord] {
        expenses.filter { record in
            guard DateHelper.isSameMonth(record.date, month) else { return false }
            if let categoryId, record.categoryId != categoryId {
                return false
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                let catName = category(for: record.categoryId).name
                let matchesNote = record.note.localizedCaseInsensitiveContains(query)
                let matchesCategory = catName.localizedCaseInsensitiveContains(query)
                return matchesNote || matchesCategory
            }
            return true
        }
    }

    func totalSpent(in month: Date) -> Double {
        expenses(in: month).reduce(0) { $0 + $1.amount }
    }

    func groupedByDay(in month: Date, categoryId: String? = nil, searchText: String = "") -> [(day: Date, items: [ExpenseRecord], total: Double)] {
        let calendar = Calendar.current
        let filtered = expenses(in: month, categoryId: categoryId, searchText: searchText)
        let dict = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { day in
            let items = (dict[day] ?? []).sorted { $0.date > $1.date }
            let total = items.reduce(0) { $0 + $1.amount }
            return (day: day, items: items, total: total)
        }
    }

    func categoryBreakdown(in month: Date) -> [(category: ExpenseCategory, amount: Double, ratio: Double)] {
        let monthExpenses = expenses(in: month)
        let total = monthExpenses.reduce(0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        let grouped = Dictionary(grouping: monthExpenses) { $0.categoryId }
        return grouped.map { (catId, records) in
            let sum = records.reduce(0) { $0 + $1.amount }
            return (category: category(for: catId), amount: sum, ratio: sum / total)
        }
        .sorted { $0.amount > $1.amount }
    }

    // MARK: - Export

    func exportCSV() -> URL? {
        var csv = "日期,分类,金额,备注\n"
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"

        for item in expenses.sorted(by: { $0.date > $1.date }) {
            let dateStr = formatter.string(from: item.date)
            let catName = category(for: item.categoryId).name.replacingOccurrences(of: "\"", with: "\"\"")
            let note = item.note.replacingOccurrences(of: "\"", with: "\"\"")
            let amountStr = String(format: "%.2f", item.amount)
            csv += "\"\(dateStr)\",\"\(catName)\",\(amountStr),\"\(note)\"\n"
        }

        let exportURL = documentsDirectory.appendingPathComponent("轻记账_账单导出.csv")
        do {
            try csv.write(to: exportURL, atomically: true, encoding: .utf8)
            return exportURL
        } catch {
            print("CSV export failed: \(error)")
            return nil
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (142, 142, 147)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
