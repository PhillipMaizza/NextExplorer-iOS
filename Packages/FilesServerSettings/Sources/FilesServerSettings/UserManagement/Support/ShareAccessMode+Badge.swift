import CoreModels
import DesignSystem
import SwiftUI

extension ShareAccessMode {
    var chipTone: DSChip.Tone {
        switch self {
        case .readonly: .amber
        case .readwrite: .green
        }
    }
}
