import XCTest

/// Check 13: window screenshots of an entry in light and in dark, compared
/// against entry 29's colors afterward.
class AppearanceLight: RememberUITestCase {
    var mode: String { "light" }
    override var extraArguments: [String] { ["-uiAppearance", "light"] }

    @MainActor func testCheck13Entry() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("Paul meets the Fremen. **Bold** and _italic_ in Literata.")
        stopAt(142)
        shot("check 13 \(mode): entry")
        tabs.firstMatch.click()
        shot("check 13 \(mode): overview")
    }
}

final class AppearanceDark: AppearanceLight {
    override var mode: String { "dark" }
    override var extraArguments: [String] { ["-uiAppearance", "dark"] }
}
