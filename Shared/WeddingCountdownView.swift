import SwiftUI
import WidgetKit

// MARK: - Style

private enum WidgetStyle {
    static let ink = Color(red: 0.17, green: 0.17, blue: 0.17)        // 2C2C2C
    static let inkSoft = Color(red: 0.42, green: 0.42, blue: 0.42)    // 6B6B6B
    static let accent = Color(red: 0.65, green: 0.53, blue: 0.49)     // A5877C
    static let blush = Color(red: 0.83, green: 0.71, blue: 0.66)      // D4B5A9
    static let paperTop = Color(red: 0.98, green: 0.97, blue: 0.95)   // FAF8F3
    static let paperBottom = Color(red: 0.96, green: 0.93, blue: 0.90) // F5EEE6
    static let track = Color(red: 0.91, green: 0.87, blue: 0.83)

    static var paper: LinearGradient {
        LinearGradient(colors: [paperTop, paperBottom], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Views

/// The countdown widget's content for every supported family.
///
/// Lives in `Shared/` and takes the family as a parameter (instead of reading
/// it from the widget environment) so the app can render the exact same views
/// in its debug gallery.
struct WeddingCountdownView: View {
    let snapshot: WeddingWidgetSnapshot?
    var now: Date = Date()
    let family: WidgetFamily

    /// The widget's background, applied by the host (container background in
    /// the extension, a plain fill in the debug gallery).
    static var paper: LinearGradient { WidgetStyle.paper }

    private var daysToGo: Int { snapshot?.daysToGo(from: now) ?? 0 }

    var body: some View {
        switch family {
        case .systemMedium: medium
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        default: small
        }
    }

    // MARK: Countdown wording

    /// What the big number is: days to go before the day, days married after.
    private var number: String { "\(abs(daysToGo))" }

    private var caption: LocalizedStringKey {
        if daysToGo < 0 { return "days married" }
        return "days to go"
    }

    private var isWeddingDay: Bool { snapshot != nil && daysToGo == 0 }

    /// One spoken sentence for VoiceOver, e.g. "180 days to go".
    private var spokenCountdown: Text {
        if isWeddingDay { return Text("Today is the day") }
        return Text(verbatim: number) + Text(verbatim: " ") + Text(caption)
    }

    // MARK: Home Screen, small

    private var small: some View {
        Group {
            if let snapshot {
                VStack(spacing: 2) {
                    Text(snapshot.coupleNames)
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .foregroundStyle(WidgetStyle.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 0)

                    countdownBlock(numberSize: 52)

                    Spacer(minLength: 0)

                    progressBar(snapshot)
                }
            } else {
                emptyState
            }
        }
    }

    // MARK: Home Screen, medium

    private var medium: some View {
        Group {
            if let snapshot {
                HStack(spacing: 16) {
                    VStack(spacing: 2) {
                        countdownBlock(numberSize: 54)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(snapshot.coupleNames)
                            .font(.system(size: 15, weight: .semibold, design: .serif))
                            .foregroundStyle(WidgetStyle.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Text(snapshot.weddingDate, format: .dateTime.day().month(.wide).year())
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(WidgetStyle.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Spacer(minLength: 0)

                        if let next = snapshot.nextTaskTitle, !next.isEmpty, daysToGo > 0 {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Image(systemName: "circle")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(WidgetStyle.accent)
                                Text(next)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(WidgetStyle.ink)
                                    .lineLimit(2)
                            }
                        }

                        progressBar(snapshot)

                        Text("\(snapshot.completedTasks) of \(snapshot.totalTasks) tasks")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(WidgetStyle.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                emptyState
            }
        }
    }

    // MARK: Lock Screen

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if snapshot == nil {
                Image(systemName: "heart")
                    .font(.system(size: 20, weight: .medium))
            } else if isWeddingDay {
                Image(systemName: "heart.fill")
                    .font(.system(size: 22, weight: .medium))
            } else {
                VStack(spacing: -1) {
                    Text(verbatim: number)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Image(systemName: "heart.fill")
                        .font(.system(size: 8))
                }
                .padding(.horizontal, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenCountdown)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let snapshot {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 10))
                    Text(snapshot.coupleNames)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }
                .widgetAccentable()

                if isWeddingDay {
                    Text("Today is the day")
                        .font(.system(size: 15, weight: .semibold))
                } else {
                    (Text(verbatim: number).font(.system(size: 15, weight: .bold))
                     + Text(verbatim: " ")
                     + Text(caption).font(.system(size: 15, weight: .medium)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                if let next = snapshot.nextTaskTitle, !next.isEmpty, daysToGo > 0 {
                    Text(next)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                Text("Open BridePlan to set your wedding date")
                    .font(.system(size: 13, weight: .medium))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Group {
            if snapshot == nil {
                Label { Text(verbatim: "BridePlan") } icon: { Image(systemName: "heart") }
            } else if isWeddingDay {
                Label { Text("Today is the day") } icon: { Image(systemName: "heart.fill") }
            } else {
                Label {
                    Text(verbatim: number) + Text(verbatim: " ") + Text(caption)
                } icon: {
                    Image(systemName: "heart.fill")
                }
            }
        }
    }

    // MARK: Pieces

    private func countdownBlock(numberSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            if isWeddingDay {
                Image(systemName: "heart.fill")
                    .font(.system(size: numberSize * 0.62))
                    .foregroundStyle(WidgetStyle.accent)
                    .padding(.bottom, 4)
                Text("Today is the day")
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .foregroundStyle(WidgetStyle.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            } else {
                Text(verbatim: number)
                    .font(.system(size: numberSize, weight: .light, design: .serif))
                    .foregroundStyle(WidgetStyle.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                Text(caption)
                    .font(.system(size: 12, weight: .regular, design: .serif))
                    .foregroundStyle(WidgetStyle.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenCountdown)
    }

    private func progressBar(_ snapshot: WeddingWidgetSnapshot) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WidgetStyle.track)
                Capsule()
                    .fill(WidgetStyle.accent)
                    .frame(width: max(4, geo.size.width * snapshot.progress))
            }
        }
        .frame(height: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Int((snapshot.progress * 100).rounded()))% planned"))
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "heart")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(WidgetStyle.accent)
            Text("Open BridePlan to set your wedding date")
                .font(.system(size: 12, weight: .medium, design: .serif))
                .foregroundStyle(WidgetStyle.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
        }
    }
}
