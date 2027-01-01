import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

public extension UserManagementFeature {
    enum SortOption: String, Hashable, Sendable, CaseIterable {
        case type
        case name
        case email

        var title: String {
            switch self {
            case .type: L10n.UserManagement.sortType
            case .name: L10n.UserManagement.sortName
            case .email: L10n.UserManagement.sortEmail
            }
        }

        var icon: Image {
            switch self {
            case .type: IconKit.shield
            case .name: IconKit.textformat
            case .email: IconKit.envelope
            }
        }
    }

    enum SortSheetPhase: Equatable, Sendable {
        case hidden
        case shown
    }

    enum DetailTab: String, Hashable, Sendable, CaseIterable {
        case profile
        case security
        case volumes

        var title: String {
            switch self {
            case .profile: L10n.UserManagement.tabProfile
            case .security: L10n.UserManagement.tabSecurity
            case .volumes: L10n.UserManagement.tabVolumes
            }
        }
    }
}
