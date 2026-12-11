enum TipJarOwnership: Equatable, CaseIterable, Sendable {
    case elsewhere
    case sheet
    case toast

    var showsSheet: Bool {
        self == .sheet
    }

    var showsToast: Bool {
        self != .elsewhere
    }

    mutating func promptChanged(isPending: Bool, isOwner: Bool) {
        if isPending {
            self = isOwner ? .sheet : .elsewhere
        } else if self == .sheet {
            self = .toast
        }
    }
}
