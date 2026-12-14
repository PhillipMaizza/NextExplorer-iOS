import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// One action a Browse item offers without opening its menu: a list row's swipe action, and the
/// same action as a VoiceOver action on a grid tile, which has no swipe.
public struct BrowseQuickAction: Identifiable {
    public let title: String
    public let icon: Image
    public let tint: Color
    public var isEnabled = true
    public let perform: () -> Void

    public var id: String {
        title
    }

    public init(title: String, icon: Image, tint: Color, isEnabled: Bool = true, perform: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.tint = tint
        self.isEnabled = isEnabled
        self.perform = perform
    }
}

/// The quick actions as buttons: icons tinted for a swipe, or named for VoiceOver.
public struct BrowseQuickActionButtons: View {
    public enum Style {
        case swipe
        case accessibility
    }

    let actions: [BrowseQuickAction]
    let style: Style

    public init(actions: [BrowseQuickAction], style: Style) {
        self.actions = actions
        self.style = style
    }

    public var body: some View {
        ForEach(actions) { action in
            switch style {
            case .swipe:
                Button(action: action.perform) { action.icon }
                    .tint(action.tint)
                    .disabled(!action.isEnabled)
                    .accessibilityLabel(action.title)
            case .accessibility:
                if action.isEnabled {
                    Button(action.title, action: action.perform)
                }
            }
        }
    }
}

#Preview("Swipe") {
    List {
        Text(verbatim: SampleName.notesText)
            .swipeActions(edge: .trailing) {
                BrowseQuickActionButtons(
                    actions: [
                        BrowseQuickAction(
                            title: L10n.Common.delete,
                            icon: IconKit.delete,
                            tint: .negative,
                            perform: {}
                        ),
                        BrowseQuickAction(
                            title: L10n.Browse.actionRename,
                            icon: IconKit.rename,
                            tint: .positive,
                            perform: {}
                        ),
                    ],
                    style: .swipe
                )
            }
    }
}
