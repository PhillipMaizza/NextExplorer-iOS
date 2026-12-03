import SwiftUI

extension AppearanceMode {
    var swatchScheme: ColorScheme {
        isDark ? .dark : .light
    }
}
