import Foundation
import UserNotifications

// MARK: - Smart Trial Notification Manager
class TrialNotificationManager {
    static let shared = TrialNotificationManager()
    private let notificationManager = NotificationManager.shared

    /// Upper bound used when clearing engagement reminders, so a shorter trial
    /// still cleans up ids scheduled by an older/longer trial configuration.
    private static let maxEngagementDays = 14

    /// Welcome nudges, scheduled when the couple allows notifications during
    /// onboarding. They say nothing about a trial: at that point nobody has
    /// started one yet.
    func scheduleEngagementOnlyNotifications(days: Int = 3) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: engagementIds + Self.legacyTrialIds)
        scheduleEngagementNotifications(trialDays: max(1, days))
    }

    private func scheduleEngagementNotifications(trialDays: Int) {
        let engagementMessages = [
            String(localized: "Welcome to BridePlan! Ready to start planning your perfect day? 💕"),
            String(localized: "Your wedding countdown has begun! Check your timeline today ✨"),
            String(localized: "How's your budget looking? Track your spending with ease 💰"),
            String(localized: "Don't forget to add your guests! Manage RSVPs effortlessly 👥"),
            String(localized: "Tasks keeping you organized? Mark off what you've completed ✅"),
            String(localized: "Your wedding plans are coming together beautifully! 🌸")
        ]

        // One per full day of the trial, never more than we have copy for.
        let lastDay = min(max(trialDays, 1), engagementMessages.count)
        for day in 1...lastDay {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Your Wedding Planning Journey")
            content.body = engagementMessages[day - 1]
            content.sound = .default
            content.categoryIdentifier = "ENGAGEMENT"

            // Schedule for 7 PM each day
            let triggerDate = Calendar.current.date(byAdding: .day, value: day, to: Date())!
            var dateComponents = Calendar.current.dateComponents([.year, .month, .day], from: triggerDate)
            dateComponents.hour = 19
            dateComponents.minute = 0

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
            let request = UNNotificationRequest(
                identifier: "engagement_day_\(day)",
                content: content,
                trigger: trigger
            )

            UNUserNotificationCenter.current().add(request)
        }
    }

    /// The one reminder onboarding promises: the day before a started trial
    /// turns into a paid plan. 25 hours ahead, because Apple asks for
    /// cancellations at least 24 hours before the renewal.
    func scheduleTrialEndReminder(trialEnd: Date, now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.trialEndId])

        let lead = trialEnd.addingTimeInterval(-25 * 60 * 60).timeIntervalSince(now)
        guard lead > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "Your Free Trial Ends Soon")
        content.body = String(localized: "Your trial ends tomorrow. Keep planning your perfect wedding day! 🎊")
        content.sound = .default
        content.categoryIdentifier = "TRIAL_REMINDER"

        center.add(UNNotificationRequest(
            identifier: Self.trialEndId,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: lead, repeats: false)
        ))
    }

    private static let trialEndId = "trial_end_reminder"

    /// Up to 1.7 these were scheduled during onboarding, for people who had not
    /// started a trial, and deleted for everyone who did.
    private static let legacyTrialIds = ["trial_reminder_main", "trial_reminder_final"]

    func cancelLegacyTrialReminders() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: Self.legacyTrialIds)
    }

    private var engagementIds: [String] {
        (1...Self.maxEngagementDays).map { "engagement_day_\($0)" }
    }
}
