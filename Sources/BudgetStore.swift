import Foundation
import SwiftUI

@MainActor
final class BudgetStore: ObservableObject {
    @Published var transactions: [TransactionRecord] = []
    @Published var categories: [ExpenseCategory] = ExpenseCategory.defaults
    @Published var settings: BudgetSettings = BudgetSettings()
    @Published var noteHistory: [NoteHistoryItem] = []

    private let fileManager = FileManager.default

    private var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var transactionsURL: URL { documentsDirectory.appendingPathComponent("expenses.json") }
    private var categoriesURL: URL { documentsDirectory.appendingPathComponent("categories.json") }
    private var settingsURL: URL { documentsDirectory.appendingPathComponent("budget_settings.json") }
    private var noteHistoryURL: URL { documentsDirectory.appendingPathComponent("note_history.json") }

    init() {
        loadAll()
    }

    // MARK: - Persistence

    func loadAll() {
        if let loadedTransactions: [TransactionRecord] = loadJSON(from: transactionsURL) {
            transactions = loadedTransactions.sorted { $0.date > $1.date }
        }
        if let loadedSettings: BudgetSettings = loadJSON(from: settingsURL) {
            settings = loadedSettings
        }
        if var loadedCategories: [ExpenseCategory] = loadJSON(from: categoriesURL), !loadedCategories.isEmpty {
            if !settings.didSeedExtendedCategories {
                let existingIds = Set(loadedCategories.map { $0.id })
                let missingDefaults = ExpenseCategory.defaults.filter { !existingIds.contains($0.id) }
                if !missingDefaults.isEmpty {
                    loadedCategories.append(contentsOf: missingDefaults)
                    saveJSON(loadedCategories, to: categoriesURL)
                }
                settings.didSeedExtendedCategories = true
                saveJSON(settings, to: settingsURL)
            }
            categories = loadedCategories
        } else {
            settings.didSeedExtendedCategories = true
            saveJSON(settings, to: settingsURL)
        }

        if let loadedHistory: [NoteHistoryItem] = loadJSON(from: noteHistoryURL) {
            noteHistory = loadedHistory
        } else if !transactions.isEmpty {
            seedNoteHistoryFromExistingTransactions()
        }
    }

    private func seedNoteHistoryFromExistingTransactions() {
        var seeded: [NoteHistoryItem] = []
        for record in transactions.sorted(by: { $0.date < $1.date }) {
            let trimmed = record.note.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let idx = seeded.firstIndex(where: {
                $0.type == record.type && $0.categoryId == record.categoryId && $0.text == trimmed
            }) {
                seeded[idx].useCount += 1
                if record.date > seeded[idx].lastUsedAt {
                    seeded[idx].lastUsedAt = record.date
                }
            } else {
                seeded.append(NoteHistoryItem(
                    text: trimmed,
                    type: record.type,
                    categoryId: record.categoryId,
                    useCount: 1,
                    lastUsedAt: record.date
                ))
            }
        }
        noteHistory = seeded
        saveJSON(noteHistory, to: noteHistoryURL)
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

    // MARK: - Transaction Operations

    func addTransaction(
        type: TransactionType,
        amount: Double,
        categoryId: String,
        budgetContributionRatio: Double? = nil,
        date: Date,
        note: String
    ) {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = TransactionRecord(
            type: type,
            amount: amount,
            categoryId: categoryId,
            budgetContributionRatio: type == .income ? budgetContributionRatio : nil,
            date: date,
            note: trimmedNote
        )
        transactions.append(record)
        transactions.sort { $0.date > $1.date }
        saveJSON(transactions, to: transactionsURL)
        recordNoteHistory(text: trimmedNote, type: type, categoryId: categoryId)
    }

    func updateTransaction(_ updated: TransactionRecord) {
        guard let index = transactions.firstIndex(where: { $0.id == updated.id }) else { return }
        var normalized = updated
        normalized.note = updated.note.trimmingCharacters(in: .whitespacesAndNewlines)
        transactions[index] = normalized
        transactions.sort { $0.date > $1.date }
        saveJSON(transactions, to: transactionsURL)
        recordNoteHistory(text: normalized.note, type: normalized.type, categoryId: normalized.categoryId)
    }

    func deleteTransaction(_ record: TransactionRecord) {
        transactions.removeAll { $0.id == record.id }
        saveJSON(transactions, to: transactionsURL)
    }

    // MARK: - Note History Operations

    func recordNoteHistory(text: String, type: TransactionType, categoryId: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let index = noteHistory.firstIndex(where: {
            $0.type == type && $0.categoryId == categoryId && $0.text == trimmed
        }) {
            noteHistory[index].useCount += 1
            noteHistory[index].lastUsedAt = Date()
        } else {
            noteHistory.append(NoteHistoryItem(
                text: trimmed,
                type: type,
                categoryId: categoryId,
                useCount: 1,
                lastUsedAt: Date()
            ))
        }
        saveJSON(noteHistory, to: noteHistoryURL)
    }

    func suggestedNotes(
        for type: TransactionType,
        categoryId: String,
        query: String,
        limit: Int = 12
    ) -> [NoteHistoryItem] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let typeFiltered = noteHistory.filter { item in
            guard item.type == type else { return false }
            if trimmedQuery.isEmpty { return true }
            return item.text.localizedCaseInsensitiveContains(trimmedQuery)
        }

        let sorted = typeFiltered.sorted { lhs, rhs in
            let lhsMatchesCat = (lhs.categoryId == categoryId)
            let rhsMatchesCat = (rhs.categoryId == categoryId)
            if lhsMatchesCat != rhsMatchesCat {
                return lhsMatchesCat
            }
            if lhs.lastUsedAt != rhs.lastUsedAt {
                return lhs.lastUsedAt > rhs.lastUsedAt
            }
            return lhs.useCount > rhs.useCount
        }

        var seenTexts = Set<String>()
        var result: [NoteHistoryItem] = []
        for item in sorted {
            if !seenTexts.contains(item.text) {
                seenTexts.insert(item.text)
                result.append(item)
                if result.count >= limit { break }
            }
        }
        return result
    }

    func deleteNoteHistory(_ item: NoteHistoryItem) {
        noteHistory.removeAll { $0.id == item.id }
        saveJSON(noteHistory, to: noteHistoryURL)
    }

    func clearNoteHistory() {
        noteHistory.removeAll()
        saveJSON(noteHistory, to: noteHistoryURL)
    }

    // MARK: - Budget Operations

    func baseBudgetLimit(for month: Date) -> Double {
        let key = DateHelper.yearMonthKey(for: month)
        return settings.monthlyOverrides[key] ?? settings.defaultMonthlyLimit
    }

    func incomeBudgetAddition(for month: Date) -> Double {
        transactions(in: month, typeFilter: .income).reduce(0) { $0 + $1.addedBudgetAmount }
    }

    func budgetLimit(for month: Date) -> Double {
        baseBudgetLimit(for: month) + incomeBudgetAddition(for: month)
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

    func setDefaultIncomeContributionRatio(_ ratio: Double) {
        settings.defaultIncomeContributionRatio = min(max(ratio, 0.0), 1.0)
        saveJSON(settings, to: settingsURL)
    }

    // MARK: - Category Operations

    func categories(for type: TransactionType) -> [ExpenseCategory] {
        categories.filter { $0.type == type }
    }

    func category(for id: String, fallbackType: TransactionType = .expense) -> ExpenseCategory {
        if let match = categories.first(where: { $0.id == id }) {
            return match
        }
        return fallbackType == .income
            ? ExpenseCategory(id: "income_other", name: "其他收入", iconName: "plus.circle.fill", colorHex: "#8E8E93", type: .income)
            : ExpenseCategory(id: "other", name: "其他", iconName: "ellipsis.circle.fill", colorHex: "#8E8E93", type: .expense)
    }

    func addCategory(name: String, iconName: String, colorHex: String, type: TransactionType) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newCategory = ExpenseCategory(
            id: UUID().uuidString,
            name: trimmed,
            iconName: iconName,
            colorHex: colorHex,
            type: type
        )
        categories.append(newCategory)
        saveJSON(categories, to: categoriesURL)
    }

    func deleteCategory(_ category: ExpenseCategory) {
        guard categories(for: category.type).count > 1 else { return }
        categories.removeAll { $0.id == category.id }
        saveJSON(categories, to: categoriesURL)
    }

    // MARK: - Queries & Aggregations

    func transactions(
        in month: Date,
        typeFilter: TransactionType? = nil,
        categoryId: String? = nil,
        searchText: String = ""
    ) -> [TransactionRecord] {
        transactions.filter { record in
            guard DateHelper.isSameMonth(record.date, month) else { return false }
            if let typeFilter, record.type != typeFilter {
                return false
            }
            if let categoryId, record.categoryId != categoryId {
                return false
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                let catName = category(for: record.categoryId, fallbackType: record.type).name
                let matchesNote = record.note.localizedCaseInsensitiveContains(query)
                let matchesCategory = catName.localizedCaseInsensitiveContains(query)
                return matchesNote || matchesCategory
            }
            return true
        }
    }

    func totalSpent(in month: Date) -> Double {
        transactions(in: month, typeFilter: .expense).reduce(0) { $0 + $1.amount }
    }

    func totalIncome(in month: Date) -> Double {
        transactions(in: month, typeFilter: .income).reduce(0) { $0 + $1.amount }
    }

    // MARK: - Daily Progress Calculations

    func spentBeforeToday(in month: Date) -> Double {
        let todayStart = DateHelper.startOfToday()
        return transactions(in: month, typeFilter: .expense)
            .filter { $0.date < todayStart }
            .reduce(0) { $0 + $1.amount }
    }

    func spentToday() -> Double {
        let calendar = Calendar.current
        return transactions
            .filter { $0.type == .expense && calendar.isDateInToday($0.date) }
            .reduce(0) { $0 + $1.amount }
    }

    func todayBudgetLimit(for month: Date) -> Double {
        let effectiveMonthBudget = budgetLimit(for: month)
        let remainingBeforeToday = max(0, effectiveMonthBudget - spentBeforeToday(in: month))
        let remainingDays = DateHelper.remainingDaysInMonth(containing: Date())
        return remainingBeforeToday / Double(remainingDays)
    }

    func groupedByDay(
        in month: Date,
        typeFilter: TransactionType? = nil,
        categoryId: String? = nil,
        searchText: String = ""
    ) -> [(day: Date, items: [TransactionRecord], expenseTotal: Double, incomeTotal: Double)] {
        let calendar = Calendar.current
        let filtered = transactions(in: month, typeFilter: typeFilter, categoryId: categoryId, searchText: searchText)
        let dict = Dictionary(grouping: filtered) { calendar.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { day in
            let items = (dict[day] ?? []).sorted { $0.date > $1.date }
            let expenseTotal = items.filter { $0.type == .expense }.reduce(0) { $0 + $1.amount }
            let incomeTotal = items.filter { $0.type == .income }.reduce(0) { $0 + $1.amount }
            return (day: day, items: items, expenseTotal: expenseTotal, incomeTotal: incomeTotal)
        }
    }

    func categoryBreakdown(in month: Date, type: TransactionType) -> [(category: ExpenseCategory, amount: Double, ratio: Double)] {
        let monthRecords = transactions(in: month, typeFilter: type)
        let total = monthRecords.reduce(0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        let grouped = Dictionary(grouping: monthRecords) { $0.categoryId }
        return grouped.map { (catId, records) in
            let sum = records.reduce(0) { $0 + $1.amount }
            return (category: category(for: catId, fallbackType: type), amount: sum, ratio: sum / total)
        }
        .sorted { $0.amount > $1.amount }
    }

    // MARK: - Export

    func exportCSV() -> URL? {
        var csv = "日期,类型,分类,金额,计入额度比例,增加额度,备注\n"
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"

        for item in transactions.sorted(by: { $0.date > $1.date }) {
            let dateStr = formatter.string(from: item.date)
            let typeStr = item.type.title
            let catName = category(for: item.categoryId, fallbackType: item.type).name.replacingOccurrences(of: "\"", with: "\"\"")
            let note = item.note.replacingOccurrences(of: "\"", with: "\"\"")
            let amountStr = String(format: "%.2f", item.amount)
            let ratioStr = item.type == .income ? String(format: "%.0f%%", (item.budgetContributionRatio ?? 0) * 100) : "-"
            let addedStr = item.type == .income ? String(format: "%.2f", item.addedBudgetAmount) : "0.00"
            csv += "\"\(dateStr)\",\"\(typeStr)\",\"\(catName)\",\(amountStr),\"\(ratioStr)\",\(addedStr),\"\(note)\"\n"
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
