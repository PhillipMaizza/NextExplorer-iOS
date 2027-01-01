#if os(macOS)
    import AppKit
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import Localization
    import NXTFoundation
    import PDFKit
    import SwiftUI
    import UniformTypeIdentifiers

    private enum Metrics {
        static let appIconSize: CGFloat = .size16
        /// "View as Text" is for a quick look at the bytes, not for loading a disk image into memory.
        static let rawTextByteLimit = 2 * ByteSize.mebibyte
        /// Apps found for a type are reused this long, so a right click never waits on Launch
        /// Services, yet an app installed meanwhile soon shows up.
        static let appLookupLifetime: TimeInterval = 60
    }

    public struct MacOpenWithApps: Equatable, Sendable {
        public let preferred: MacOpenWithApp?
        public let all: [MacOpenWithApp]
    }

    public struct MacOpenWithApp: Identifiable, Equatable, Sendable {
        public let url: URL
        public let name: String
        public let icon: Image
        public var id: URL {
            url
        }

        public static func == (lhs: MacOpenWithApp, rhs: MacOpenWithApp) -> Bool {
            lhs.url == rhs.url
        }

        @MainActor private static var lookups: [String: (date: Date, apps: MacOpenWithApps)] = [:]

        /// Every candidate app's icon comes from Launch Services, so one lookup per file type
        /// is kept for a minute rather than repeated for each menu.
        @MainActor
        static func apps(forFileNamed fileName: String) -> MacOpenWithApps {
            let type = UTType(filenameExtension: (fileName as NSString).pathExtension) ?? .data
            let now = Date()
            if let cached = lookups[type.identifier], now.timeIntervalSince(cached.date) < Metrics.appLookupLifetime {
                return cached.apps
            }
            let workspace = NSWorkspace.shared
            let all = workspace.urlsForApplications(toOpen: type).map(app(at:))
            let found = MacOpenWithApps(preferred: workspace.urlForApplication(toOpen: type).map(app(at:)), all: all)
            lookups[type.identifier] = (now, found)
            return found
        }

        @MainActor
        private static func app(at url: URL) -> MacOpenWithApp {
            let name = FileManager.default.displayName(atPath: url.path)
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            // Menu sized, like the app icons in Finder's Open With menu.
            icon.size = NSSize(width: Metrics.appIconSize, height: Metrics.appIconSize)
            return MacOpenWithApp(
                url: url,
                name: (name as NSString).deletingPathExtension,
                icon: Image(nsImage: icon)
            )
        }
    }

    /// What the Mac can print directly, judged from the file's type.
    enum MacPrintKind {
        case pdf, image, text

        init?(fileName: String) {
            guard let type = UTType(filenameExtension: (fileName as NSString).pathExtension) else { return nil }
            if type.conforms(to: .pdf) {
                self = .pdf
            } else if type.conforms(to: .image) {
                self = .image
            } else if type.conforms(to: .text) || type.conforms(to: .sourceCode) {
                self = .text
            } else {
                return nil
            }
        }
    }

    /// Whether "View as Text" makes sense for a file: a text or source type, or a file with no
    /// extension at all (README, Makefile, Dockerfile), which is almost always text.
    enum MacRawTextSupport {
        static func applies(toFileNamed fileName: String) -> Bool {
            let pathExtension = (fileName as NSString).pathExtension
            guard !pathExtension.isEmpty else { return true }
            guard let type = UTType(filenameExtension: pathExtension) else { return false }
            return type.conforms(to: .text) || type.conforms(to: .sourceCode)
        }
    }

    /// Where Open With copies go: inside the preview cache folder, so Clear Cache and every
    /// sign out remove them, but outside the folders its eviction trims, so a file another app
    /// has open is never deleted under it.
    enum MacOpenWithCopy {
        static let directoryName = CacheLayout.openWithDirectoryName

        static func make(from source: URL, named name: String) async throws -> URL {
            try await Task.detached(priority: .userInitiated) {
                let fileManager = FileManager.default
                let caches = try fileManager.url(
                    for: .cachesDirectory,
                    in: .userDomainMask,
                    appropriateFor: nil,
                    create: true
                )
                let root = caches
                    .appendingPathComponent(CacheLayout.previewCacheName, isDirectory: true)
                    .appendingPathComponent(directoryName, isDirectory: true)
                removeStaleCopies(in: root, now: Date())
                let folder = root.appendingPathComponent(
                    CacheAccountScope.scopedFileName(UUID().uuidString),
                    isDirectory: true
                )
                try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
                let copy = folder.appendingPathComponent(SafeFileName.component(name))
                try fileManager.copyItem(at: source, to: copy)
                try fileManager.setAttributes([.posixPermissions: lockedPermissions], ofItemAtPath: copy.path)
                return copy
            }.value
        }

        /// Read only for everyone: the other app opens it as a locked document.
        static let lockedPermissions = 0o444

        /// A copy kept this long is assumed done with; older ones go the next time a file is
        /// opened elsewhere, so repeated opens never pile up on disk.
        static let staleCopyLifetime: TimeInterval = .day

        static func removeStaleCopies(in root: URL, now: Date) {
            let fileManager = FileManager.default
            guard let folders = try? fileManager.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.creationDateKey], options: [.skipsHiddenFiles]
            ) else { return }
            for folder in folders {
                let created = (try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? now
                if now.timeIntervalSince(created) > staleCopyLifetime {
                    try? fileManager.removeItem(at: folder)
                }
            }
        }
    }

    /// Carries a parsed PDF back from the detached load; only touched on the main actor after.
    private struct PDFBox: @unchecked Sendable {
        let document: PDFDocument
    }

    public struct RawTextDocument: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let name: String
        public let text: String
    }

    extension SystemShareSource {
        var fileName: String? {
            switch self {
            case let .remote(item, _): item.name
            case let .local(url): url?.lastPathComponent
            case .unavailable: nil
            }
        }
    }

    enum MacOpenWithFile {
        static func readText(at url: URL) async throws -> String {
            try await Task.detached(priority: .userInitiated) {
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                let data = try handle.read(upToCount: Metrics.rawTextByteLimit) ?? Data()
                return String(decoding: data, as: UTF8.self)
            }.value
        }

        /// Loads the file off the main actor, then shows the system print panel as a sheet.
        @MainActor
        static func print(_ url: URL, as kind: MacPrintKind) async throws {
            let operation = try await printOperation(for: kind, at: url)
            if let window = NSApp.keyWindow {
                operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
            } else {
                operation.run()
            }
        }

        @MainActor
        private static func printOperation(for kind: MacPrintKind, at url: URL) async throws -> NSPrintOperation {
            let printInfo = NSPrintInfo.shared
            switch kind {
            case .pdf:
                let box = try await Task.detached(priority: .userInitiated) {
                    guard let document = PDFDocument(url: url) else { throw CocoaError(.fileReadCorruptFile) }
                    return PDFBox(document: document)
                }.value
                guard let pdfOperation = box.document.printOperation(
                    for: printInfo,
                    scalingMode: .pageScaleToFit,
                    autoRotate: true
                ) else {
                    throw CocoaError(.fileReadUnknown)
                }
                return pdfOperation
            case .image:
                let image = try await Task.detached(priority: .userInitiated) {
                    guard let image = try NSImage(data: Data(contentsOf: url)) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    return image
                }.value
                let imageView = NSImageView(frame: NSRect(origin: .zero, size: printInfo.imageablePageBounds.size))
                imageView.image = image
                imageView.imageScaling = .scaleProportionallyUpOrDown
                return NSPrintOperation(view: imageView, printInfo: printInfo)
            case .text:
                let text = try await readText(at: url)
                let textView = NSTextView(frame: NSRect(origin: .zero, size: printInfo.imageablePageBounds.size))
                textView.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
                textView.string = text
                textView.isVerticallyResizable = true
                textView.sizeToFit()
                return NSPrintOperation(view: textView, printInfo: printInfo)
            }
        }
    }
#endif
