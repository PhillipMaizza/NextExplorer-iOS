import Localization
import SwiftUI

public enum PasswordReveal: Hashable, Sendable, CaseIterable {
    case hidden
    case revealed

    public var isRevealed: Bool {
        self == .revealed
    }

    public var toggled: Self {
        isRevealed ? .hidden : .revealed
    }

    public mutating func toggle() {
        self = toggled
    }

    public var icon: Image {
        switch self {
        case .hidden: IconKit.eye
        case .revealed: IconKit.eyeSlash
        }
    }

    public var toggleLabel: String {
        switch self {
        case .hidden: L10n.Login.showPassword
        case .revealed: L10n.Login.hidePassword
        }
    }
}
