import CoreModels
import Foundation

extension [User] {
    func matching(_ query: String) -> [User] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return self }
        return filter { user in
            [user.displayName, user.username, user.email]
                .compactMap(\.self)
                .contains { $0.localizedCaseInsensitiveContains(needle) }
        }
    }
}
