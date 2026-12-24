#if DEBUG
import SwiftUI
import WidgetKit

/// Debug-only: renders the countdown widget's views at their real sizes, so
/// the layouts can be checked in the simulator (`-debugWidgetGallery YES`)
/// without adding a widget to the Home Screen by hand.
struct DebugWidgetGallery: View {
    private func sample(days: Int, names: String = "Emma & James", next: String? = "Send the invitations",
                        done: Int = 9, total: Int = 27) -> WeddingWidgetSnapshot {
        WeddingWidgetSnapshot(
            coupleNames: names,
            weddingDate: Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date(),
            totalTasks: total,
            completedTasks: done,
            nextTaskTitle: next,
            nextTaskDue: nil
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    tile(sample(days: 180), .systemSmall)
                    tile(sample(days: 0), .systemSmall)
                }
                HStack(spacing: 14) {
                    tile(nil, .systemSmall)
                    tile(sample(days: -12, names: "Maximilian & Anna-Katharina"), .systemSmall)
                }
                tile(sample(days: 1203, names: "Maximilian & Anna-Katharina",
                            next: "Notfalltasche für den Hochzeitstag packen und Ringe abholen"), .systemMedium)
                tile(sample(days: 42, done: 27), .systemMedium)
                HStack(spacing: 14) {
                    tile(sample(days: 180), .accessoryCircular)
                    tile(sample(days: 7), .accessoryRectangular)
                }
                tile(sample(days: 180), .accessoryInline)
            }
            .padding(16)
        }
        .background(Color(white: 0.25).ignoresSafeArea())
    }

    @ViewBuilder
    private func tile(_ snapshot: WeddingWidgetSnapshot?, _ family: WidgetFamily) -> some View {
        switch family {
        case .systemMedium:
            card(snapshot, family, width: 364, height: 170)
        case .accessoryCircular:
            WeddingCountdownView(snapshot: snapshot, family: family)
                .frame(width: 76, height: 76)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .foregroundStyle(.white)
        case .accessoryRectangular:
            WeddingCountdownView(snapshot: snapshot, family: family)
                .frame(width: 172, height: 76)
                .foregroundStyle(.white)
        case .accessoryInline:
            WeddingCountdownView(snapshot: snapshot, family: family)
                .foregroundStyle(.white)
        default:
            card(snapshot, family, width: 170, height: 170)
        }
    }

    private func card(_ snapshot: WeddingWidgetSnapshot?, _ family: WidgetFamily, width: CGFloat, height: CGFloat) -> some View {
        WeddingCountdownView(snapshot: snapshot, family: family)
            .padding(16) // the system's default widget content margins
            .frame(width: width, height: height)
            .background(WeddingCountdownView.paper)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
#endif
