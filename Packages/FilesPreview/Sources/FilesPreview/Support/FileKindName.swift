import Localization

enum FileKindName {
    static func title(_ kind: String) -> String {
        switch kind.lowercased() {
        case "doc", "docx", "odt": L10n.FileInfo.kindDocument
        case "xls", "xlsx", "ods": L10n.FileInfo.kindSpreadsheet
        case "ppt", "pptx", "odp": L10n.FileInfo.kindPresentation
        case "txt": L10n.FileInfo.kindText
        case "md", "markdown": "Markdown"
        default: kind.uppercased()
        }
    }
}
