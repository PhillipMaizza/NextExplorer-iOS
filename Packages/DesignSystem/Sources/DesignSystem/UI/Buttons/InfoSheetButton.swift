import Localization
import SwiftUI

public struct DSInfoSheet: View {
    private let title: String
    private let message: String
    private let onClose: () -> Void

    public init(title: String, message: String, onClose: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.onClose = onClose
    }

    public var body: some View {
        DSDynamicHeightSheet {
            VStack(alignment: .leading, spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.info,
                    title: title,
                    tone: .neutral,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
                Text(message)
                    .type(.body2(.regular), style: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.space24)
        }
    }
}

public struct DSInfoButton: View {
    public enum Placement {
        case toolbar
        case label
    }

    private let placement: Placement
    private let action: () -> Void

    public init(placement: Placement = .toolbar, action: @escaping () -> Void) {
        self.placement = placement
        self.action = action
    }

    public var body: some View {
        switch placement {
        case .toolbar:
            Button(action: action) {
                IconKit.info.foregroundStyle(Color.primaryDS)
            }
            .accessibilityLabel(L10n.Common.moreInfo)
        case .label:
            Button(action: action) {
                IconKit.help
                    .iconFrame(.iconSmall)
                    .foregroundStyle(Color.secondaryDS)
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Common.moreInfo)
        }
    }
}

public struct InfoSheetButton: View {
    private let title: String
    private let message: String
    private let placement: DSInfoButton.Placement
    @State private var isPresented = false

    public init(title: String, message: String, placement: DSInfoButton.Placement = .toolbar) {
        self.title = title
        self.message = message
        self.placement = placement
    }

    public var body: some View {
        DSInfoButton(placement: placement) { isPresented = true }
            .dsSheet(isPresented: $isPresented) {
                DSInfoSheet(title: title, message: message) { isPresented = false }
            }
    }
}

#Preview {
    NavigationStack {
        Color.clear.toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                InfoSheetButton(title: "Thumbnails", message: "Previews the server builds for images.")
            }
        }
    }
}
