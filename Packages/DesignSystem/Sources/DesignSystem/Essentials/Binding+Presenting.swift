import SwiftUI

public extension Binding {
    func isPresenting<Case: Hashable & Sendable>(_ value: Case) -> Binding<Bool> where Value == Case? {
        self[dynamicMember: \.[presenting: value]]
    }
}

public extension Optional where Wrapped: Hashable & Sendable {
    subscript(presenting value: Wrapped) -> Bool {
        get { self == value }
        set {
            if newValue {
                self = value
            } else if self == value {
                self = nil
            }
        }
    }
}
