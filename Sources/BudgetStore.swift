import Foundation
import SwiftUI

@MainActor
final class BudgetStore: ObservableObject {
    @Published var transactions: [TransactionRecord] = []
    @Published var categories: [ExpenseCategory] = ExpenseCategory.defaults
    @Published var settings: BudgetSettings = BudgetSettings()
    @Published var noteHistory: [NoteHistoryItem] = []
    @Published var recurringRules: [RecurringRule] = []
    @Published var lastAutoAppliedCount: Int = 0
    @Published var isAmountHidden: Bool = true

    private let fileManager = FileManager.default

    private var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var transactionsURL: URL { documentsDirectory.appendingPathComponent("expenses.json") }
    private var categoriesURL: URL { documentsDirectory.appendingPathComponent("categories.json") }
    private var settingsURL: URL { documentsDirectory.appendingPathComponent("budget_settings.json") }
    private var noteHistoryURL: URL { documentsDirectory.appendingPathComponent("note_history.json") }
    private var recurringRulesURL: URL { documentsDirectory.appendingPathComponent("recurring_rules.json") }

    init() {
        loadAll()
        isAmountHidden = settings.privacyModeDefaultOn
        lastAutoAppliedCount = applyDueRecurringRules()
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

        if let loadedRules: [RecurringRule] = loadJSON(from: recurringRulesURL) {
            recurringRules = loadedRules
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

    private func saveAllData() {
        saveJSON(transactions, to: transactionsURL)
        saveJSON(categories, to: categoriesURL)
        saveJSON(settings, to: settingsURL)
        saveJSON(noteHistory, to: noteHistoryURL)
        saveJSON(recurringRules, to: recurringRulesURL)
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

    func restoreTransaction(_ record: TransactionRecord) {
        guard !transactions.contains(where: { $0.id == record.id }) else { return }
        transactions.append(record)
        transactions.sort { $0.date > $1.date }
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

    // MARK: - Recurring Rules Operations

    func addRecurringRule(_ rule: RecurringRule) {
        recurringRules.append(rule)
        saveJSON(recurringRules, to: recurringRulesURL)
        let applied = applyDueRecurringRules()
        if applied > 0 {
            lastAutoAppliedCount += applied
        }
    }

    func updateRecurringRule(_ updated: RecurringRule) {
        guard let idx = recurringRules.firstIndex(where: { $0.id == updated.id }) else { return }
        recurringRules[idx] = updated
        saveJSON(recurringRules, to: recurringRulesURL)
    }

    func deleteRecurringRule(_ rule: RecurringRule) {
        recurringRules.removeAll { $0.id == rule.id }
        saveJSON(recurringRules, to: recurringRulesURL)
    }

    @discardableResult
    func applyDueRecurringRules(now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let currentYearMonth = DateHelper.yearMonthKey(for: now)
        let currentDay = calendar.component(.day, from: now)
        let maxDayInMonth = DateHelper.daysInMonth(containing: now)

        var addedCount = 0
        var didModifyRules = false

        for index in recurringRules.indices {
            guard recurringRules[index].isEnabled else { continue }
            guard recurringRules[index].lastTriggeredYearMonth != currentYearMonth else { continue }

            let targetDay = min(max(recurringRules[index].dayOfMonth, 1), maxDayInMonth)
            guard currentDay >= targetDay else { continue }

            var comps = calendar.dateComponents([.year, .month], from: now)
            comps.day = targetDay
            comps.hour = 9
            comps.minute = 0
            let triggerDate = calendar.date(from: comps) ?? now

            let rule = recurringRules[index]
            let record = TransactionRecord(
                type: rule.type,
                amount: rule.amount,
                categoryId: rule.categoryId,
                budgetContributionRatio: rule.type == .income ? rule.budgetContributionRatio : nil,
                date: triggerDate,
                note: rule.note
            )
            transactions.append(record)
            recurringRules[index].lastTriggeredYearMonth = currentYearMonth
            addedCount += 1
            didModifyRules = true
        }

        if addedCount > 0 {
            transactions.sort { $0.date > $1.date }
            saveJSON(transactions, to: transactionsURL)
        }
        if didModifyRules {
            saveJSON(recurringRules, to: recurringRulesURL)
        }
        return addedCount
    }

    // MARK: - Budget & Reminder Operations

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

    func setDailyReminder(enabled: Bool, hour: Int, minute: Int) {
        settings.dailyReminderEnabled = enabled
        settings.dailyReminderHour = hour
        settings.dailyReminderMinute = minute
        saveJSON(settings, to: settingsURL)
        if enabled {
            NotificationManager.scheduleDailyReminder(hour: hour, minute: minute)
        } else {
            NotificationManager.cancelDailyReminder()
        }
    }

    // MARK: - Privacy Mode Operations

    func togglePrivacyMode() {
        isAmountHidden.toggle()
    }

    func lockPrivacyOnBackground() {
        if settings.privacyAutoLockOnBackground {
            isAmountHidden = true
        }
    }

    func setPrivacyModeDefaultOn(_ enabled: Bool) {
        settings.privacyModeDefaultOn = enabled
        saveJSON(settings, to: settingsURL)
    }

    func setPrivacyAutoLockOnBackground(_ enabled: Bool) {
        settings.privacyAutoLockOnBackground = enabled
        saveJSON(settings, to: settingsURL)
    }

    func setAppTheme(_ theme: AppTheme) {
        settings.appTheme = theme
        saveJSON(settings, to: settingsURL)
    }

    var theme: ThemePalette {
        settings.appTheme.palette
    }

    func displayAmount(
        _ value: Double,
        showPositiveSign: Bool = false,
        showNegativeSign: Bool = false
    ) -> String {
        let sign: String
        if showPositiveSign {
            sign = "+"
        } else if showNegativeSign {
            sign = "-"
        } else {
            sign = ""
        }
        if isAmountHidden {
            return "\(sign)¥••••"
        }
        return String(format: "%@¥%.2f", sign, abs(value))
    }

    func displayIntegerAmount(_ value: Double) -> String {
        if isAmountHidden {
            return "¥••••"
        }
        return String(format: "¥%.0f", value)
    }

    // MARK: - Category Operations

    func categories(for type: TransactionType) -> [ExpenseCategory] {
        categories.filter { $0.type == type }
    }

    func transactionCount(forCategoryId id: String) -> Int {
        transactions.filter { $0.categoryId == id }.count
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

    func spentBeforeToday(in month: Date, referenceDate: Date = Date()) -> Double {
        let todayStart = DateHelper.startOfDay(for: referenceDate)
        return transactions(in: month, typeFilter: .expense)
            .filter { $0.date < todayStart }
            .reduce(0) { $0 + $1.amount }
    }

    func spentToday(on referenceDate: Date = Date()) -> Double {
        let calendar = Calendar.current
        return transactions
            .filter { $0.type == .expense && calendar.isDate($0.date, inSameDayAs: referenceDate) }
            .reduce(0) { $0 + $1.amount }
    }

    func todayBudgetLimit(for month: Date, referenceDate: Date = Date()) -> Double {
        let effectiveMonthBudget = budgetLimit(for: month)
        let remainingBeforeToday = max(0, effectiveMonthBudget - spentBeforeToday(in: month, referenceDate: referenceDate))
        let remainingDays = DateHelper.remainingDaysInMonth(containing: referenceDate)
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

    func dailyExpenseTotals(in month: Date) -> [(day: Int, amount: Double)] {
        let calendar = Calendar.current
        let dayCount = DateHelper.daysInMonth(containing: month)
        var sums = [Int: Double]()
        for record in transactions(in: month, typeFilter: .expense) {
            let day = calendar.component(.day, from: record.date)
            sums[day, default: 0] += record.amount
        }
        return (1...dayCount).map { day in
            (day: day, amount: sums[day] ?? 0)
        }
    }

    func averageDailyExpense(in month: Date, referenceDate: Date = Date()) -> Double {
        let elapsed = DateHelper.elapsedDaysInMonth(containing: month, relativeTo: referenceDate)
        guard elapsed > 0 else { return 0 }
        return totalSpent(in: month) / Double(elapsed)
    }

    func maxSingleExpense(in month: Date) -> TransactionRecord? {
        transactions(in: month, typeFilter: .expense).max { $0.amount < $1.amount }
    }

    // MARK: - Export & Full Backup

    func exportCSV() -> URL? {
        var csv = "\u{FEFF}日期,类型,分类,金额,计入额度比例,增加额度,备注\n"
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

    func exportFullBackupJSON() -> URL? {
        let payload = FullBackupPayload(
            transactions: transactions,
            categories: categories,
            settings: settings,
            noteHistory: noteHistory,
            recurringRules: recurringRules
        )
        let filename = "轻记账备份_\(DateHelper.fileDateString()).json"
        let backupURL = documentsDirectory.appendingPathComponent(filename)
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(payload)
            try data.write(to: backupURL, options: .atomic)
            return backupURL
        } catch {
            print("Backup export failed: \(error)")
            return nil
        }
    }

    func importBackupJSON(from url: URL, mode: BackupImportMode) throws -> String {
        let accessGranted = url.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(FullBackupPayload.self, from: data)

        switch mode {
        case .overwrite:
            transactions = payload.transactions.sorted { $0.date > $1.date }
            categories = payload.categories.isEmpty ? ExpenseCategory.defaults : payload.categories
            settings = payload.settings
            noteHistory = payload.noteHistory
            recurringRules = payload.recurringRules
            saveAllData()
            return "已覆盖恢复 \(transactions.count) 条账单记录。"

        case .merge:
            let existingTxIds = Set(transactions.map { $0.id })
            let newTransactions = payload.transactions.filter { !existingTxIds.contains($0.id) }
            transactions.append(contentsOf: newTransactions)
            transactions.sort { $0.date > $1.date }

            let existingCatIds = Set(categories.map { $0.id })
            let newCategories = payload.categories.filter { !existingCatIds.contains($0.id) }
            categories.append(contentsOf: newCategories)

            for (monthKey, overrideLimit) in payload.settings.monthlyOverrides {
                if settings.monthlyOverrides[monthKey] == nil {
                    settings.monthlyOverrides[monthKey] = overrideLimit
                }
            }

            for incomingNote in payload.noteHistory {
                if let idx = noteHistory.firstIndex(where: {
                    $0.type == incomingNote.type && $0.categoryId == incomingNote.categoryId && $0.text == incomingNote.text
                }) {
                    noteHistory[idx].useCount = max(noteHistory[idx].useCount, incomingNote.useCount)
                    noteHistory[idx].lastUsedAt = max(noteHistory[idx].lastUsedAt, incomingNote.lastUsedAt)
                } else {
                    noteHistory.append(incomingNote)
                }
            }

            let existingRuleIds = Set(recurringRules.map { $0.id })
            let newRules = payload.recurringRules.filter { !existingRuleIds.contains($0.id) }
            recurringRules.append(contentsOf: newRules)

            saveAllData()
            return "已合并导入 \(newTransactions.count) 条新账单。"
        }
    }
}

struct PrivacyToggleButton: View {
    @EnvironmentObject private var store: BudgetStore

    var body: some View {
        Button {
            store.togglePrivacyMode()
        } label: {
            Image(systemName: store.isAmountHidden ? "eye.slash" : "eye")
                .font(.subheadline.weight(.medium))
                .foregroundColor(store.isAmountHidden ? store.theme.textSecondary : store.theme.positive)
        }
        .accessibilityLabel(store.isAmountHidden ? "显示金额" : "隐藏金额")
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
