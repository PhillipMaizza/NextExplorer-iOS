import AppStorageKeys
import SwiftUI

extension AppearanceMode {
    var swatchScheme: ColorScheme {
        switch self {
        case .dark: .dark
        case .system, .light: .light
        }
    }
}
