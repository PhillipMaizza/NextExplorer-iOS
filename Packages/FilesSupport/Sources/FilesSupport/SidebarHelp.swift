public enum SidebarHelp {
    static func row(title: String, shortcut: String?) -> String {
        [title, shortcut].compactMap(\.self).joined(separator: "  ")
    }

    public static func account(displayName: String, server: String?) -> String {
        [displayName, server].compactMap(\.self).joined(separator: "\n")
    }
}
