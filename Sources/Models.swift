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
        ExpenseCategory(id: "snacks", name: "零食饮品", iconName: "cup.and.saucer.fill", colorHex: "#FFCC00", type: .expense),
        ExpenseCategory(id: "daily", name: "日用百货", iconName: "cart.fill", colorHex: "#30B0C7", type: .expense),
        ExpenseCategory(id: "transport", name: "交通", iconName: "tram.fill", colorHex: "#007AFF", type: .expense),
        ExpenseCategory(id: "shopping", name: "购物", iconName: "bag.fill", colorHex: "#AF52DE", type: .expense),
        ExpenseCategory(id: "clothing", name: "服饰美容", iconName: "tshirt.fill", colorHex: "#FF2D55", type: .expense),
        ExpenseCategory(id: "housing", name: "住房", iconName: "house.fill", colorHex: "#5856D6", type: .expense),
        ExpenseCategory(id: "utilities", name: "水电燃气", iconName: "bolt.fill", colorHex: "#FF9F0A", type: .expense),
        ExpenseCategory(id: "telecom", name: "通讯网费", iconName: "wifi", colorHex: "#32ADE6", type: .expense),
        ExpenseCategory(id: "entertainment", name: "娱乐", iconName: "gamecontroller.fill", colorHex: "#BF5AF2", type: .expense),
        ExpenseCategory(id: "study", name: "学习提升", iconName: "book.fill", colorHex: "#0A84FF", type: .expense),
        ExpenseCategory(id: "gift", name: "人情礼物", iconName: "gift.fill", colorHex: "#FF375F", type: .expense),
        ExpenseCategory(id: "fitness", name: "运动健身", iconName: "sportscourt.fill", colorHex: "#34C759", type: .expense),
        ExpenseCategory(id: "digital", name: "数码配件", iconName: "desktopcomputer", colorHex: "#64D2FF", type: .expense),
        ExpenseCategory(id: "travel", name: "旅行出游", iconName: "airplane", colorHex: "#5AC8FA", type: .expense),
        ExpenseCategory(id: "medical", name: "医疗", iconName: "cross.case.fill", colorHex: "#30D158", type: .expense),
        ExpenseCategory(id: "pet", name: "宠物", iconName: "pawprint.fill", colorHex: "#AC8E68", type: .expense),
        ExpenseCategory(id: "other", name: "其他", iconName: "ellipsis.circle.fill", colorHex: "#8E8E93", type: .expense)
    ]

    static let defaultIncomes: [ExpenseCategory] = [
        ExpenseCategory(id: "salary", name: "工资", iconName: "briefcase.fill", colorHex: "#34C759", type: .income),
        ExpenseCategory(id: "bonus", name: "奖金", iconName: "star.fill", colorHex: "#FF9500", type: .income),
        ExpenseCategory(id: "parttime", name: "兼职", iconName: "laptopcomputer", colorHex: "#007AFF", type: .income),
        ExpenseCategory(id: "redpacket", name: "红包", iconName: "envelope.fill", colorHex: "#FF3B30", type: .income),
        ExpenseCategory(id: "reimburse", name: "报销", iconName: "doc.text.fill", colorHex: "#5856D6", type: .income),
        ExpenseCategory(id: "invest", name: "理财", iconName: "chart.line.uptrend.xyaxis", colorHex: "#AF52DE", type: .income),
        ExpenseCategory(id: "resell", name: "闲置转卖", iconName: "arrow.triangle.2.circlepath", colorHex: "#30B0C7", type: .income),
        ExpenseCategory(id: "refund", name: "退款返现", iconName: "arrow.uturn.backward.circle.fill", colorHex: "#FF9F0A", type: .income),
        ExpenseCategory(id: "allowance", name: "生活费/补贴", iconName: "banknote.fill", colorHex: "#30D158", type: .income),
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

struct NoteHistoryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var text: String
    var type: TransactionType
    var categoryId: String
    var useCount: Int
    var lastUsedAt: Date
}

struct RecurringRule: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var type: TransactionType = .expense
    var amount: Double
    var categoryId: String
    var budgetContributionRatio: Double?
    var dayOfMonth: Int
    var note: String
    var isEnabled: Bool = true
    var lastTriggeredYearMonth: String?
}

struct BudgetSettings: Codable {
    var defaultMonthlyLimit: Double = 3000.0
    var warningRatio: Double = 0.8
    var defaultIncomeContributionRatio: Double = 0.0
    var didSeedExtendedCategories: Bool = false
    var dailyReminderEnabled: Bool = false
    var dailyReminderHour: Int = 21
    var dailyReminderMinute: Int = 0
    var privacyModeDefaultOn: Bool = true
    var privacyAutoLockOnBackground: Bool = true
    var appTheme: AppTheme = .minimal
    /// Keyed by "yyyy-MM", e.g. "2026-11"
    var monthlyOverrides: [String: Double] = [:]

    init(
        defaultMonthlyLimit: Double = 3000.0,
        warningRatio: Double = 0.8,
        defaultIncomeContributionRatio: Double = 0.0,
        didSeedExtendedCategories: Bool = false,
        dailyReminderEnabled: Bool = false,
        dailyReminderHour: Int = 21,
        dailyReminderMinute: Int = 0,
        privacyModeDefaultOn: Bool = true,
        privacyAutoLockOnBackground: Bool = true,
        appTheme: AppTheme = .minimal,
        monthlyOverrides: [String: Double] = [:]
    ) {
        self.defaultMonthlyLimit = defaultMonthlyLimit
        self.warningRatio = warningRatio
        self.defaultIncomeContributionRatio = defaultIncomeContributionRatio
        self.didSeedExtendedCategories = didSeedExtendedCategories
        self.dailyReminderEnabled = dailyReminderEnabled
        self.dailyReminderHour = dailyReminderHour
        self.dailyReminderMinute = dailyReminderMinute
        self.privacyModeDefaultOn = privacyModeDefaultOn
        self.privacyAutoLockOnBackground = privacyAutoLockOnBackground
        self.appTheme = appTheme
        self.monthlyOverrides = monthlyOverrides
    }

    enum CodingKeys: String, CodingKey {
        case defaultMonthlyLimit
        case warningRatio
        case defaultIncomeContributionRatio
        case didSeedExtendedCategories
        case dailyReminderEnabled
        case dailyReminderHour
        case dailyReminderMinute
        case privacyModeDefaultOn
        case privacyAutoLockOnBackground
        case appTheme
        case monthlyOverrides
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        defaultMonthlyLimit = try container.decodeIfPresent(Double.self, forKey: .defaultMonthlyLimit) ?? 3000.0
        warningRatio = try container.decodeIfPresent(Double.self, forKey: .warningRatio) ?? 0.8
        defaultIncomeContributionRatio = try container.decodeIfPresent(Double.self, forKey: .defaultIncomeContributionRatio) ?? 0.0
        didSeedExtendedCategories = try container.decodeIfPresent(Bool.self, forKey: .didSeedExtendedCategories) ?? false
        dailyReminderEnabled = try container.decodeIfPresent(Bool.self, forKey: .dailyReminderEnabled) ?? false
        dailyReminderHour = try container.decodeIfPresent(Int.self, forKey: .dailyReminderHour) ?? 21
        dailyReminderMinute = try container.decodeIfPresent(Int.self, forKey: .dailyReminderMinute) ?? 0
        privacyModeDefaultOn = try container.decodeIfPresent(Bool.self, forKey: .privacyModeDefaultOn) ?? true
        privacyAutoLockOnBackground = try container.decodeIfPresent(Bool.self, forKey: .privacyAutoLockOnBackground) ?? true
        appTheme = try container.decodeIfPresent(AppTheme.self, forKey: .appTheme) ?? .minimal
        monthlyOverrides = try container.decodeIfPresent([String: Double].self, forKey: .monthlyOverrides) ?? [:]
    }
}

struct FullBackupPayload: Codable {
    var version: Int = 1
    var exportedAt: Date = Date()
    var transactions: [TransactionRecord]
    var categories: [ExpenseCategory]
    var settings: BudgetSettings
    var noteHistory: [NoteHistoryItem]
    var recurringRules: [RecurringRule]

    enum CodingKeys: String, CodingKey {
        case version, exportedAt, transactions, categories, settings, noteHistory, recurringRules
    }

    init(
        version: Int = 1,
        exportedAt: Date = Date(),
        transactions: [TransactionRecord],
        categories: [ExpenseCategory],
        settings: BudgetSettings,
        noteHistory: [NoteHistoryItem],
        recurringRules: [RecurringRule]
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.transactions = transactions
        self.categories = categories
        self.settings = settings
        self.noteHistory = noteHistory
        self.recurringRules = recurringRules
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        exportedAt = try container.decodeIfPresent(Date.self, forKey: .exportedAt) ?? Date()
        transactions = try container.decodeIfPresent([TransactionRecord].self, forKey: .transactions) ?? []
        categories = try container.decodeIfPresent([ExpenseCategory].self, forKey: .categories) ?? ExpenseCategory.defaults
        settings = try container.decodeIfPresent(BudgetSettings.self, forKey: .settings) ?? BudgetSettings()
        noteHistory = try container.decodeIfPresent([NoteHistoryItem].self, forKey: .noteHistory) ?? []
        recurringRules = try container.decodeIfPresent([RecurringRule].self, forKey: .recurringRules) ?? []
    }
}

enum BackupImportMode {
    case overwrite
    case merge
}

enum DateHelper {
    private static let yearMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    private static let fileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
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

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static func yearMonthKey(for date: Date) -> String {
        yearMonthFormatter.string(from: date)
    }

    static func fileDateString(for date: Date = Date()) -> String {
        fileDateFormatter.string(from: date)
    }

    static func displayMonth(for date: Date) -> String {
        displayMonthFormatter.string(from: date)
    }

    static func dayHeader(for date: Date) -> String {
        dayHeaderFormatter.string(from: date)
    }

    static func timeString(for date: Date) -> String {
        timeFormatter.string(from: date)
    }

    static func daysInMonth(containing date: Date) -> Int {
        Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    static func elapsedDaysInMonth(containing month: Date, relativeTo now: Date = Date()) -> Int {
        let calendar = Calendar.current
        if isSameMonth(month, now) {
            return max(1, calendar.component(.day, from: now))
        }
        if month < calendar.startOfDay(for: now) {
            return daysInMonth(containing: month)
        }
        return 0
    }

    static func remainingDaysInMonth(containing date: Date) -> Int {
        let total = daysInMonth(containing: date)
        let today = Calendar.current.component(.day, from: date)
        return max(1, total - today + 1)
    }

    static func startOfDay(for date: Date = Date()) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    static func shiftMonth(_ date: Date, by offset: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: offset, to: date) ?? date
    }

    static func isSameMonth(_ lhs: Date, _ rhs: Date) -> Bool {
        Calendar.current.isDate(lhs, equalTo: rhs, toGranularity: .month)
    }
}
