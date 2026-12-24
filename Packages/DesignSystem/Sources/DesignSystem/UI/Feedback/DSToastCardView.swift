import CoreModels
import SwiftUI

struct DSToastCardView: View {
    let message: DSToastMessage
    let extraBottomInset: CGFloat
    private let presenter = DSToastPresenter.shared

    private var clearance: CGFloat {
        extraBottomInset + max(.space16, presenter.accessoryHeight + .space8)
    }

    var body: some View {
        DSNoticeCard(
            message,
            onAction: {
                presenter.dismissVisible()
                message.action?()
            },
            onClose: { presenter.dismissVisible() }
        )
        .padding(.horizontal, .space16)
        .padding(.bottom, clearance)
        .transition(.dsSlide(from: .bottom))
        .accessibilityElement(children: message.action == nil ? .combine : .contain)
        .accessibilityAddTraits(message.action == nil ? .isStaticText : [])
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in presenter.hold(true) }
                .onEnded { _ in presenter.hold(false) }
        )
    }
}

#Preview("With action") {
    DSToastCardView(message: .success("Moved 1 item", actionTitle: "Undo") {}, extraBottomInset: .zero)
}

#Preview("Dark") {
    DSToastCardView(message: .success(SampleName.savedToDocuments), extraBottomInset: .zero)
        .preferredColorScheme(.dark)
}
