import CoreModels
import NXTSwiftUI
import SwiftUI

extension FileItem {
    /// The colour the web client dedicates to an extension, as raw hex to match it exactly rather
    /// than deriving semantic colours for about 50 one off brand colours: a `.py` file is the same
    /// shade of blue here as on the web.
    static func kindColor(forKind kind: String) -> Color? {
        kindColorsByName[kind.lowercased()].map { Color(hex: $0) }
    }

    private static let kindColorsByName: [String: UInt32] = {
        let groups: [(UInt32, [String])] =
            [
                (0xE81123, ["pdf"]),
                (0x2563EB, ["doc", "docx", "rtf"]),
                (0x16A34A, ["xls", "xlsx"]),
                (0xF97316, ["ppt", "pptx"]),
                (0x22C55E, ["csv"]),
                (0x6B7280, ["txt", "ini", "conf", "cfg", "lock", "dmg"]),
                (0x0EA5E9, ["md", "markdown", "sql", "db", "sqlite", "sqlite3", "msi"]),
                (0xE44D26, ["html", "htm"]),
                (0x188038, ["gsheet"]),
                (0x1A73E8, ["gdoc"]),
                (0xF9AB00, ["gslides"]),
                (0x7627BB, ["gform"]),
                (0xEA4335, ["gdraw"]),
                (0x2965F1, ["css"]),
                (0xC6538C, ["scss"]),
                (0x1D365D, ["less"]),
                (0xF7DF1E, ["js"]),
                (0x3178C6, ["ts", "tsx"]),
                (0x61DAFB, ["jsx"]),
                (0x41B883, ["vue"]),
                (0x8B5CF6, ["json", "svg"]),
                (0x14B8A6, ["yml", "yaml"]),
                (0xEC4899, ["xml"]),
                (0x374151, ["sh", "bash", "zsh"]),
                (0x3776AB, ["py"]),
                (0xCC342D, ["rb"]),
                (0x777BB4, ["php"]),
                (0x00ADD8, ["go"]),
                (0xDEA584, ["rs"]),
                (0xE11D48, ["java"]),
                (0x7F52FF, ["kt", "kts"]),
                (0xFA7343, ["swift"]),
                (0x5C6BC0, ["c"]),
                (0x00599C, ["cpp", "cc", "cxx"]),
                (0x239120, ["cs"]),
                (0x0F766E, ["toml"]),
                (0x059669, ["env"]),
                (0x9CA3AF, ["ttf", "otf", "woff", "woff2", "log"]),
                (0x001E36, ["psd"]),
                (0x300000, ["ai"]),
                (0xA259FF, ["fig"]),
                (0xFDB300, ["sketch"]),
                (0x111827, ["exe"]),
                (0x34D399, ["apk"]),
                (0xF59E0B, ["pkg"]),
                (0xCC0000, ["deb"]),
                (0xEE0000, ["rpm"]),
                (0xD1D5DB, ["tmp", "bak"]),
            ]
        return Dictionary(
            groups.flatMap { hex, kinds in kinds.map { ($0, hex) } },
            uniquingKeysWith: { first, _ in first }
        )
    }()
}
