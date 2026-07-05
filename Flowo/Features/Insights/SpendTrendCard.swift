import SwiftUI
import Charts

// MARK: - Spending over time — bar chart with a period selector

struct SpendTrendCard: View {
    let txns: [Txn]
    @State private var period: TrendPeriod = .week

    private var buckets: [SpendBucket] { period.buckets(from: txns) }
    private var total: Double { buckets.reduce(0) { $0 + $1.amount } }
    private var peak: Double { max(buckets.map(\.amount).max() ?? 0, 1) }

    var body: some View {
        SoftCard(radius: 26, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("spending over time").nunito(15, .black).foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(Money.format(total)) total").nunito(12, .heavy).foregroundStyle(Palette.inkSoft)
                }

                periodPicker

                if total == 0 {
                    Text("nothing spent in this window — clean slate")
                        .nunito(12.5, .semibold).foregroundStyle(Palette.inkFaint)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    chart
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var periodPicker: some View {
        HStack(spacing: 8) {
            ForEach(TrendPeriod.allCases, id: \.self) { p in
                Button {
                    Haptics.selection()
                    withAnimation(.springFast) { period = p }
                } label: {
                    PillChip(label: p.label, selected: period == p)
                }
                .buttonStyle(.pressable)
            }
        }
    }

    private var chart: some View {
        Chart(buckets) { bucket in
            BarMark(
                x: .value("period", bucket.label),
                y: .value("spent", bucket.amount),
                width: .fixed(period.barWidth)
            )
            .foregroundStyle(Palette.lavender.gradient)
            .cornerRadius(6)
            .annotation(position: .top, spacing: 3) {
                if bucket.amount >= peak * 0.85 {
                    Text(Money.compact(bucket.amount))
                        .nunito(9, .heavy).foregroundStyle(Palette.inkSoft)
                }
            }
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let label = value.as(String.self) {
                        Text(label).font(Fonts.nunito(9.5, .bold)).foregroundStyle(Palette.inkFaint)
                    }
                }
            }
        }
        .frame(height: 140)
    }
}

// MARK: - Model

struct SpendBucket: Identifiable {
    let id = UUID()
    let label: String
    let amount: Double
}

enum TrendPeriod: CaseIterable {
    case week, month, sixMonths, year

    var label: String {
        switch self {
        case .week: "7 days"
        case .month: "4 weeks"
        case .sixMonths: "6 months"
        case .year: "1 year"
        }
    }

    var barWidth: CGFloat {
        switch self {
        case .week: 22
        case .month: 34
        case .sixMonths: 26
        case .year: 14
        }
    }

    /// Expense totals bucketed into the period's grid, oldest → newest.
    func buckets(from txns: [Txn], now: Date = .now) -> [SpendBucket] {
        let cal = Calendar.current
        let spends = txns.filter { $0.deletedAt == nil && !$0.isIncome }

        func sum(in range: Range<Date>) -> Double {
            spends.filter { $0.date >= range.lowerBound && $0.date < range.upperBound }
                .reduce(0) { $0 + $1.amount }
        }

        switch self {
        case .week:
            let start = cal.startOfDay(for: now)
            return (0..<7).reversed().map { back in
                let day = cal.date(byAdding: .day, value: -back, to: start)!
                let next = cal.date(byAdding: .day, value: 1, to: day)!
                return SpendBucket(label: day.formatted(.dateTime.weekday(.narrow)), amount: sum(in: day..<next))
            }
        case .month:
            let startOfWeek = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            return (0..<4).reversed().map { back in
                let wk = cal.date(byAdding: .weekOfYear, value: -back, to: startOfWeek)!
                let next = cal.date(byAdding: .weekOfYear, value: 1, to: wk)!
                let label = back == 0 ? "this" : "\(back)w"
                return SpendBucket(label: label, amount: sum(in: wk..<next))
            }
        case .sixMonths:
            return monthBuckets(count: 6, now: now, cal: cal, sum: sum)
        case .year:
            return monthBuckets(count: 12, now: now, cal: cal, sum: sum)
        }
    }

    private func monthBuckets(count: Int, now: Date, cal: Calendar, sum: (Range<Date>) -> Double) -> [SpendBucket] {
        let startOfMonth = cal.startOfMonth(for: now)
        return (0..<count).reversed().map { back in
            let m = cal.date(byAdding: .month, value: -back, to: startOfMonth)!
            let next = cal.date(byAdding: .month, value: 1, to: m)!
            return SpendBucket(label: m.formatted(.dateTime.month(.narrow)), amount: sum(m..<next))
        }
    }
}
