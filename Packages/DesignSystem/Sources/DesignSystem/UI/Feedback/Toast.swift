import CoreModels
import SwiftUI

/// One toast on screen at a time, app wide. Every `dsToast` registers its message here; the
/// newest shows, and a new one waits for the current one to animate out first. A message still
/// set underneath (e.g. a persistent progress toast) comes back once the newer one clears.
@MainActor
@Observable
final class DSToastPresenter {
    static let shared = DSToastPresenter()

    private(set) var visibleID: String?
    @ObservationIgnored private var requests: [(owner: UUID, id: String)] = []
    @ObservationIgnored private(set) var swapTask: Task<Void, Never>?

    func set(_ message: DSToastMessage?, owner: UUID) {
        requests.removeAll { $0.owner == owner }
        if let message {
            requests.append((owner, message.id))
        }
        let target = requests.last?.id
        guard target != visibleID else { return }
        swapTask?.cancel()
        guard visibleID != nil else {
            visibleID = target
            return
        }
        visibleID = nil
        guard target != nil else { return }
        swapTask = Task { [weak self] in
            try? await DSMotion.waitForStep(.seconds(DSMotion.toastDuration))
            guard !Task.isCancelled, let self else { return }
            visibleID = requests.last?.id
        }
    }
}

public struct DSToastNotice: Equatable, Sendable {
    public let text: String
    public let serial: Int

    public init(_ text: String, serial: Int) {
        self.text = text
        self.serial = serial
    }

    public init(_ text: String, after previous: DSToastNotice?) {
        self.init(text, serial: (previous?.serial ?? 0) + 1)
    }
}

private struct DSToastModifier: ViewModifier {
    @Binding var message: DSToastMessage?
    /// Extra clearance above the base inset: for screens that reserve their own chrome
    /// (e.g. a breadcrumb bar) at the bottom via `safeAreaInset`, which this overlay would
    /// otherwise sit on top of rather than above.
    var extraBottomInset: CGFloat = 0
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
            content.overlay(alignment: .bottomTrailing) {
                DSNotificationHost(message: $message, extraBottomInset: extraBottomInset)
            }
        #else
            content.overlay(alignment: isRegularLayout ? .bottomTrailing : .bottom) {
                if isRegularLayout {
                    DSNotificationHost(message: $message, extraBottomInset: extraBottomInset)
                } else {
                    DSToastOverlay(message: $message, extraBottomInset: extraBottomInset)
                }
            }
        #endif
    }
}

private struct DismissTimer: Hashable {
    let id: String
    let isHeld: Bool
}

/// A `View`, not modifier code, so the body reliably tracks `DSToastPresenter`.
private struct DSToastOverlay: View {
    @Binding var message: DSToastMessage?
    let extraBottomInset: CGFloat

    @State private var owner = UUID()
    @State private var isHeld = false
    private let presenter = DSToastPresenter.shared

    /// The message, only while it is the one on screen.
    private var visibleMessage: DSToastMessage? {
        guard let message, message.id == presenter.visibleID else { return nil }
        return message
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Keeps the overlay alive (and its lifecycle hooks firing) while nothing shows.
            Color.clear
                .allowsHitTesting(false)
            if let message = visibleMessage {
                toast(message)
            }
        }
        .animation(DSMotion.toast, value: visibleMessage)
        .onAppear { presenter.set(message, owner: owner) }
        .onChange(of: message) { _, newValue in presenter.set(newValue, owner: owner) }
        .onDisappear { presenter.set(nil, owner: owner) }
        .onChange(of: visibleMessage?.id) { isHeld = false }
        // Persistent progress toasts (e.g. "Extracting\u{2026}") aren't outcomes: only the
        // auto dismissing failure and success styles buzz, each with its own notification kind.
        .hapticFeedback(.error, trigger: visibleMessage?.id) { _, newValue in
            newValue != nil && visibleMessage?.isPersistent == false && visibleMessage?.isSuccess == false
        }
        .hapticFeedback(.success, trigger: visibleMessage?.id) { _, newValue in
            newValue != nil && visibleMessage?.isSuccess == true
        }
    }

    private func toast(_ message: DSToastMessage) -> some View {
        toastBody(message)
            .padding(.horizontal, .space16)
            .padding(.bottom, .space16 + extraBottomInset)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: message.action == nil ? .combine : .contain)
            .accessibilityAddTraits(message.action == nil ? .isStaticText : [])
            .task(id: message.id) {
                AccessibilityNotification.Announcement(message.text).post()
            }
            .task(id: DismissTimer(id: message.id, isHeld: isHeld)) {
                guard let delay = message.dismissDelay, !isHeld,
                      !(UITestEnvironment.isActive && message.action != nil) else { return }
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
                self.message = nil
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in isHeld = true }
                    .onEnded { _ in isHeld = false }
            )
    }

    private func toastBody(_ message: DSToastMessage) -> some View {
        DSNoticeCard(message, onAction: { run(message) }, onClose: { self.message = nil })
    }

    private func run(_ message: DSToastMessage) {
        self.message = nil
        message.action?()
    }
}

public extension View {
    /// Shows `message` as a bottom toast while not `nil`, auto clearing the binding after a
    /// few seconds. Set `message` to `nil` yourself to dismiss early. `extraBottomInset` lifts
    /// the toast above any of the screen's own bottom chrome (e.g. a breadcrumb bar) that a
    /// plain overlay wouldn't otherwise know to clear.
    func dsToast(_ message: Binding<DSToastMessage?>, extraBottomInset: CGFloat = 0) -> some View {
        modifier(DSToastModifier(message: message, extraBottomInset: extraBottomInset))
    }

    func dsToast(
        _ notice: DSToastNotice?,
        onDismiss: @escaping () -> Void,
        extraBottomInset: CGFloat = 0
    ) -> some View {
        dsToast(
            Binding(
                get: { notice.map { DSToastMessage.success($0.text, id: "\($0.text)#\($0.serial)") } },
                set: {
                    if $0 == nil {
                        onDismiss()
                    }
                }
            ),
            extraBottomInset: extraBottomInset
        )
    }

    func dsToast(shown message: DSToastMessage?, extraBottomInset: CGFloat = 0) -> some View {
        dsToast(.constant(message), extraBottomInset: extraBottomInset)
    }
}

#Preview("Warning") {
    @Previewable @State var message: DSToastMessage? = DSToastMessage(
        icon: IconKit.errorFill,
        text: "Unsupported file type"
    )

    Color.backgroundPrimary
        .ignoresSafeArea()
        .dsToast($message)
}

#Preview("Progress") {
    @Previewable @State var message: DSToastMessage? = .progress("Extracting…")

    Color.backgroundPrimary
        .ignoresSafeArea()
        .dsToast($message)
}

#Preview("Success") {
    @Previewable @State var message: DSToastMessage? = .success(SampleName.savedToDocuments)

    Color.backgroundPrimary
        .ignoresSafeArea()
        .dsToast($message)
}

#Preview("Success with action") {
    @Previewable @State var message: DSToastMessage? = .success("Moved 1 item", actionTitle: "Undo") {}

    Color.backgroundPrimary
        .ignoresSafeArea()
        .dsToast($message)
}
