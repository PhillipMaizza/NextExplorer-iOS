#if os(macOS)
    import SwiftUI

    public struct FocusedMenuAction {
        let perform: () -> Void

        public init(perform: @escaping () -> Void) {
            self.perform = perform
        }

        public func callAsFunction() {
            perform()
        }
    }

    public extension FocusedValues {
        @Entry var archiveFolderBack: FocusedMenuAction?
    }
#endif
