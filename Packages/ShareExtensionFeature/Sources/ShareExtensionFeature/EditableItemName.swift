import CoreModels
import Foundation
import NXTFoundation

/// One shared item's name in the share sheet: what it came with and what the user typed. Only the part
/// before the extension is edited; the extension stays as the item had it.
struct EditableItemName: Equatable, Sendable {
    let original: SharedItemName
    var text: String

    init(_ original: SharedItemName) {
        self.original = original
        text = original.base
    }

    var trimmed: String {
        text.trimmed
    }

    var isEdited: Bool {
        trimmed != original.base
    }

    /// Why the typed name cannot be used; `nil` while it is fine or empty (an empty name only holds
    /// the Upload button back).
    var problem: FileNameRule.Problem? {
        FileNameRule.problem(forTrimmed: trimmed)
    }

    var isAcceptable: Bool {
        FileNameRule.isAcceptable(trimmed: trimmed)
    }
}
