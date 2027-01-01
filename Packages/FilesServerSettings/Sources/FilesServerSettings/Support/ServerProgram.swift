import Localization

enum ServerProgram: String {
    case ffmpeg
    case ffprobe
    case ripgrep
    case rsync
    case sevenZip = "7-Zip"

    var title: String {
        switch self {
        case .ffmpeg: "FFmpeg"
        case .ffprobe: "FFprobe"
        case .ripgrep, .rsync, .sevenZip: rawValue
        }
    }

    var purpose: String {
        switch self {
        case .ffmpeg: L10n.ServerTools.purposeFfmpeg
        case .ffprobe: L10n.ServerTools.purposeFfprobe
        case .ripgrep: L10n.ServerTools.purposeRipgrep
        case .rsync: L10n.ServerTools.purposeRsync
        case .sevenZip: L10n.ServerTools.purposeSevenZip
        }
    }
}
