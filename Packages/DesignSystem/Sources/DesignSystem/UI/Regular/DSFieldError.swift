import CoreModels
import Localization
import SwiftUI

public struct DSFieldError: View {
    let message: String?
    let onRetry: (() -> Void)?

    public init(message: String?, onRetry: (() -> Void)? = nil) {
        self.message = message
        self.onRetry = onRetry
    }

    public var body: some View {
        if let message {
            DSNote(message, kind: .error, actionTitle: onRetry == nil ? nil : L10n.Common.retry, action: onRetry ?? {})
                .padding(.top, .space8)
                .contentTransition(.opacity)
                .animation(DSMotion.stateFade, value: message)
                .regularDialogReveal()
        }
    }
}

#Preview("Field error") {
    DSFieldError(message: SampleName.serverUnreachable, onRetry: {})
        .padding()
        .background(Color.regularCard)
}
