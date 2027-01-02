import CoreModels
import FilesSettings
import FilesSupport
#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesTransfers
    import Foundation
    import Keychain
    import NetworkClient
    import SwiftUI
    #if os(iOS)
        import UIKit
    #endif

    public extension AppFeature {
        static func prepareUITestDependencies(from environment: [String: String] = ProcessInfo.processInfo.environment)
        {
            guard environment[UITestEnvironment.mockKey] == UITestLaunchKey.on else { return }
            if let bundleID = Bundle.main.bundleIdentifier {
                for key in (UserDefaults.standard.persistentDomain(forName: bundleID) ?? [:]).keys {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
            if environment[UITestEnvironment.disableAnimationsKey] == UITestLaunchKey.on {
                #if os(iOS)
                    MainActor.assumeIsolated {
                        UIView.setAnimationsEnabled(false)
                    }
                #endif
            }
            let auth = UITestSupport.Auth(rawValue: environment[UITestLaunchKey.auth.rawValue] ?? "") ?? .loggedOut
            let scenario = UITestSupport
                .Scenario(rawValue: environment[UITestLaunchKey.scenario.rawValue] ?? "") ?? .normal
            let expiry = LockIsolated(false)
            prepareDependencies {
                $0.authClient = UITestSupport.authClient(auth, expiry: expiry)
                $0.filesClient = UITestSupport.filesClient(scenario, expiry: expiry)
                UITestSupport.applyLaunchOverrides(environment, to: &$0.filesClient)
                UITestSupport.installStores(environment, into: &$0)
            }
        }
    }

    extension UITestSupport {
        static func applyLaunchOverrides(_ environment: [String: String], to client: inout FilesClient) {
            empty(UITestArea.parse(environment[UITestLaunchKey.emptyAreas.rawValue]), in: &client)
            fail(
                UITestArea.parse(environment[UITestLaunchKey.failingAreas.rawValue]),
                as: UITestFailure(rawValue: environment[UITestLaunchKey.failure.rawValue] ?? "") ?? .network,
                in: &client
            )
            if environment[UITestLaunchKey.searchOffline.rawValue] == UITestLaunchKey.on {
                client.search = { _, _, _, _ in throw FilesClientError.offline }
            }
        }

        static func installStores(_ environment: [String: String], into dependencies: inout DependencyValues) {
            dependencies.keychainClient = .inMemory()
            dependencies.clientCertificateClient = .inMemory()
            dependencies.directoryCacheStore = .inMemory()
            dependencies.jsonCacheStore = .inMemory()
            dependencies.previewCacheStore = .testValue
            dependencies.thumbnailCache = .testValue
            dependencies.offlineFileStore = .inMemory()
            dependencies.deviceSaver.saveToPhotos = { _, _ in }
            #if os(macOS)
                chooseSaveFolder(in: &dependencies.saveLocationPicker)
            #endif
            if environment[UITestLaunchKey.legacyDownloads.rawValue] == UITestLaunchKey.on {
                dependencies.localDownloadStore = legacyDownloadStore()
            }
            if environment[UITestLaunchKey.offlineSeed.rawValue] == UITestLaunchKey.on {
                dependencies.offlineFileStore = seededOfflineStore()
                dependencies.localDownloadStore = legacyDownloadStore()
            }
            if environment[UITestLaunchKey.offlineLaunch.rawValue] == UITestLaunchKey.on {
                startOffline(&dependencies)
            }
            if environment[UITestLaunchKey.noConnection.rawValue] == UITestLaunchKey.on {
                dependencies.connectivity.isOnline = { false }
                dependencies.connectivity.events = {
                    AsyncStream { continuation in
                        continuation.yield(false)
                        continuation.finish()
                    }
                }
            }
        }

        #if os(macOS)
            private static func chooseSaveFolder(in picker: inout SaveLocationPicker) {
                let folder = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UITestFixture.saveFolderName, isDirectory: true)
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                picker.chooseFile = { folder.appendingPathComponent($0) }
                picker.chooseFolder = { folder }
            }
        #endif
    }

    public extension View {
        func disablesAnimationsUnderUITest() -> some View {
            transaction(UITestSupport.stripAnimations)
        }
    }
#endif
