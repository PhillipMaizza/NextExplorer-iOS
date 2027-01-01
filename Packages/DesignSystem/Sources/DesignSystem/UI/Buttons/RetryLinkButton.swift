import Localization
import SwiftUI

/// The app's "Try Again" affordance: a borderless accent link with no fill or outline, used
/// wherever a load can be retried in place (list error states, the file preview failure
/// screens). Deliberately low chrome so it reads as an inline link, not a call to action.
public struct RetryLinkButton: View {
    let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(L10n.Common.retry)
                .type(.body3(.semibold), style: .link)
                .padding(.top, .space8)
        }
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview {
    RetryLinkButton(action: {})
        .padding()
}
