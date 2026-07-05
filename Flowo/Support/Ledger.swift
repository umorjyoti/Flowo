import Foundation

/// Pure derivations over transactions — balance, month stats, daily budget, streak.
/// Views fetch with @Query and pass rows in; widgets reuse the same math.
enum Ledger {
    static func active(_ txns: [Txn]) -> [Txn] {
        txns.filter { $0.deletedAt == nil }
    }

    struct MonthStats {
        var openedWith: Double
        var added: Double
        var spent: Double
        var balance: Double { openedWith + added - spent }
    }

    /// Month math shown on the hero flip and Insights (opening + added − spent).
    static func stats(for month: Date, txns: [Txn], settings: AppSettings = .shared) -> MonthStats {
        let cal = Calendar.current
        let start = cal.startOfMonth(for: month)
        let end = cal.date(byAdding: .month, value: 1, to: start)!
        let rows = active(txns)

        // Opening = onboarding balance + everything that happened before this month.
        var opened = settings.openingBalance
        for t in rows where t.date < start {
            opened += t.isIncome ? t.amount : -t.amount
        }
        var added = 0.0, spent = 0.0
        for t in rows where t.date >= start && t.date < end {
            if t.isIncome { added += t.amount } else { spent += t.amount }
        }
        return MonthStats(openedWith: opened, added: added, spent: spent)
    }

    static func currentBalance(txns: [Txn], settings: AppSettings = .shared) -> Double {
        stats(for: .now, txns: txns, settings: settings).balance
    }

    static func spentToday(txns: [Txn], now: Date = .now) -> Double {
        let cal = Calendar.current
        return active(txns)
            .filter { !$0.isIncome && cal.isDate($0.date, inSameDayAs: now) }
            .reduce(0) { $0 + $1.amount }
    }

    /// Daily budget, in priority order: explicit daily budget → monthly budget ÷ days →
    /// auto (today's opening balance spread over the days left, the onboarding framing).
    static func dailyAllowance(txns: [Txn], settings: AppSettings = .shared, now: Date = .now) -> Double {
        if settings.dailyBudget > 0 { return settings.dailyBudget }
        let cal = Calendar.current
        if settings.monthlyBudget > 0 {
            return settings.monthlyBudget / Double(cal.daysInMonth(for: now))
        }
        let daysLeft = max(cal.daysInMonth(for: now) - cal.component(.day, from: now) + 1, 1)
        let balanceStartOfToday = currentBalance(txns: txns, settings: settings) + spentToday(txns: txns, now: now)
        return max(balanceStartOfToday / Double(daysLeft), 0)
    }

    /// Month-to-date spend vs the effective monthly budget (explicit, or daily×days).
    static func monthlyBudget(settings: AppSettings = .shared, now: Date = .now) -> Double {
        if settings.monthlyBudget > 0 { return settings.monthlyBudget }
        if settings.dailyBudget > 0 {
            return settings.dailyBudget * Double(Calendar.current.daysInMonth(for: now))
        }
        return 0
    }

    /// "₹987 left in today's budget" (F3 header).
    static func leftToday(txns: [Txn], settings: AppSettings = .shared, now: Date = .now) -> Double {
        dailyAllowance(txns: txns, settings: settings, now: now) - spentToday(txns: txns, now: now)
    }

    /// Streak counts *days logged*, not days under budget (handoff rule) —
    /// consecutive days with at least one entry, ending today or yesterday.
    static func streak(txns: [Txn], now: Date = .now) -> Int {
        let cal = Calendar.current
        let loggedDays = Set(active(txns).map { cal.startOfDay(for: $0.date) })
        guard !loggedDays.isEmpty else { return 0 }

        var day = cal.startOfDay(for: now)
        if !loggedDays.contains(day) {
            // today not logged yet — streak still alive if yesterday was
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: day),
                  loggedDays.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while loggedDays.contains(day) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    /// Spend per category for a month, sorted descending (Insights bars).
    static func categoryTotals(for month: Date, txns: [Txn]) -> [(name: String, emoji: String, colorKey: String, total: Double)] {
        let cal = Calendar.current
        let start = cal.startOfMonth(for: month)
        let end = cal.date(byAdding: .month, value: 1, to: start)!
        var totals: [String: (emoji: String, colorKey: String, total: Double)] = [:]
        for t in active(txns) where !t.isIncome && t.date >= start && t.date < end {
            var row = totals[t.categoryName] ?? (t.categoryEmoji, t.categoryColorKey, 0)
            row.total += t.amount
            totals[t.categoryName] = row
        }
        return totals
            .map { (name: $0.key, emoji: $0.value.emoji, colorKey: $0.value.colorKey, total: $0.value.total) }
            .sorted { $0.total > $1.total }
    }

    /// Round-up amount for a spend: distance to the next multiple of `unit` (0 if already exact).
    static func roundUp(_ amount: Double, unit: Double) -> Double {
        guard unit > 0, amount > 0 else { return 0 }
        let next = (amount / unit).rounded(.up) * unit
        return max(next - amount, 0)
    }
}
