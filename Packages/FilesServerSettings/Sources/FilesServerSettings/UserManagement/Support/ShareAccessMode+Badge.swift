import CoreModels
import DesignSystem
import SwiftUI

extension ShareAccessMode {
    var chipTone: DSChip.Tone {
        switch self {
        case .readonly: .gray
        case .readwrite: .green
        }
    }

    var badgeTint: Color {
        switch self {
        case .readonly: .accentText
        case .readwrite: .positive
        }
    }
}
