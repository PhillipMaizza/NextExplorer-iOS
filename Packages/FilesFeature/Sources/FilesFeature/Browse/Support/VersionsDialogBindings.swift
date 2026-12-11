import ComposableArchitecture
import SwiftUI

extension StoreOf<VersionsFeature> {
    func isPresenting(_ kind: VersionsDialog.Kind) -> Binding<Bool> {
        Binding(
            get: { self.dialog?.kind == kind },
            set: { isPresented in
                if !isPresented {
                    self.send(.dialogDismissed(kind))
                }
            }
        )
    }

    func presented<Value>(_ kind: VersionsDialog.Kind, _ value: KeyPath<State, Value?>) -> Binding<Value?> {
        Binding(
            get: { self.state[keyPath: value] },
            set: { newValue in
                if newValue == nil {
                    self.send(.dialogDismissed(kind))
                }
            }
        )
    }
}
