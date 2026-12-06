import Localization
import SwiftUI

#if os(macOS)
    public struct DialogCloseButton: View {
        private enum Constants {
            static let size: CGFloat = .size32
        }

        private let action: () -> Void

        public init(action: @escaping () -> Void) {
            self.action = action
        }

        public var body: some View {
            Button(action: action) {
                IconKit.close
                    .iconFrame(.iconXSmall)
                    .foregroundStyle(Color.macChromeSecondary)
                    .frame(width: Constants.size, height: Constants.size)
                    .background(Circle().fill(Color.macChromeButton))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(L10n.Common.close)
        }
    }

    #Preview {
        DialogCloseButton {}
            .padding(.space24)
    }
#endif
