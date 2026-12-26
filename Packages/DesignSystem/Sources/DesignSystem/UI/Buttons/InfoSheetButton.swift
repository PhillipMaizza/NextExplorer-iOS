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
    private let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            IconKit.info.foregroundStyle(Color.primaryDS).regularDisabledDim()
        }
        .accessibilityLabel(L10n.Common.moreInfo)
    }
}

public struct InfoSheetButton: View {
    private let title: String
    private let message: String
    @State private var isPresented = false

    public init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        DSInfoButton { isPresented = true }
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
