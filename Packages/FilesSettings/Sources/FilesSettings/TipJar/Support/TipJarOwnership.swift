enum TipJarOwnership: Equatable, CaseIterable, Sendable {
    case elsewhere
    case sheet

    var showsSheet: Bool {
        self == .sheet
    }

    mutating func promptChanged(isPending: Bool, isOwner: Bool) {
        self = isPending && isOwner ? .sheet : .elsewhere
    }
}
