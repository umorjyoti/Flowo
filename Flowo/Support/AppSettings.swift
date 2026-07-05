import Foundation
import Observation

/// App-group-backed settings so widgets read the same values.
/// ponytail: plain didSet persistence, no property wrapper machinery.
@Observable
final class AppSettings {
    static let shared = AppSettings()
    private let d = FlowoStore.defaults

    var onboarded: Bool { didSet { d.set(onboarded, forKey: "onboarded") } }
    var currencyCode: String { didSet { d.set(currencyCode, forKey: "currencyCode") } }
    var openingBalance: Double { didSet { d.set(openingBalance, forKey: "openingBalance") } }
    /// Month the opening balance applies from (start of month).
    var openingDate: Date { didSet { d.set(openingDate.timeIntervalSince1970, forKey: "openingDate") } }
    var userName: String { didSet { d.set(userName, forKey: "userName") } }

    var roundUpEnabled: Bool { didSet { d.set(roundUpEnabled, forKey: "roundUpEnabled") } }
    var roundUpJarID: String { didSet { d.set(roundUpJarID, forKey: "roundUpJarID") } }
    var roundUpUnit: Double { didSet { d.set(roundUpUnit, forKey: "roundUpUnit") } }

    /// "system" | "light" | "dark" (profile override per F8).
    var themeOverride: String { didSet { d.set(themeOverride, forKey: "themeOverride") } }
    var appLockEnabled: Bool { didSet { d.set(appLockEnabled, forKey: "appLockEnabled") } }

    /// Highest streak length already rewarded (so each milestone pays out once).
    var lastRewardedStreak: Int { didSet { d.set(lastRewardedStreak, forKey: "lastRewardedStreak") } }

    // Single financial goal (ponytail: settings fields, not a model — one goal at a time).
    var goalName: String { didSet { d.set(goalName, forKey: "goalName") } }
    var goalAmount: Double { didSet { d.set(goalAmount, forKey: "goalAmount") } }
    var goalDate: Date? { didSet { d.set(goalDate?.timeIntervalSince1970 ?? 0, forKey: "goalDate") } }

    // Explicit budgets (0 = auto: derive daily from balance ÷ days left, per onboarding).
    var dailyBudget: Double { didSet { d.set(dailyBudget, forKey: "dailyBudget") } }
    var monthlyBudget: Double { didSet { d.set(monthlyBudget, forKey: "monthlyBudget") } }

    /// Home balance masked until revealed with Face ID; persists across launches.
    var balanceHidden: Bool { didSet { d.set(balanceHidden, forKey: "balanceHidden") } }

    private init() {
        onboarded = d.bool(forKey: "onboarded")
        currencyCode = d.string(forKey: "currencyCode") ?? "INR"
        openingBalance = d.double(forKey: "openingBalance")
        let t = d.double(forKey: "openingDate")
        openingDate = t > 0 ? Date(timeIntervalSince1970: t) : Calendar.current.startOfMonth(for: .now)
        userName = d.string(forKey: "userName") ?? ""
        roundUpEnabled = d.bool(forKey: "roundUpEnabled")
        roundUpJarID = d.string(forKey: "roundUpJarID") ?? ""
        roundUpUnit = d.object(forKey: "roundUpUnit") != nil ? d.double(forKey: "roundUpUnit") : 50
        themeOverride = d.string(forKey: "themeOverride") ?? "system"
        appLockEnabled = d.bool(forKey: "appLockEnabled")
        lastRewardedStreak = d.integer(forKey: "lastRewardedStreak")
        goalName = d.string(forKey: "goalName") ?? ""
        goalAmount = d.double(forKey: "goalAmount")
        let g = d.double(forKey: "goalDate")
        goalDate = g > 0 ? Date(timeIntervalSince1970: g) : nil
        dailyBudget = d.double(forKey: "dailyBudget")
        monthlyBudget = d.double(forKey: "monthlyBudget")
        balanceHidden = d.bool(forKey: "balanceHidden")
    }
}

extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? date
    }

    func daysInMonth(for date: Date) -> Int {
        range(of: .day, in: .month, for: date)?.count ?? 30
    }
}
