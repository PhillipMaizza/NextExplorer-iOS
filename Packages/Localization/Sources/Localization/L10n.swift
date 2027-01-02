import Foundation

// Generated from strings.tsv by Scripts/gen-l10n.py. Do not edit by hand.

public enum L10n {
    public enum AccessMode {
        public static var readonly: String { tr("accessMode.readonly") }  // "Read only"
        public static var readwrite: String { tr("accessMode.readwrite") }  // "Read and write"
    }
    public enum AccessRules {
        public static var addRule: String { tr("accessRules.addRule") }  // "Add rule"
        public static var editRule: String { tr("accessRules.editRule") }  // "Edit rule"
        public static var empty: String { tr("accessRules.empty") }  // "No access rules yet"
        public static var emptyHint: String { tr("accessRules.emptyHint") }  // "Add a rule to override access for a path."
        public static func errorPath(_ a0: CVarArg) -> String { tr("accessRules.errorPath", a0) }
        public static var navigationTitle: String { tr("accessRules.navigationTitle") }  // "Folder access rules"
        public static var newRule: String { tr("accessRules.newRule") }  // "New rule"
        public static var onlyThisFolder: String { tr("accessRules.onlyThisFolder") }  // "Only this folder"
        public static var pathLabel: String { tr("accessRules.pathLabel") }  // "Path"
        public static var pathPlaceholder: String { tr("accessRules.pathPlaceholder") }  // "Documents/Reports"
        public static var permissionHidden: String { tr("accessRules.permissionHidden") }  // "Hidden"
        public static var permissionReadOnly: String { tr("accessRules.permissionReadOnly") }  // "Read only"
        public static var permissionReadWrite: String { tr("accessRules.permissionReadWrite") }  // "Read and write"
        public static var recursive: String { tr("accessRules.recursive") }  // "Apply to subfolders"
        public static var remove: String { tr("accessRules.remove") }  // "Remove"
        public static func removeMessage(_ a0: CVarArg) -> String { tr("accessRules.removeMessage", a0) }
        public static var removeRule: String { tr("accessRules.removeRule") }  // "Remove rule"
        public static var removeTitle: String { tr("accessRules.removeTitle") }  // "Remove this rule?"
        public static var saveButton: String { tr("accessRules.saveButton") }  // "Save changes"
        public static var subtitle: String { tr("accessRules.subtitle") }
        public static var unavailable: String { tr("accessRules.unavailable") }  // "Folder access rules are only available to administrators."
        public static var withSubfolders: String { tr("accessRules.withSubfolders") }  // "With subfolders"
    }
    public enum ActivityLog {
        public static var actionAccountPasskey: String { tr("activityLog.action.accountPasskey") }  // "Passkey changed"
        public static var actionAccountPassword: String { tr("activityLog.action.accountPassword") }  // "Password changed"
        public static var actionAccountToken: String { tr("activityLog.action.accountToken") }  // "API token changed"
        public static var actionAccountTwoFactor: String { tr("activityLog.action.accountTwoFactor") }  // "Two-factor authentication changed"
        public static var actionAdminActivityClear: String { tr("activityLog.action.adminActivityClear") }  // "Log cleared"
        public static var actionAdminSettings: String { tr("activityLog.action.adminSettings") }  // "Settings changed"
        public static var actionAdminUser: String { tr("activityLog.action.adminUser") }  // "Account changed"
        public static var actionFileDelete: String { tr("activityLog.action.fileDelete") }  // "Move to trash"
        public static var actionFileDownload: String { tr("activityLog.action.fileDownload") }  // "Downloaded"
        public static var actionFilePurge: String { tr("activityLog.action.filePurge") }  // "Removed for good"
        public static var actionFileRestore: String { tr("activityLog.action.fileRestore") }  // "Restored"
        public static var actionFileUpload: String { tr("activityLog.action.fileUpload") }  // "Uploaded"
        public static var actionShareCreate: String { tr("activityLog.action.shareCreate") }  // "Share link created"
        public static var actionShareDelete: String { tr("activityLog.action.shareDelete") }  // "Share link deleted"
        public static var actionShareDownload: String { tr("activityLog.action.shareDownload") }  // "Downloaded through a link"
        public static var actionShareUpload: String { tr("activityLog.action.shareUpload") }  // "Uploaded through a link"
        public static var actionSignIn: String { tr("activityLog.action.signIn") }  // "Sign in"
        public static var actionSignOut: String { tr("activityLog.action.signOut") }  // "Sign out"
        public static var actionVersionsPurge: String { tr("activityLog.action.versionsPurge") }  // "Versions deleted"
        public static var anyAction: String { tr("activityLog.anyAction") }  // "Any activity"
        public static var anyOutcome: String { tr("activityLog.anyOutcome") }  // "Any outcome"
        public static var clear: String { tr("activityLog.clear") }  // "Empty the log"
        public static var clearButton: String { tr("activityLog.clearButton") }  // "Empty"
        public static var clearConfirm: String { tr("activityLog.clearConfirm") }  // "Empty the log"
        public static var clearMessage: String { tr("activityLog.clearMessage") }  // "Every recorded line is deleted. This can’t be undone."
        public static var clearTitle: String { tr("activityLog.clearTitle") }  // "Empty the log?"
        public static var enabled: String { tr("activityLog.enabled") }  // "Record activity"
        public static var enabledHelp: String { tr("activityLog.enabledHelp") }
        public static var filterAction: String { tr("activityLog.filterAction") }  // "Activity"
        public static var filterOutcome: String { tr("activityLog.filterOutcome") }  // "Outcome"
        public static func fromAddress(_ a0: CVarArg) -> String { tr("activityLog.fromAddress", a0) }
        public static func keptFor(_ a0: CVarArg) -> String { tr("activityLog.keptFor", a0) }
        public static var more: String { tr("activityLog.more") }  // "Show more"
        public static var navigationTitle: String { tr("activityLog.navigationTitle") }  // "Activity log"
        public static var noMatches: String { tr("activityLog.noMatches") }  // "Nothing matches these filters."
        public static var none: String { tr("activityLog.none") }  // "Nothing recorded yet"
        public static var off: String { tr("activityLog.off") }  // "The log is off, so nothing is being recorded."
        public static var outcomeOk: String { tr("activityLog.outcomeOk") }  // "Succeeded"
        public static var outcomeRefused: String { tr("activityLog.outcomeRefused") }  // "Refused"
        public static var recordingOff: String { tr("activityLog.recordingOff") }  // "Recording off"
        public static var recordingOn: String { tr("activityLog.recordingOn") }  // "Recording on"
        public static var refresh: String { tr("activityLog.refresh") }  // "Refresh"
        public static var refusedSuffix: String { tr("activityLog.refusedSuffix") }  // "Refused"
        public static var retention: String { tr("activityLog.retention") }  // "Keep for"
        public static var retentionInvalid: String { tr("activityLog.retentionInvalid") }  // "Between 1 and 3650 days."
        public static var saveButton: String { tr("activityLog.saveButton") }  // "Save changes"
        public static var searchPlaceholder: String { tr("activityLog.searchPlaceholder") }  // "Search activity"
        public static var subtitle: String { tr("activityLog.subtitle") }
        public static var unavailable: String { tr("activityLog.unavailable") }  // "The activity log is only available to administrators."
    }
    public enum ApiTokens {
        public static var badgeActive: String { tr("apiTokens.badgeActive") }  // "Active"
        public static var badgeExpired: String { tr("apiTokens.badgeExpired") }  // "Expired"
        public static var badgeExpiresSoon: String { tr("apiTokens.badgeExpiresSoon") }  // "Expires soon"
        public static var copiedToken: String { tr("apiTokens.copiedToken") }  // "Copied"
        public static var copyToken: String { tr("apiTokens.copyToken") }  // "Copy token"
        public static var createSubmit: String { tr("apiTokens.createSubmit") }  // "Create token"
        public static func created(_ a0: CVarArg) -> String { tr("apiTokens.created", a0) }
        public static var emptyMessage: String { tr("apiTokens.emptyMessage") }  // "Create one to let a script use your account."
        public static var emptyTitle: String { tr("apiTokens.emptyTitle") }  // "No API tokens"
        public static func expired(_ a0: CVarArg) -> String { tr("apiTokens.expired", a0) }
        public static func expires(_ a0: CVarArg) -> String { tr("apiTokens.expires", a0) }
        public static var expiry30: String { tr("apiTokens.expiry30") }  // "In 30 days"
        public static var expiry90: String { tr("apiTokens.expiry90") }  // "In 90 days"
        public static var expiryNever: String { tr("apiTokens.expiryNever") }  // "Never"
        public static var expiryYear: String { tr("apiTokens.expiryYear") }  // "In 1 year"
        public static var fieldAccess: String { tr("apiTokens.fieldAccess") }  // "Access"
        public static var fieldCreated: String { tr("apiTokens.fieldCreated") }  // "Created"
        public static var fieldExpiry: String { tr("apiTokens.fieldExpiry") }  // "Expires"
        public static var fieldLastUsed: String { tr("apiTokens.fieldLastUsed") }  // "Last used"
        public static var fieldName: String { tr("apiTokens.fieldName") }  // "Name"
        public static var fieldPassword: String { tr("apiTokens.fieldPassword") }  // "Your password"
        public static var fieldStatus: String { tr("apiTokens.fieldStatus") }  // "Status"
        public static var formTitle: String { tr("apiTokens.formTitle") }  // "Create API token"
        public static var intro: String { tr("apiTokens.intro") }
        public static var issuedDone: String { tr("apiTokens.issuedDone") }  // "I’ve copied it"
        public static var issuedIntro: String { tr("apiTokens.issuedIntro") }
        public static var issuedTitle: String { tr("apiTokens.issuedTitle") }  // "Copy your token"
        public static func lastUsed(_ a0: CVarArg) -> String { tr("apiTokens.lastUsed", a0) }
        public static func lastUsedFrom(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("apiTokens.lastUsedFrom", a0, a1) }
        public static var lengthYear: String { tr("apiTokens.lengthYear") }  // "1 year"
        public static func limitReached(_ a0: CVarArg) -> String { tr("apiTokens.limitReached", a0) }
        public static func menuAccessibilityLabel(_ a0: CVarArg) -> String { tr("apiTokens.menuAccessibilityLabel", a0) }
        public static var namePlaceholder: String { tr("apiTokens.namePlaceholder") }  // "For example, backup script"
        public static func nameTooLong(_ a0: CVarArg) -> String { tr("apiTokens.nameTooLong", a0) }
        public static var navigationTitle: String { tr("apiTokens.navigationTitle") }  // "API tokens"
        public static var neverExpires: String { tr("apiTokens.neverExpires") }  // "Never expires"
        public static var neverUsed: String { tr("apiTokens.neverUsed") }  // "Never used"
        public static var newButton: String { tr("apiTokens.newButton") }  // "New token"
        public static var noPasswordWarning: String { tr("apiTokens.noPasswordWarning") }
        public static var passwordHint: String { tr("apiTokens.passwordHint") }  // "Enter your password to create a token."
        public static var renameAction: String { tr("apiTokens.renameAction") }  // "Rename"
        public static var renameSave: String { tr("apiTokens.renameSave") }  // "Save"
        public static var renameTitle: String { tr("apiTokens.renameTitle") }  // "Rename token"
        public static var revokeAction: String { tr("apiTokens.revokeAction") }  // "Revoke"
        public static var revokeConfirm: String { tr("apiTokens.revokeConfirm") }  // "Revoke"
        public static func revokeMessage(_ a0: CVarArg) -> String { tr("apiTokens.revokeMessage", a0) }
        public static var revokeTitle: String { tr("apiTokens.revokeTitle") }  // "Revoke token?"
        public static var scopeRead: String { tr("apiTokens.scopeRead") }  // "Read only"
        public static var scopeWrite: String { tr("apiTokens.scopeWrite") }  // "Read and write"
        public static var scopeWriteWarning: String { tr("apiTokens.scopeWriteWarning") }
    }
    public enum Appearance {
        public static var dark: String { tr("appearance.dark") }  // "Dark"
        public static var light: String { tr("appearance.light") }  // "Light"
        public static var system: String { tr("appearance.system") }  // "System"
    }
    public enum Archive {
        public static var emptyArchive: String { tr("archive.emptyArchive") }  // "This archive is empty"
        public static var emptyArchiveHint: String { tr("archive.emptyArchiveHint") }  // "There is nothing in it to open or extract."
        public static var emptyFolder: String { tr("archive.emptyFolder") }  // "This folder is empty"
        public static var entryEncrypted: String { tr("archive.entryEncrypted") }  // "This file is encrypted and can’t be previewed."
        public static var entryTooLarge: String { tr("archive.entryTooLarge") }  // "This item is too large to open."
        public static var openArchiveFailed: String { tr("archive.openArchiveFailed") }  // "Couldn’t open this archive."
        public static var openFailed: String { tr("archive.openFailed") }  // "Couldn’t open this file."
        public static var passwordProtected: String { tr("archive.passwordProtected") }  // "This archive is protected by a password."
        public static var tooManyEntries: String { tr("archive.tooManyEntries") }  // "This archive holds too many items to open."
        public static var unreadable: String { tr("archive.unreadable") }  // "This archive is empty or can’t be read."
    }
    public enum Browse {
        public static var actionAddToFavorites: String { tr("browse.actionAddToFavorites") }  // "Add to favorites"
        public static var actionClearClipboard: String { tr("browse.actionClearClipboard") }  // "Clear clipboard"
        public static var actionCompress: String { tr("browse.actionCompress") }  // "Compress"
        public static var actionCopy: String { tr("browse.actionCopy") }  // "Copy"
        public static var actionCopyPath: String { tr("browse.actionCopyPath") }  // "Copy path"
        public static var actionCopyTo: String { tr("browse.actionCopyTo") }  // "Copy to folder"
        public static var actionCut: String { tr("browse.actionCut") }  // "Cut"
        public static var actionDelete: String { tr("browse.actionDelete") }  // "Delete"
        public static var actionDownload: String { tr("browse.actionDownload") }  // "Download"
        public static var actionDuplicate: String { tr("browse.actionDuplicate") }  // "Duplicate"
        public static var actionExtract: String { tr("browse.actionExtract") }  // "Extract"
        public static var actionExtractHere: String { tr("browse.actionExtractHere") }  // "Extract here"
        public static var actionGetInfo: String { tr("browse.actionGetInfo") }  // "Get info"
        public static var actionKeepOffline: String { tr("browse.actionKeepOffline") }  // "Keep offline"
        public static var actionMove: String { tr("browse.actionMove") }  // "Move"
        public static var actionMoveTo: String { tr("browse.actionMoveTo") }  // "Move to"
        public static var actionMoveToFolder: String { tr("browse.actionMoveToFolder") }  // "Move to folder"
        public static var actionNewFile: String { tr("browse.actionNewFile") }  // "Create file"
        public static var actionNewFolder: String { tr("browse.actionNewFolder") }  // "Create folder"
        public static var actionOpenAtLaunch: String { tr("browse.actionOpenAtLaunch") }  // "Open at launch"
        public static var actionOpenInBrowser: String { tr("browse.actionOpenInBrowser") }  // "Open in browser"
        public static var actionPaste: String { tr("browse.actionPaste") }  // "Paste"
        public static func actionPasteCount(_ a0: CVarArg) -> String { tr("browse.actionPasteCount", a0) }
        public static var actionPasteHere: String { tr("browse.actionPasteHere") }  // "Paste here"
        public static var actionPasteIntoFolder: String { tr("browse.actionPasteIntoFolder") }  // "Paste into folder"
        public static var actionPermissions: String { tr("browse.actionPermissions") }  // "Permissions"
        public static var actionPreview: String { tr("browse.actionPreview") }  // "Preview"
        public static var actionRefreshSize: String { tr("browse.actionRefreshSize") }  // "Refresh size"
        public static var actionRemoveFromFavorites: String { tr("browse.actionRemoveFromFavorites") }  // "Remove from favorites"
        public static var actionRemoveFromOffline: String { tr("browse.actionRemoveFromOffline") }  // "Remove from offline"
        public static var actionRename: String { tr("browse.actionRename") }  // "Rename"
        public static var actionShare: String { tr("browse.actionShare") }  // "Create share link"
        public static var actionShowAllVersions: String { tr("browse.actionShowAllVersions") }  // "Show all versions"
        public static var actionStopOpeningAtLaunch: String { tr("browse.actionStopOpeningAtLaunch") }  // "Stop opening at launch"
        public static var actionVersions: String { tr("browse.actionVersions") }  // "Versions"
        public static var archivePasswordInvalid: String { tr("browse.archivePasswordInvalid") }  // "That password isn’t right, or the archive is damaged."
        public static var archivePasswordMessage: String { tr("browse.archivePasswordMessage") }  // "This archive is protected. Enter its password to extract it."
        public static func archivePasswordMessageNamed(_ a0: CVarArg) -> String { tr("browse.archivePasswordMessageNamed", a0) }
        public static var archivePasswordPlaceholder: String { tr("browse.archivePasswordPlaceholder") }  // "Archive password"
        public static var archivePasswordTitle: String { tr("browse.archivePasswordTitle") }  // "Password required"
        public static var breadcrumbHint: String { tr("browse.breadcrumbHint") }  // "Opens this folder"
        public static func bulkFavoriteFailed(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.bulkFavoriteFailed", a0, a1) }
        public static func clipboardCutMany(_ a0: CVarArg) -> String { tr("browse.clipboardCutMany", a0) }
        public static func clipboardCutOne(_ a0: CVarArg) -> String { tr("browse.clipboardCutOne", a0) }
        public static func clipboardReadyMany(_ a0: CVarArg) -> String { tr("browse.clipboardReadyMany", a0) }
        public static func clipboardReadyOne(_ a0: CVarArg) -> String { tr("browse.clipboardReadyOne", a0) }
        public static func contentSummary(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.contentSummary", a0, a1) }
        public static var deleteChecking: String { tr("browse.deleteChecking") }  // "Checking whether this can go to the trash."
        public static func deleteConfirmMany(_ a0: CVarArg) -> String { tr("browse.deleteConfirmMany", a0) }
        public static func deleteConfirmOne(_ a0: CVarArg) -> String { tr("browse.deleteConfirmOne", a0) }
        public static var deleteConfirmTitle: String { tr("browse.deleteConfirmTitle") }  // "Delete?"
        public static func deleteLinkedSharesMany(_ a0: CVarArg) -> String { tr("browse.deleteLinkedSharesMany", a0) }
        public static var deleteLinkedSharesOne: String { tr("browse.deleteLinkedSharesOne") }  // "This also removes 1 share link that points here."
        public static var deleteMessage: String { tr("browse.deleteMessage") }  // "This can’t be undone."
        public static var deleteUnchecked: String { tr("browse.deleteUnchecked") }
        public static func destinationPickerAlreadyThere(_ a0: CVarArg) -> String { tr("browse.destinationPickerAlreadyThere", a0) }
        public static var destinationPickerChooseFolder: String { tr("browse.destinationPickerChooseFolder") }  // "Choose a folder"
        public static var destinationPickerConfirmCopy: String { tr("browse.destinationPickerConfirmCopy") }  // "Copy here"
        public static var destinationPickerConfirmMove: String { tr("browse.destinationPickerConfirmMove") }  // "Move here"
        public static func destinationPickerCopyItems(_ a0: CVarArg) -> String { tr("browse.destinationPickerCopyItems", a0) }
        public static func destinationPickerCopyNamed(_ a0: CVarArg) -> String { tr("browse.destinationPickerCopyNamed", a0) }
        public static var destinationPickerCopyTitle: String { tr("browse.destinationPickerCopyTitle") }  // "Copy to"
        public static func destinationPickerInside(_ a0: CVarArg) -> String { tr("browse.destinationPickerInside", a0) }
        public static func destinationPickerInto(_ a0: CVarArg) -> String { tr("browse.destinationPickerInto", a0) }
        public static var destinationPickerIntoItself: String { tr("browse.destinationPickerIntoItself") }  // "A folder can’t go inside itself"
        public static var destinationPickerLoadFailed: String { tr("browse.destinationPickerLoadFailed") }  // "Couldn’t load folders."
        public static var destinationPickerLocations: String { tr("browse.destinationPickerLocations") }  // "Locations"
        public static func destinationPickerMoveItems(_ a0: CVarArg) -> String { tr("browse.destinationPickerMoveItems", a0) }
        public static func destinationPickerMoveNamed(_ a0: CVarArg) -> String { tr("browse.destinationPickerMoveNamed", a0) }
        public static var destinationPickerMoveTitle: String { tr("browse.destinationPickerMoveTitle") }  // "Move to"
        public static var destinationPickerNoFolders: String { tr("browse.destinationPickerNoFolders") }  // "No folders here"
        public static var destinationPickerNoRights: String { tr("browse.destinationPickerNoRights") }  // "You can’t add these items here"
        public static var destinationPickerRecent: String { tr("browse.destinationPickerRecent") }  // "Recent"
        public static var destinationPickerReplaceTitle: String { tr("browse.destinationPickerReplaceTitle") }  // "Replace which file?"
        public static func downloadAsTitle(_ a0: CVarArg) -> String { tr("browse.downloadAsTitle", a0) }
        public static var downloadOneArchive: String { tr("browse.downloadOneArchive") }  // "One archive"
        public static var downloadSaveTo: String { tr("browse.downloadSaveTo") }  // "Send to"
        public static func downloadSavedAllTo(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.downloadSavedAllTo", a0, a1) }
        public static func downloadSavedTo(_ a0: CVarArg) -> String { tr("browse.downloadSavedTo", a0) }
        public static var downloadSeparateFiles: String { tr("browse.downloadSeparateFiles") }  // "Separate files"
        public static var downloadSeparateFilesHint: String { tr("browse.downloadSeparateFilesHint") }  // "Each folder comes as its own zip."
        public static var downloadToFilesApp: String { tr("browse.downloadToFilesApp") }  // "Files"
        public static func fileCount(_ a0: CVarArg) -> String { tr("browse.fileCount", a0) }
        public static func folderCount(_ a0: CVarArg) -> String { tr("browse.folderCount", a0) }
        public static var launchFolderChangeConfirm: String { tr("browse.launchFolderChangeConfirm") }  // "Change folder"
        public static var launchFolderChangeKeep: String { tr("browse.launchFolderChangeKeep") }  // "Keep the old one"
        public static func launchFolderChangeMessage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.launchFolderChangeMessage", a0, a1) }
        public static var launchFolderChangeTitle: String { tr("browse.launchFolderChangeTitle") }  // "Change what opens at launch?"
        public static var launchFolderInfoMessage: String { tr("browse.launchFolderInfoMessage") }
        public static var launchFolderInfoTitle: String { tr("browse.launchFolderInfoTitle") }  // "Opens at launch"
        public static func launchFolderMissing(_ a0: CVarArg) -> String { tr("browse.launchFolderMissing", a0) }
        public static func launchFolderSet(_ a0: CVarArg) -> String { tr("browse.launchFolderSet", a0) }
        public static var locations: String { tr("browse.locations") }  // "Locations"
        public static var myFiles: String { tr("browse.myFiles") }  // "My Files"
        public static var myFilesSubtitle: String { tr("browse.myFilesSubtitle") }  // "Only visible to you"
        public static var nameErrorReserved: String { tr("browse.nameErrorReserved") }  // "The server uses that name. Choose another."
        public static var nameErrorSeparators: String { tr("browse.nameErrorSeparators") }  // "A name can’t contain / or \."
        public static var navigationTitle: String { tr("browse.navigationTitle") }  // "Browse"
        public static var newFileLabel: String { tr("browse.newFileLabel") }  // "File name"
        public static var newFilePlaceholder: String { tr("browse.newFilePlaceholder") }  // "notes.txt"
        public static var newFileTypeHint: String { tr("browse.newFileTypeHint") }
        public static var newFolderConfirm: String { tr("browse.newFolderConfirm") }  // "Create"
        public static var newFolderPlaceholder: String { tr("browse.newFolderPlaceholder") }  // "Folder name"
        public static var noValue: String { tr("browse.noValue") }  // "--"
        public static func offlineBannerDetail(_ a0: CVarArg) -> String { tr("browse.offlineBannerDetail", a0) }
        public static var open: String { tr("browse.open") }  // "Open"
        public static var openFolderAtLaunch: String { tr("browse.openFolderAtLaunch") }  // "Open this folder at launch"
        public static var openTrash: String { tr("browse.openTrash") }  // "Open trash"
        public static var pasteAlreadyHere: String { tr("browse.pasteAlreadyHere") }  // "Already in this folder"
        public static var pasteOpenFolder: String { tr("browse.pasteOpenFolder") }  // "Open a folder to paste"
        public static var progressCompressing: String { tr("browse.progressCompressing") }  // "Compressing…"
        public static var progressCopying: String { tr("browse.progressCopying") }  // "Copying…"
        public static func progressCopyingNamed(_ a0: CVarArg) -> String { tr("browse.progressCopyingNamed", a0) }
        public static var progressDeleting: String { tr("browse.progressDeleting") }  // "Deleting…"
        public static var progressExtracting: String { tr("browse.progressExtracting") }  // "Extracting…"
        public static var progressMoving: String { tr("browse.progressMoving") }  // "Moving…"
        public static func progressMovingNamed(_ a0: CVarArg) -> String { tr("browse.progressMovingNamed", a0) }
        public static var readyToMove: String { tr("browse.readyToMove") }  // "Ready to move"
        public static var readyToPaste: String { tr("browse.readyToPaste") }  // "Ready to paste"
        public static var renameLabel: String { tr("browse.renameLabel") }  // "New name"
        public static var renameNamePlaceholder: String { tr("browse.renameNamePlaceholder") }  // "Name"
        public static var renameTitle: String { tr("browse.renameTitle") }  // "Rename"
        public static var scopeEverywhere: String { tr("browse.scopeEverywhere") }  // "Everywhere"
        public static var scopeThisFolder: String { tr("browse.scopeThisFolder") }  // "This folder"
        public static var searchEverywhere: String { tr("browse.searchEverywhere") }  // "Search all folders"
        public static func searchEverywhereSubtitle(_ a0: CVarArg) -> String { tr("browse.searchEverywhereSubtitle", a0) }
        public static var searchEverywhereTitle: String { tr("browse.searchEverywhereTitle") }  // "Not here?"
        public static var searchFailed: String { tr("browse.searchFailed") }  // "Couldn’t search. Check your connection and try again."
        public static func searchFirstOnly(_ a0: CVarArg) -> String { tr("browse.searchFirstOnly", a0) }
        public static var searchHitInBoth: String { tr("browse.searchHitInBoth") }  // "In name and text"
        public static var searchHitInText: String { tr("browse.searchHitInText") }  // "In text"
        public static func searchHitLine(_ a0: CVarArg) -> String { tr("browse.searchHitLine", a0) }
        public static func searchInFolder(_ a0: CVarArg) -> String { tr("browse.searchInFolder", a0) }
        public static var searchInspectorTip: String { tr("browse.searchInspectorTip") }  // "Select a result to see where it is and how it matched."
        public static var searchInspectorTitle: String { tr("browse.searchInspectorTitle") }  // "No result selected"
        public static func searchLineSnippet(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.searchLineSnippet", a0, a1) }
        public static var searchMatchedByName: String { tr("browse.searchMatchedByName") }  // "Name"
        public static func searchNoMatchesInFolder(_ a0: CVarArg) -> String { tr("browse.searchNoMatchesInFolder", a0) }
        public static var searchShowMore: String { tr("browse.searchShowMore") }  // "Show more"
        public static var searchStoppedEarly: String { tr("browse.searchStoppedEarly") }
        public static func searchTooShort(_ a0: CVarArg) -> String { tr("browse.searchTooShort", a0) }
        public static var sectionPersonal: String { tr("browse.sectionPersonal") }  // "Personal"
        public static var showDownloads: String { tr("browse.showDownloads") }  // "Show downloads"
        public static var showInEnclosingFolder: String { tr("browse.showInEnclosingFolder") }  // "Show in enclosing folder"
        public static var showInFinder: String { tr("browse.showInFinder") }  // "Show in Finder"
        public static var today: String { tr("browse.today") }  // "Today"
        public static var transferConflictKeepBoth: String { tr("browse.transferConflictKeepBoth") }  // "Keep both"
        public static func transferConflictMessageMany(_ a0: CVarArg) -> String { tr("browse.transferConflictMessageMany", a0) }
        public static var transferConflictMessageNamed: String { tr("browse.transferConflictMessageNamed") }  // "It already exists in this folder."
        public static func transferConflictMessageOne(_ a0: CVarArg) -> String { tr("browse.transferConflictMessageOne", a0) }
        public static var transferConflictReplace: String { tr("browse.transferConflictReplace") }  // "Replace"
        public static var transferConflictTitle: String { tr("browse.transferConflictTitle") }  // "Replace items?"
        public static func transferConflictTitleOne(_ a0: CVarArg) -> String { tr("browse.transferConflictTitleOne", a0) }
        public static func transferCopiedTo(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.transferCopiedTo", a0, a1) }
        public static func transferCopiedWithSkipped(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.transferCopiedWithSkipped", a0, a1) }
        public static func transferMovedTo(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.transferMovedTo", a0, a1) }
        public static func transferMovedWithSkipped(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("browse.transferMovedWithSkipped", a0, a1) }
        public static var yesterday: String { tr("browse.yesterday") }  // "Yesterday"
    }
    public enum ChangePassword {
        public static var addIntro: String { tr("changePassword.addIntro") }
        public static var addNavigationTitle: String { tr("changePassword.addNavigationTitle") }  // "Add password"
        public static var addSubmitButton: String { tr("changePassword.addSubmitButton") }  // "Add password"
        public static func errorMinLength(_ a0: CVarArg) -> String { tr("changePassword.errorMinLength", a0) }
        public static var errorMismatch: String { tr("changePassword.errorMismatch") }  // "Passwords don’t match."
        public static var fieldConfirmPassword: String { tr("changePassword.fieldConfirmPassword") }  // "Re-enter new password"
        public static var fieldConfirmPasswordLabel: String { tr("changePassword.fieldConfirmPasswordLabel") }  // "Confirm new password"
        public static var fieldCurrentPassword: String { tr("changePassword.fieldCurrentPassword") }  // "Current password"
        public static var fieldNewPasswordLabel: String { tr("changePassword.fieldNewPasswordLabel") }  // "New password"
        public static func fieldNewPasswordPrompt(_ a0: CVarArg) -> String { tr("changePassword.fieldNewPasswordPrompt", a0) }
        public static var intro: String { tr("changePassword.intro") }
        public static var navigationTitle: String { tr("changePassword.navigationTitle") }  // "Change password"
        public static var submitButton: String { tr("changePassword.submitButton") }  // "Update password"
        public static var wrongCurrent: String { tr("changePassword.wrongCurrent") }  // "That password isn’t right."
    }
    public enum ClientCertificate {
        public static var certificateLabel: String { tr("clientCertificate.certificateLabel") }  // "Certificate"
        public static var chooseAnother: String { tr("clientCertificate.chooseAnother") }  // "Choose another file"
        public static var chooseFile: String { tr("clientCertificate.chooseFile") }  // "Choose file"
        public static var errorInvalidFile: String { tr("clientCertificate.errorInvalidFile") }  // "This isn’t a valid .p12 or .pfx certificate file."
        public static var errorNoIdentity: String { tr("clientCertificate.errorNoIdentity") }
        public static var errorRemove: String { tr("clientCertificate.errorRemove") }  // "Couldn’t remove the certificate from this device."
        public static var errorStorage: String { tr("clientCertificate.errorStorage") }  // "Couldn’t save the certificate on this device."
        public static var errorTooLarge: String { tr("clientCertificate.errorTooLarge") }  // "That file is too large to be a certificate."
        public static var errorUnreadable: String { tr("clientCertificate.errorUnreadable") }  // "Couldn’t read that file."
        public static var errorWrongPassword: String { tr("clientCertificate.errorWrongPassword") }  // "That password doesn’t unlock this file."
        public static var expiredWarning: String { tr("clientCertificate.expiredWarning") }
        public static func expires(_ a0: CVarArg) -> String { tr("clientCertificate.expires", a0) }
        public static func expiringSoonWarning(_ a0: CVarArg) -> String { tr("clientCertificate.expiringSoonWarning", a0) }
        public static var fileLabel: String { tr("clientCertificate.fileLabel") }  // "File"
        public static var install: String { tr("clientCertificate.install") }  // "Install"
        public static var installedIntro: String { tr("clientCertificate.installedIntro") }
        public static var intro: String { tr("clientCertificate.intro") }
        public static func issuedBy(_ a0: CVarArg) -> String { tr("clientCertificate.issuedBy", a0) }
        public static var none: String { tr("clientCertificate.none") }  // "No certificate installed"
        public static var passwordLabel: String { tr("clientCertificate.passwordLabel") }  // "File password"
        public static var passwordPrompt: String { tr("clientCertificate.passwordPrompt") }  // "The password the file was exported with"
        public static var remove: String { tr("clientCertificate.remove") }  // "Remove certificate"
        public static var removeConfirm: String { tr("clientCertificate.removeConfirm") }  // "Remove"
        public static func removeMessage(_ a0: CVarArg) -> String { tr("clientCertificate.removeMessage", a0) }
        public static var removeTitle: String { tr("clientCertificate.removeTitle") }  // "Remove certificate?"
        public static var replace: String { tr("clientCertificate.replace") }  // "Replace certificate"
        public static var serverLabel: String { tr("clientCertificate.serverLabel") }  // "Server"
        public static var title: String { tr("clientCertificate.title") }  // "Client certificate"
    }
    public enum Common {
        public static var add: String { tr("common.add") }  // "Add"
        public static var back: String { tr("common.back") }  // "Back"
        public static var cancel: String { tr("common.cancel") }  // "Cancel"
        public static var change: String { tr("common.change") }  // "Change"
        public static var clear: String { tr("common.clear") }  // "Clear"
        public static var clearFinished: String { tr("common.clearFinished") }  // "Clear finished"
        public static var close: String { tr("common.close") }  // "Close"
        public static var collapsed: String { tr("common.collapsed") }  // "Collapsed"
        public static var copied: String { tr("common.copied") }  // "Copied"
        public static var copy: String { tr("common.copy") }  // "Copy"
        public static var create: String { tr("common.create") }  // "Create"
        public static var decrease: String { tr("common.decrease") }  // "Decrease"
        public static func defaultValue(_ a0: CVarArg) -> String { tr("common.defaultValue", a0) }
        public static var delete: String { tr("common.delete") }  // "Delete"
        public static var done: String { tr("common.done") }  // "Done"
        public static var download: String { tr("common.download") }  // "Download"
        public static var edit: String { tr("common.edit") }  // "Edit"
        public static var emailPlaceholder: String { tr("common.emailPlaceholder") }  // "name@example.com"
        public static var expanded: String { tr("common.expanded") }  // "Expanded"
        public static var filters: String { tr("common.filters") }  // "Filters"
        public static var increase: String { tr("common.increase") }  // "Increase"
        public static var loadFailedTitle: String { tr("common.loadFailedTitle") }  // "Couldn’t load"
        public static var loading: String { tr("common.loading") }  // "Loading…"
        public static var minimize: String { tr("common.minimize") }  // "Minimize"
        public static var more: String { tr("common.more") }  // "More"
        public static var moreInfo: String { tr("common.moreInfo") }  // "More info"
        public static var never: String { tr("common.never") }  // "Never"
        public static var none: String { tr("common.none") }  // "None"
        public static var off: String { tr("common.off") }  // "Off"
        public static var on: String { tr("common.on") }  // "On"
        public static var openSettings: String { tr("common.openSettings") }  // "Open Settings"
        public static func pair(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("common.pair", a0, a1) }
        public static var password: String { tr("common.password") }  // "Password"
        public static var remove: String { tr("common.remove") }  // "Remove"
        public static var resetFilters: String { tr("common.resetFilters") }  // "Reset filters"
        public static var retry: String { tr("common.retry") }  // "Try again"
        public static var retryFailed: String { tr("common.retryFailed") }  // "Try failed files again"
        public static var save: String { tr("common.save") }  // "Save"
        public static var saveFailed: String { tr("common.saveFailed") }  // "Couldn’t save. Try again."
        public static var saveFailedTitle: String { tr("common.saveFailedTitle") }  // "Couldn’t save"
        public static var search: String { tr("common.search") }  // "Search"
        public static var select: String { tr("common.select") }  // "Select"
        public static func selectedCount(_ a0: CVarArg) -> String { tr("common.selectedCount", a0) }
        public static var share: String { tr("common.share") }  // "Share"
        public static var sort: String { tr("common.sort") }  // "Sort"
        public static var unavailableTitle: String { tr("common.unavailableTitle") }  // "For administrators only"
        public static func valueRange(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("common.valueRange", a0, a1) }
    }
    public enum CreateShare {
        public static var accessCanDownload: String { tr("createShare.accessCanDownload") }  // "Can download"
        public static var accessCanDownloadHint: String { tr("createShare.accessCanDownloadHint") }  // "Open and download."
        public static var accessCanEdit: String { tr("createShare.accessCanEdit") }  // "Can edit"
        public static var accessCanEditFileHint: String { tr("createShare.accessCanEditFileHint") }  // "Open, download and change the file."
        public static var accessCanEditHint: String { tr("createShare.accessCanEditHint") }  // "Open, change, add and delete files."
        public static var accessCustom: String { tr("createShare.accessCustom") }  // "Custom"
        public static var accessCustomHint: String { tr("createShare.accessCustomHint") }  // "Choose each permission."
        public static var accessViewOnly: String { tr("createShare.accessViewOnly") }  // "View only"
        public static var accessViewOnlyHint: String { tr("createShare.accessViewOnlyHint") }  // "Open and read. No downloads."
        public static var addPeople: String { tr("createShare.addPeople") }  // "Add people"
        public static var createdBanner: String { tr("createShare.createdBanner") }  // "Share link created"
        public static var directFileLink: String { tr("createShare.directFileLink") }  // "Direct file link"
        public static var directFolderLink: String { tr("createShare.directFolderLink") }  // "Direct folder ZIP link"
        public static var directLinkMode: String { tr("createShare.directLinkMode") }  // "Opens as"
        public static var errorPasswordRequired: String { tr("createShare.errorPasswordRequired") }  // "Enter a password or turn off password protection."
        public static var errorPastExpiration: String { tr("createShare.errorPastExpiration") }  // "Pick an expiration date in the future."
        public static var fieldDate: String { tr("createShare.fieldDate") }  // "Date"
        public static var fieldExpires: String { tr("createShare.fieldExpires") }  // "Expires"
        public static var loadingUsers: String { tr("createShare.loadingUsers") }  // "Loading users…"
        public static var noOtherUsers: String { tr("createShare.noOtherUsers") }  // "No other users to share with."
        public static var passwordNeedsLink: String { tr("createShare.passwordNeedsLink") }  // "Only for links open to anyone"
        public static var peopleCan: String { tr("createShare.peopleCan") }  // "People can"
        public static var permissionCreateFiles: String { tr("createShare.permissionCreateFiles") }  // "Create files"
        public static var permissionCreateFolders: String { tr("createShare.permissionCreateFolders") }  // "Create folders"
        public static var permissionDelete: String { tr("createShare.permissionDelete") }  // "Delete files"
        public static var permissionUpload: String { tr("createShare.permissionUpload") }  // "Upload files and folders"
        public static var sectionLabel: String { tr("createShare.sectionLabel") }  // "Label"
        public static var sectionShareLink: String { tr("createShare.sectionShareLink") }  // "Share link"
        public static var sectionWhoCanAccess: String { tr("createShare.sectionWhoCanAccess") }  // "Who can access"
        public static var submit: String { tr("createShare.submit") }  // "Create share link"
        public static var summaryAccess: String { tr("createShare.summaryAccess") }  // "Access"
        public static var summaryExpires: String { tr("createShare.summaryExpires") }  // "Expires"
        public static var summaryPasswordProtected: String { tr("createShare.summaryPasswordProtected") }  // "Protected"
        public static var summarySharedWith: String { tr("createShare.summarySharedWith") }  // "Shared with"
        public static var summarySpecificPeople: String { tr("createShare.summarySpecificPeople") }  // "Specific people"
        public static var title: String { tr("createShare.title") }  // "Create share link"
        public static var titleCreated: String { tr("createShare.titleCreated") }  // "Share created"
        public static var togglePasswordProtect: String { tr("createShare.togglePasswordProtect") }  // "Password protect"
        public static var versionsDownload: String { tr("createShare.versionsDownload") }  // "Download versions"
        public static var versionsVisible: String { tr("createShare.versionsVisible") }  // "Show file versions"
        public static var versionsVisibleHint: String { tr("createShare.versionsVisibleHint") }
        public static var viewInShared: String { tr("createShare.viewInShared") }  // "View in Shared"
    }
    public enum DateFormat {
        public static var automatic: String { tr("dateFormat.automatic") }  // "Automatic"
    }
    public enum Dialog {
        public static var dontDownload: String { tr("dialog.dontDownload") }  // "Don’t download"
        public static var dontRestore: String { tr("dialog.dontRestore") }  // "Don’t restore"
        public static var dontTrust: String { tr("dialog.dontTrust") }  // "Don’t trust"
        public static var keepAsMember: String { tr("dialog.keepAsMember") }  // "Keep as member"
        public static var keepCache: String { tr("dialog.keepCache") }  // "Keep cache"
        public static var keepCertificate: String { tr("dialog.keepCertificate") }  // "Keep certificate"
        public static var keepCurrent: String { tr("dialog.keepCurrent") }  // "Keep current version"
        public static var keepDownloads: String { tr("dialog.keepDownloads") }  // "Keep downloads"
        public static var keepFavorites: String { tr("dialog.keepFavorites") }  // "Keep favorites"
        public static var keepFile: String { tr("dialog.keepFile") }  // "Keep the file"
        public static var keepFiles: String { tr("dialog.keepFiles") }  // "Keep files"
        public static var keepInTrash: String { tr("dialog.keepInTrash") }  // "Keep in trash"
        public static var keepLink: String { tr("dialog.keepLink") }  // "Keep link"
        public static var keepLog: String { tr("dialog.keepLog") }  // "Keep the log"
        public static var keepPasskeys: String { tr("dialog.keepPasskeys") }  // "Keep passkeys"
        public static var keepRule: String { tr("dialog.keepRule") }  // "Keep rule"
        public static var keepToken: String { tr("dialog.keepToken") }  // "Keep token"
        public static var keepTwoFactor: String { tr("dialog.keepTwoFactor") }  // "Keep it on"
        public static var keepUser: String { tr("dialog.keepUser") }  // "Keep user"
        public static var keepVersion: String { tr("dialog.keepVersion") }  // "Keep version"
        public static var keepVersions: String { tr("dialog.keepVersions") }  // "Keep versions"
        public static var keepVolume: String { tr("dialog.keepVolume") }  // "Keep volume"
        public static var leaveAsIs: String { tr("dialog.leaveAsIs") }  // "Leave as is"
        public static var notNow: String { tr("dialog.notNow") }  // "Not now"
        public static var saveChangesTitle: String { tr("dialog.saveChangesTitle") }  // "Save your changes?"
        public static var stayHere: String { tr("dialog.stayHere") }  // "Stay here"
        public static var stayOnAccount: String { tr("dialog.stayOnAccount") }  // "Stay on this account"
        public static var staySignedIn: String { tr("dialog.staySignedIn") }  // "Stay signed in"
    }
    public enum DirectLinkMode {
        public static var auto: String { tr("directLinkMode.auto") }  // "Auto"
        public static var download: String { tr("directLinkMode.download") }  // "Download"
        public static var inline: String { tr("directLinkMode.inline") }  // "Preview"
        public static var raw: String { tr("directLinkMode.raw") }  // "Plain file"
    }
    public enum DownloadQueue {
        public static func barFailedMany(_ a0: CVarArg) -> String { tr("downloadQueue.barFailedMany", a0) }
        public static var barFailedOne: String { tr("downloadQueue.barFailedOne") }  // "1 download failed"
        public static func barTitleMany(_ a0: CVarArg) -> String { tr("downloadQueue.barTitleMany", a0) }
        public static func barTitleOne(_ a0: CVarArg) -> String { tr("downloadQueue.barTitleOne", a0) }
        public static func bytesOf(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("downloadQueue.bytesOf", a0, a1) }
        public static var cancelAll: String { tr("downloadQueue.cancelAll") }  // "Cancel all downloads"
        public static var emptyHint: String { tr("downloadQueue.emptyHint") }  // "Files you download show up here with live progress."
        public static var emptyList: String { tr("downloadQueue.emptyList") }  // "No downloads in progress."
        public static var emptyTitle: String { tr("downloadQueue.emptyTitle") }  // "No downloads yet"
        public static var failedGeneric: String { tr("downloadQueue.failedGeneric") }  // "Couldn’t download this file."
        public static var navigationTitle: String { tr("downloadQueue.navigationTitle") }  // "Download queue"
        public static var notifyDone: String { tr("downloadQueue.notifyDone") }  // "Downloads finished"
        public static var photosAccessDenied: String { tr("downloadQueue.photosAccessDenied") }  // "Allow Photos access in Settings to save pictures and videos."
        public static var photosSaveFailed: String { tr("downloadQueue.photosSaveFailed") }  // "Couldn’t add this to Photos."
        public static func savedMany(_ a0: CVarArg) -> String { tr("downloadQueue.savedMany", a0) }
        public static var savedOne: String { tr("downloadQueue.savedOne") }  // "Saved to Downloads"
        public static var savedToDevice: String { tr("downloadQueue.savedToDevice") }  // "Downloaded"
        public static var savedToPhotos: String { tr("downloadQueue.savedToPhotos") }  // "Saved to Photos"
        public static var statusSaved: String { tr("downloadQueue.statusSaved") }  // "Saved"
        public static func summary(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("downloadQueue.summary", a0, a1) }
        public static func timeLeft(_ a0: CVarArg) -> String { tr("downloadQueue.timeLeft", a0) }
    }
    public enum Downloads {
        public static var errorGeneric: String { tr("downloads.errorGeneric") }  // "Couldn’t complete that action."
        public static var errorMissing: String { tr("downloads.errorMissing") }  // "That file could no longer be found."
        public static func removeNamed(_ a0: CVarArg) -> String { tr("downloads.removeNamed", a0) }
        public static func shareNamed(_ a0: CVarArg) -> String { tr("downloads.shareNamed", a0) }
    }
    public enum EditShare {
        public static var custom: String { tr("editShare.custom") }  // "Custom"
        public static var discard: String { tr("editShare.discard") }  // "Discard"
        public static var discardTitle: String { tr("editShare.discardTitle") }  // "Discard changes?"
        public static var keepEditing: String { tr("editShare.keepEditing") }  // "Keep editing"
        public static var neverFooter: String { tr("editShare.neverFooter") }  // "The link keeps working until you delete it."
        public static var passwordKeepHint: String { tr("editShare.passwordKeepHint") }  // "Leave blank to keep the current password"
        public static var save: String { tr("editShare.save") }  // "Save changes"
        public static var saved: String { tr("editShare.saved") }  // "Changes saved"
        public static var title: String { tr("editShare.title") }  // "Edit share link"
        public static var usersHint: String { tr("editShare.usersHint") }  // "Only the people you pick, after they sign in."
    }
    public enum EmptyGuide {
        public static func accessRulesHidden(_ a0: CVarArg) -> String { tr("emptyGuide.accessRulesHidden", a0) }
        public static func accessRulesReadOnly(_ a0: CVarArg) -> String { tr("emptyGuide.accessRulesReadOnly", a0) }
        public static var browseDropTitle: String { tr("emptyGuide.browseDropTitle") }  // "Drop files here to upload"
        public static var browseRootAddFolder: String { tr("emptyGuide.browseRootAddFolder") }  // "Add a folder there on the server, then refresh."
        public static var browseRootNoVolumesTitle: String { tr("emptyGuide.browseRootNoVolumesTitle") }  // "The server has no volumes"
        public static var browseRootUnassignedBody: String { tr("emptyGuide.browseRootUnassignedBody") }
        public static var browseRootUnassignedTitle: String { tr("emptyGuide.browseRootUnassignedTitle") }  // "No volumes yet"
        public static var browseRootVolumeFolders: String { tr("emptyGuide.browseRootVolumeFolders") }
        public static var clearSearch: String { tr("emptyGuide.clearSearch") }  // "Clear search"
        public static func errorCode(_ a0: CVarArg) -> String { tr("emptyGuide.errorCode", a0) }
        public static func favoritesBody(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("emptyGuide.favoritesBody", a0, a1) }
        public static func favoritesBodyCard(_ a0: CVarArg) -> String { tr("emptyGuide.favoritesBodyCard", a0) }
        public static func favoritesBodyTouch(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("emptyGuide.favoritesBodyTouch", a0, a1) }
        public static var favoritesTitle: String { tr("emptyGuide.favoritesTitle") }  // "Keep folders one click away"
        public static var favoritesTitleCard: String { tr("emptyGuide.favoritesTitleCard") }  // "Pick your favorite folders"
        public static var favoritesTitleTouch: String { tr("emptyGuide.favoritesTitleTouch") }  // "Keep folders one tap away"
        public static var folderMissingBody: String { tr("emptyGuide.folderMissingBody") }
        public static var folderMissingTitle: String { tr("emptyGuide.folderMissingTitle") }  // "This folder isn’t here"
        public static var goBack: String { tr("emptyGuide.goBack") }  // "Go back"
        public static var goToBrowse: String { tr("emptyGuide.goToBrowse") }  // "Go to Browse"
        public static var goToShared: String { tr("emptyGuide.goToShared") }  // "Go to Shared"
        public static var hideDetails: String { tr("emptyGuide.hideDetails") }  // "Hide details"
        public static var listFailedCertificateTitle: String { tr("emptyGuide.listFailedCertificateTitle") }  // "Check your client certificate"
        public static var listFailedChecks: String { tr("emptyGuide.listFailedChecks") }  // "Check these, then try again:"
        public static var listFailedNetwork: String { tr("emptyGuide.listFailedNetwork") }  // "Wi-Fi or another network is on"
        public static var listFailedNoAccessBody: String { tr("emptyGuide.listFailedNoAccessBody") }  // "Ask the server’s administrator to give your account access."
        public static var listFailedNoAccessTitle: String { tr("emptyGuide.listFailedNoAccessTitle") }  // "You don’t have access"
        public static var listFailedOfflineBody: String { tr("emptyGuide.listFailedOfflineBody") }  // "Connect to the internet, or open your offline files."
        public static var listFailedOfflineTitle: String { tr("emptyGuide.listFailedOfflineTitle") }  // "You’re offline"
        public static var listFailedOtherBody: String { tr("emptyGuide.listFailedOtherBody") }
        public static var listFailedOtherTitle: String { tr("emptyGuide.listFailedOtherTitle") }  // "Couldn’t load this list"
        public static func listFailedServer(_ a0: CVarArg) -> String { tr("emptyGuide.listFailedServer", a0) }
        public static var listFailedServerBody: String { tr("emptyGuide.listFailedServerBody") }  // "It may be busy or restarting, so trying again usually works."
        public static func listFailedStep(_ a0: CVarArg) -> String { tr("emptyGuide.listFailedStep", a0) }
        public static var listFailedTitle: String { tr("emptyGuide.listFailedTitle") }  // "Couldn’t reach the server"
        public static var listFailedVPN: String { tr("emptyGuide.listFailedVPN") }  // "VPN is connected, if the server needs one"
        public static var localNetworkBlocked: String { tr("emptyGuide.localNetworkBlocked") }  // "NextExplorer may not be allowed to use the local network."
        public static var noConnection: String { tr("emptyGuide.noConnection") }  // "No connection"
        public static var noResponse: String { tr("emptyGuide.noResponse") }  // "No response"
        public static func offlineBody(_ a0: CVarArg) -> String { tr("emptyGuide.offlineBody", a0) }
        public static func offlineBodyTouch(_ a0: CVarArg) -> String { tr("emptyGuide.offlineBodyTouch", a0) }
        public static var offlineTitle: String { tr("emptyGuide.offlineTitle") }  // "Keep files on this Mac"
        public static var offlineTitleDevice: String { tr("emptyGuide.offlineTitleDevice") }  // "Keep files on this device"
        public static func openAccessRules(_ a0: CVarArg) -> String { tr("emptyGuide.openAccessRules", a0) }
        public static var openOffline: String { tr("emptyGuide.openOffline") }  // "Open Offline"
        public static var readOnlyLocked: String { tr("emptyGuide.readOnlyLocked") }
        public static var readOnlyOpen: String { tr("emptyGuide.readOnlyOpen") }  // "Files added here show up for you to open and download."
        public static var readOnlyOpenOnly: String { tr("emptyGuide.readOnlyOpenOnly") }  // "Files added here show up for you to open."
        public static var readOnlyTitle: String { tr("emptyGuide.readOnlyTitle") }  // "This folder is read only"
        public static var searchFailedBanner: String { tr("emptyGuide.searchFailedBanner") }  // "Server search didn’t finish"
        public static var searchFailedTitle: String { tr("emptyGuide.searchFailedTitle") }  // "Search didn’t finish"
        public static var searchNoMatchesAnywhereTip: String { tr("emptyGuide.searchNoMatchesAnywhereTip") }  // "Check the spelling, or try part of the name."
        public static var searchNoMatchesTip: String { tr("emptyGuide.searchNoMatchesTip") }  // "Check the spelling, or search all folders."
        public static func searchNoMatchesTitle(_ a0: CVarArg) -> String { tr("emptyGuide.searchNoMatchesTitle", a0) }
        public static var serverProblemBody: String { tr("emptyGuide.serverProblemBody") }
        public static var serverProblemTitle: String { tr("emptyGuide.serverProblemTitle") }  // "The server ran into a problem"
        public static var sessionExpiredTitle: String { tr("emptyGuide.sessionExpiredTitle") }  // "Your session expired"
        public static func sharedBody(_ a0: CVarArg) -> String { tr("emptyGuide.sharedBody", a0) }
        public static var sharedBodyCard: String { tr("emptyGuide.sharedBodyCard") }
        public static func sharedBodyTouch(_ a0: CVarArg) -> String { tr("emptyGuide.sharedBodyTouch", a0) }
        public static var sharedTitle: String { tr("emptyGuide.sharedTitle") }  // "Share with a link"
        public static var sharedTitleCard: String { tr("emptyGuide.sharedTitleCard") }  // "Nothing shared yet"
        public static var sharedWithMeTitle: String { tr("emptyGuide.sharedWithMeTitle") }  // "Nothing shared with you yet"
        public static var showDetails: String { tr("emptyGuide.showDetails") }  // "Show details"
        public static var status403: String { tr("emptyGuide.status403") }  // "Forbidden"
        public static var status404: String { tr("emptyGuide.status404") }  // "Not found"
        public static var status500: String { tr("emptyGuide.status500") }  // "Internal server error"
        public static var status502: String { tr("emptyGuide.status502") }  // "Bad gateway"
        public static var status503: String { tr("emptyGuide.status503") }  // "Service unavailable"
        public static var status504: String { tr("emptyGuide.status504") }  // "Gateway timeout"
        public static var trashRestore: String { tr("emptyGuide.trashRestore") }
        public static var trashShareLinks: String { tr("emptyGuide.trashShareLinks") }
        public static var trashTitle: String { tr("emptyGuide.trashTitle") }  // "The trash is empty"
    }
    public enum EmptyState {
        public static var dropHintFiles: String { tr("emptyState.dropHintFiles") }  // "You can also drag files here from Files or Photos."
        public static var dropHintFinder: String { tr("emptyState.dropHintFinder") }  // "You can also drag files here from Finder."
        public static var folderEmpty: String { tr("emptyState.folderEmpty") }  // "This folder is empty"
        public static var folderEmptyBody: String { tr("emptyState.folderEmptyBody") }
        public static var loadFailed: String { tr("emptyState.loadFailed") }  // "Couldn’t reach the server."
        public static func noSearchMatches(_ a0: CVarArg) -> String { tr("emptyState.noSearchMatches", a0) }
    }
    public enum Error {
        public static func accountsSignedOut(_ a0: CVarArg) -> String { tr("error.accountsSignedOut", a0) }
        public static func accountsSignedOutHint(_ a0: CVarArg) -> String { tr("error.accountsSignedOutHint", a0) }
        public static var archiveFailed: String { tr("error.archiveFailed") }  // "Couldn’t compress or extract"
        public static var changedOnServer: String { tr("error.changedOnServer") }  // "This file was changed on the server after you opened it."
        public static var clientCertificateRejected: String { tr("error.clientCertificateRejected") }  // "The server refused your client certificate."
        public static var clientCertificateRequired: String { tr("error.clientCertificateRequired") }  // "This server needs a client certificate. Add one in Settings."
        public static var decoding: String { tr("error.decoding") }  // "The server sent an answer the app can’t read."
        public static var deleteFailed: String { tr("error.deleteFailed") }  // "Couldn’t delete"
        public static var emptyTrashFailed: String { tr("error.emptyTrashFailed") }  // "Couldn’t empty the trash"
        public static var favoriteFailed: String { tr("error.favoriteFailed") }  // "Couldn’t update favorites"
        public static var forbidden: String { tr("error.forbidden") }  // "You don’t have permission to do that."
        public static var network: String { tr("error.network") }  // "Couldn’t reach the server."
        public static var offline: String { tr("error.offline") }
        public static var rateLimited: String { tr("error.rateLimited") }  // "Too many requests. Try again shortly."
        public static var redoFailed: String { tr("error.redoFailed") }  // "Couldn’t redo"
        public static var refreshFailed: String { tr("error.refreshFailed") }  // "Couldn’t refresh"
        public static var restoreFailed: String { tr("error.restoreFailed") }  // "Couldn’t restore"
        public static func server(_ a0: CVarArg) -> String { tr("error.server", a0) }
        public static var serverCertificateChanged: String { tr("error.serverCertificateChanged") }
        public static var serverCertificateNotTrusted: String { tr("error.serverCertificateNotTrusted") }
        public static var sessionExpired: String { tr("error.sessionExpired") }  // "Your session expired. Sign in again."
        public static var timedOut: String { tr("error.timedOut") }
        public static var transferFailed: String { tr("error.transferFailed") }  // "Couldn’t move or copy"
        public static var undoFailed: String { tr("error.undoFailed") }  // "Couldn’t undo"
    }
    public enum ExcludedPaths {
        public static var newPath: String { tr("excludedPaths.newPath") }  // "Add a new path"
    }
    public enum Favorites {
        public static var accessibilityBadge: String { tr("favorites.accessibilityBadge") }  // "Favorite"
        public static var actionEdit: String { tr("favorites.actionEdit") }  // "Edit"
        public static var actionRemoveFromFavorites: String { tr("favorites.actionRemoveFromFavorites") }  // "Remove from favorites"
        public static var editColorBlue: String { tr("favorites.editColorBlue") }  // "Blue"
        public static var editColorDefault: String { tr("favorites.editColorDefault") }  // "Default"
        public static var editColorGreen: String { tr("favorites.editColorGreen") }  // "Green"
        public static var editColorLabel: String { tr("favorites.editColorLabel") }  // "Color"
        public static var editColorOrange: String { tr("favorites.editColorOrange") }  // "Orange"
        public static var editColorPurple: String { tr("favorites.editColorPurple") }  // "Purple"
        public static var editColorRed: String { tr("favorites.editColorRed") }  // "Red"
        public static var editColorYellow: String { tr("favorites.editColorYellow") }  // "Yellow"
        public static var editIconLabel: String { tr("favorites.editIconLabel") }  // "Icon"
        public static var editIconOutline: String { tr("favorites.editIconOutline") }  // "Outline"
        public static var editIconSolid: String { tr("favorites.editIconSolid") }  // "Solid"
        public static var editNameErrorEmpty: String { tr("favorites.editNameErrorEmpty") }  // "Name can’t be empty."
        public static var editNameLabel: String { tr("favorites.editNameLabel") }  // "Name"
        public static var editSave: String { tr("favorites.editSave") }  // "Save"
        public static var editTitle: String { tr("favorites.editTitle") }  // "Edit favorite"
        public static var emptyList: String { tr("favorites.emptyList") }  // "Star folders in Browse to see them here."
        public static func iconPosition(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("favorites.iconPosition", a0, a1) }
        public static var navigationTitle: String { tr("favorites.navigationTitle") }  // "Favorites"
        public static func removeConfirm(_ a0: CVarArg) -> String { tr("favorites.removeConfirm", a0) }
        public static func removeFailedCount(_ a0: CVarArg) -> String { tr("favorites.removeFailedCount", a0) }
        public static func removeFailedNamed(_ a0: CVarArg) -> String { tr("favorites.removeFailedNamed", a0) }
        public static var removeMessage: String { tr("favorites.removeMessage") }  // "This only removes them from Favorites."
        public static var reorderFailed: String { tr("favorites.reorderFailed") }  // "Couldn’t save the new order."
    }
    public enum FfmpegSettings {
        public static var containerPathHelp: String { tr("ffmpegSettings.containerPathHelp") }
        public static var defaultHelp: String { tr("ffmpegSettings.defaultHelp") }
        public static func detected(_ a0: CVarArg) -> String { tr("ffmpegSettings.detected", a0) }
        public static var ffmpegPath: String { tr("ffmpegSettings.ffmpegPath") }  // "Executable path"
        public static var ffmpegPlaceholder: String { tr("ffmpegSettings.ffmpegPlaceholder") }  // "/usr/local/bin/ffmpeg"
        public static var ffprobePath: String { tr("ffmpegSettings.ffprobePath") }  // "Executable path"
        public static var ffprobePlaceholder: String { tr("ffmpegSettings.ffprobePlaceholder") }  // "/usr/local/bin/ffprobe"
        public static var ffprobeTitle: String { tr("ffmpegSettings.ffprobeTitle") }  // "FFprobe"
        public static var invalid: String { tr("ffmpegSettings.invalid") }
        public static var navigationTitle: String { tr("ffmpegSettings.navigationTitle") }  // "FFmpeg"
        public static var saveButton: String { tr("ffmpegSettings.saveButton") }  // "Save changes"
        public static var serverPathHelp: String { tr("ffmpegSettings.serverPathHelp") }
        public static var subtitle: String { tr("ffmpegSettings.subtitle") }
        public static var unavailable: String { tr("ffmpegSettings.unavailable") }  // "FFmpeg settings are only available to administrators."
    }
    public enum FileInfo {
        public static func dateRange(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("fileInfo.dateRange", a0, a1) }
        public static var dateUnknown: String { tr("fileInfo.dateUnknown") }  // "Date unknown"
        public static var deleteAll: String { tr("fileInfo.deleteAll") }  // "Delete all versions"
        public static var deleteAllTitle: String { tr("fileInfo.deleteAllTitle") }  // "Delete all versions?"
        public static var deleteMessage: String { tr("fileInfo.deleteMessage") }
        public static var deleteTitle: String { tr("fileInfo.deleteTitle") }  // "Delete this version?"
        public static func diskFreeOf(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("fileInfo.diskFreeOf", a0, a1) }
        public static var kindDocument: String { tr("fileInfo.kindDocument") }  // "Word document"
        public static var kindPresentation: String { tr("fileInfo.kindPresentation") }  // "PowerPoint presentation"
        public static var kindSpreadsheet: String { tr("fileInfo.kindSpreadsheet") }  // "Excel spreadsheet"
        public static var kindText: String { tr("fileInfo.kindText") }  // "Text"
        public static func moreSelected(_ a0: CVarArg) -> String { tr("fileInfo.moreSelected", a0) }
        public static var navigationTitleFolder: String { tr("fileInfo.navigationTitleFolder") }  // "Folder"
        public static var newLink: String { tr("fileInfo.newLink") }  // "New link"
        public static var notShared: String { tr("fileInfo.notShared") }  // "No share links"
        public static var partialScan: String { tr("fileInfo.partialScan") }  // "Very large folder, only part of it was counted."
        public static var quickFavorite: String { tr("fileInfo.quickFavorite") }  // "Favorite"
        public static var quickShowInFolder: String { tr("fileInfo.quickShowInFolder") }  // "Show in folder"
        public static var renamePlaceholder: String { tr("fileInfo.renamePlaceholder") }  // "Version name"
        public static var renameTitle: String { tr("fileInfo.renameTitle") }  // "Rename version"
        public static func replaceMessage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("fileInfo.replaceMessage", a0, a1) }
        public static var replaceTitle: String { tr("fileInfo.replaceTitle") }  // "Replace this file?"
        public static var restoreConfirm: String { tr("fileInfo.restoreConfirm") }  // "Restore"
        public static func restoreMessage(_ a0: CVarArg) -> String { tr("fileInfo.restoreMessage", a0) }
        public static var restoreTitle: String { tr("fileInfo.restoreTitle") }  // "Restore this version?"
        public static var rowCamera: String { tr("fileInfo.rowCamera") }  // "Camera"
        public static var rowContains: String { tr("fileInfo.rowContains") }  // "Contains"
        public static var rowCoordinates: String { tr("fileInfo.rowCoordinates") }  // "Coordinates"
        public static var rowCreated: String { tr("fileInfo.rowCreated") }  // "Created"
        public static var rowDateCreated: String { tr("fileInfo.rowDateCreated") }  // "Date created"
        public static var rowDateModified: String { tr("fileInfo.rowDateModified") }  // "Date modified"
        public static var rowDateTaken: String { tr("fileInfo.rowDateTaken") }  // "Date taken"
        public static var rowDimensions: String { tr("fileInfo.rowDimensions") }  // "Dimensions"
        public static var rowDuration: String { tr("fileInfo.rowDuration") }  // "Duration"
        public static var rowFiles: String { tr("fileInfo.rowFiles") }  // "Files"
        public static var rowFolders: String { tr("fileInfo.rowFolders") }  // "Folders"
        public static var rowKind: String { tr("fileInfo.rowKind") }  // "Kind"
        public static var rowLens: String { tr("fileInfo.rowLens") }  // "Lens"
        public static var rowLine: String { tr("fileInfo.rowLine") }  // "Line"
        public static var rowLocation: String { tr("fileInfo.rowLocation") }  // "Location"
        public static var rowMatched: String { tr("fileInfo.rowMatched") }  // "Matched"
        public static var rowModified: String { tr("fileInfo.rowModified") }  // "Modified"
        public static var rowSize: String { tr("fileInfo.rowSize") }  // "Size"
        public static var rowSoftware: String { tr("fileInfo.rowSoftware") }  // "Software"
        public static var rowTotalSize: String { tr("fileInfo.rowTotalSize") }  // "Total size"
        public static var rowWhere: String { tr("fileInfo.rowWhere") }  // "Where"
        public static var sectionPhoto: String { tr("fileInfo.sectionPhoto") }  // "Photo details"
        public static var sectionSelected: String { tr("fileInfo.sectionSelected") }  // "Selected"
        public static var sectionServerDisk: String { tr("fileInfo.sectionServerDisk") }  // "Server disk"
        public static var sectionSharing: String { tr("fileInfo.sectionSharing") }  // "Sharing"
        public static var sectionVersions: String { tr("fileInfo.sectionVersions") }  // "Versions"
        public static var sectionVideo: String { tr("fileInfo.sectionVideo") }  // "Video details"
        public static var selectionFootnote: String { tr("fileInfo.selectionFootnote") }
        public static var versionActions: String { tr("fileInfo.versionActions") }  // "Version actions"
        public static var versionCurrent: String { tr("fileInfo.versionCurrent") }  // "Current"
        public static func versionDeleteFailed(_ a0: CVarArg) -> String { tr("fileInfo.versionDeleteFailed", a0) }
        public static var versionKept: String { tr("fileInfo.versionKept") }  // "Kept"
        public static var versionPin: String { tr("fileInfo.versionPin") }  // "Keep this version"
        public static var versionRename: String { tr("fileInfo.versionRename") }  // "Rename"
        public static var versionReplace: String { tr("fileInfo.versionReplace") }  // "Replace another file"
        public static func versionReplaced(_ a0: CVarArg) -> String { tr("fileInfo.versionReplaced", a0) }
        public static var versionRestore: String { tr("fileInfo.versionRestore") }  // "Restore"
        public static func versionRestored(_ a0: CVarArg) -> String { tr("fileInfo.versionRestored", a0) }
        public static var versionSaveCopy: String { tr("fileInfo.versionSaveCopy") }  // "Save as copy"
        public static var versionTextTruncated: String { tr("fileInfo.versionTextTruncated") }  // "Showing the first part of this version."
        public static var versionUnpin: String { tr("fileInfo.versionUnpin") }  // "Stop keeping this version"
        public static var versionViewText: String { tr("fileInfo.versionViewText") }  // "View text"
        public static var versionsLoadFailed: String { tr("fileInfo.versionsLoadFailed") }
        public static var versionsNone: String { tr("fileInfo.versionsNone") }  // "No earlier versions"
        public static var versionsNoneHint: String { tr("fileInfo.versionsNoneHint") }
    }
    public enum Filter {
        public static var all: String { tr("filter.all") }  // "All types"
        public static var archives: String { tr("filter.archives") }  // "Archives"
        public static var audio: String { tr("filter.audio") }  // "Audio"
        public static var documents: String { tr("filter.documents") }  // "Documents"
        public static var folders: String { tr("filter.folders") }  // "Folders"
        public static var images: String { tr("filter.images") }  // "Images"
        public static var other: String { tr("filter.other") }  // "Other"
        public static var videos: String { tr("filter.videos") }  // "Videos"
    }
    public enum FolderSizeSettings {
        public static var addButton: String { tr("folderSizeSettings.addButton") }  // "Add"
        public static var additional: String { tr("folderSizeSettings.additional") }  // "Added by you"
        public static var discardButton: String { tr("folderSizeSettings.discardButton") }  // "Discard"
        public static var environment: String { tr("folderSizeSettings.environment") }  // "Set by the server"
        public static func locked(_ a0: CVarArg) -> String { tr("folderSizeSettings.locked", a0) }
        public static var modeFull: String { tr("folderSizeSettings.modeFull") }  // "Everything inside them"
        public static var modeOff: String { tr("folderSizeSettings.modeOff") }  // "Off"
        public static var modeShallow: String { tr("folderSizeSettings.modeShallow") }  // "Their own files only"
        public static var navigationTitle: String { tr("folderSizeSettings.navigationTitle") }  // "Folder sizes"
        public static var none: String { tr("folderSizeSettings.none") }  // "No paths configured"
        public static var placeholder: String { tr("folderSizeSettings.placeholder") }  // "Stacks/docker/overlay2"
        public static var purpose: String { tr("folderSizeSettings.purpose") }  // "Show how big folders are, and choose folders to leave out."
        public static var running: String { tr("folderSizeSettings.running") }  // "Measure folder sizes"
        public static var runningHelp: String { tr("folderSizeSettings.runningHelp") }
        public static var saveButton: String { tr("folderSizeSettings.saveButton") }  // "Save changes"
        public static var subtitle: String { tr("folderSizeSettings.subtitle") }  // "Exclude paths from folder size calculation and indexing."
        public static var unavailable: String { tr("folderSizeSettings.unavailable") }  // "Folder size settings are only available to administrators."
    }
    public enum Gallery {
        public static var checkConnection: String { tr("gallery.checkConnection") }  // "Check the connection and try again."
        public static var decodeFailed: String { tr("gallery.decodeFailed") }  // "The file may be damaged or in a format this Mac can’t read."
        public static var loadFailed: String { tr("gallery.loadFailed") }  // "Couldn’t load this image."
        public static func loadFailedTitle(_ a0: CVarArg) -> String { tr("gallery.loadFailedTitle", a0) }
        public static var passwordInvalid: String { tr("gallery.passwordInvalid") }  // "That password isn’t right."
        public static var passwordProtected: String { tr("gallery.passwordProtected") }  // "This document is protected. Enter its password to open it."
    }
    public enum Grid {
        public static var sectionFiles: String { tr("grid.sectionFiles") }  // "Files"
        public static var sectionFolders: String { tr("grid.sectionFolders") }  // "Folders"
        public static var settingsButton: String { tr("grid.settingsButton") }  // "Grid settings"
    }
    public enum Language {
        public static var navigationTitle: String { tr("language.navigationTitle") }  // "Language"
        public static var systemDefault: String { tr("language.systemDefault") }  // "System default"
        public static var systemDefaultSubtitle: String { tr("language.systemDefaultSubtitle") }  // "Follow your device language"
    }
    public enum Licenses {
        public static var navigationTitle: String { tr("licenses.navigationTitle") }  // "Open source licenses"
    }
    public enum Lock {
        public static func errorUnreachable(_ a0: CVarArg) -> String { tr("lock.errorUnreachable", a0) }
        public static func otherAccount(_ a0: CVarArg) -> String { tr("lock.otherAccount", a0) }
        public static var reason: String { tr("lock.reason") }  // "Locked by Require sign in. Sign in again to open your files."
        public static var selectOrAddAccount: String { tr("lock.selectOrAddAccount") }  // "Select or add account"
        public static var signIn: String { tr("lock.signIn") }  // "Sign in"
        public static var status: String { tr("lock.status") }  // "Locked"
        public static var subtitle: String { tr("lock.subtitle") }  // "Sign in again to open your files."
        public static var title: String { tr("lock.title") }  // "NextExplorer is locked"
    }
    public enum LockedSettings {
        public static var accountFooter: String { tr("lockedSettings.accountFooter") }
        public static func note(_ a0: CVarArg) -> String { tr("lockedSettings.note", a0) }
        public static var showLockScreen: String { tr("lockedSettings.showLockScreen") }  // "Show lock screen"
    }
    public enum Login {
        public static var addClientCertificate: String { tr("login.addClientCertificate") }  // "Add certificate"
        public static var addClientCertificateHint: String { tr("login.addClientCertificateHint") }  // "Only if your server asks for one"
        public static var changeClientCertificate: String { tr("login.changeClientCertificate") }  // "Change"
        public static var checkingServer: String { tr("login.checkingServer") }  // "Checking the server"
        public static var clientCertificateAdded: String { tr("login.clientCertificateAdded") }  // "Certificate added"
        public static var codeField: String { tr("login.codeField") }  // "Code"
        public static var codeIntroAuthenticator: String { tr("login.codeIntroAuthenticator") }
        public static var codeIntroRecovery: String { tr("login.codeIntroRecovery") }  // "Enter one of your recovery codes. Each one works only once."
        public static var codeSubmit: String { tr("login.codeSubmit") }  // "Verify"
        public static var codeTitle: String { tr("login.codeTitle") }  // "Enter your code"
        public static var codeUseAuthenticator: String { tr("login.codeUseAuthenticator") }  // "Use the authenticator code instead"
        public static var codeUseRecovery: String { tr("login.codeUseRecovery") }  // "Use a recovery code instead"
        public static var continueButton: String { tr("login.continueButton") }  // "Continue"
        public static var diagnosticsButton: String { tr("login.diagnosticsButton") }  // "Share sign in log"
        public static var diagnosticsEmpty: String { tr("login.diagnosticsEmpty") }  // "No sign in attempts yet"
        public static var diagnosticsIntro: String { tr("login.diagnosticsIntro") }
        public static var diagnosticsTitle: String { tr("login.diagnosticsTitle") }  // "Sign in log"
        public static func errorAccountAlreadyAdded(_ a0: CVarArg) -> String { tr("login.errorAccountAlreadyAdded", a0) }
        public static var errorAccountNameInUse: String { tr("login.errorAccountNameInUse") }
        public static var errorClientCertificateRejected: String { tr("login.errorClientCertificateRejected") }  // "The server refused this client certificate."
        public static var errorClientCertificateRequired: String { tr("login.errorClientCertificateRequired") }  // "This server asks for a client certificate."
        public static var errorIncomplete: String { tr("login.errorIncomplete") }  // "Sign in didn’t complete. Try again."
        public static var errorInvalidCode: String { tr("login.errorInvalidCode") }  // "That code isn’t right. Wait for a new one."
        public static var errorInvalidCredentials: String { tr("login.errorInvalidCredentials") }  // "That name or password isn’t right."
        public static var errorInvalidServer: String { tr("login.errorInvalidServer") }  // "Enter a valid server address."
        public static var errorKeychain: String { tr("login.errorKeychain") }  // "Couldn’t save your session on this device."
        public static var errorNoAuthMethods: String { tr("login.errorNoAuthMethods") }
        public static var errorRateLimited: String { tr("login.errorRateLimited") }  // "Too many attempts. Wait a few minutes and try again."
        public static var errorSecondFactorExpired: String { tr("login.errorSecondFactorExpired") }  // "That sign in expired. Enter your password again."
        public static func errorServer(_ a0: CVarArg) -> String { tr("login.errorServer", a0) }
        public static var errorServerCertificateChanged: String { tr("login.errorServerCertificateChanged") }
        public static var errorServerCertificateNotTrusted: String { tr("login.errorServerCertificateNotTrusted") }  // "This server’s certificate isn’t trusted."
        public static var errorSessionExpired: String { tr("login.errorSessionExpired") }  // "Your session expired. Sign in again."
        public static var errorSso: String { tr("login.errorSso") }  // "Single sign‑on didn’t complete. Try again."
        public static var errorUnexpectedResponse: String { tr("login.errorUnexpectedResponse") }  // "That isn’t a NextExplorer server. Check the address."
        public static var errorUnreachable: String { tr("login.errorUnreachable") }  // "Couldn’t reach that server. Check the address and try again."
        public static var forgotPasswordHint: String { tr("login.forgotPasswordHint") }  // "Forgot it? Your server’s administrator can set a new one."
        public static var helpShort: String { tr("login.helpShort") }  // "Help"
        public static var hidePassword: String { tr("login.hidePassword") }  // "Hide password"
        public static var identifierField: String { tr("login.identifierField") }  // "Username or email"
        public static var logShort: String { tr("login.logShort") }  // "Log"
        public static var lostCodesHint: String { tr("login.lostCodesHint") }
        public static var manageClientCertificate: String { tr("login.manageClientCertificate") }  // "Manage certificate"
        public static var orDivider: String { tr("login.orDivider") }  // "or"
        public static var otherServerQuestion: String { tr("login.otherServerQuestion") }  // "Where’s the other server?"
        public static var passwordField: String { tr("login.passwordField") }  // "Password"
        public static var plaintextWarning: String { tr("login.plaintextWarning") }
        public static var portHint: String { tr("login.portHint") }
        public static var recoveryTitle: String { tr("login.recoveryTitle") }  // "Enter a recovery code"
        public static var schemeAccessibility: String { tr("login.schemeAccessibility") }  // "Connection type"
        public static var schemeHttpDetail: String { tr("login.schemeHttpDetail") }  // "Not encrypted, local networks only"
        public static var schemeHttpsDetail: String { tr("login.schemeHttpsDetail") }  // "Encrypted, recommended"
        public static var serverAddressLabel: String { tr("login.serverAddressLabel") }  // "Server address"
        public static var serverInfoAccessibility: String { tr("login.serverInfoAccessibility") }  // "About connecting to a server"
        public static var serverInfoAdminBody: String { tr("login.serverInfoAdminBody") }
        public static var serverInfoAdminTitle: String { tr("login.serverInfoAdminTitle") }  // "Someone set it up for me"
        public static var serverInfoBack: String { tr("login.serverInfoBack") }  // "Back to sign in"
        public static var serverInfoBody: String { tr("login.serverInfoBody") }
        public static var serverInfoGuide: String { tr("login.serverInfoGuide") }  // "Open setup guide"
        public static var serverInfoIntro: String { tr("login.serverInfoIntro") }
        public static var serverInfoNeedAccount: String { tr("login.serverInfoNeedAccount") }  // "Your account"
        public static var serverInfoNeedAccountDetail: String { tr("login.serverInfoNeedAccountDetail") }  // "Username or email and password, or SSO"
        public static var serverInfoNeedAddress: String { tr("login.serverInfoNeedAddress") }  // "The web address"
        public static var serverInfoNeedAddressDetail: String { tr("login.serverInfoNeedAddressDetail") }  // "Like files.example.com"
        public static var serverInfoNeedCertificate: String { tr("login.serverInfoNeedCertificate") }  // "A certificate file"
        public static var serverInfoNeedCertificateDetail: String { tr("login.serverInfoNeedCertificateDetail") }  // "Only if they say the server needs one"
        public static var serverInfoQuestion: String { tr("login.serverInfoQuestion") }  // "Do you have a server?"
        public static var serverInfoSetupTitle: String { tr("login.serverInfoSetupTitle") }  // "Set up my own"
        public static var serverInfoTitle: String { tr("login.serverInfoTitle") }  // "What is a server?"
        public static var serverQuestion: String { tr("login.serverQuestion") }  // "What’s the address of your server?"
        public static var serverSubtitle: String { tr("login.serverSubtitle") }  // "The address you open NextExplorer at in a browser."
        public static var sessionEndedNotice: String { tr("login.sessionEndedNotice") }
        public static var showPassword: String { tr("login.showPassword") }  // "Show password"
        public static var ssoButton: String { tr("login.ssoButton") }  // "Sign in with SSO"
        public static var ssoClientCertificateNote: String { tr("login.ssoClientCertificateNote") }
        public static var ssoOnlyNote: String { tr("login.ssoOnlyNote") }
        public static var stepCode: String { tr("login.stepCode") }  // "Code"
        public static var stepLogIn: String { tr("login.stepLogIn") }  // "Sign in"
        public static var stepServer: String { tr("login.stepServer") }  // "Server"
        public static var submit: String { tr("login.submit") }  // "Sign in"
        public static var testConnection: String { tr("login.testConnection") }  // "Test connection"
        public static var troubleTitle: String { tr("login.troubleTitle") }  // "Trouble signing in?"
        public static var trustCertificateButton: String { tr("login.trustCertificateButton") }  // "Trust and continue"
        public static func trustCertificateMessage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("login.trustCertificateMessage", a0, a1) }
        public static var trustCertificateTitle: String { tr("login.trustCertificateTitle") }  // "Trust this server?"
        public static func usingClientCertificate(_ a0: CVarArg) -> String { tr("login.usingClientCertificate", a0) }
    }
    public enum MacSettings {
        public static var accountSettings: String { tr("macSettings.accountSettings") }  // "Account settings"
        public static var addAccount: String { tr("macSettings.addAccount") }  // "Add account"
        public static var addAccountOnHeader: String { tr("macSettings.addAccountOnHeader") }  // "Add an account on"
        public static var anotherServer: String { tr("macSettings.anotherServer") }  // "Another server"
        public static var anotherServerDetail: String { tr("macSettings.anotherServerDetail") }  // "Enter a server address"
        public static var cache: String { tr("macSettings.cache") }  // "Cache"
        public static var cachedFiles: String { tr("macSettings.cachedFiles") }  // "Cached files"
        public static var changePassword: String { tr("macSettings.changePassword") }  // "Change password"
        public static var choose: String { tr("macSettings.choose") }  // "Choose"
        public static var email: String { tr("macSettings.email") }  // "Email"
        public static var permission: String { tr("macSettings.permission") }  // "Permission"
        public static var role: String { tr("macSettings.role") }  // "Role"
        public static var roleAdmin: String { tr("macSettings.roleAdmin") }  // "Administrator"
        public static var signOut: String { tr("macSettings.signOut") }  // "Sign out"
        public static var status: String { tr("macSettings.status") }  // "Status"
        public static var statusSignedIn: String { tr("macSettings.statusSignedIn") }  // "Signed in"
        public static var support: String { tr("macSettings.support") }  // "Help and support"
        public static var switchAccount: String { tr("macSettings.switchAccount") }  // "Switch to this account"
        public static var switchAccountHeader: String { tr("macSettings.switchAccountHeader") }  // "Switch account"
        public static var username: String { tr("macSettings.username") }  // "Username"
    }
    public enum Media {
        public static var audioTrack: String { tr("media.audioTrack") }  // "Audio track"
        public static var clientCertificateUnsupported: String { tr("media.clientCertificateUnsupported") }
        public static var pause: String { tr("media.pause") }  // "Pause"
        public static var play: String { tr("media.play") }  // "Play"
        public static var playbackSpeed: String { tr("media.playbackSpeed") }  // "Playback speed"
        public static var position: String { tr("media.position") }  // "Playback position"
        public static func positionValue(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("media.positionValue", a0, a1) }
        public static var skipBack: String { tr("media.skipBack") }  // "Back 10 seconds"
        public static var skipForward: String { tr("media.skipForward") }  // "Forward 10 seconds"
        public static func speedValue(_ a0: CVarArg) -> String { tr("media.speedValue", a0) }
        public static var subtitles: String { tr("media.subtitles") }  // "Subtitles"
        public static var tracks: String { tr("media.tracks") }  // "Audio and subtitles"
    }
    public enum Menu {
        public static var about: String { tr("menu.about") }  // "About NextExplorer"
        public static var clearRecent: String { tr("menu.clearRecent") }  // "Clear Menu"
        public static var copyPath: String { tr("menu.copyPath") }  // "Copy Path"
        public static var enclosingFolder: String { tr("menu.enclosingFolder") }  // "Enclosing Folder"
        public static var forward: String { tr("menu.forward") }  // "Forward"
        public static var getInfo: String { tr("menu.getInfo") }  // "Get Info"
        public static var go: String { tr("menu.go") }  // "Go"
        public static var goToFolder: String { tr("menu.goToFolder") }  // "Go to Folder"
        public static var goToFolderPlaceholder: String { tr("menu.goToFolderPlaceholder") }  // "Documents/Reports"
        public static var goToFolderTitle: String { tr("menu.goToFolderTitle") }  // "Go to the folder:"
        public static var hideInspector: String { tr("menu.hideInspector") }  // "Hide Inspector"
        public static var newFile: String { tr("menu.newFile") }  // "Create File"
        public static var newFolder: String { tr("menu.newFolder") }  // "Create Folder"
        public static var quitTransfersConfirm: String { tr("menu.quitTransfersConfirm") }  // "Quit"
        public static var quitTransfersMessage: String { tr("menu.quitTransfersMessage") }
        public static var quitTransfersTitle: String { tr("menu.quitTransfersTitle") }  // "Quit NextExplorer?"
        public static var rateApp: String { tr("menu.rateApp") }  // "Rate NextExplorer"
        public static var recentFolders: String { tr("menu.recentFolders") }  // "Recent Folders"
        public static var redo: String { tr("menu.redo") }  // "Redo"
        public static var refresh: String { tr("menu.refresh") }  // "Refresh"
        public static var selectAll: String { tr("menu.selectAll") }  // "Select All"
        public static var showAll: String { tr("menu.showAll") }  // "Show all"
        public static var support: String { tr("menu.support") }  // "NextExplorer Support"
        public static var toggleSidebar: String { tr("menu.toggleSidebar") }  // "Show or Hide Sidebar"
        public static var undo: String { tr("menu.undo") }  // "Undo"
        public static var zoomIn: String { tr("menu.zoomIn") }  // "Zoom In"
        public static var zoomOut: String { tr("menu.zoomOut") }  // "Zoom Out"
        public static var zoomToFit: String { tr("menu.zoomToFit") }  // "Zoom to Fit"
    }
    public enum OfficeEditor {
        public static var offlineCopy: String { tr("officeEditor.offlineCopy") }  // "Can’t edit offline. Showing the saved copy."
        public static var openFailedTitle: String { tr("officeEditor.openFailedTitle") }  // "Couldn’t open the editor"
        public static var saved: String { tr("officeEditor.saved") }  // "All changes saved"
        public static var saving: String { tr("officeEditor.saving") }  // "Saving…"
        public static var viewOnly: String { tr("officeEditor.viewOnly") }  // "View only"
    }
    public enum Offline {
        public static func added(_ a0: CVarArg) -> String { tr("offline.added", a0) }
        public static func available(_ a0: CVarArg) -> String { tr("offline.available", a0) }
        public static var badgeAvailable: String { tr("offline.badgeAvailable") }  // "Available offline"
        public static var chooseFiles: String { tr("offline.chooseFiles") }  // "Choose files"
        public static var downloadFailed: String { tr("offline.downloadFailed") }  // "The offline download couldn’t be completed."
        public static func downloadingName(_ a0: CVarArg) -> String { tr("offline.downloadingName", a0) }
        public static var footnote: String { tr("offline.footnote") }  // "Downloaded files open even without a connection."
        public static var manageEmpty: String { tr("offline.manageEmpty") }  // "Nothing is downloaded for offline use."
        public static var manageEmptyTitle: String { tr("offline.manageEmptyTitle") }  // "Nothing downloaded yet"
        public static var manageRow: String { tr("offline.manageRow") }  // "Manage offline files"
        public static var manageTitle: String { tr("offline.manageTitle") }  // "Offline files"
        public static var newFilesBadge: String { tr("offline.newFilesBadge") }  // "New files available offline"
        public static var preferOfflineSubtitle: String { tr("offline.preferOfflineSubtitle") }
        public static var preferOfflineToggle: String { tr("offline.preferOfflineToggle") }  // "Play downloaded copies"
        public static var preparing: String { tr("offline.preparing") }  // "Preparing…"
        public static func progressCount(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("offline.progressCount", a0, a1) }
        public static var removeConfirmMessage: String { tr("offline.removeConfirmMessage") }
        public static var removeConfirmTitle: String { tr("offline.removeConfirmTitle") }  // "Remove offline files?"
        public static func removeEmptiesFolderMessage(_ a0: CVarArg) -> String { tr("offline.removeEmptiesFolderMessage", a0) }
        public static var removeItemMessage: String { tr("offline.removeItemMessage") }
        public static func removeItemTitle(_ a0: CVarArg) -> String { tr("offline.removeItemTitle", a0) }
        public static var removeItemsMessage: String { tr("offline.removeItemsMessage") }
        public static func removeItemsTitle(_ a0: CVarArg) -> String { tr("offline.removeItemsTitle", a0) }
        public static var removeRow: String { tr("offline.removeRow") }  // "Remove offline files"
        public static var renameOnServerHint: String { tr("offline.renameOnServerHint") }  // "This renames the file on the server too."
        public static var resyncRow: String { tr("offline.resyncRow") }  // "Update offline files"
        public static var rowUpdateFailed: String { tr("offline.rowUpdateFailed") }  // "Couldn’t update"
        public static var rowUpdating: String { tr("offline.rowUpdating") }  // "Updating…"
        public static var rowWaitingForNetwork: String { tr("offline.rowWaitingForNetwork") }  // "Waiting for network"
        public static var sectionSavedEarlier: String { tr("offline.sectionSavedEarlier") }  // "Saved earlier"
        public static var sectionTitle: String { tr("offline.sectionTitle") }  // "Offline"
        public static func selectionAtLeast(_ a0: CVarArg) -> String { tr("offline.selectionAtLeast", a0) }
        public static var selectionDownload: String { tr("offline.selectionDownload") }  // "Download"
        public static var selectionEmpty: String { tr("offline.selectionEmpty") }  // "This folder is empty"
        public static var selectionEstimate: String { tr("offline.selectionEstimate") }  // "Estimated download"
        public static var selectionInsufficientSpace: String { tr("offline.selectionInsufficientSpace") }  // "Not enough free space on this device"
        public static var selectionLoadFailed: String { tr("offline.selectionLoadFailed") }  // "This folder couldn’t be loaded."
        public static var selectionTitle: String { tr("offline.selectionTitle") }  // "Keep offline"
        public static var settingsRow: String { tr("offline.settingsRow") }  // "Keep files offline"
        public static var shareNotKept: String { tr("offline.shareNotKept") }  // "These files aren’t on this device yet."
        public static var tabEmpty: String { tr("offline.tabEmpty") }
        public static var thisIPadOnly: String { tr("offline.thisIPadOnly") }  // "This iPad only"
        public static var thisMacOnly: String { tr("offline.thisMacOnly") }  // "This Mac only"
        public static var tunnelSpeedNote: String { tr("offline.tunnelSpeedNote") }
        public static var waitingForNetwork: String { tr("offline.waitingForNetwork") }  // "Will download when you’re back online"
    }
    public enum OpenWith {
        public static var failed: String { tr("openWith.failed") }  // "Couldn’t open this file."
        public static func openIn(_ a0: CVarArg) -> String { tr("openWith.openIn", a0) }
        public static var openWith: String { tr("openWith.openWith") }  // "Open with"
        public static var print: String { tr("openWith.print") }  // "Print"
        public static var viewAsText: String { tr("openWith.viewAsText") }  // "View as text"
    }
    public enum PdfPreview {
        public static func pageIndicator(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("pdfPreview.pageIndicator", a0, a1) }
    }
    public enum Permissions {
        public static var applyToEnclosed: String { tr("permissions.applyToEnclosed") }  // "Apply to enclosed items"
        public static var errorAccountName: String { tr("permissions.errorAccountName") }
        public static var fieldGroup: String { tr("permissions.fieldGroup") }  // "Group"
        public static var fieldOwner: String { tr("permissions.fieldOwner") }  // "Owner"
        public static var modeSavedOwnershipFailed: String { tr("permissions.modeSavedOwnershipFailed") }  // "The mode was saved, but not the owner or group."
        public static var numericLabel: String { tr("permissions.numericLabel") }  // "Numeric"
        public static var ownershipNote: String { tr("permissions.ownershipNote") }
        public static var rightExecute: String { tr("permissions.rightExecute") }  // "Execute"
        public static var rightOpen: String { tr("permissions.rightOpen") }  // "Open"
        public static var rightRead: String { tr("permissions.rightRead") }  // "Read"
        public static var rightRun: String { tr("permissions.rightRun") }  // "Run"
        public static var rightWrite: String { tr("permissions.rightWrite") }  // "Write"
        public static var scopeEveryone: String { tr("permissions.scopeEveryone") }  // "Everyone"
        public static var scopeGroup: String { tr("permissions.scopeGroup") }  // "Group"
        public static var scopeOthers: String { tr("permissions.scopeOthers") }  // "Others"
        public static var scopeOwner: String { tr("permissions.scopeOwner") }  // "Owner"
        public static var sectionMode: String { tr("permissions.sectionMode") }  // "Mode"
        public static var title: String { tr("permissions.title") }  // "Permissions"
        public static func titleFor(_ a0: CVarArg) -> String { tr("permissions.titleFor", a0) }
    }
    public enum PreviewToolbar {
        public static var close: String { tr("previewToolbar.close") }  // "Close"
        public static var createShareLink: String { tr("previewToolbar.createShareLink") }  // "Create share link"
        public static var delete: String { tr("previewToolbar.delete") }  // "Delete"
        public static var download: String { tr("previewToolbar.download") }  // "Download"
        public static var rename: String { tr("previewToolbar.rename") }  // "Rename"
        public static var savePhoto: String { tr("previewToolbar.savePhoto") }  // "Save photo"
        public static var saveVideo: String { tr("previewToolbar.saveVideo") }  // "Save video"
        public static var share: String { tr("previewToolbar.share") }  // "Share"
        public static var shareFailed: String { tr("previewToolbar.shareFailed") }  // "Couldn’t share this file"
    }
    public enum RequireSignIn {
        public static var appStart: String { tr("requireSignIn.appStart") }  // "Only when the app restarts"
        public static var fiveMinutes: String { tr("requireSignIn.fiveMinutes") }  // "After 5 minutes"
        public static var footer: String { tr("requireSignIn.footer") }
        public static var immediately: String { tr("requireSignIn.immediately") }  // "Immediately"
        public static var keepOfflineFiles: String { tr("requireSignIn.keepOfflineFiles") }  // "Keep offline files"
        public static var keepOfflineFilesFooter: String { tr("requireSignIn.keepOfflineFilesFooter") }
        public static var navigationTitle: String { tr("requireSignIn.navigationTitle") }  // "Require sign in"
        public static var oneMinute: String { tr("requireSignIn.oneMinute") }  // "After 1 minute"
        public static var sectionLock: String { tr("requireSignIn.sectionLock") }  // "Lock after leaving"
        public static var thirtySeconds: String { tr("requireSignIn.thirtySeconds") }  // "After 30 seconds"
        public static var toggle: String { tr("requireSignIn.toggle") }  // "Require sign in"
    }
    public enum Search {
        public static var fromAllFolders: String { tr("search.fromAllFolders") }  // "Results from all folders"
        public static var inOtherFolders: String { tr("search.inOtherFolders") }  // "In other folders"
        public static func nothingInThisFolder(_ a0: CVarArg) -> String { tr("search.nothingInThisFolder", a0) }
        public static var onDevice: String { tr("search.onDevice") }  // "On this device"
        public static func onlyFolder(_ a0: CVarArg) -> String { tr("search.onlyFolder", a0) }
        public static var remote: String { tr("search.remote") }  // "Remote"
        public static var showAllEverywhere: String { tr("search.showAllEverywhere") }  // "Show all results everywhere"
        public static var volumes: String { tr("search.volumes") }  // "Volumes"
    }
    public enum SearchIndexSettings {
        public static var addButton: String { tr("searchIndexSettings.addButton") }  // "Add"
        public static var additional: String { tr("searchIndexSettings.additional") }  // "Added by you"
        public static var discardButton: String { tr("searchIndexSettings.discardButton") }  // "Discard"
        public static var environment: String { tr("searchIndexSettings.environment") }  // "Set by the server"
        public static func locked(_ a0: CVarArg) -> String { tr("searchIndexSettings.locked", a0) }
        public static var navigationTitle: String { tr("searchIndexSettings.navigationTitle") }  // "Search index"
        public static var none: String { tr("searchIndexSettings.none") }  // "No paths configured"
        public static var placeholder: String { tr("searchIndexSettings.placeholder") }  // "Backups/2024"
        public static var purpose: String { tr("searchIndexSettings.purpose") }  // "Search inside documents, and choose folders to leave out."
        public static var running: String { tr("searchIndexSettings.running") }  // "Keep a search index"
        public static var runningHelp: String { tr("searchIndexSettings.runningHelp") }
        public static var saveButton: String { tr("searchIndexSettings.saveButton") }  // "Save changes"
        public static var subtitle: String { tr("searchIndexSettings.subtitle") }  // "Exclude paths from content indexing."
        public static var unavailable: String { tr("searchIndexSettings.unavailable") }  // "Search index settings are only available to administrators."
    }
    public enum Select {
        public static var deselectAll: String { tr("select.deselectAll") }  // "Deselect all"
        public static var gridView: String { tr("select.gridView") }  // "Grid view"
        public static var listView: String { tr("select.listView") }  // "List view"
        public static var selectAll: String { tr("select.selectAll") }  // "Select all"
        public static var selectItems: String { tr("select.selectItems") }  // "Select items"
        public static var slideTipMessage: String { tr("select.slideTipMessage") }
        public static var slideTipTitle: String { tr("select.slideTipTitle") }  // "Slide to select"
    }
    public enum ServerCertificate {
        public static func changedMessage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("serverCertificate.changedMessage", a0, a1) }
        public static var changedTitle: String { tr("serverCertificate.changedTitle") }  // "This server’s certificate changed"
        public static var check: String { tr("serverCertificate.check") }  // "Check"
        public static var header: String { tr("serverCertificate.header") }  // "Connection"
        public static var notSaved: String { tr("serverCertificate.notSaved") }  // "Couldn’t save your choice on this device"
        public static var title: String { tr("serverCertificate.title") }  // "Server certificate"
        public static var trustNew: String { tr("serverCertificate.trustNew") }  // "Trust the new one"
        public static var trusted: String { tr("serverCertificate.trusted") }  // "Trusted"
        public static var unreachable: String { tr("serverCertificate.unreachable") }  // "Couldn’t reach the server"
    }
    public enum ServerDetails {
        public static var cameraDeniedMessage: String { tr("serverDetails.cameraDeniedMessage") }  // "Turn on camera access in Settings to take a photo."
        public static var cameraDeniedTitle: String { tr("serverDetails.cameraDeniedTitle") }  // "Camera access off"
        public static var changeLogo: String { tr("serverDetails.changeLogo") }  // "Change icon"
        public static var chooseFromGallery: String { tr("serverDetails.chooseFromGallery") }  // "Choose from Photos"
        public static var logoErrorTooLarge: String { tr("serverDetails.logoErrorTooLarge") }  // "That image is too large. Pick one under 2 MB."
        public static var nameErrorEmpty: String { tr("serverDetails.nameErrorEmpty") }  // "Server name can’t be empty."
        public static var nameHelp: String { tr("serverDetails.nameHelp") }
        public static var nameLabel: String { tr("serverDetails.nameLabel") }  // "Server name"
        public static var namePlaceholder: String { tr("serverDetails.namePlaceholder") }  // "Explorer"
        public static var takePhoto: String { tr("serverDetails.takePhoto") }  // "Take photo"
        public static var updateButton: String { tr("serverDetails.updateButton") }  // "Save changes"
        public static var urlFootnote: String { tr("serverDetails.urlFootnote") }  // "To use another address, add it as a new account."
        public static var urlLabel: String { tr("serverDetails.urlLabel") }  // "Server address"
    }
    public enum ServerSettings {
        public static var detailSeparator: String { tr("serverSettings.detailSeparator") }  // " · "
        public static func featureOffHowTo(_ a0: CVarArg) -> String { tr("serverSettings.featureOffHowTo", a0) }
        public static var featureOffKept: String { tr("serverSettings.featureOffKept") }
        public static var featureOffTitle: String { tr("serverSettings.featureOffTitle") }  // "This feature is off"
        public static var featureOffUseSwitch: String { tr("serverSettings.featureOffUseSwitch") }  // "Turn it on with the switch above."
    }
    public enum ServerTools {
        public static func cannotOpenFormats(_ a0: CVarArg) -> String { tr("serverTools.cannotOpenFormats", a0) }
        public static var installed: String { tr("serverTools.installed") }  // "Installed"
        public static var missing: String { tr("serverTools.missing") }  // "Missing"
        public static func missingFormats(_ a0: CVarArg) -> String { tr("serverTools.missingFormats", a0) }
        public static var navigationTitle: String { tr("serverTools.navigationTitle") }  // "Server tools"
        public static var notUsed: String { tr("serverTools.notUsed") }  // "Not used"
        public static func package(_ a0: CVarArg) -> String { tr("serverTools.package", a0) }
        public static var purposeFfmpeg: String { tr("serverTools.purposeFfmpeg") }  // "Makes thumbnails and previews of videos."
        public static var purposeFfprobe: String { tr("serverTools.purposeFfprobe") }  // "Reads length, size and format of videos and music."
        public static var purposeRipgrep: String { tr("serverTools.purposeRipgrep") }  // "Searches for words inside files."
        public static var purposeRsync: String { tr("serverTools.purposeRsync") }  // "Copies and moves large folders."
        public static var purposeSevenZip: String { tr("serverTools.purposeSevenZip") }  // "Opens and creates archives."
        public static var subtitle: String { tr("serverTools.subtitle") }
        public static var unavailable: String { tr("serverTools.unavailable") }  // "Server tools are only available to administrators."
    }
    public enum Settings {
        public static func accountActiveLabel(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("settings.accountActiveLabel", a0, a1) }
        public static var accountChangeFailed: String { tr("settings.accountChangeFailed") }  // "Couldn’t change your accounts right now. Try again."
        public static var accountSignOut: String { tr("settings.accountSignOut") }  // "Sign out"
        public static var accountSignOutMessage: String { tr("settings.accountSignOutMessage") }
        public static var addAccount: String { tr("settings.addAccount") }  // "Add account"
        public static var adminGroupAccess: String { tr("settings.adminGroupAccess") }  // "Access and recovery"
        public static var adminGroupMonitoring: String { tr("settings.adminGroupMonitoring") }  // "Monitoring"
        public static func appVersion(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("settings.appVersion", a0, a1) }
        public static var badgeActive: String { tr("settings.badgeActive") }  // "Active"
        public static var changesSaved: String { tr("settings.changesSaved") }  // "Changes saved"
        public static var clearCacheConfirm: String { tr("settings.clearCacheConfirm") }  // "Clear"
        public static var clearCacheMessage: String { tr("settings.clearCacheMessage") }
        public static var clearCacheTitle: String { tr("settings.clearCacheTitle") }  // "Clear cache?"
        public static var clientCertificate: String { tr("settings.clientCertificate") }  // "Client certificate"
        public static var clientCertificateExpired: String { tr("settings.clientCertificateExpired") }  // "Expired"
        public static var clientCertificateExpiresSoon: String { tr("settings.clientCertificateExpiresSoon") }  // "Expires soon"
        public static var clientCertificateNone: String { tr("settings.clientCertificateNone") }  // "None"
        public static var creditsLikeApp: String { tr("settings.creditsLikeApp") }  // "Like the app?"
        public static var creditsMadeBy: String { tr("settings.creditsMadeBy") }  // "Made with ❤️ by Phillip Maizza"
        public static var dateFormatNavigationTitle: String { tr("settings.dateFormatNavigationTitle") }  // "Date format"
        public static var dateFormatShowTime: String { tr("settings.dateFormatShowTime") }  // "Show time"
        public static var defaultSortFooter: String { tr("settings.defaultSortFooter") }
        public static var groupAdministration: String { tr("settings.groupAdministration") }  // "Administration"
        public static var groupApp: String { tr("settings.groupApp") }  // "App"
        public static var groupFileLists: String { tr("settings.groupFileLists") }  // "File lists"
        public static var groupPreviews: String { tr("settings.groupPreviews") }  // "Previews"
        public static var groupTheme: String { tr("settings.groupTheme") }  // "Theme"
        public static func launchFolderAccount(_ a0: CVarArg) -> String { tr("settings.launchFolderAccount", a0) }
        public static var launchFolderClear: String { tr("settings.launchFolderClear") }  // "Remove launch folder"
        public static func launchFolderFooter(_ a0: CVarArg) -> String { tr("settings.launchFolderFooter", a0) }
        public static var launchFolderFooterMac: String { tr("settings.launchFolderFooterMac") }
        public static var launchFolderFooterTouch: String { tr("settings.launchFolderFooterTouch") }
        public static var launchFolderTopLevel: String { tr("settings.launchFolderTopLevel") }  // "Top level"
        public static var maxUploadSize: String { tr("settings.maxUploadSize") }  // "Maximum upload size"
        public static var maxUploadSizeHelp: String { tr("settings.maxUploadSizeHelp") }  // "Per file, in MB. 0 means no limit."
        public static func moreAccountsBadge(_ a0: CVarArg) -> String { tr("settings.moreAccountsBadge", a0) }
        public static var navigationTitle: String { tr("settings.navigationTitle") }  // "Settings"
        public static var removeAllDownloadsConfirm: String { tr("settings.removeAllDownloadsConfirm") }  // "Remove all"
        public static var removeAllDownloadsMessage: String { tr("settings.removeAllDownloadsMessage") }
        public static var removeAllDownloadsTitle: String { tr("settings.removeAllDownloadsTitle") }  // "Remove all downloads?"
        public static var rowAccessRules: String { tr("settings.rowAccessRules") }  // "Folder access rules"
        public static var rowAddPassword: String { tr("settings.rowAddPassword") }  // "Add password"
        public static var rowAppearance: String { tr("settings.rowAppearance") }  // "Appearance"
        public static var rowBranding: String { tr("settings.rowBranding") }  // "Name and logo"
        public static var rowChangePassword: String { tr("settings.rowChangePassword") }  // "Change password"
        public static var rowClearCache: String { tr("settings.rowClearCache") }  // "Clear cache"
        public static var rowDateFormat: String { tr("settings.rowDateFormat") }  // "Date format"
        public static var rowDefaultSort: String { tr("settings.rowDefaultSort") }  // "Default sort"
        public static var rowLanguage: String { tr("settings.rowLanguage") }  // "Language"
        public static var rowOpenSourceLicenses: String { tr("settings.rowOpenSourceLicenses") }  // "Open source licenses"
        public static var rowOpensAtLaunch: String { tr("settings.rowOpensAtLaunch") }  // "Opens at launch"
        public static var rowPrivacyPolicy: String { tr("settings.rowPrivacyPolicy") }  // "Privacy policy"
        public static var rowRateApp: String { tr("settings.rowRateApp") }  // "Rate NextExplorer"
        public static var rowRemoveAllDownloads: String { tr("settings.rowRemoveAllDownloads") }  // "Remove all downloads"
        public static var rowRequireSignIn: String { tr("settings.rowRequireSignIn") }  // "Require sign in"
        public static var rowServer: String { tr("settings.rowServer") }  // "Server"
        public static var rowSortOrder: String { tr("settings.rowSortOrder") }  // "Order"
        public static var rowSupport: String { tr("settings.rowSupport") }  // "Help and support"
        public static var rowTermsOfUse: String { tr("settings.rowTermsOfUse") }  // "Terms of use"
        public static var rowThumbnailSize: String { tr("settings.rowThumbnailSize") }  // "Grid size"
        public static var rowThumbnails: String { tr("settings.rowThumbnails") }  // "Thumbnails"
        public static var rowUserManagement: String { tr("settings.rowUserManagement") }  // "User management"
        public static var sectionAccounts: String { tr("settings.sectionAccounts") }  // "Accounts"
        public static var sectionAdmin: String { tr("settings.sectionAdmin") }  // "Admin"
        public static var sectionDisplay: String { tr("settings.sectionDisplay") }  // "Display"
        public static var sectionFiles: String { tr("settings.sectionFiles") }  // "Files"
        public static var sectionFolders: String { tr("settings.sectionFolders") }  // "Folders"
        public static var sectionGeneral: String { tr("settings.sectionGeneral") }  // "General"
        public static var sectionInfo: String { tr("settings.sectionInfo") }  // "Info"
        public static var sectionLegal: String { tr("settings.sectionLegal") }  // "Legal"
        public static var sectionOnlyOffice: String { tr("settings.sectionOnlyOffice") }  // "ONLYOFFICE"
        public static var sectionPasting: String { tr("settings.sectionPasting") }  // "Pasting"
        public static var sectionSecurity: String { tr("settings.sectionSecurity") }  // "Security"
        public static var sectionServerStorage: String { tr("settings.sectionServerStorage") }  // "On the server"
        public static var sectionSorting: String { tr("settings.sectionSorting") }  // "Sorting"
        public static var sectionStorage: String { tr("settings.sectionStorage") }  // "Storage"
        public static var sectionSupport: String { tr("settings.sectionSupport") }  // "Support"
        public static var serverAddressRow: String { tr("settings.serverAddressRow") }  // "Address"
        public static var serverFeatureActivity: String { tr("settings.serverFeatureActivity") }  // "Activity log"
        public static var serverFeatureArchives: String { tr("settings.serverFeatureArchives") }  // "Extract"
        public static var serverFeatureFolderSizes: String { tr("settings.serverFeatureFolderSizes") }  // "Folder sizes"
        public static var serverFeatureTrash: String { tr("settings.serverFeatureTrash") }  // "Trash"
        public static var serverFeatureVersions: String { tr("settings.serverFeatureVersions") }  // "File versions"
        public static var serverFeaturesHeader: String { tr("settings.serverFeaturesHeader") }  // "Features"
        public static func serverNeeds(_ a0: CVarArg) -> String { tr("settings.serverNeeds", a0) }
        public static var serverNotAvailableFooter: String { tr("settings.serverNotAvailableFooter") }
        public static var serverNotAvailableHeader: String { tr("settings.serverNotAvailableHeader") }  // "Not available on this server"
        public static func serverOlderNote(_ a0: CVarArg) -> String { tr("settings.serverOlderNote", a0) }
        public static func serverStorageUsed(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("settings.serverStorageUsed", a0, a1) }
        public static var serverVersionRow: String { tr("settings.serverVersionRow") }  // "Server version"
        public static var signOutAlertTitle: String { tr("settings.signOutAlertTitle") }  // "Sign out?"
        public static var signOutButton: String { tr("settings.signOutButton") }  // "Sign out"
        public static var signOutFailed: String { tr("settings.signOutFailed") }  // "Couldn’t sign out right now. Try again."
        public static var signOutMessage: String { tr("settings.signOutMessage") }
        public static func signOutNamedTitle(_ a0: CVarArg) -> String { tr("settings.signOutNamedTitle", a0) }
        public static var signingOut: String { tr("settings.signingOut") }  // "Signing out…"
        public static var storageFootnote: String { tr("settings.storageFootnote") }
        public static var storageFootnoteDevice: String { tr("settings.storageFootnoteDevice") }
        public static var storageFootnoteMac: String { tr("settings.storageFootnoteMac") }
        public static var switchAccount: String { tr("settings.switchAccount") }  // "Switch account"
        public static var switchAccountButton: String { tr("settings.switchAccountButton") }  // "Switch"
        public static func switchAccountMessage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("settings.switchAccountMessage", a0, a1) }
        public static var switchAccountTitle: String { tr("settings.switchAccountTitle") }  // "Switch account?"
        public static var switchFailed: String { tr("settings.switchFailed") }  // "Couldn’t switch accounts right now. Try again."
        public static var toggleHaptics: String { tr("settings.toggleHaptics") }  // "Haptics"
        public static var toggleKeepClipboard: String { tr("settings.toggleKeepClipboard") }  // "Keep items after paste"
        public static var toggleKeepClipboardSubtitle: String { tr("settings.toggleKeepClipboardSubtitle") }
        public static var toggleOpenInOnlyOffice: String { tr("settings.toggleOpenInOnlyOffice") }  // "Edit Office files in ONLYOFFICE"
        public static var toggleOpenInOnlyOfficeFooter: String { tr("settings.toggleOpenInOnlyOfficeFooter") }
        public static var toggleRenderHTML: String { tr("settings.toggleRenderHTML") }  // "Render HTML pages"
        public static var toggleRenderMarkdown: String { tr("settings.toggleRenderMarkdown") }  // "Render Markdown files"
        public static var toggleShowExtensionWhenRenaming: String { tr("settings.toggleShowExtensionWhenRenaming") }  // "Show extension when renaming"
        public static var toggleShowExtensionWhenRenamingHint: String { tr("settings.toggleShowExtensionWhenRenamingHint") }  // "When off, a rename can’t change a file’s type by accident."
        public static var toggleShowExtensionWhenRenamingInfo: String { tr("settings.toggleShowExtensionWhenRenamingInfo") }
        public static var toggleShowExtensions: String { tr("settings.toggleShowExtensions") }  // "Show filename extensions"
        public static var toggleShowHiddenFiles: String { tr("settings.toggleShowHiddenFiles") }  // "Show hidden files"
        public static var toggleShowTabLabels: String { tr("settings.toggleShowTabLabels") }  // "Show tab labels"
        public static var toggleShowThumbnails: String { tr("settings.toggleShowThumbnails") }  // "Show thumbnails"
        public static var uploadDefaultsClear: String { tr("settings.uploadDefaultsClear") }  // "Ask each time"
        public static var uploadDefaultsFolder: String { tr("settings.uploadDefaultsFolder") }  // "Default folder"
        public static var uploadDefaultsFolderNone: String { tr("settings.uploadDefaultsFolderNone") }  // "Ask each time"
        public static var uploadDefaultsFooter: String { tr("settings.uploadDefaultsFooter") }
        public static var uploadDefaultsNeedsFolder: String { tr("settings.uploadDefaultsNeedsFolder") }  // "Choose a default folder first."
        public static var uploadDefaultsRow: String { tr("settings.uploadDefaultsRow") }  // "Sharing to NextExplorer"
        public static var uploadDefaultsWithoutAsking: String { tr("settings.uploadDefaultsWithoutAsking") }  // "Upload without asking"
    }
    public enum ShareTarget {
        public static var anyone: String { tr("shareTarget.anyone") }  // "Anyone with the link"
        public static var users: String { tr("shareTarget.users") }  // "Specific people"
    }
    public enum ShareUpload {
        public static var accountHint: String { tr("shareUpload.accountHint") }  // "Choose which account receives the files."
        public static var accountLabel: String { tr("shareUpload.accountLabel") }  // "Account"
        public static func accountSummary(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.accountSummary", a0, a1) }
        public static var causeCannotRead: String { tr("shareUpload.causeCannotRead") }  // "It couldn’t be read."
        public static var causeFolder: String { tr("shareUpload.causeFolder") }  // "Folders can’t be shared. Share the files inside instead."
        public static var causeNotEnoughSpace: String { tr("shareUpload.causeNotEnoughSpace") }  // "There isn’t enough free space on this device."
        public static var causeUnknown: String { tr("shareUpload.causeUnknown") }  // "It couldn’t be prepared."
        public static var certificateRejected: String { tr("shareUpload.certificateRejected") }
        public static var certificateRequired: String { tr("shareUpload.certificateRequired") }
        public static func checking(_ a0: CVarArg) -> String { tr("shareUpload.checking", a0) }
        public static var defaultFolderUnavailable: String { tr("shareUpload.defaultFolderUnavailable") }
        public static func deferredBody(_ a0: CVarArg) -> String { tr("shareUpload.deferredBody", a0) }
        public static var deferredTitle: String { tr("shareUpload.deferredTitle") }  // "Large files are waiting"
        public static var failed: String { tr("shareUpload.failed") }  // "The files couldn’t be prepared for upload."
        public static func failedItemLine(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.failedItemLine", a0, a1) }
        public static var failedItemsHeader: String { tr("shareUpload.failedItemsHeader") }  // "These files couldn’t be prepared:"
        public static func failureForbidden(_ a0: CVarArg) -> String { tr("shareUpload.failureForbidden", a0) }
        public static func failureNetwork(_ a0: CVarArg) -> String { tr("shareUpload.failureNetwork", a0) }
        public static func failureOther(_ a0: CVarArg) -> String { tr("shareUpload.failureOther", a0) }
        public static func failureServerFull(_ a0: CVarArg) -> String { tr("shareUpload.failureServerFull", a0) }
        public static func failureTooLarge(_ a0: CVarArg) -> String { tr("shareUpload.failureTooLarge", a0) }
        public static func failureUnauthorized(_ a0: CVarArg) -> String { tr("shareUpload.failureUnauthorized", a0) }
        public static func fallbackItemName(_ a0: CVarArg) -> String { tr("shareUpload.fallbackItemName", a0) }
        public static var folderChoose: String { tr("shareUpload.folderChoose") }  // "Choose a folder"
        public static var folderHint: String { tr("shareUpload.folderHint") }  // "Opens the folder picker."
        public static var folderLabel: String { tr("shareUpload.folderLabel") }  // "Folder"
        public static var insufficientSpace: String { tr("shareUpload.insufficientSpace") }
        public static var keepOpen: String { tr("shareUpload.keepOpen") }  // "Keep this open until preparing finishes."
        public static var livePhotoNote: String { tr("shareUpload.livePhotoNote") }  // "Live Photos upload with their motion video."
        public static var locked: String { tr("shareUpload.locked") }
        public static var nameHint: String { tr("shareUpload.nameHint") }
        public static var nameLabel: String { tr("shareUpload.nameLabel") }  // "File name"
        public static var namesLabel: String { tr("shareUpload.namesLabel") }  // "File names"
        public static var nothingToUpload: String { tr("shareUpload.nothingToUpload") }  // "There’s nothing here NextExplorer can upload."
        public static var notificationAllFailedTitle: String { tr("shareUpload.notificationAllFailedTitle") }  // "Upload failed"
        public static func notificationDoneBody(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.notificationDoneBody", a0, a1) }
        public static var notificationDoneTitle: String { tr("shareUpload.notificationDoneTitle") }  // "Upload finished"
        public static var notificationFailedTitle: String { tr("shareUpload.notificationFailedTitle") }  // "Some files didn’t upload"
        public static var notificationHiddenPreview: String { tr("shareUpload.notificationHiddenPreview") }  // "Open NextExplorer to see how your upload went."
        public static func notificationMoreNames(_ a0: CVarArg) -> String { tr("shareUpload.notificationMoreNames", a0) }
        public static var openApp: String { tr("shareUpload.openApp") }  // "Open NextExplorer"
        public static func preparing(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.preparing", a0, a1) }
        public static func preparingCount(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.preparingCount", a0, a1) }
        public static func readyCount(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shareUpload.readyCount", a0, a1) }
        public static var retryFailedBody: String { tr("shareUpload.retryFailedBody") }  // "Open NextExplorer and share the files again."
        public static var retryFailedTitle: String { tr("shareUpload.retryFailedTitle") }  // "Couldn’t try again"
        public static var retrySignInBody: String { tr("shareUpload.retrySignInBody") }  // "Sign in to NextExplorer, then tap Try again."
        public static var sessionUnreadable: String { tr("shareUpload.sessionUnreadable") }
        public static var signedOut: String { tr("shareUpload.signedOut") }  // "Sign in to NextExplorer first, then share again."
        public static var started: String { tr("shareUpload.started") }
        public static var startedDeferred: String { tr("shareUpload.startedDeferred") }
        public static var startedTitle: String { tr("shareUpload.startedTitle") }  // "Your upload has started"
        public static var title: String { tr("shareUpload.title") }  // "Upload to NextExplorer"
        public static func unreachable(_ a0: CVarArg) -> String { tr("shareUpload.unreachable", a0) }
        public static var upload: String { tr("shareUpload.upload") }  // "Upload"
        public static var uploadReady: String { tr("shareUpload.uploadReady") }  // "Upload ready files"
    }
    public enum Shared {
        public static var actionShareLink: String { tr("shared.actionShareLink") }  // "Share link"
        public static var anyoneWithLink: String { tr("shared.anyoneWithLink") }  // "Anyone with the link"
        public static var badgeExpired: String { tr("shared.badgeExpired") }  // "expired"
        public static var canEdit: String { tr("shared.canEdit") }  // "can edit"
        public static func controlsShare(_ a0: CVarArg) -> String { tr("shared.controlsShare", a0) }
        public static var copiedDirectFile: String { tr("shared.copiedDirectFile") }  // "Direct file link copied"
        public static var copiedFolderZip: String { tr("shared.copiedFolderZip") }  // "Folder ZIP link copied"
        public static var copiedShareLink: String { tr("shared.copiedShareLink") }  // "Share link copied"
        public static var copyFileLink: String { tr("shared.copyFileLink") }  // "Copy file link"
        public static var copyFolderLink: String { tr("shared.copyFolderLink") }  // "Copy folder link"
        public static var copyLink: String { tr("shared.copyLink") }  // "Copy link"
        public static var copyShareLink: String { tr("shared.copyShareLink") }  // "Copy share link"
        public static func daysLeft(_ a0: CVarArg) -> String { tr("shared.daysLeft", a0) }
        public static var deleteLink: String { tr("shared.deleteLink") }  // "Delete link"
        public static var deleteMessage: String { tr("shared.deleteMessage") }
        public static func deleteNamedTitle(_ a0: CVarArg) -> String { tr("shared.deleteNamedTitle", a0) }
        public static var direct: String { tr("shared.direct") }  // "Direct"
        public static var directDownloadDetail: String { tr("shared.directDownloadDetail") }  // "Always saves the file"
        public static var directDownloadLink: String { tr("shared.directDownloadLink") }  // "Direct download link"
        public static var directHint: String { tr("shared.directHint") }  // "Skips the share page. Use it to embed or script the file."
        public static var directOpen: String { tr("shared.directOpen") }  // "Open in browser"
        public static var directOpenDetail: String { tr("shared.directOpenDetail") }  // "Shows it if the browser can, else downloads"
        public static var directRawDetail: String { tr("shared.directRawDetail") }  // "Plain bytes, for scripts and embeds"
        public static var directZip: String { tr("shared.directZip") }  // "ZIP download"
        public static var directZipDetail: String { tr("shared.directZipDetail") }  // "The whole folder as one ZIP file"
        public static func downloadCount(_ a0: CVarArg) -> String { tr("shared.downloadCount", a0) }
        public static var emptyByMe: String { tr("shared.emptyByMe") }  // "Share a file or folder to see its link here."
        public static var emptyWithMe: String { tr("shared.emptyWithMe") }  // "Links other people share with you show up here."
        public static func endsOn(_ a0: CVarArg) -> String { tr("shared.endsOn", a0) }
        public static func expiredFooter(_ a0: CVarArg) -> String { tr("shared.expiredFooter", a0) }
        public static func expiresUntil(_ a0: CVarArg) -> String { tr("shared.expiresUntil", a0) }
        public static var filterAll: String { tr("shared.filterAll") }  // "All"
        public static var filterAnyone: String { tr("shared.filterAnyone") }  // "Anyone"
        public static func filteredByPeople(_ a0: CVarArg) -> String { tr("shared.filteredByPeople", a0) }
        public static func fromSharer(_ a0: CVarArg) -> String { tr("shared.fromSharer", a0) }
        public static var inSevenDays: String { tr("shared.inSevenDays") }  // "In 7 days"
        public static var inSixtyDays: String { tr("shared.inSixtyDays") }  // "In 60 days"
        public static var inThirtyDays: String { tr("shared.inThirtyDays") }  // "In 30 days"
        public static func itemCount(_ a0: CVarArg) -> String { tr("shared.itemCount", a0) }
        public static var limit: String { tr("shared.limit") }  // "Limit"
        public static var link: String { tr("shared.link") }  // "Link"
        public static var linkExpires: String { tr("shared.linkExpires") }  // "Link expires"
        public static var links: String { tr("shared.links") }  // "Links"
        public static func linksExpired(_ a0: CVarArg) -> String { tr("shared.linksExpired", a0) }
        public static var metaAccess: String { tr("shared.metaAccess") }  // "Access"
        public static var metaDownloads: String { tr("shared.metaDownloads") }  // "Downloads"
        public static var metaExpired: String { tr("shared.metaExpired") }  // "Expired"
        public static var metaExpires: String { tr("shared.metaExpires") }  // "Expires"
        public static var metaLabel: String { tr("shared.metaLabel") }  // "Label"
        public static var metaLastOpened: String { tr("shared.metaLastOpened") }  // "Last opened"
        public static var metaReceived: String { tr("shared.metaReceived") }  // "Received"
        public static var metaShared: String { tr("shared.metaShared") }  // "Shared"
        public static var metaSharedBy: String { tr("shared.metaSharedBy") }  // "Shared by"
        public static var metaSharedWith: String { tr("shared.metaSharedWith") }  // "Shared with"
        public static var moreLinks: String { tr("shared.moreLinks") }  // "More links"
        public static func moreRecipients(_ a0: CVarArg) -> String { tr("shared.moreRecipients", a0) }
        public static var navigationTitle: String { tr("shared.navigationTitle") }  // "Shared"
        public static var neverExpires: String { tr("shared.neverExpires") }  // "never expires"
        public static var neverOpened: String { tr("shared.neverOpened") }  // "Not yet"
        public static var noAccountNeeded: String { tr("shared.noAccountNeeded") }  // "No account needed to open it"
        public static func noSearchMatches(_ a0: CVarArg) -> String { tr("shared.noSearchMatches", a0) }
        public static func noSearchMatchesFiltered(_ a0: CVarArg) -> String { tr("shared.noSearchMatchesFiltered", a0) }
        public static func pathStep(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shared.pathStep", a0, a1) }
        public static var people: String { tr("shared.people") }  // "People"
        public static func peopleCount(_ a0: CVarArg) -> String { tr("shared.peopleCount", a0) }
        public static var publicLink: String { tr("shared.publicLink") }  // "Public link"
        public static func quotedLabel(_ a0: CVarArg) -> String { tr("shared.quotedLabel", a0) }
        public static var searchPrompt: String { tr("shared.searchPrompt") }  // "Search share links"
        public static var sectionExpired: String { tr("shared.sectionExpired") }  // "Expired"
        public static var segmentByMe: String { tr("shared.segmentByMe") }  // "By me"
        public static var segmentWithMe: String { tr("shared.segmentWithMe") }  // "With me"
        public static var setNewDate: String { tr("shared.setNewDate") }  // "Set a new date"
        public static func shareCount(_ a0: CVarArg) -> String { tr("shared.shareCount", a0) }
        public static var sharedByUnknown: String { tr("shared.sharedByUnknown") }  // "Someone"
        public static var sharedWithMe: String { tr("shared.sharedWithMe") }  // "Shared with me"
        public static var showLess: String { tr("shared.showLess") }  // "Show less"
        public static var showMore: String { tr("shared.showMore") }  // "Show more"
        public static var statOpened: String { tr("shared.statOpened") }  // "Opened"
        public static var statusPassword: String { tr("shared.statusPassword") }  // "password"
        public static func statusStep(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("shared.statusStep", a0, a1) }
        public static var tomorrow: String { tr("shared.tomorrow") }  // "Tomorrow"
        public static var viewOnly: String { tr("shared.viewOnly") }  // "view only"
    }
    public enum Sort {
        public static var ascending: String { tr("sort.ascending") }  // "Ascending"
        public static var dateAdded: String { tr("sort.dateAdded") }  // "Date added"
        public static var dateModified: String { tr("sort.dateModified") }  // "Date modified"
        public static var dateShared: String { tr("sort.dateShared") }  // "Date shared"
        public static var descending: String { tr("sort.descending") }  // "Descending"
        public static var expiration: String { tr("sort.expiration") }  // "Expiration"
        public static var kind: String { tr("sort.kind") }  // "Kind"
        public static var name: String { tr("sort.name") }  // "Name"
        public static var sheetTitle: String { tr("sort.sheetTitle") }  // "Sort by"
        public static var size: String { tr("sort.size") }  // "Size"
    }
    public enum Spotlight {
        public static var hintMove: String { tr("spotlight.hintMove") }  // "Move"
        public static var hintOpen: String { tr("spotlight.hintOpen") }  // "Open"
        public static var placeholder: String { tr("spotlight.placeholder") }  // "Search files and folders"
    }
    public enum Tab {
        public static var browse: String { tr("tab.browse") }  // "Browse"
        public static var favorites: String { tr("tab.favorites") }  // "Favorites"
        public static var offline: String { tr("tab.offline") }  // "Offline"
        public static var settings: String { tr("tab.settings") }  // "Settings"
        public static var shared: String { tr("tab.shared") }  // "Shared"
    }
    public enum TextPreview {
        public static var conflictMessage: String { tr("textPreview.conflictMessage") }
        public static var conflictMessageNoVersions: String { tr("textPreview.conflictMessageNoVersions") }
        public static var conflictOverwrite: String { tr("textPreview.conflictOverwrite") }  // "Keep my version"
        public static var conflictReload: String { tr("textPreview.conflictReload") }  // "Discard my edits and reload"
        public static func conflictTitle(_ a0: CVarArg) -> String { tr("textPreview.conflictTitle", a0) }
        public static var dontSave: String { tr("textPreview.dontSave") }  // "Don’t save"
        public static var loadFailed: String { tr("textPreview.loadFailed") }
        public static var saveFailedMessage: String { tr("textPreview.saveFailedMessage") }  // "Your changes are still here."
        public static var saved: String { tr("textPreview.saved") }  // "Saved"
        public static var unsavedMessage: String { tr("textPreview.unsavedMessage") }  // "Your changes are lost if you don’t save them."
    }
    public enum ThumbnailSettings {
        public static var concurrency: String { tr("thumbnailSettings.concurrency") }  // "Thumbnails at once"
        public static var concurrencyHelp: String { tr("thumbnailSettings.concurrencyHelp") }  // "How many thumbnails the server builds at once."
        public static var enable: String { tr("thumbnailSettings.enable") }  // "Generate thumbnails"
        public static var enableHelp: String { tr("thumbnailSettings.enableHelp") }  // "Turn off to serve full images everywhere instead."
        public static var maxDimension: String { tr("thumbnailSettings.maxDimension") }  // "Max size"
        public static var maxDimensionHelp: String { tr("thumbnailSettings.maxDimensionHelp") }  // "Longest edge of a generated thumbnail, in pixels."
        public static var navigationTitle: String { tr("thumbnailSettings.navigationTitle") }  // "Thumbnails"
        public static var quality: String { tr("thumbnailSettings.quality") }  // "Quality"
        public static var qualityHelp: String { tr("thumbnailSettings.qualityHelp") }  // "Higher looks better and uses more space."
        public static var saveButton: String { tr("thumbnailSettings.saveButton") }  // "Save changes"
        public static var subtitle: String { tr("thumbnailSettings.subtitle") }
        public static var unavailable: String { tr("thumbnailSettings.unavailable") }  // "Thumbnail settings are only available to administrators."
    }
    public enum ThumbnailSize {
        public static var large: String { tr("thumbnailSize.large") }  // "Large"
        public static var medium: String { tr("thumbnailSize.medium") }  // "Medium"
        public static var small: String { tr("thumbnailSize.small") }  // "Small"
    }
    public enum TipJar {
        public static var amountLarge: String { tr("tipJar.amountLarge") }  // "Large"
        public static var amountMedium: String { tr("tipJar.amountMedium") }  // "Medium"
        public static var amountSmall: String { tr("tipJar.amountSmall") }  // "Small"
        public static var errorLoad: String { tr("tipJar.errorLoad") }  // "Couldn’t load the tip options. Try again."
        public static var errorPurchase: String { tr("tipJar.errorPurchase") }  // "The purchase didn’t go through. Try again."
        public static var explanation: String { tr("tipJar.explanation") }
        public static var freeWays: String { tr("tipJar.freeWays") }  // "Free ways to help"
        public static func give(_ a0: CVarArg) -> String { tr("tipJar.give", a0) }
        public static var pending: String { tr("tipJar.pending") }  // "Waiting for approval. You’ll be charged once it’s approved."
        public static var reportProblem: String { tr("tipJar.reportProblem") }  // "Report a problem or idea"
        public static var starOnGitHub: String { tr("tipJar.starOnGitHub") }  // "Star it on GitHub"
        public static var supporter: String { tr("tipJar.supporter") }  // "Supporter"
        public static var supporterHint: String { tr("tipJar.supporterHint") }  // "This mark now shows next to the version in Settings."
        public static var thanksMessage: String { tr("tipJar.thanksMessage") }  // "You helped keep NextExplorer free for everyone."
        public static var thanksTitle: String { tr("tipJar.thanksTitle") }  // "Thank you!"
        public static var title: String { tr("tipJar.title") }  // "Support the project"
    }
    public enum Transfers {
        public static var cancelAllMessage: String { tr("transfers.cancelAllMessage") }  // "Finished files stay."
        public static var cancelDownloadsQuestion: String { tr("transfers.cancelDownloadsQuestion") }  // "Cancel all downloads?"
        public static var cancelUploadsQuestion: String { tr("transfers.cancelUploadsQuestion") }  // "Cancel all uploads?"
        public static func downloadProblems(_ a0: CVarArg) -> String { tr("transfers.downloadProblems", a0) }
        public static var downloads: String { tr("transfers.downloads") }  // "Downloads"
        public static var keepGoing: String { tr("transfers.keepGoing") }  // "Keep going"
        public static var retryAllFailed: String { tr("transfers.retryAllFailed") }  // "Try all failed again"
        public static var reviewCertificate: String { tr("transfers.reviewCertificate") }  // "Review certificate"
        public static var title: String { tr("transfers.title") }  // "Transfers"
        public static func uploadProblems(_ a0: CVarArg) -> String { tr("transfers.uploadProblems", a0) }
    }
    public enum Trash {
        public static var columnDaysLeft: String { tr("trash.columnDaysLeft") }  // "Days left"
        public static var columnDeletedBy: String { tr("trash.columnDeletedBy") }  // "Deleted by"
        public static var columnDeletedOn: String { tr("trash.columnDeletedOn") }  // "Deleted on"
        public static var columnOriginalLocation: String { tr("trash.columnOriginalLocation") }  // "Original location"
        public static var columnRemoved: String { tr("trash.columnRemoved") }  // "Removed"
        public static func confirmDeleteMessage(_ a0: CVarArg) -> String { tr("trash.confirmDeleteMessage", a0) }
        public static func confirmDeleteNamed(_ a0: CVarArg) -> String { tr("trash.confirmDeleteNamed", a0) }
        public static func confirmDeleteSomeUnavailable(_ a0: CVarArg) -> String { tr("trash.confirmDeleteSomeUnavailable", a0) }
        public static var confirmDeleteTitle: String { tr("trash.confirmDeleteTitle") }  // "Delete permanently?"
        public static func confirmDeleteUnavailable(_ a0: CVarArg) -> String { tr("trash.confirmDeleteUnavailable", a0) }
        public static func confirmEmptyCount(_ a0: CVarArg) -> String { tr("trash.confirmEmptyCount", a0) }
        public static var confirmEmptyTitle: String { tr("trash.confirmEmptyTitle") }  // "Empty the trash?"
        public static var deleteForbidden: String { tr("trash.deleteForbidden") }  // "You no longer have access to its folder."
        public static func deleteLinkedShares(_ a0: CVarArg) -> String { tr("trash.deleteLinkedShares", a0) }
        public static func deleteMessage(_ a0: CVarArg) -> String { tr("trash.deleteMessage", a0) }
        public static var deleteMessageGeneric: String { tr("trash.deleteMessageGeneric") }  // "Deleted items can be restored from the trash."
        public static var deletePermanently: String { tr("trash.deletePermanently") }  // "Delete permanently"
        public static func deletedBy(_ a0: CVarArg) -> String { tr("trash.deletedBy", a0) }
        public static var deletedByShareLink: String { tr("trash.deletedByShareLink") }  // "Share link"
        public static var deletedByUnknown: String { tr("trash.deletedByUnknown") }  // "Unknown"
        public static var deletedByYou: String { tr("trash.deletedByYou") }  // "You"
        public static func deletedForGoodIn(_ a0: CVarArg) -> String { tr("trash.deletedForGoodIn", a0) }
        public static var deletedForGoodToday: String { tr("trash.deletedForGoodToday") }  // "Deleted for good today"
        public static func deletedOnDate(_ a0: CVarArg) -> String { tr("trash.deletedOnDate", a0) }
        public static func deletedPermanently(_ a0: CVarArg) -> String { tr("trash.deletedPermanently", a0) }
        public static var deletedThroughShareLink: String { tr("trash.deletedThroughShareLink") }  // "Deleted through a share link"
        public static var disabledNotice: String { tr("trash.disabledNotice") }
        public static func emptied(_ a0: CVarArg) -> String { tr("trash.emptied", a0) }
        public static var emptyFile: String { tr("trash.emptyFile") }  // "This file is empty"
        public static var emptyState: String { tr("trash.emptyState") }  // "The trash is empty."
        public static var emptyTrash: String { tr("trash.emptyTrash") }  // "Empty trash"
        public static var failureBlocked: String { tr("trash.failureBlocked") }
        public static var failureBusy: String { tr("trash.failureBusy") }
        public static var failureCancelled: String { tr("trash.failureCancelled") }  // "The restore stopped before reaching it."
        public static var failureDestinationForbidden: String { tr("trash.failureDestinationForbidden") }  // "You can’t create items in that folder."
        public static var failureForbidden: String { tr("trash.failureForbidden") }
        public static var failureInvalidDestination: String { tr("trash.failureInvalidDestination") }  // "You can’t restore to that folder. Choose another one."
        public static var failureLost: String { tr("trash.failureLost") }  // "The file is missing on the server."
        public static var failureNotFound: String { tr("trash.failureNotFound") }  // "It is no longer in the trash."
        public static var failureUnavailable: String { tr("trash.failureUnavailable") }  // "Its volume isn’t available."
        public static var failureUnknown: String { tr("trash.failureUnknown") }  // "The server couldn’t restore it. Try again."
        public static var folderEmpty: String { tr("trash.folderEmpty") }  // "This folder is empty"
        public static var folderLoadFailed: String { tr("trash.folderLoadFailed") }  // "This folder couldn’t be opened."
        public static var inTrash: String { tr("trash.inTrash") }  // "In trash"
        public static func inTrashFor(_ a0: CVarArg) -> String { tr("trash.inTrashFor", a0) }
        public static var keptPermanentWarning: String { tr("trash.keptPermanentWarning") }  // "Deleting permanently can’t be undone."
        public static func keptReason(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("trash.keptReason", a0, a1) }
        public static var keptTitle: String { tr("trash.keptTitle") }  // "Can’t move to the trash"
        public static func keptTooLarge(_ a0: CVarArg, _ a1: CVarArg, _ a2: CVarArg) -> String { tr("trash.keptTooLarge", a0, a1, a2) }
        public static var lastDay: String { tr("trash.lastDay") }  // "Last day"
        public static func leftBehind(_ a0: CVarArg) -> String { tr("trash.leftBehind", a0) }
        public static var loadFailed: String { tr("trash.loadFailed") }  // "The trash couldn’t be loaded."
        public static var locationPersonal: String { tr("trash.locationPersonal") }  // "Personal folder"
        public static var locationUnknown: String { tr("trash.locationUnknown") }  // "Unknown location"
        public static var moveAndDelete: String { tr("trash.moveAndDelete") }  // "Move and delete"
        public static func moveManyTitle(_ a0: CVarArg) -> String { tr("trash.moveManyTitle", a0) }
        public static func moveMixedTitle(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("trash.moveMixedTitle", a0, a1) }
        public static func moveOneTitle(_ a0: CVarArg) -> String { tr("trash.moveOneTitle", a0) }
        public static var moveToTrash: String { tr("trash.moveToTrash") }  // "Move to trash"
        public static func movedToTrash(_ a0: CVarArg) -> String { tr("trash.movedToTrash", a0) }
        public static func notDeleted(_ a0: CVarArg) -> String { tr("trash.notDeleted", a0) }
        public static func notDeletedNamed(_ a0: CVarArg) -> String { tr("trash.notDeletedNamed", a0) }
        public static func notRestored(_ a0: CVarArg) -> String { tr("trash.notRestored", a0) }
        public static func notRestoredNamed(_ a0: CVarArg) -> String { tr("trash.notRestoredNamed", a0) }
        public static var offBody: String { tr("trash.offBody") }  // "Deleting removes items right away."
        public static var offTitle: String { tr("trash.offTitle") }  // "The trash is off"
        public static func openFailedNamed(_ a0: CVarArg) -> String { tr("trash.openFailedNamed", a0) }
        public static var openFolderToRestore: String { tr("trash.openFolderToRestore") }  // "Open a folder to restore here."
        public static var openLocation: String { tr("trash.openLocation") }  // "Open original location"
        public static var reasonDisabled: String { tr("trash.reasonDisabled") }  // "The trash is switched off."
        public static var reasonNoZone: String { tr("trash.reasonNoZone") }  // "It isn’t in a place that has a trash."
        public static var reasonOtherDevice: String { tr("trash.reasonOtherDevice") }  // "It’s on a different disk from the trash."
        public static var reasonTooLarge: String { tr("trash.reasonTooLarge") }  // "It is larger than the whole trash of its volume."
        public static var reasonUnknown: String { tr("trash.reasonUnknown") }  // "The server didn’t say why."
        public static var reasonZoneRoot: String { tr("trash.reasonZoneRoot") }  // "A whole volume can’t go into its own trash."
        public static var reasonZoneUnwritable: String { tr("trash.reasonZoneUnwritable") }  // "The trash of its volume can’t be written to."
        public static var removedToday: String { tr("trash.removedToday") }  // "Removed today"
        public static func renamed(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("trash.renamed", a0, a1) }
        public static func replaceKept(_ a0: CVarArg) -> String { tr("trash.replaceKept", a0) }
        public static var restore: String { tr("trash.restore") }  // "Restore"
        public static var restoreFolder: String { tr("trash.restoreFolder") }  // "Restore whole folder"
        public static var restoreHere: String { tr("trash.restoreHere") }  // "Restore here"
        public static func restoreItems(_ a0: CVarArg) -> String { tr("trash.restoreItems", a0) }
        public static var restoreTo: String { tr("trash.restoreTo") }  // "Restore to folder"
        public static var restoreToTitle: String { tr("trash.restoreToTitle") }  // "Restore to"
        public static func restored(_ a0: CVarArg) -> String { tr("trash.restored", a0) }
        public static var restoring: String { tr("trash.restoring") }  // "Restoring…"
        public static var searchPrompt: String { tr("trash.searchPrompt") }  // "Search trash"
        public static var sharesBadge: String { tr("trash.sharesBadge") }  // "Had share links"
        public static var sharesChooseElsewhere: String { tr("trash.sharesChooseElsewhere") }  // "Brought back, they will point to the new location."
        public static func sharesChooseMessage(_ a0: CVarArg) -> String { tr("trash.sharesChooseMessage", a0) }
        public static var sharesChooseTitle: String { tr("trash.sharesChooseTitle") }  // "Restore share links too?"
        public static var sharesDrop: String { tr("trash.sharesDrop") }  // "Delete the links"
        public static func sharesDropped(_ a0: CVarArg) -> String { tr("trash.sharesDropped", a0) }
        public static var sharesKeep: String { tr("trash.sharesKeep") }  // "Restore with links"
        public static func sharesRestored(_ a0: CVarArg) -> String { tr("trash.sharesRestored", a0) }
        public static func stayedUnavailable(_ a0: CVarArg) -> String { tr("trash.stayedUnavailable", a0) }
        public static var staysFor: String { tr("trash.staysFor") }  // "Stays for"
        public static func subtitle(_ a0: CVarArg) -> String { tr("trash.subtitle", a0) }
        public static func timeLeft(_ a0: CVarArg) -> String { tr("trash.timeLeft", a0) }
        public static var title: String { tr("trash.title") }  // "Trash"
        public static var unavailable: String { tr("trash.unavailable") }  // "Volume unavailable"
        public static var unavailableNote: String { tr("trash.unavailableNote") }  // "Its volume is not available, so it can’t be restored now."
    }
    public enum TrashSettings {
        public static var available: String { tr("trashSettings.available") }  // "Available"
        public static var checkpointMinutes: String { tr("trashSettings.checkpointMinutes") }  // "Time between versions in Office"
        public static var dailyDays: String { tr("trashSettings.dailyDays") }  // "Then one per day"
        public static var discardButton: String { tr("trashSettings.discardButton") }  // "Discard"
        public static var enabled: String { tr("trashSettings.enabled") }  // "Send deleted items to the trash"
        public static var enabledHelp: String { tr("trashSettings.enabledHelp") }
        public static var environmentNote: String { tr("trashSettings.environmentNote") }
        public static func eventAdopted(_ a0: CVarArg) -> String { tr("trashSettings.eventAdopted", a0) }
        public static var eventBreaker: String { tr("trashSettings.eventBreaker") }  // "Too many items missing at once: nothing was changed"
        public static func eventEvicted(_ a0: CVarArg) -> String { tr("trashSettings.eventEvicted", a0) }
        public static func eventFailed(_ a0: CVarArg) -> String { tr("trashSettings.eventFailed", a0) }
        public static func eventForgotten(_ a0: CVarArg) -> String { tr("trashSettings.eventForgotten", a0) }
        public static func eventLost(_ a0: CVarArg) -> String { tr("trashSettings.eventLost", a0) }
        public static func eventVersionEvicted(_ a0: CVarArg) -> String { tr("trashSettings.eventVersionEvicted", a0) }
        public static var eventVersionFailed: String { tr("trashSettings.eventVersionFailed") }  // "A version couldn’t be removed"
        public static var eventVersionLost: String { tr("trashSettings.eventVersionLost") }  // "A version was missing its content"
        public static func eventVersionTooLarge(_ a0: CVarArg) -> String { tr("trashSettings.eventVersionTooLarge", a0) }
        public static var eventVersionsBreaker: String { tr("trashSettings.eventVersionsBreaker") }  // "Too many versions missing at once: nothing was changed"
        public static var hourlyDays: String { tr("trashSettings.hourlyDays") }  // "Then one per hour"
        public static var items: String { tr("trashSettings.items") }  // "Items"
        public static var journalHeader: String { tr("trashSettings.journalHeader") }  // "History"
        public static var keepAllHours: String { tr("trashSettings.keepAllHours") }  // "Keep every version"
        public static var keepDeletedFor: String { tr("trashSettings.keepDeletedFor") }  // "Keep deleted items for"
        public static var lastCleanUp: String { tr("trashSettings.lastCleanUp") }  // "Last clean up"
        public static func lastPass(_ a0: CVarArg) -> String { tr("trashSettings.lastPass", a0) }
        public static func lastPassPurged(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("trashSettings.lastPassPurged", a0, a1) }
        public static var maxPerFile: String { tr("trashSettings.maxPerFile") }  // "Versions per file at most"
        public static func maxPerFileSummary(_ a0: CVarArg) -> String { tr("trashSettings.maxPerFileSummary", a0) }
        public static var maxPercent: String { tr("trashSettings.maxPercent") }  // "Share of each volume"
        public static var maxPercentHelp: String { tr("trashSettings.maxPercentHelp") }  // "The most the trash may hold on a volume, from 1 to 90%."
        public static var maxSize: String { tr("trashSettings.maxSize") }  // "Size cap per volume"
        public static var maxSizeHelp: String { tr("trashSettings.maxSizeHelp") }  // "Optional. The smaller of the share and the cap applies."
        public static var maxSizeInvalid: String { tr("trashSettings.maxSizeInvalid") }  // "Enter a size above 0, or leave it empty."
        public static var maxSizeNone: String { tr("trashSettings.maxSizeNone") }  // "No cap"
        public static var navigationTitle: String { tr("trashSettings.navigationTitle") }  // "Trash and version rules"
        public static var never: String { tr("trashSettings.never") }  // "not yet"
        public static var noBudget: String { tr("trashSettings.noBudget") }  // "no limit"
        public static var retention: String { tr("trashSettings.retention") }  // "Retention"
        public static var retentionHelp: String { tr("trashSettings.retentionHelp") }  // "From 1 to 3650 days."
        public static var runMaintenance: String { tr("trashSettings.runMaintenance") }  // "Run maintenance now"
        public static var saveButton: String { tr("trashSettings.saveButton") }  // "Save changes"
        public static var sharedSpace: String { tr("trashSettings.sharedSpace") }
        public static var subtitle: String { tr("trashSettings.subtitle") }
        public static var tiersHelp: String { tr("trashSettings.tiersHelp") }
        public static var tiersPlain: String { tr("trashSettings.tiersPlain") }
        public static var trashHeader: String { tr("trashSettings.trashHeader") }  // "Trash"
        public static var trashInvalid: String { tr("trashSettings.trashInvalid") }
        public static var unavailable: String { tr("trashSettings.unavailable") }
        public static var unavailableMissing: String { tr("trashSettings.unavailableMissing") }  // "Not mounted or removed"
        public static var unavailableReplaced: String { tr("trashSettings.unavailableReplaced") }  // "Another disk in its place"
        public static var unavailableUnreadable: String { tr("trashSettings.unavailableUnreadable") }  // "Unreadable"
        public static func usage(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("trashSettings.usage", a0, a1) }
        public static var verify: String { tr("trashSettings.verify") }  // "Verify"
        public static func verifyIssues(_ a0: CVarArg) -> String { tr("trashSettings.verifyIssues", a0) }
        public static var verifyOk: String { tr("trashSettings.verifyOk") }  // "Every volume’s trash is consistent."
        public static var versionsEnabled: String { tr("trashSettings.versionsEnabled") }  // "Keep earlier versions of files"
        public static var versionsEnabledHelp: String { tr("trashSettings.versionsEnabledHelp") }
        public static var versionsEnvironmentNote: String { tr("trashSettings.versionsEnvironmentNote") }
        public static var versionsHeader: String { tr("trashSettings.versionsHeader") }  // "File versions"
        public static var versionsInvalid: String { tr("trashSettings.versionsInvalid") }
        public static var versionsSubtitle: String { tr("trashSettings.versionsSubtitle") }
        public static func zoneKindPersonal(_ a0: CVarArg) -> String { tr("trashSettings.zoneKindPersonal", a0) }
        public static func zoneKindUserVolume(_ a0: CVarArg) -> String { tr("trashSettings.zoneKindUserVolume", a0) }
        public static var zoneMismatch: String { tr("trashSettings.zoneMismatch") }
        public static func zoneProblems(_ a0: CVarArg) -> String { tr("trashSettings.zoneProblems", a0) }
        public static var zonesEmpty: String { tr("trashSettings.zonesEmpty") }  // "Nothing has been deleted into a trash yet."
        public static var zonesHeader: String { tr("trashSettings.zonesHeader") }  // "Trash by volume"
        public static var zonesSubtitle: String { tr("trashSettings.zonesSubtitle") }
    }
    public enum TwoFactor {
        public static var addStepTitle: String { tr("twoFactor.addStepTitle") }  // "Add a second step"
        public static var codeAccessibilityLabel: String { tr("twoFactor.codeAccessibilityLabel") }  // "Authenticator code"
        public static var confirmButton: String { tr("twoFactor.confirmButton") }  // "Verify and turn on"
        public static var copyCodesButton: String { tr("twoFactor.copyCodesButton") }  // "Copy codes"
        public static var copyKeyAccessibilityLabel: String { tr("twoFactor.copyKeyAccessibilityLabel") }  // "Copy setup key"
        public static var hideQRCode: String { tr("twoFactor.hideQRCode") }  // "Hide QR code"
        public static var keyLabel: String { tr("twoFactor.keyLabel") }  // "Setup key"
        public static var leaveCodesConfirm: String { tr("twoFactor.leaveCodesConfirm") }  // "Leave"
        public static var leaveCodesMessage: String { tr("twoFactor.leaveCodesMessage") }
        public static var leaveCodesTitle: String { tr("twoFactor.leaveCodesTitle") }  // "Leave without saving your codes?"
        public static func lowCodes(_ a0: CVarArg) -> String { tr("twoFactor.lowCodes", a0) }
        public static var lowCodesHint: String { tr("twoFactor.lowCodesHint") }  // "Get new codes before you run out."
        public static var manageButton: String { tr("twoFactor.manageButton") }  // "Manage"
        public static var navigationTitle: String { tr("twoFactor.navigationTitle") }  // "Two-factor authentication"
        public static var newCodesButton: String { tr("twoFactor.newCodesButton") }  // "Get new recovery codes"
        public static var offIntro: String { tr("twoFactor.offIntro") }
        public static var onTitle: String { tr("twoFactor.onTitle") }  // "Two-factor authentication is on"
        public static var openAppButton: String { tr("twoFactor.openAppButton") }  // "Open in authenticator app"
        public static var passwordConfirmButton: String { tr("twoFactor.passwordConfirmButton") }  // "Get new codes"
        public static var passwordField: String { tr("twoFactor.passwordField") }  // "Password"
        public static var passwordNewCodesIntro: String { tr("twoFactor.passwordNewCodesIntro") }
        public static var passwordTurnOffIntro: String { tr("twoFactor.passwordTurnOffIntro") }  // "Enter your password to turn off two-factor authentication."
        public static var qrAccessibilityLabel: String { tr("twoFactor.qrAccessibilityLabel") }  // "QR code for your authenticator app"
        public static var qrHint: String { tr("twoFactor.qrHint") }  // "Scan it with an app on another device"
        public static func recoveryCodesLeft(_ a0: CVarArg) -> String { tr("twoFactor.recoveryCodesLeft", a0) }
        public static var recoveryDoneButton: String { tr("twoFactor.recoveryDoneButton") }  // "I’ve saved them"
        public static var recoveryIntro: String { tr("twoFactor.recoveryIntro") }
        public static var recoveryTitle: String { tr("twoFactor.recoveryTitle") }  // "Save your recovery codes"
        public static var shareCodesButton: String { tr("twoFactor.shareCodesButton") }  // "Share codes"
        public static var showQRCode: String { tr("twoFactor.showQRCode") }  // "Show QR code"
        public static var stepAddKey: String { tr("twoFactor.stepAddKey") }  // "Add the key to your app"
        public static var stepEnterCode: String { tr("twoFactor.stepEnterCode") }  // "Enter the code it shows"
        public static var turnOffButton: String { tr("twoFactor.turnOffButton") }  // "Turn off"
        public static var turnOnButton: String { tr("twoFactor.turnOnButton") }  // "Turn on"
    }
    public enum UnsupportedPreview {
        public static var cannotOpen: String { tr("unsupportedPreview.cannotOpen") }  // "This app can’t open this type of file."
        public static var downloadInstead: String { tr("unsupportedPreview.downloadInstead") }  // "Download it instead"
        public static var genericType: String { tr("unsupportedPreview.genericType") }  // "File"
        public static func noPreview(_ a0: CVarArg) -> String { tr("unsupportedPreview.noPreview", a0) }
        public static var noPreviewForType: String { tr("unsupportedPreview.noPreviewForType") }  // "No preview for this type"
    }
    public enum UploadSettings {
        public static var autoFallback: String { tr("uploadSettings.autoFallback") }  // "Switch to parts when needed"
        public static var autoFallbackHelp: String { tr("uploadSettings.autoFallbackHelp") }
        public static var chunkSize: String { tr("uploadSettings.chunkSize") }  // "Part size"
        public static var chunkSizeHelp: String { tr("uploadSettings.chunkSizeHelp") }
        public static func chunkSizeValue(_ a0: CVarArg) -> String { tr("uploadSettings.chunkSizeValue", a0) }
        public static var chunkedEnable: String { tr("uploadSettings.chunkedEnable") }  // "Send large files in parts"
        public static var chunkedEnableHelp: String { tr("uploadSettings.chunkedEnableHelp") }  // "Large uploads go out as several smaller requests (TUS)."
        public static var chunkedEnablePlain: String { tr("uploadSettings.chunkedEnablePlain") }
        public static var navigationTitle: String { tr("uploadSettings.navigationTitle") }  // "Uploads"
        public static var saveButton: String { tr("uploadSettings.saveButton") }  // "Save changes"
        public static var subtitle: String { tr("uploadSettings.subtitle") }  // "Configure how files are sent to the server."
        public static var unavailable: String { tr("uploadSettings.unavailable") }  // "Upload settings are only available to administrators."
    }
    public enum Uploads {
        public static var actionTakePhoto: String { tr("uploads.actionTakePhoto") }  // "Take photo or video"
        public static var actionUploadFromFiles: String { tr("uploads.actionUploadFromFiles") }  // "Upload from Files"
        public static var actionUploadFromPhotos: String { tr("uploads.actionUploadFromPhotos") }  // "Upload from Photos"
        public static func barFailedMany(_ a0: CVarArg) -> String { tr("uploads.barFailedMany", a0) }
        public static var barFailedOne: String { tr("uploads.barFailedOne") }  // "1 upload failed"
        public static func barTitleMany(_ a0: CVarArg) -> String { tr("uploads.barTitleMany", a0) }
        public static func barTitleOne(_ a0: CVarArg) -> String { tr("uploads.barTitleOne", a0) }
        public static var cameraDeniedMessage: String { tr("uploads.cameraDeniedMessage") }  // "Allow camera access in Settings to take a photo or video."
        public static var cameraDeniedTitle: String { tr("uploads.cameraDeniedTitle") }  // "Camera access needed"
        public static var cancelAll: String { tr("uploads.cancelAll") }  // "Cancel all uploads"
        public static var clear: String { tr("uploads.clear") }  // "Clear"
        public static var complete: String { tr("uploads.complete") }  // "Upload complete"
        public static func completeMany(_ a0: CVarArg) -> String { tr("uploads.completeMany", a0) }
        public static var destinationConfirm: String { tr("uploads.destinationConfirm") }  // "Upload here"
        public static var destinationRootNotice: String { tr("uploads.destinationRootNotice") }
        public static var destinationTitle: String { tr("uploads.destinationTitle") }  // "Upload to"
        public static var discardConfirm: String { tr("uploads.discardConfirm") }  // "Discard"
        public static var discardMessage: String { tr("uploads.discardMessage") }  // "The files you added won’t be uploaded."
        public static var discardTitle: String { tr("uploads.discardTitle") }  // "Discard upload?"
        public static var emptyHint: String { tr("uploads.emptyHint") }  // "Files you upload show up here with live progress."
        public static var emptyList: String { tr("uploads.emptyList") }  // "No uploads yet."
        public static var emptyTitle: String { tr("uploads.emptyTitle") }  // "No uploads yet"
        public static var failedGeneric: String { tr("uploads.failedGeneric") }  // "Couldn’t upload this file."
        public static var menuTitle: String { tr("uploads.menuTitle") }  // "Upload"
        public static var navigationTitle: String { tr("uploads.navigationTitle") }  // "Uploads"
        public static func notifyBody(_ a0: CVarArg) -> String { tr("uploads.notifyBody", a0) }
        public static var notifyDone: String { tr("uploads.notifyDone") }  // "Uploads finished"
        public static var overLimit: String { tr("uploads.overLimit") }  // "It’s larger than your maximum upload size."
        public static var reviewAddMore: String { tr("uploads.reviewAddMore") }  // "Add more files"
        public static var reviewChooseFolder: String { tr("uploads.reviewChooseFolder") }  // "Choose a folder"
        public static var reviewInsecureNetworkNotice: String { tr("uploads.reviewInsecureNetworkNotice") }
        public static var reviewNothing: String { tr("uploads.reviewNothing") }  // "Nothing to upload"
        public static var reviewPickFolderHint: String { tr("uploads.reviewPickFolderHint") }  // "Pick a folder to upload these files into."
        public static func reviewPreparing(_ a0: CVarArg) -> String { tr("uploads.reviewPreparing", a0) }
        public static func reviewPreviewFile(_ a0: CVarArg) -> String { tr("uploads.reviewPreviewFile", a0) }
        public static func reviewReady(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("uploads.reviewReady", a0, a1) }
        public static var reviewSameName: String { tr("uploads.reviewSameName") }  // "Same name"
        public static var reviewSameNameNote: String { tr("uploads.reviewSameNameNote") }  // "Some files share a name. Rename or remove one."
        public static var reviewSectionPath: String { tr("uploads.reviewSectionPath") }  // "Folder"
        public static func reviewTitleMany(_ a0: CVarArg) -> String { tr("uploads.reviewTitleMany", a0) }
        public static var reviewTitleOne: String { tr("uploads.reviewTitleOne") }  // "Upload 1 file"
        public static func reviewTotal(_ a0: CVarArg) -> String { tr("uploads.reviewTotal", a0) }
        public static var reviewUploadButton: String { tr("uploads.reviewUploadButton") }  // "Upload"
        public static var stagingFailed: String { tr("uploads.stagingFailed") }  // "Those files couldn’t be read."
        public static func stagingSkipped(_ a0: CVarArg) -> String { tr("uploads.stagingSkipped", a0) }
        public static var statusWaiting: String { tr("uploads.statusWaiting") }  // "Waiting"
        public static func summary(_ a0: CVarArg, _ a1: CVarArg) -> String { tr("uploads.summary", a0, a1) }
        public static var uploadMore: String { tr("uploads.uploadMore") }  // "Upload more files"
        public static func uploadedTo(_ a0: CVarArg) -> String { tr("uploads.uploadedTo", a0) }
    }
    public enum UserDetail {
        public static var dangerZoneRemoveUser: String { tr("userDetail.dangerZoneRemoveUser") }  // "Remove user"
        public static var dangerZoneSubtitle: String { tr("userDetail.dangerZoneSubtitle") }
        public static var dangerZoneTitle: String { tr("userDetail.dangerZoneTitle") }  // "Danger zone"
        public static var directoryPickerFailed: String { tr("userDetail.directoryPickerFailed") }  // "Couldn’t load folders."
        public static var directoryPickerGoUp: String { tr("userDetail.directoryPickerGoUp") }  // "Up one folder"
        public static func directoryPickerOpen(_ a0: CVarArg) -> String { tr("userDetail.directoryPickerOpen", a0) }
        public static var directoryPickerUseThis: String { tr("userDetail.directoryPickerUseThis") }  // "Use this folder"
        public static func failedGrantAdmin(_ a0: CVarArg) -> String { tr("userDetail.failedGrantAdmin", a0) }
        public static var failedRecovery: String { tr("userDetail.failedRecovery") }  // "Couldn’t update account recovery"
        public static func failedRemoveUser(_ a0: CVarArg) -> String { tr("userDetail.failedRemoveUser", a0) }
        public static var failedVolume: String { tr("userDetail.failedVolume") }  // "Couldn’t remove the volume"
        public static func grantAdminMessage(_ a0: CVarArg) -> String { tr("userDetail.grantAdminMessage", a0) }
        public static var grantAdminTitle: String { tr("userDetail.grantAdminTitle") }  // "Make administrator?"
        public static var lockRelease: String { tr("userDetail.lockRelease") }  // "Unlock"
        public static var lockTitle: String { tr("userDetail.lockTitle") }  // "Sign in lock"
        public static func lockedUntil(_ a0: CVarArg) -> String { tr("userDetail.lockedUntil", a0) }
        public static var passkeysRemove: String { tr("userDetail.passkeysRemove") }  // "Remove passkeys"
        public static var passkeysSubtitle: String { tr("userDetail.passkeysSubtitle") }
        public static var passkeysTitle: String { tr("userDetail.passkeysTitle") }  // "Passkeys"
        public static var passwordHasLocal: String { tr("userDetail.passwordHasLocal") }  // "This user signs in with an email and password."
        public static var passwordReset: String { tr("userDetail.passwordReset") }  // "Reset password"
        public static var passwordSSOOnly: String { tr("userDetail.passwordSSOOnly") }
        public static var passwordSet: String { tr("userDetail.passwordSet") }  // "Set password"
        public static var profileDisplayNameField: String { tr("userDetail.profileDisplayNameField") }  // "Display name"
        public static var profileDisplayNamePlaceholder: String { tr("userDetail.profileDisplayNamePlaceholder") }  // "Display name"
        public static var profileEmailField: String { tr("userDetail.profileEmailField") }  // "Email"
        public static var profileSave: String { tr("userDetail.profileSave") }  // "Save changes"
        public static var profileUsernameField: String { tr("userDetail.profileUsernameField") }  // "Username"
        public static var profileUsernamePlaceholder: String { tr("userDetail.profileUsernamePlaceholder") }  // "Username"
        public static func removeUserMessage(_ a0: CVarArg) -> String { tr("userDetail.removeUserMessage", a0) }
        public static var removeUserTitle: String { tr("userDetail.removeUserTitle") }  // "Remove user?"
        public static func removeVolumeMessage(_ a0: CVarArg) -> String { tr("userDetail.removeVolumeMessage", a0) }
        public static var removeVolumeTitle: String { tr("userDetail.removeVolumeTitle") }  // "Remove volume?"
        public static func resetPasskeysMessage(_ a0: CVarArg) -> String { tr("userDetail.resetPasskeysMessage", a0) }
        public static var resetPasskeysTitle: String { tr("userDetail.resetPasskeysTitle") }  // "Remove passkeys?"
        public static func resetTwoFactorMessage(_ a0: CVarArg) -> String { tr("userDetail.resetTwoFactorMessage", a0) }
        public static var resetTwoFactorTitle: String { tr("userDetail.resetTwoFactorTitle") }  // "Reset two-factor authentication?"
        public static var roleAdmin: String { tr("userDetail.roleAdmin") }  // "Administrator"
        public static var roleAdminLocked: String { tr("userDetail.roleAdminLocked") }  // "Administrators can’t be demoted from the app."
        public static var roleAdminSubtitle: String { tr("userDetail.roleAdminSubtitle") }  // "Full control over files, shares and users."
        public static var roleGrantAdmin: String { tr("userDetail.roleGrantAdmin") }  // "Make administrator"
        public static var roleMember: String { tr("userDetail.roleMember") }  // "Member"
        public static var roleMemberSubtitle: String { tr("userDetail.roleMemberSubtitle") }  // "Can use the files they have access to."
        public static var sectionAccountRecovery: String { tr("userDetail.sectionAccountRecovery") }  // "Account recovery"
        public static var sectionAssignedVolumes: String { tr("userDetail.sectionAssignedVolumes") }  // "Assigned volumes"
        public static var sectionGeneralInfo: String { tr("userDetail.sectionGeneralInfo") }  // "General info"
        public static var sectionLocalPassword: String { tr("userDetail.sectionLocalPassword") }  // "Local password"
        public static var sectionRoles: String { tr("userDetail.sectionRoles") }  // "Roles and permissions"
        public static var sectionSSO: String { tr("userDetail.sectionSSO") }  // "Single sign‑on"
        public static var ssoBadge: String { tr("userDetail.ssoBadge") }  // "SSO"
        public static var ssoLinked: String { tr("userDetail.ssoLinked") }  // "Linked"
        public static var ssoNone: String { tr("userDetail.ssoNone") }  // "No linked single sign‑on providers."
        public static var twoFactorOn: String { tr("userDetail.twoFactorOn") }
        public static var twoFactorReset: String { tr("userDetail.twoFactorReset") }  // "Reset two-factor"
        public static var twoFactorTitle: String { tr("userDetail.twoFactorTitle") }  // "Two-factor authentication"
        public static func volumeEditAccessibility(_ a0: CVarArg) -> String { tr("userDetail.volumeEditAccessibility", a0) }
        public static var volumeErrorLabelTaken: String { tr("userDetail.volumeErrorLabelTaken") }  // "This user already has a volume with this name."
        public static var volumeErrorPathTaken: String { tr("userDetail.volumeErrorPathTaken") }  // "This folder is already assigned to this user."
        public static func volumeErrorReservedLabel(_ a0: CVarArg) -> String { tr("userDetail.volumeErrorReservedLabel", a0) }
        public static func volumeRemoveAccessibility(_ a0: CVarArg) -> String { tr("userDetail.volumeRemoveAccessibility", a0) }
        public static var volumeSheetAccessMode: String { tr("userDetail.volumeSheetAccessMode") }  // "Access mode"
        public static var volumeSheetDirectory: String { tr("userDetail.volumeSheetDirectory") }  // "Folder"
        public static var volumeSheetLabelField: String { tr("userDetail.volumeSheetLabelField") }  // "Label"
        public static var volumeSheetLabelPlaceholder: String { tr("userDetail.volumeSheetLabelPlaceholder") }  // "Volume label"
        public static var volumeSheetSaveNew: String { tr("userDetail.volumeSheetSaveNew") }  // "Assign volume"
        public static var volumeSheetTitleEdit: String { tr("userDetail.volumeSheetTitleEdit") }  // "Edit volume"
        public static var volumeSheetTitleNew: String { tr("userDetail.volumeSheetTitleNew") }  // "Assign volume"
        public static var volumesAssign: String { tr("userDetail.volumesAssign") }  // "Assign volume"
        public static var volumesFootnote: String { tr("userDetail.volumesFootnote") }
        public static var volumesNone: String { tr("userDetail.volumesNone") }  // "No volumes assigned"
        public static var volumesNoneSubtitle: String { tr("userDetail.volumesNoneSubtitle") }
    }
    public enum UserManagement {
        public static var badgeAdmin: String { tr("userManagement.badgeAdmin") }  // "Admin"
        public static var clearSearch: String { tr("userManagement.clearSearch") }  // "Clear search"
        public static var createEmailField: String { tr("userManagement.createEmailField") }  // "Email"
        public static var createGrantAdminSubtitle: String { tr("userManagement.createGrantAdminSubtitle") }
        public static var createGrantAdminToggle: String { tr("userManagement.createGrantAdminToggle") }  // "Make administrator"
        public static var createNavigationTitle: String { tr("userManagement.createNavigationTitle") }  // "Create user"
        public static func createPasswordPlaceholder(_ a0: CVarArg) -> String { tr("userManagement.createPasswordPlaceholder", a0) }
        public static var createSubmit: String { tr("userManagement.createSubmit") }  // "Create user"
        public static var createUser: String { tr("userManagement.createUser") }  // "Create user"
        public static var createUsernameField: String { tr("userManagement.createUsernameField") }  // "Username (optional)"
        public static var createUsernamePlaceholder: String { tr("userManagement.createUsernamePlaceholder") }  // "Derived from email"
        public static var emptyList: String { tr("userManagement.emptyList") }  // "No users yet"
        public static var emptyListHint: String { tr("userManagement.emptyListHint") }  // "Create a user to give someone access to this server."
        public static var errorEmailInvalid: String { tr("userManagement.errorEmailInvalid") }  // "Enter a valid email address."
        public static var errorEmailRequired: String { tr("userManagement.errorEmailRequired") }  // "Email is required."
        public static var errorEmailTaken: String { tr("userManagement.errorEmailTaken") }  // "This email is already in use."
        public static func errorPasswordTooShort(_ a0: CVarArg) -> String { tr("userManagement.errorPasswordTooShort", a0) }
        public static var errorUsernameRequired: String { tr("userManagement.errorUsernameRequired") }  // "Username is required."
        public static var errorUsernameTaken: String { tr("userManagement.errorUsernameTaken") }  // "This username is already in use."
        public static var navigationTitle: String { tr("userManagement.navigationTitle") }  // "User management"
        public static func noSearchMatches(_ a0: CVarArg) -> String { tr("userManagement.noSearchMatches", a0) }
        public static var searchPrompt: String { tr("userManagement.searchPrompt") }  // "Search users"
        public static var setPasswordNavigationTitle: String { tr("userManagement.setPasswordNavigationTitle") }  // "Reset password"
        public static var setPasswordNewField: String { tr("userManagement.setPasswordNewField") }  // "New password"
        public static func setPasswordPlaceholder(_ a0: CVarArg) -> String { tr("userManagement.setPasswordPlaceholder", a0) }
        public static func setPasswordResetIntro(_ a0: CVarArg) -> String { tr("userManagement.setPasswordResetIntro", a0) }
        public static var setPasswordResetTitle: String { tr("userManagement.setPasswordResetTitle") }  // "Reset password"
        public static func setPasswordSetIntro(_ a0: CVarArg) -> String { tr("userManagement.setPasswordSetIntro", a0) }
        public static var setPasswordSetTitle: String { tr("userManagement.setPasswordSetTitle") }  // "Set password"
        public static var sortEmail: String { tr("userManagement.sortEmail") }  // "Email"
        public static var sortName: String { tr("userManagement.sortName") }  // "Name"
        public static var sortType: String { tr("userManagement.sortType") }  // "Role"
        public static var tabProfile: String { tr("userManagement.tabProfile") }  // "Profile"
        public static var tabSecurity: String { tr("userManagement.tabSecurity") }  // "Security"
        public static var tabVolumes: String { tr("userManagement.tabVolumes") }  // "Volumes"
        public static var toastAdminGranted: String { tr("userManagement.toastAdminGranted") }  // "Now an administrator"
        public static var toastPasskeysRemoved: String { tr("userManagement.toastPasskeysRemoved") }  // "Passkeys removed"
        public static var toastPasswordUpdated: String { tr("userManagement.toastPasswordUpdated") }  // "Password updated"
        public static var toastProfileUpdated: String { tr("userManagement.toastProfileUpdated") }  // "Profile updated"
        public static var toastTwoFactorReset: String { tr("userManagement.toastTwoFactorReset") }  // "Two-factor authentication reset"
        public static var toastUnlocked: String { tr("userManagement.toastUnlocked") }  // "Account unlocked"
        public static var toastUserCreated: String { tr("userManagement.toastUserCreated") }  // "User created"
        public static var toastUserRemoved: String { tr("userManagement.toastUserRemoved") }  // "User removed"
        public static var toastVolumeRemoved: String { tr("userManagement.toastVolumeRemoved") }  // "Volume removed"
        public static var toastVolumeSaved: String { tr("userManagement.toastVolumeSaved") }  // "Volume saved"
    }
    public enum VersionedFiles {
        public static var anyState: String { tr("versionedFiles.anyState") }  // "Any state"
        public static var anyZone: String { tr("versionedFiles.anyZone") }  // "Any volume"
        public static func confirmAllTitle(_ a0: CVarArg) -> String { tr("versionedFiles.confirmAllTitle", a0) }
        public static var confirmDelete: String { tr("versionedFiles.confirmDelete") }  // "Delete"
        public static func confirmDeleteCount(_ a0: CVarArg) -> String { tr("versionedFiles.confirmDeleteCount", a0) }
        public static var confirmMessage: String { tr("versionedFiles.confirmMessage") }  // "Deleted versions can’t be restored."
        public static var deleteAll: String { tr("versionedFiles.deleteAll") }  // "Delete all versions"
        public static var deleteFailed: String { tr("versionedFiles.deleteFailed") }  // "Some versions couldn’t be deleted. Check them and try again."
        public static func deleteSelected(_ a0: CVarArg) -> String { tr("versionedFiles.deleteSelected", a0) }
        public static var deleteSelectedNone: String { tr("versionedFiles.deleteSelectedNone") }  // "Delete selected"
        public static func deleteVersions(_ a0: CVarArg) -> String { tr("versionedFiles.deleteVersions", a0) }
        public static var filtersTitle: String { tr("versionedFiles.filtersTitle") }  // "Sort and filter"
        public static var navigationTitle: String { tr("versionedFiles.navigationTitle") }  // "Stored versions"
        public static var next: String { tr("versionedFiles.next") }  // "Next"
        public static var none: String { tr("versionedFiles.none") }  // "No file has earlier versions."
        public static func pageRange(_ a0: CVarArg, _ a1: CVarArg, _ a2: CVarArg) -> String { tr("versionedFiles.pageRange", a0, a1, a2) }
        public static var pathHeader: String { tr("versionedFiles.pathHeader") }  // "Path"
        public static var previous: String { tr("versionedFiles.previous") }  // "Previous"
        public static var refresh: String { tr("versionedFiles.refresh") }  // "Refresh"
        public static var searchPlaceholder: String { tr("versionedFiles.searchPlaceholder") }  // "Search versions"
        public static var sortBytes: String { tr("versionedFiles.sortBytes") }  // "Space used"
        public static var sortNewest: String { tr("versionedFiles.sortNewest") }  // "Most recent"
        public static var sortPath: String { tr("versionedFiles.sortPath") }  // "Path"
        public static var sortVersions: String { tr("versionedFiles.sortVersions") }  // "Number of versions"
        public static var stateHeader: String { tr("versionedFiles.stateHeader") }  // "State"
        public static var stateLive: String { tr("versionedFiles.stateLive") }  // "File still there"
        public static var stateOrphaned: String { tr("versionedFiles.stateOrphaned") }  // "File gone"
        public static var stateTrashed: String { tr("versionedFiles.stateTrashed") }  // "In the trash"
        public static var subtitle: String { tr("versionedFiles.subtitle") }
        public static func summary(_ a0: CVarArg, _ a1: CVarArg, _ a2: CVarArg) -> String { tr("versionedFiles.summary", a0, a1, a2) }
        public static var unavailable: String { tr("versionedFiles.unavailable") }  // "File versions are only available to administrators."
        public static func versionBy(_ a0: CVarArg) -> String { tr("versionedFiles.versionBy", a0) }
        public static func versionCount(_ a0: CVarArg) -> String { tr("versionedFiles.versionCount", a0) }
        public static var versionUnavailable: String { tr("versionedFiles.versionUnavailable") }  // "Unavailable"
        public static var versionsHeader: String { tr("versionedFiles.versionsHeader") }  // "Versions"
        public static var zone: String { tr("versionedFiles.zone") }  // "Volume"
        public static var zoneUnknown: String { tr("versionedFiles.zoneUnknown") }  // "Unknown volume"
    }
}

// Looks up through `LocalizationOverride.bundle` so an in-app language switch resolves live
// (it points at the chosen language's compiled `.lproj`); with no override it is `.module`,
// i.e. the system-resolved language. The key itself is the fallback when a language is
// missing an entry, which the String Catalog only fills for `en`.
private func tr(_ key: String) -> String {
    LocalizationOverride.bundle.localizedString(forKey: key, value: key, table: "Localizable")
}

private func tr(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: tr(key), locale: LocalizationOverride.locale, arguments: arguments)
}
