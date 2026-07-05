import Foundation
import SwiftData

// ponytail: sync-readiness = UUID id + updatedAt + deletedAt (soft delete) on every model.
// Shapes stay flat/Mongo-friendly so a backend can bolt on later; no other abstraction.

enum FlowoStore {
    static let appGroupID = "group.com.umorjyoti.flowo"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static let schema = Schema([
        Txn.self, SpendCategory.self,
        Jar.self, JarEntry.self,
        Loan.self, EmiPayment.self,
        Investment.self,
    ])

    /// One container per process — opening the same sqlite twice within a process
    /// (which the widget's timeline + intents did) crashes SwiftData and blanks the widget.
    static let shared: ModelContainer = container()

    static func container(inMemory: Bool = false) -> ModelContainer {
        let config: ModelConfiguration
        if inMemory {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            config = ModelConfiguration(schema: schema, url: base.appendingPathComponent("Flowo.sqlite"))
        } else {
            config = ModelConfiguration(schema: schema) // previews / missing entitlement
        }
        if let c = try? ModelContainer(for: schema, configurations: [config]) {
            return c
        }
        // Never crash a widget/app over store init — fall back to in-memory.
        return try! ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }
}

// MARK: - Transactions

@Model
final class Txn {
    @Attribute(.unique) var id: UUID
    var amount: Double
    var isIncome: Bool
    var categoryName: String
    var categoryEmoji: String
    var categoryColorKey: String
    var note: String
    var date: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(
        amount: Double,
        isIncome: Bool = false,
        categoryName: String,
        categoryEmoji: String,
        categoryColorKey: String = "lavender",
        note: String = "",
        date: Date = .now
    ) {
        self.id = UUID()
        self.amount = amount
        self.isIncome = isIncome
        self.categoryName = categoryName
        self.categoryEmoji = categoryEmoji
        self.categoryColorKey = categoryColorKey
        self.note = note
        self.date = date
        self.updatedAt = .now
    }
}

@Model
final class SpendCategory {
    @Attribute(.unique) var id: UUID
    var name: String
    var emoji: String
    var colorKey: String // pink | sand | blue | mint | lavender | peach
    var usageCount: Int  // ranks widget slots + chip order
    var sortOrder: Int
    var updatedAt: Date
    var deletedAt: Date?

    init(name: String, emoji: String, colorKey: String, sortOrder: Int, usageCount: Int = 0) {
        self.id = UUID()
        self.name = name
        self.emoji = emoji
        self.colorKey = colorKey
        self.sortOrder = sortOrder
        self.usageCount = usageCount
        self.updatedAt = .now
    }

    /// Design defaults (F3): treats, food, transit, shopping, other.
    static func seedDefaults(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<SpendCategory>())) ?? 0
        guard existing == 0 else { return }
        let defaults: [(String, String, String)] = [
            ("treats", "🧋", "pink"),
            ("food", "🍔", "sand"),
            ("transit", "🚇", "blue"),
            ("shopping", "🛍️", "mint"),
            ("other", "✨", "lavender"),
        ]
        for (i, c) in defaults.enumerated() {
            context.insert(SpendCategory(name: c.0, emoji: c.1, colorKey: c.2, sortOrder: i))
        }
    }
}

// MARK: - Jars

@Model
final class Jar {
    @Attribute(.unique) var id: UUID
    var name: String
    var emoji: String
    var colorKey: String // mint | lavender | peach | pink | blue
    var goal: Double
    var targetDate: Date?
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \JarEntry.jar) var entries: [JarEntry] = []

    init(name: String, emoji: String, colorKey: String = "mint", goal: Double, targetDate: Date? = nil) {
        self.id = UUID()
        self.name = name
        self.emoji = emoji
        self.colorKey = colorKey
        self.goal = goal
        self.targetDate = targetDate
        self.createdAt = .now
        self.updatedAt = .now
    }

    var saved: Double {
        entries.filter { $0.deletedAt == nil }.reduce(0) { $0 + $1.amount }
    }

    var progress: Double {
        goal > 0 ? min(max(saved / goal, 0), 1) : 0
    }

    /// "₹115/day tucks this away by december" framing.
    var perDayToTarget: Double? {
        guard let targetDate, targetDate > .now, goal > saved else { return nil }
        let days = max(Calendar.current.dateComponents([.day], from: .now, to: targetDate).day ?? 1, 1)
        return (goal - saved) / Double(days)
    }
}

enum JarEntryKind: String {
    case manual, roundup, streak, withdraw
}

@Model
final class JarEntry {
    @Attribute(.unique) var id: UUID
    var amount: Double // negative for withdrawals
    var kindRaw: String
    var note: String
    var date: Date
    var updatedAt: Date
    var deletedAt: Date?
    var jar: Jar?

    init(amount: Double, kind: JarEntryKind, note: String = "", date: Date = .now) {
        self.id = UUID()
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.note = note
        self.date = date
        self.updatedAt = .now
    }

    var kind: JarEntryKind { JarEntryKind(rawValue: kindRaw) ?? .manual }
}

// MARK: - Loans

enum LoanKind: String {
    case loan, card // card = credit-card bill

    var noun: String { self == .card ? "bill" : "EMI" }
    var icon: String { self == .card ? "creditcard.fill" : "building.columns.fill" }
    var title: String { self == .card ? "credit cards" : "loans" }
}

@Model
final class Loan {
    @Attribute(.unique) var id: UUID
    var name: String
    var emoji: String
    var kindRaw: String
    var originalAmount: Double // "left to pay" when the loan was added
    var emiAmount: Double
    var startDate: Date // anchors the monthly due day
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \EmiPayment.loan) var payments: [EmiPayment] = []

    init(name: String, emoji: String = "📱", kind: LoanKind = .loan, originalAmount: Double, emiAmount: Double, startDate: Date = .now) {
        self.id = UUID()
        self.name = name
        self.emoji = emoji
        self.kindRaw = kind.rawValue
        self.originalAmount = originalAmount
        self.emiAmount = emiAmount
        self.startDate = startDate
        self.createdAt = .now
        self.updatedAt = .now
    }

    var kind: LoanKind { LoanKind(rawValue: kindRaw) ?? .loan }
    var isCard: Bool { kind == .card }

    var activePayments: [EmiPayment] {
        payments.filter { $0.deletedAt == nil }.sorted { $0.date < $1.date }
    }

    var paidTotal: Double { activePayments.reduce(0) { $0 + $1.amount } }
    var remaining: Double { max(originalAmount - paidTotal, 0) }
    var percentPaid: Double { originalAmount > 0 ? min(paidTotal / originalAmount, 1) : 0 }
    var isPaidOff: Bool { remaining <= 0.005 }

    var totalEMIs: Int { emiAmount > 0 ? Int(ceil(originalAmount / emiAmount)) : 0 }
    var emisLeft: Int { emiAmount > 0 ? Int(ceil(remaining / emiAmount)) : 0 }
    var emisPaidCount: Int { activePayments.count }

    /// Next unpaid due date: startDate's day-of-month, first occurrence after the last payment (or today).
    var nextDueDate: Date {
        let cal = Calendar.current
        let anchor = activePayments.last?.date ?? max(startDate, .now)
        return cal.date(byAdding: .month, value: 1, to: anchor) ?? anchor
    }

    /// The freedom date the whole flow celebrates.
    var debtFreeDate: Date {
        guard emisLeft > 0 else { return activePayments.last?.date ?? .now }
        return Calendar.current.date(byAdding: .month, value: emisLeft - 1, to: nextDueDate) ?? nextDueDate
    }

    /// "pay ₹X extra this month → free N days sooner" nudge.
    func daysSooner(extra: Double) -> Int {
        guard emiAmount > 0, remaining > extra, extra > 0 else { return 0 }
        let now = emisLeft
        let after = Int(ceil((remaining - extra) / emiAmount))
        let months = now - after
        guard months > 0 else {
            // partial-month effect: pro-rate days within the final EMI
            let fraction = extra / emiAmount
            return Int(fraction * 30)
        }
        return months * 30
    }
}

// MARK: - Investments

@Model
final class Investment {
    @Attribute(.unique) var id: UUID
    var name: String
    var emoji: String
    var kindRaw: String // stocks | mutual fund | gold | fd | crypto | other
    var invested: Double
    var currentValue: Double
    var createdAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(name: String, emoji: String = "📈", kind: String = "stocks", invested: Double, currentValue: Double? = nil) {
        self.id = UUID()
        self.name = name
        self.emoji = emoji
        self.kindRaw = kind
        self.invested = invested
        self.currentValue = currentValue ?? invested
        self.createdAt = .now
        self.updatedAt = .now
    }

    var gain: Double { currentValue - invested }
    var gainPercent: Double { invested > 0 ? gain / invested * 100 : 0 }

    static let kinds: [(key: String, emoji: String)] = [
        ("stocks", "📈"), ("mutual fund", "🪴"), ("gold", "🪙"),
        ("fd", "🏦"), ("crypto", "🪐"), ("other", "✨"),
    ]
}

@Model
final class EmiPayment {
    @Attribute(.unique) var id: UUID
    var amount: Double
    var date: Date
    var updatedAt: Date
    var deletedAt: Date?
    var loan: Loan?

    init(amount: Double, date: Date = .now) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.updatedAt = .now
    }
}
