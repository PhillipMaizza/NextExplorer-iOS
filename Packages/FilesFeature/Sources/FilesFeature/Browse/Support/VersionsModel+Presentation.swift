import SwiftUI

extension VersionsModel {
    func isPresented(_ keyPath: ReferenceWritableKeyPath<VersionsModel, (some Any)?>) -> Binding<Bool> {
        Binding(get: { self[keyPath: keyPath] != nil }, set: {
            if !$0 {
                self[keyPath: keyPath] = nil
            }
        })
    }
}
