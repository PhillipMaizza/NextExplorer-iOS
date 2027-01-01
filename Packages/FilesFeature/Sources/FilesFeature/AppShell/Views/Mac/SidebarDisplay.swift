enum SidebarDisplay: Equatable, CaseIterable, Sendable {
    case expanded
    case rail
    case squeezedToRail

    static func settled(isSqueezed: Bool, isCompact: Bool) -> Self {
        if isSqueezed {
            return .squeezedToRail
        }
        return isCompact ? .rail : .expanded
    }

    var isRail: Bool {
        self != .expanded
    }
}
