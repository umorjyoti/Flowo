import Foundation

enum Money {
    static let currencies: [(code: String, symbol: String)] = [
        ("INR", "₹"), ("USD", "$"), ("EUR", "€"), ("GBP", "£"),
    ]

    static func symbol(_ code: String = AppSettings.shared.currencyCode) -> String {
        currencies.first { $0.code == code }?.symbol ?? code
    }

    private static func formatter(_ code: String) -> NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        // Indian digit grouping (1,00,000) for INR; western otherwise.
        f.locale = Locale(identifier: code == "INR" ? "en_IN" : "en_US")
        return f
    }

    /// "₹42,318" — whole rupees, currency symbol, no decimals (per design).
    static func format(_ amount: Double, code: String = AppSettings.shared.currencyCode) -> String {
        let n = formatter(code).string(from: NSNumber(value: (amount).rounded())) ?? "0"
        return symbol(code) + n
    }

    /// "−₹180" / "+₹2,000" — signed for transaction rows.
    static func signed(_ amount: Double, isIncome: Bool, code: String = AppSettings.shared.currencyCode) -> String {
        (isIncome ? "+" : "−") + format(abs(amount), code: code)
    }

    /// "₹16k" — compact for tight cards/widgets.
    static func compact(_ amount: Double, code: String = AppSettings.shared.currencyCode) -> String {
        let a = abs(amount)
        if a >= 10_000_000 { return symbol(code) + String(format: "%.1fcr", a / 10_000_000) }
        if a >= 100_000 { return symbol(code) + String(format: "%.1fL", a / 100_000).replacingOccurrences(of: ".0L", with: "L") }
        if a >= 1_000 { return symbol(code) + String(format: "%.1fk", a / 1_000).replacingOccurrences(of: ".0k", with: "k") }
        return format(a, code: code)
    }
}
