import Localization
import SwiftUI

public struct InfoSheetButton: View {
    private let title: String
    private let message: String
    @State private var isPresented = false

    public init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        Button { isPresented = true } label: {
            IconKit.info.foregroundStyle(Color.primaryDS)
        }
        .accessibilityLabel(L10n.Common.moreInfo)
        .dsSheet(isPresented: $isPresented) {
            DSDynamicHeightSheet {
                VStack(alignment: .leading, spacing: .space16) {
                    DSSheetHeader(
                        icon: IconKit.info,
                        title: title,
                        tint: .primaryDS,
                        closeAccessibilityLabel: L10n.Common.close
                    ) {
                        isPresented = false
                    }
                    Text(message)
                        .type(.body2(.regular), style: .secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.space24)
            }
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
