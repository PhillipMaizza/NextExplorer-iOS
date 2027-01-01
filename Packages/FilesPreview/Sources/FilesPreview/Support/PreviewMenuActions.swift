struct PreviewMenuActions: OptionSet {
    let rawValue: Int

    static let info = Self(rawValue: 1 << 0)
    static let share = Self(rawValue: 1 << 1)
    static let shareLink = Self(rawValue: 1 << 2)
    static let download = Self(rawValue: 1 << 3)
    static let delete = Self(rawValue: 1 << 4)
    static let all: Self = [.info, .share, .shareLink, .download, .delete]
}
