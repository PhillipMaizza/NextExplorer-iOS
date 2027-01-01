import SwiftUI

public enum ScreenClass: Equatable, Sendable {
    case phone
    case phoneOpen
    case padPortrait
    case padLandscape
    case mac

    public var isRegular: Bool {
        self != .phone
    }

    var isPad: Bool {
        self == .padPortrait || self == .padLandscape
    }

    public var usesPadDesign: Bool {
        isPad || self == .phoneOpen
    }

    var isLandscape: Bool {
        self == .padLandscape
    }

    #if os(iOS)
        init(sizeClass: UserInterfaceSizeClass?, size: CGSize) {
            if sizeClass != .regular {
                self = .phone
            } else if Device.isPhone {
                self = .phoneOpen
            } else {
                self = size.width > size.height ? .padLandscape : .padPortrait
            }
        }
    #endif
}

public enum Device {
    #if os(iOS)
        @MainActor
        private static func readsPhoneIdiom() -> Bool {
            UIDevice.current.userInterfaceIdiom == .phone
        }
    #endif

    public static var isPhone: Bool {
        #if os(iOS)
            if Thread.isMainThread {
                return MainActor.assumeIsolated(readsPhoneIdiom)
            }
            return DispatchQueue.main.sync(execute: readsPhoneIdiom)
        #else
            return false
        #endif
    }
}

public extension EnvironmentValues {
    #if os(macOS)
        @Entry var screen = ScreenClass.mac
    #else
        @Entry var screen = ScreenClass.phone
    #endif
    @Entry var layoutSize = CGSize.zero

    var isRegularLayout: Bool {
        screen.isRegular
    }
}

public extension View {
    func resolvingScreen() -> some View {
        modifier(ResolvedScreen())
    }

    func forcingRegularScreen() -> some View {
        modifier(ForcedRegularScreen())
    }
}

private struct ForcedRegularScreen: ViewModifier {
    @Environment(\.screen) private var screen

    func body(content: Content) -> some View {
        content.environment(\.screen, screen.isRegular ? screen : .padLandscape)
    }
}

private struct ResolvedScreen: ViewModifier {
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
        @State private var size = CGSize.zero
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
            content.environment(\.screen, .mac)
        #else
            let screen = ScreenClass(sizeClass: sizeClass, size: size)
            content
                .environment(\.screen, screen)
                .environment(\.fieldSize, screen.isRegular ? .regular : .touch)
                .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
        #endif
    }
}
