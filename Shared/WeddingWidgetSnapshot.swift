import Foundation
import Security

/// The few facts the Home Screen and Lock Screen widgets show.
///
/// The widget extension cannot open the app's SwiftData store, so the app
/// writes this small value into a shared keychain group whenever it goes to
/// the background, and the widget reads it back. Compiled into both targets.
struct WeddingWidgetSnapshot: Codable, Equatable {
    /// Team prefix + shared group, as listed in both targets' entitlements.
    static let keychainGroup = "278224X5RW.com.manuelworlitzer.weddingplanner.shared"
    static let storageService = "com.manuelworlitzer.weddingplanner.widget"
    static let storageKey = "weddingWidgetSnapshot.v1"
    static let widgetKind = "WeddingCountdownWidget"

    var coupleNames: String
    var weddingDate: Date
    var totalTasks: Int
    var completedTasks: Int
    /// Title of the next open task, already in the user's language.
    var nextTaskTitle: String?
    var nextTaskDue: Date?

    // MARK: Derived

    /// Whole calendar days from `now` to the wedding day. Negative after it.
    func daysToGo(from now: Date = Date(), calendar: Calendar = .current) -> Int {
        Self.calendarDays(from: now, to: weddingDate, calendar: calendar)
    }

    /// 0…1 share of the checklist that is done.
    var progress: Double {
        guard totalTasks > 0 else { return 0 }
        return min(1, max(0, Double(completedTasks) / Double(totalTasks)))
    }

    /// Calendar days between two dates, ignoring the time of day: a wedding
    /// "tomorrow" is one day away at 08:00 and at 23:00 alike.
    static func calendarDays(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let a = calendar.startOfDay(for: start)
        let b = calendar.startOfDay(for: end)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    // MARK: Storage

    /// One generic-password item in a keychain group that the app and the
    /// widget extension both list in `keychain-access-groups`.
    ///
    /// A shared keychain group is used instead of an App Group because it
    /// needs no identifier registered in the developer account. If an App
    /// Group is added later, only the four functions below change.
    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: storageService,
            kSecAttrAccount as String: storageKey,
            kSecAttrAccessGroup as String: keychainGroup,
        ]
    }

    private static func readData() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    private static func writeData(_ data: Data) -> Bool {
        let update = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if update == errSecSuccess { return true }
        guard update == errSecItemNotFound else { return false }
        var add = baseQuery
        add[kSecValueData as String] = data
        // Lock Screen widgets render while the phone is locked.
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func load() -> WeddingWidgetSnapshot? {
        guard let data = readData() else { return nil }
        return try? JSONDecoder().decode(WeddingWidgetSnapshot.self, from: data)
    }

    /// Stores the snapshot. Returns `true` when it differs from what was
    /// stored before, so the caller only reloads widgets when something changed.
    @discardableResult
    func save() -> Bool {
        if Self.load() == self { return false }
        guard let data = try? JSONEncoder().encode(self) else { return false }
        return Self.writeData(data)
    }

    /// Removes the snapshot (no wedding yet). Returns `true` if one existed.
    @discardableResult
    static func clear() -> Bool {
        SecItemDelete(baseQuery as CFDictionary) == errSecSuccess
    }
}
