import SwiftUI
import WidgetKit

// MARK: - Bundle

@main
struct BridePlanWidgetBundle: WidgetBundle {
    var body: some Widget {
        WeddingCountdownWidget()
    }
}

// MARK: - Timeline

struct WeddingCountdownEntry: TimelineEntry {
    let date: Date
    /// `nil` until the app has stored a wedding (fresh install, onboarding
    /// not finished) — the widget then asks the user to open the app.
    let snapshot: WeddingWidgetSnapshot?
}

/// Reads the family from the widget environment and hands everything to the
/// shared, parameter-driven view (which the app can also render in debug).
struct WeddingCountdownEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WeddingCountdownEntry

    var body: some View {
        WeddingCountdownView(snapshot: entry.snapshot, now: entry.date, family: family)
            .containerBackground(for: .widget) { WeddingCountdownView.paper }
    }
}

struct WeddingCountdownProvider: TimelineProvider {
    /// Shown in the widget gallery and while the first timeline loads.
    static var sample: WeddingWidgetSnapshot {
        WeddingWidgetSnapshot(
            coupleNames: "Emma & James",
            weddingDate: Calendar.current.date(byAdding: .day, value: 180, to: Date()) ?? Date(),
            totalTasks: 27,
            completedTasks: 9,
            nextTaskTitle: String(localized: "Send the invitations"),
            nextTaskDue: nil
        )
    }

    func placeholder(in context: Context) -> WeddingCountdownEntry {
        WeddingCountdownEntry(date: Date(), snapshot: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (WeddingCountdownEntry) -> Void) {
        let stored = WeddingWidgetSnapshot.load()
        completion(WeddingCountdownEntry(date: Date(), snapshot: stored ?? (context.isPreview ? Self.sample : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeddingCountdownEntry>) -> Void) {
        let snapshot = WeddingWidgetSnapshot.load()
        let calendar = Calendar.current
        let now = Date()

        // The number only changes at midnight, so one entry per day is exact
        // and costs nothing: today, then the next two weeks of midnights.
        var entries = [WeddingCountdownEntry(date: now, snapshot: snapshot)]
        let startOfToday = calendar.startOfDay(for: now)
        for offset in 1...14 {
            if let midnight = calendar.date(byAdding: .day, value: offset, to: startOfToday) {
                entries.append(WeddingCountdownEntry(date: midnight, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Widget

struct WeddingCountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WeddingWidgetSnapshot.widgetKind, provider: WeddingCountdownProvider()) { entry in
            WeddingCountdownEntryView(entry: entry)
        }
        .configurationDisplayName(Text("Wedding Countdown"))
        .description(Text("The days until your wedding and what is next on your plan."))
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ])
    }
}
