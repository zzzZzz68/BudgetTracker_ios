import Foundation

enum TransactionType: String, Codable, CaseIterable, Hashable {
    case expense
    case income

    var title: String {
        switch self {
        case .expense: return "支出"
        case .income: return "收入"
        }
    }
}

struct ExpenseCategory: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var iconName: String
    var colorHex: String
    var type: TransactionType

    init(id: String, name: String, iconName: String, colorHex: String, type: TransactionType = .expense) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.type = type
    }

    enum CodingKeys: String, CodingKey {
        case id, name, iconName, colorHex, type
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        iconName = try container.decode(String.self, forKey: .iconName)
        colorHex = try container.decode(String.self, forKey: .colorHex)
        type = try container.decodeIfPresent(TransactionType.self, forKey: .type) ?? .expense
    }

    static let defaultExpenses: [ExpenseCategory] = [
        ExpenseCategory(id: "food", name: "餐饮", iconName: "fork.knife", colorHex: "#FF9500", type: .expense),
        ExpenseCategory(id: "transport", name: "交通", iconName: "tram.fill", colorHex: "#007AFF", type: .expense),
        ExpenseCategory(id: "shopping", name: "购物", iconName: "bag.fill", colorHex: "#AF52DE", type: .expense),
        ExpenseCategory(id: "entertainment", name: "娱乐", iconName: "gamecontroller.fill", colorHex: "#FF2D55", type: .expense),
        ExpenseCategory(id: "housing", name: "住房", iconName: "house.fill", colorHex: "#5856D6", type: .expense),
        ExpenseCategory(id: "medical", name: "医疗", iconName: "cross.case.fill", colorHex: "#34C759", type: .expense),
        ExpenseCategory(id: "other", name: "其他", iconName: "ellipsis.circle.fill", colorHex: "#8E8E93", type: .expense)
    ]

    static let defaultIncomes: [ExpenseCategory] = [
        ExpenseCategory(id: "salary", name: "工资", iconName: "briefcase.fill", colorHex: "#34C759", type: .income),
        ExpenseCategory(id: "bonus", name: "奖金", iconName: "star.fill", colorHex: "#FF9500", type: .income),
        ExpenseCategory(id: "parttime", name: "兼职", iconName: "laptopcomputer", colorHex: "#007AFF", type: .income),
        ExpenseCategory(id: "redpacket", name: "红包", iconName: "envelope.fill", colorHex: "#FF3B30", type: .income),
        ExpenseCategory(id: "reimburse", name: "报销", iconName: "doc.text.fill", colorHex: "#5856D6", type: .income),
        ExpenseCategory(id: "invest", name: "理财", iconName: "chart.line.uptrend.xyaxis", colorHex: "#AF52DE", type: .income),
        ExpenseCategory(id: "income_other", name: "其他收入", iconName: "plus.circle.fill", colorHex: "#8E8E93", type: .income)
    ]

    static let defaults: [ExpenseCategory] = defaultExpenses + defaultIncomes
}

struct TransactionRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var type: TransactionType = .expense
    var amount: Double
    var categoryId: String
    var budgetContributionRatio: Double?
    var date: Date
    var note: String
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        type: TransactionType = .expense,
        amount: Double,
        categoryId: String,
        budgetContributionRatio: Double? = nil,
        date: Date,
        note: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.categoryId = categoryId
        self.budgetContributionRatio = budgetContributionRatio
        self.date = date
        self.note = note
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id, type, amount, categoryId, budgetContributionRatio, date, note, createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try container.decodeIfPresent(TransactionType.self, forKey: .type) ?? .expense
        amount = try container.decode(Double.self, forKey: .amount)
        categoryId = try container.decode(String.self, forKey: .categoryId)
        budgetContributionRatio = try container.decodeIfPresent(Double.self, forKey: .budgetContributionRatio)
        date = try container.decode(Date.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? date
    }

    var addedBudgetAmount: Double {
        guard type == .income else { return 0 }
        let ratio = min(max(budgetContributionRatio ?? 0, 0), 1)
        return amount * ratio
    }
}

struct BudgetSettings: Codable {
    var defaultMonthlyLimit: Double = 3000.0
    var warningRatio: Double = 0.8
    var defaultIncomeContributionRatio: Double = 0.0
    /// Keyed by "yyyy-MM", e.g. "2026-11"
    var monthlyOverrides: [String: Double] = [:]

    init(
        defaultMonthlyLimit: Double = 3000.0,
        warningRatio: Double = 0.8,
        defaultIncomeContributionRatio: Double = 0.0,
        monthlyOverrides: [String: Double] = [:]
    ) {
        self.defaultMonthlyLimit = defaultMonthlyLimit
        self.warningRatio = warningRatio
        self.defaultIncomeContributionRatio = defaultIncomeContributionRatio
        self.monthlyOverrides = monthlyOverrides
    }

    enum CodingKeys: String, CodingKey {
        case defaultMonthlyLimit, warningRatio, defaultIncomeContributionRatio, monthlyOverrides
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        defaultMonthlyLimit = try container.decodeIfPresent(Double.self, forKey: .defaultMonthlyLimit) ?? 3000.0
        warningRatio = try container.decodeIfPresent(Double.self, forKey: .warningRatio) ?? 0.8
        defaultIncomeContributionRatio = try container.decodeIfPresent(Double.self, forKey: .defaultIncomeContributionRatio) ?? 0.0
        monthlyOverrides = try container.decodeIfPresent([String: Double].self, forKey: .monthlyOverrides) ?? [:]
    }
}

enum DateHelper {
    private static let yearMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    private static let displayMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter
    }()

    private static let dayHeaderFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日 EEEE"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter
    }()

    static func yearMonthKey(for date: Date) -> String {
        yearMonthFormatter.string(from: date)
    }

    static func displayMonth(for date: Date) -> String {
        displayMonthFormatter.string(from: date)
    }

    static func dayHeader(for date: Date) -> String {
        dayHeaderFormatter.string(from: date)
    }

    static func remainingDaysInMonth(containing date: Date) -> Int {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: date) else {
            return 1
        }
        let today = calendar.component(.day, from: date)
        return max(1, range.count - today + 1)
    }

    static func startOfToday() -> Date {
        Calendar.current.startOfDay(for: Date())
    }

    static func shiftMonth(_ date: Date, by offset: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: offset, to: date) ?? date
    }

    static func isSameMonth(_ lhs: Date, _ rhs: Date) -> Bool {
        Calendar.current.isDate(lhs, equalTo: rhs, toGranularity: .month)
    }
}
