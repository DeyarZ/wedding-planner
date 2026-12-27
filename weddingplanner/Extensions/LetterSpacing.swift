import SwiftUI

private let isArabicUI = Bundle.main.preferredLocalizations.first?.hasPrefix("ar") == true

/// `tracking`, except in Arabic: spacing pulls the joined letters of a word apart.
extension Text {
    func letterSpacing(_ value: CGFloat) -> Text {
        isArabicUI ? self : tracking(value)
    }
}

extension View {
    func letterSpacing(_ value: CGFloat) -> some View {
        tracking(isArabicUI ? 0 : value)
    }
}
