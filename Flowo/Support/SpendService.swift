import Foundation
import SwiftData
import WidgetKit

/// Single write-path for money actions — the app sheet, swipe actions, and
/// widget intents all route here so streaks/round-ups behave identically.
enum SpendService {
    // MARK: Spends

    @discardableResult
    static func logSpend(
        amount: Double,
        category: SpendCategory,
        note: String = "",
        date: Date = .now,
        context: ModelContext,
        settings: AppSettings = .shared
    ) -> Txn {
        let txn = Txn(
            amount: amount,
            categoryName: category.name,
            categoryEmoji: category.emoji,
            categoryColorKey: category.colorKey,
            note: note,
            date: date
        )
        context.insert(txn)
        category.usageCount += 1
        category.updatedAt = .now

        applyRoundUp(for: amount, context: context, settings: settings)
        rewardStreakIfNeeded(context: context, settings: settings)

        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return txn
    }

    @discardableResult
    static func logIncome(amount: Double, note: String = "", date: Date = .now, context: ModelContext) -> Txn {
        let txn = Txn(amount: amount, isIncome: true, categoryName: "added", categoryEmoji: "💸", categoryColorKey: "mint", note: note, date: date)
        context.insert(txn)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return txn
    }

    /// Soft delete (undo-able from toast).
    static func delete(_ txn: Txn, context: ModelContext) {
        txn.deletedAt = .now
        txn.updatedAt = .now
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func recategorise(_ txn: Txn, to category: SpendCategory, context: ModelContext) {
        txn.categoryName = category.name
        txn.categoryEmoji = category.emoji
        txn.categoryColorKey = category.colorKey
        txn.updatedAt = .now
        category.usageCount += 1
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func restore(_ txn: Txn, context: ModelContext) {
        txn.deletedAt = nil
        txn.updatedAt = .now
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Jars

    // ponytail: manual top-ups/withdrawals are real money moves so they create paired
    // Txns and shift the balance; round-ups + streak rewards are motivational sugar
    // and stay virtual (jar-only). Revisit if users want round-ups debited for real.

    static func topUpJar(_ jar: Jar, amount: Double, context: ModelContext) {
        let entry = JarEntry(amount: amount, kind: .manual)
        entry.jar = jar
        context.insert(entry)
        jar.updatedAt = .now
        let txn = Txn(amount: amount, categoryName: "jar · \(jar.name)", categoryEmoji: jar.emoji, categoryColorKey: jar.colorKey, note: "top-up")
        context.insert(txn)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func withdrawJar(_ jar: Jar, amount: Double, context: ModelContext) {
        let entry = JarEntry(amount: -amount, kind: .withdraw)
        entry.jar = jar
        context.insert(entry)
        jar.updatedAt = .now
        let txn = Txn(amount: amount, isIncome: true, categoryName: "jar · \(jar.name)", categoryEmoji: jar.emoji, categoryColorKey: jar.colorKey, note: "withdrawal")
        context.insert(txn)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Loans

    /// Records the EMI and the matching expense txn. Returns the payment.
    @discardableResult
    static func payEMI(loan: Loan, amount: Double? = nil, context: ModelContext) -> EmiPayment {
        let value = min(amount ?? loan.emiAmount, loan.remaining)
        let payment = EmiPayment(amount: value)
        payment.loan = loan
        context.insert(payment)
        loan.updatedAt = .now
        let txn = Txn(amount: value, categoryName: "emi · \(loan.name)", categoryEmoji: loan.emoji, categoryColorKey: "peach", note: "EMI #\(loan.emisPaidCount)")
        context.insert(txn)
        try? context.save()
        WidgetCenter.shared.reloadAllTimelines()
        return payment
    }

    // MARK: Engine internals

    private static func applyRoundUp(for amount: Double, context: ModelContext, settings: AppSettings) {
        guard settings.roundUpEnabled,
              let jarID = UUID(uuidString: settings.roundUpJarID) else { return }
        let up = Ledger.roundUp(amount, unit: settings.roundUpUnit)
        guard up > 0 else { return }
        var descriptor = FetchDescriptor<Jar>(predicate: #Predicate { $0.id == jarID })
        descriptor.fetchLimit = 1
        guard let jar = try? context.fetch(descriptor).first, jar.deletedAt == nil else { return }
        let entry = JarEntry(amount: up, kind: .roundup, note: "round-up")
        entry.jar = jar
        context.insert(entry)
        jar.updatedAt = .now
    }

    /// Every 5-day logging streak drops a small reward into the round-up jar
    /// (or the first jar). Each milestone pays once.
    private static func rewardStreakIfNeeded(context: ModelContext, settings: AppSettings) {
        let txns = (try? context.fetch(FetchDescriptor<Txn>())) ?? []
        let streak = Ledger.streak(txns: txns) + 1 // +1: current txn not saved yet
        guard streak > 0, streak % 5 == 0, streak > settings.lastRewardedStreak else { return }

        let jars = (try? context.fetch(FetchDescriptor<Jar>())) ?? []
        let target = jars.first { $0.id.uuidString == settings.roundUpJarID && $0.deletedAt == nil }
            ?? jars.first { $0.deletedAt == nil }
        guard let jar = target else { return }

        // ponytail: flat 100 currency units per milestone; make configurable if asked
        let entry = JarEntry(amount: 100, kind: .streak, note: "streak reward · \(streak) days")
        entry.jar = jar
        context.insert(entry)
        jar.updatedAt = .now
        settings.lastRewardedStreak = streak
    }
}
