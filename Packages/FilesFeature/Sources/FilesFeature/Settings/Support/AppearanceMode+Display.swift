import AppStorageKeys
import SwiftUI

extension AppearanceMode {
    var swatchScheme: ColorScheme {
        self == .dark ? .dark : .light
    }
}
