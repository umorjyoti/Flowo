import SwiftUI
import SwiftData
import WidgetKit

@main
struct FlowoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        QuickLogWidget()
        BudgetWidget()
        JarsWidget()
    }
}

// MARK: - Shared data snapshot (fetched fresh per timeline)

struct FlowoSnapshot {
    var spentToday: Double = 0
    var leftToday: Double = 0
    var balance: Double = 0
    var monthSpent: Double = 0
    var monthTotal: Double = 0
    var streak: Int = 0
    var categories: [CategorySlot] = []
    var jars: [JarSlot] = []

    struct CategorySlot: Identifiable {
        let id: String
        let name: String
        let emoji: String
        let colorKey: String
    }

    struct JarSlot: Identifiable {
        let id: String
        let name: String
        let emoji: String
        let colorKey: String
        let saved: Double
        let goal: Double
        var progress: Double { goal > 0 ? min(saved / goal, 1) : 0 }
    }

    @MainActor
    static func load() -> FlowoSnapshot {
        var snap = FlowoSnapshot()
        let context = FlowoStore.container().mainContext
        let settings = AppSettings.shared

        let txns = (try? context.fetch(FetchDescriptor<Txn>())) ?? []
        snap.spentToday = Ledger.spentToday(txns: txns)
        snap.leftToday = Ledger.leftToday(txns: txns, settings: settings)
        let stats = Ledger.stats(for: .now, txns: txns, settings: settings)
        snap.balance = stats.balance
        snap.monthSpent = stats.spent
        snap.monthTotal = stats.openedWith + stats.added
        snap.streak = Ledger.streak(txns: txns)

        let cats = (try? context.fetch(FetchDescriptor<SpendCategory>())) ?? []
        snap.categories = cats
            .filter { $0.deletedAt == nil }
            .sorted { $0.usageCount != $1.usageCount ? $0.usageCount > $1.usageCount : $0.sortOrder < $1.sortOrder }
            .prefix(4)
            .map { .init(id: $0.id.uuidString, name: $0.name, emoji: $0.emoji, colorKey: $0.colorKey) }

        let jars = (try? context.fetch(FetchDescriptor<Jar>())) ?? []
        snap.jars = jars
            .filter { $0.deletedAt == nil }
            .sorted { $0.progress > $1.progress }
            .prefix(3)
            .map { .init(id: $0.id.uuidString, name: $0.name, emoji: $0.emoji, colorKey: $0.colorKey, saved: $0.saved, goal: $0.goal) }

        return snap
    }
}

// MARK: - Quick-log draft state (app-group defaults; written by intents)

enum QuickLogDraft {
    static let kind = "FlowoQuickLog"
    // ponytail: 45s draft window instead of the handoff's 10s — widget re-render
    // latency makes 10s expire mid-typing on real devices.
    static let draftWindow: TimeInterval = 45
    static let confirmWindow: TimeInterval = 2.5

    static var categoryID: String? {
        get { FlowoStore.defaults.string(forKey: "flowoDraftCategoryID") }
        set { FlowoStore.defaults.set(newValue, forKey: "flowoDraftCategoryID") }
    }
    static var amount: String {
        get { FlowoStore.defaults.string(forKey: "flowoDraftAmount") ?? "" }
        set { FlowoStore.defaults.set(newValue, forKey: "flowoDraftAmount") }
    }
    static var expiry: Date {
        get { Date(timeIntervalSince1970: FlowoStore.defaults.double(forKey: "flowoDraftExpiry")) }
        set { FlowoStore.defaults.set(newValue.timeIntervalSince1970, forKey: "flowoDraftExpiry") }
    }
    static var loggedUntil: Date {
        get { Date(timeIntervalSince1970: FlowoStore.defaults.double(forKey: "flowoLoggedUntil")) }
        set { FlowoStore.defaults.set(newValue.timeIntervalSince1970, forKey: "flowoLoggedUntil") }
    }
    static var loggedAmount: Double {
        get { FlowoStore.defaults.double(forKey: "flowoLoggedAmount") }
        set { FlowoStore.defaults.set(newValue, forKey: "flowoLoggedAmount") }
    }
    static var loggedEmoji: String {
        get { FlowoStore.defaults.string(forKey: "flowoLoggedEmoji") ?? "✓" }
        set { FlowoStore.defaults.set(newValue, forKey: "flowoLoggedEmoji") }
    }

    static var isActive: Bool { categoryID != nil && expiry > .now }

    static func clear() {
        categoryID = nil
        amount = ""
        expiry = .distantPast
    }

    static func touch() { expiry = Date.now.addingTimeInterval(draftWindow) }

    static func reload() { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
}
