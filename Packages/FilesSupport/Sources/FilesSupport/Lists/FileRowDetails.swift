import DesignSystem

struct FileRowDetails {
    let size: String?
    let date: String

    var onOneLine: String {
        size.map { $0 + InspectorMetrics.separator + date } ?? date
    }

    var onTwoLines: String? {
        size.map { "\($0)\n\(date)" }
    }
}
