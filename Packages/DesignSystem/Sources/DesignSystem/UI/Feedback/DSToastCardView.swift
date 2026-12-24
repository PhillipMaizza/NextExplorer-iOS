import CoreModels
import SwiftUI

struct DSToastCardView: View {
    let message: DSToastMessage
    let extraBottomInset: CGFloat
    var edge = Edge.bottom
    private let presenter = DSToastPresenter.shared

    private var gap: CGFloat {
        presenter.accessoryHeight == .zero ? .space16 : .zero
    }

    private var clearance: CGFloat {
        edge == .top ? .size56 : gap + extraBottomInset + presenter.accessoryHeight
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
        .padding(edge == .top ? .top : .bottom, clearance)
        .transition(.dsSlide(from: edge))
        .accessibilityElement(children: message.action == nil ? .combine : .contain)
        .accessibilityAddTraits(message.action == nil ? .isStaticText : [])
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in presenter.hold(true) }
                .onEnded { _ in presenter.hold(false) }
        )
    }
}

#Preview("Bottom, with action") {
    DSToastCardView(message: .success("Moved 1 item", actionTitle: "Undo") {}, extraBottomInset: .zero)
}

#Preview("Top, dark") {
    DSToastCardView(message: .success(SampleName.savedToDocuments), extraBottomInset: .zero, edge: .top)
        .preferredColorScheme(.dark)
}
