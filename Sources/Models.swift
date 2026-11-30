import Foundation

struct ExpenseCategory: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var iconName: String
    var colorHex: String

    static let defaults: [ExpenseCategory] = [
        ExpenseCategory(id: "food", name: "餐饮", iconName: "fork.knife", colorHex: "#FF9500"),
        ExpenseCategory(id: "transport", name: "交通", iconName: "tram.fill", colorHex: "#007AFF"),
        ExpenseCategory(id: "shopping", name: "购物", iconName: "bag.fill", colorHex: "#AF52DE"),
        ExpenseCategory(id: "entertainment", name: "娱乐", iconName: "gamecontroller.fill", colorHex: "#FF2D55"),
        ExpenseCategory(id: "housing", name: "住房", iconName: "house.fill", colorHex: "#5856D6"),
        ExpenseCategory(id: "medical", name: "医疗", iconName: "cross.case.fill", colorHex: "#34C759"),
        ExpenseCategory(id: "other", name: "其他", iconName: "ellipsis.circle.fill", colorHex: "#8E8E93")
    ]
}

struct ExpenseRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var amount: Double
    var categoryId: String
    var date: Date
    var note: String
    var createdAt: Date = Date()
}

struct BudgetSettings: Codable {
    var defaultMonthlyLimit: Double = 3000.0
    var warningRatio: Double = 0.8
    /// Keyed by "yyyy-MM", e.g. "2026-11"
    var monthlyOverrides: [String: Double] = [:]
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

    static func shiftMonth(_ date: Date, by offset: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: offset, to: date) ?? date
    }

    static func isSameMonth(_ lhs: Date, _ rhs: Date) -> Bool {
        Calendar.current.isDate(lhs, equalTo: rhs, toGranularity: .month)
    }
}
