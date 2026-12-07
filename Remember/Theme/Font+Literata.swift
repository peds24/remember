import CoreText
import SwiftUI

enum AppFonts {
    /// Registers the bundled Literata files for this process, so there's no
    /// Info.plist font key.
    static func register() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    static func literata(size: CGFloat) -> Font {
        .custom("Literata", size: size)
    }
}
