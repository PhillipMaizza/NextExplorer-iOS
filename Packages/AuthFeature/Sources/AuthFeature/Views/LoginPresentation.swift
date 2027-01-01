import DesignSystem
import SwiftUI

public enum LoginPresentation {
    case firstLaunch
    case lock
    case addAccount(onClose: () -> Void)

    var shouldFloodIntoApp: Bool {
        switch self {
        case .firstLaunch: true
        case .lock, .addAccount: false
        }
    }

    var isLock: Bool {
        if case .lock = self {
            true
        } else {
            false
        }
    }

    var isAddAccount: Bool {
        onClose != nil
    }

    var onClose: (() -> Void)? {
        switch self {
        case let .addAccount(onClose): onClose
        case .firstLaunch, .lock: nil
        }
    }

    func dialogCancel(_ sizeClass: UserInterfaceSizeClass?) -> (() -> Void)? {
        #if os(iOS)
            guard sizeClass == .regular else { return nil }
        #endif
        return onClose
    }
}

enum LoginDialogMetrics {
    #if os(macOS)
        static let width: CGFloat = 440
    #else
        static let width: CGFloat = 560
    #endif
    static let padding: CGFloat = .space24
    static let schemeMenuWidth: CGFloat = 340
}

extension View {
    func loginDialogSurface() -> some View {
        padding(LoginDialogMetrics.padding)
            .frame(width: LoginDialogMetrics.width)
            .fittedSheetHeight()
            .regularSheetSurface()
            .presentationSizing(.fitted)
    }
}
