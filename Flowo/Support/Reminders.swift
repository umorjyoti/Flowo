import Foundation
import SwiftData
import UserNotifications

/// EMI due-date reminders — rescheduled from scratch whenever the app foregrounds.
enum Reminders {
    static func rescheduleEMIs(context: ModelContext) {
        let loans = ((try? context.fetch(FetchDescriptor<Loan>())) ?? [])
            .filter { $0.deletedAt == nil && !$0.isPaidOff }

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: loans.flatMap {
            ["emi-\($0.id)", "emi-eve-\($0.id)"]
        })
        guard !loans.isEmpty else { return }

        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let cal = Calendar.current
            for loan in loans {
                let due = loan.nextDueDate
                guard due > .now else { continue }

                schedule(center, id: "emi-\(loan.id)",
                         title: "EMI day for \(loan.name) \(loan.emoji)",
                         body: "\(Money.format(loan.emiAmount)) due — pay it and watch your debt-free day move 🏁",
                         at: cal.date(bySettingHour: 9, minute: 0, second: 0, of: due) ?? due)

                if let eve = cal.date(byAdding: .day, value: -1, to: due), eve > .now {
                    schedule(center, id: "emi-eve-\(loan.id)",
                             title: "\(loan.name) EMI tomorrow",
                             body: "\(Money.format(loan.emiAmount)) — only \(loan.emisLeft) left 💪",
                             at: cal.date(bySettingHour: 18, minute: 0, second: 0, of: eve) ?? eve)
                }
            }
        }
    }

    private static func schedule(_ center: UNUserNotificationCenter, id: String, title: String, body: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
