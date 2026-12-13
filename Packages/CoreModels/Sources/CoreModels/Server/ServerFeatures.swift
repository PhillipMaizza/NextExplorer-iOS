import Foundation

/// The subset of `GET /api/features` this app consumes. Every flag defaults to `false`, so a
/// server that omits a section reads as "feature off". Verified against
/// `backend/src/routes/features.js`, where each flag is a `{ enabled: Bool }` object.
public struct ServerFeatures: Equatable, Sendable, Decodable {
    public let isUserVolumesEnabled: Bool
    public let isVolumeUsageEnabled: Bool
    /// `personal.enabled` (`USER_DIR_ENABLED`): each account has a private folder reached through
    /// the logical `personal` path, which the root volume listing never includes.
    public let isPersonalEnabled: Bool
    /// `editor.extensions` (`EDITOR_EXTENSIONS`): extra file types the server lets the text editor
    /// open, on top of `EditableTextFiles.defaultExtensions`. Lowercased, without the dot.
    public let editorExtensions: [String]
    /// `uploads.maxChunkSizeBytes` (`MAX_CHUNK_SIZE_MIB`): the ceiling for the chunk size an admin can set.
    public let maxUploadChunkSizeBytes: Int?
    /// `search.index.enabled`, and `search.index.lockedBy` when `SEARCH_INDEX` decided it.
    public let isSearchIndexEnabled: Bool
    public let searchIndexLockedBy: String?
    /// `folderSize.mode`, and `folderSize.lockedBy` when `FOLDER_SIZE_MODE` decided it.
    public let folderSizeMode: FolderSizeMode
    public let folderSizeLockedBy: String?
    /// `trash`: whether deleting goes to the trash and for how long it keeps things. `nil` on a server
    /// older than the trash, which has no trash to show.
    public let trash: TrashAvailability?
    public let archiveExtensions: [String]?
    public let isVersionsEnabled: Bool
    public let officeExtensions: [String]
    /// `version.app`; `nil` when the server does not say or says something that is not a release number.
    public let serverVersion: ServerVersion?

    public init(
        isUserVolumesEnabled: Bool = false,
        isVolumeUsageEnabled: Bool = false,
        isPersonalEnabled: Bool = false,
        editorExtensions: [String] = [],
        maxUploadChunkSizeBytes: Int? = nil,
        isSearchIndexEnabled: Bool = false,
        searchIndexLockedBy: String? = nil,
        folderSizeMode: FolderSizeMode = .off,
        folderSizeLockedBy: String? = nil,
        trash: TrashAvailability? = nil,
        archiveExtensions: [String]? = nil,
        isVersionsEnabled: Bool = false,
        officeExtensions: [String] = [],
        serverVersion: ServerVersion? = nil
    ) {
        self.isUserVolumesEnabled = isUserVolumesEnabled
        self.isVolumeUsageEnabled = isVolumeUsageEnabled
        self.isPersonalEnabled = isPersonalEnabled
        self.editorExtensions = editorExtensions
        self.maxUploadChunkSizeBytes = maxUploadChunkSizeBytes
        self.isSearchIndexEnabled = isSearchIndexEnabled
        self.searchIndexLockedBy = searchIndexLockedBy
        self.folderSizeMode = folderSizeMode
        self.folderSizeLockedBy = folderSizeLockedBy
        self.trash = trash
        self.archiveExtensions = archiveExtensions
        self.isVersionsEnabled = isVersionsEnabled
        self.officeExtensions = officeExtensions
        self.serverVersion = serverVersion
    }

    private enum CodingKeys: String, CodingKey {
        case userVolumes
        case volumeUsage
        case personal
        case editor
        case uploads
        case search
        case folderSize
        case trash
        case archives
        case versions
        case onlyoffice
        case version
    }

    private struct FlagSection: Decodable {
        let isEnabled: Bool

        private enum CodingKeys: String, CodingKey {
            case isEnabled = "enabled"
        }
    }

    private struct EditorSection: Decodable {
        let extensions: [String]?
    }

    private struct UploadsSection: Decodable {
        let maxChunkSizeBytes: Int?
    }

    private struct SearchIndexSection: Decodable {
        let isEnabled: Bool?
        let lockedBy: String?

        private enum CodingKeys: String, CodingKey {
            case lockedBy
            case isEnabled = "enabled"
        }
    }

    private struct SearchSection: Decodable {
        let index: SearchIndexSection?
    }

    private struct ArchivesSection: Decodable {
        let extensions: [String]?
    }

    private struct OfficeSection: Decodable {
        let isEnabled: Bool?
        let extensions: [String]?

        private enum CodingKeys: String, CodingKey {
            case isEnabled = "enabled"
            case extensions
        }
    }

    private struct VersionSection: Decodable {
        let app: String?
    }

    private struct FolderSizeSection: Decodable {
        let mode: String?
        let lockedBy: String?
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let userVolumes = try container.decodeIfPresent(FlagSection.self, forKey: .userVolumes)
        let volumeUsage = try container.decodeIfPresent(FlagSection.self, forKey: .volumeUsage)
        isUserVolumesEnabled = userVolumes?.isEnabled ?? false
        isVolumeUsageEnabled = volumeUsage?.isEnabled ?? false
        isPersonalEnabled = try container.decodeIfPresent(FlagSection.self, forKey: .personal)?.isEnabled ?? false
        let editor = try? container.decodeIfPresent(EditorSection.self, forKey: .editor)
        editorExtensions = (editor?.extensions ?? []).map { $0.lowercased() }
        maxUploadChunkSizeBytes = (try? container.decodeIfPresent(UploadsSection.self, forKey: .uploads))?
            .maxChunkSizeBytes
        let searchIndex = (try? container.decodeIfPresent(SearchSection.self, forKey: .search))?.index
        isSearchIndexEnabled = searchIndex?.isEnabled ?? false
        searchIndexLockedBy = searchIndex?.lockedBy
        let folderSize = try? container.decodeIfPresent(FolderSizeSection.self, forKey: .folderSize)
        folderSizeMode = folderSize?.mode.flatMap(FolderSizeMode.init(rawValue:)) ?? .off
        folderSizeLockedBy = folderSize?.lockedBy
        trash = try? container.decodeIfPresent(TrashAvailability.self, forKey: .trash)
        archiveExtensions = (try? container.decodeIfPresent(ArchivesSection.self, forKey: .archives))?
            .extensions?.map { $0.lowercased() }
        isVersionsEnabled = (try? container.decodeIfPresent(FlagSection.self, forKey: .versions))?.isEnabled ?? false
        serverVersion = (try? container.decodeIfPresent(VersionSection.self, forKey: .version))?
            .app.flatMap { ServerVersion($0) }
        let office = try? container.decodeIfPresent(OfficeSection.self, forKey: .onlyoffice)
        let listedOfficeExtensions = (office?.extensions ?? []).map { $0.lowercased() }
        officeExtensions = office?.isEnabled == true
            ? (listedOfficeExtensions.isEmpty ? Self.defaultOfficeExtensions : listedOfficeExtensions)
            : []
    }

    private static let defaultOfficeExtensions = [
        "docx",
        "doc",
        "odt",
        "rtf",
        "xlsx",
        "xls",
        "ods",
        "csv",
        "pptx",
        "ppt",
        "odp",
    ]
}

/// The `trash` section of `GET /api/features`.
public struct TrashAvailability: Equatable, Sendable, Decodable {
    public let isEnabled: Bool
    public let retentionDays: Int?

    public init(isEnabled: Bool, retentionDays: Int?) {
        self.isEnabled = isEnabled
        self.retentionDays = retentionDays
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, retentionDays
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try container.value(.enabled, false)
        retentionDays = try container.decodeIfPresent(Int.self, forKey: .retentionDays)
    }
}

public extension ServerFeatures {
    /// Features this server is too old for, so a missing control can say why. Empty when the
    /// server does not report its version: the app never claims an age it did not read.
    var featuresNeedingNewerServer: [ServerFeatureRequirement] {
        guard let serverVersion else { return [] }
        return ServerFeatureRequirement.allCases.filter { serverVersion < $0.minimumVersion }
    }
}
