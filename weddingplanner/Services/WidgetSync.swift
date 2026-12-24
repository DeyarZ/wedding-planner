import Foundation
import WidgetKit

/// Keeps the Home Screen / Lock Screen countdown widget in step with the app.
///
/// The widget cannot read the SwiftData store, so the app hands it a small
/// `WeddingWidgetSnapshot` through a shared keychain group. Cheap enough to call
/// on every launch and every time the app leaves the foreground: timelines are
/// only reloaded when the stored snapshot actually changed.
enum WidgetSync {

    static func sync(wedding: Wedding?) {
        guard let wedding else {
            if WeddingWidgetSnapshot.clear() { reload() }
            return
        }

        // The next thing to do: the open task with the earliest due date.
        let next = (wedding.tasks ?? [])
            .filter { !$0.isCompleted }
            .min { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }

        let snapshot = WeddingWidgetSnapshot(
            coupleNames: wedding.coupleNames,
            weddingDate: wedding.date,
            totalTasks: wedding.totalTasksCount,
            completedTasks: wedding.completedTasksCount,
            nextTaskTitle: next?.title,
            nextTaskDue: next?.dueDate
        )

        if snapshot.save() { reload() }
    }

    private static func reload() {
        WidgetCenter.shared.reloadTimelines(ofKind: WeddingWidgetSnapshot.widgetKind)
    }
}
