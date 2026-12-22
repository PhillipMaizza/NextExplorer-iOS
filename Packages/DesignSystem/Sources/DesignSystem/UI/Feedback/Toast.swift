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
    private(set) var visibleMessage: DSToastMessage?
    private(set) var topOwner: UUID?
    private(set) var visibleOwner: UUID?
    private(set) var visiblePlacement = DSToastPlacement.screen
    private(set) var visibleInset: CGFloat = 0
    private(set) var host = Host.absent
    var panelHeight: CGFloat = 0
    private(set) var touch = Touch.free
    @ObservationIgnored private var requests: [Request] = []
    @ObservationIgnored private var appeared: [UUID] = []
    @ObservationIgnored private(set) var swapTask: Task<Void, Never>?
    @ObservationIgnored private var dismissTask: Task<Void, Never>?

    enum Host {
        case absent, mounted
    }

    enum Touch {
        case free, held
    }

    struct Request {
        let owner: UUID
        let message: DSToastMessage
        let placement: DSToastPlacement
        let inset: CGFloat
        let dismiss: () -> Void
    }

    func set(
        _ message: DSToastMessage?,
        owner: UUID,
        placement: DSToastPlacement = .screen,
        inset: CGFloat = 0,
        dismiss: @escaping () -> Void = {}
    ) {
        requests.removeAll { $0.owner == owner }
        if let message {
            requests.append(Request(
                owner: owner,
                message: message,
                placement: placement,
                inset: inset,
                dismiss: dismiss
            ))
        }
        let target = requests.last?.message
        guard target?.id != visibleID else {
            visibleMessage = target
            visibleInset = requests.last?.inset ?? 0
            return
        }
        swapTask?.cancel()
        guard visibleID != nil else {
            show(target)
            return
        }
        show(nil)
        guard target != nil else { return }
        swapTask = Task { [weak self] in
            try? await DSMotion.waitForStep(.seconds(DSMotion.toastDuration))
            guard !Task.isCancelled, let self else { return }
            show(requests.last?.message)
        }
    }

    func dismissVisible() {
        guard let request = requests.last else { return }
        request.dismiss()
        set(nil, owner: request.owner)
    }

    func hostAppeared() {
        host = .mounted
    }

    func hostDisappeared() {
        host = .absent
    }

    var isDrawnByHost: Bool {
        host == .mounted && visiblePlacement == .host
    }

    var isHeld: Bool {
        touch == .held
    }

    func hold(_ isHeld: Bool) {
        touch = isHeld ? .held : .free
        restartDismissTimer()
    }

    func didAppear(_ owner: UUID) {
        appeared.removeAll { $0 == owner }
        appeared.append(owner)
        topOwner = appeared.last
    }

    func didDisappear(_ owner: UUID) {
        appeared.removeAll { $0 == owner }
        topOwner = appeared.last
    }

    func forget(_ owner: UUID) {
        didDisappear(owner)
        set(nil, owner: owner)
    }

    private func show(_ message: DSToastMessage?) {
        visibleID = message?.id
        visibleMessage = message
        let request = message.flatMap { shown in requests.last { $0.message.id == shown.id } }
        visibleOwner = request?.owner
        visiblePlacement = request?.placement ?? .screen
        visibleInset = request?.inset ?? 0
        touch = .free
        restartDismissTimer()
    }

    private func restartDismissTimer() {
        dismissTask?.cancel()
        dismissTask = nil
        guard let message = visibleMessage, let delay = message.dismissDelay, !isHeld,
              !(UITestEnvironment.isActive && message.action != nil) else { return }
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            dismissVisible()
        }
    }
}

private final class DSToastOwner {
    let id = UUID()

    deinit {
        let id = id
        Task { @MainActor in DSToastPresenter.shared.forget(id) }
    }
}

/// Where a toast is drawn. `screen`: by the screen that raised it. `host`: once, by the `dsToastHost` above
/// the navigation stacks, so it keeps its place while folders are pushed and popped.
public enum DSToastPlacement: Sendable {
    case screen
    case host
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
    var placement = DSToastPlacement.screen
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
                    DSToastOverlay(message: $message, extraBottomInset: extraBottomInset, placement: placement)
                }
            }
        #endif
    }
}

private struct DSToastOverlay: View {
    @Binding var message: DSToastMessage?
    let extraBottomInset: CGFloat
    let placement: DSToastPlacement

    @State private var owner = DSToastOwner()
    private let presenter = DSToastPresenter.shared

    private var isTop: Bool {
        presenter.topOwner == owner.id
    }

    private var isDrawingHere: Bool {
        isTop && !presenter.isDrawnByHost
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Keeps the overlay alive (and its lifecycle hooks firing) while nothing shows.
            Color.clear
                .allowsHitTesting(false)
            if isDrawingHere, let message = presenter.visibleMessage {
                DSToastCardView(message: message, extraBottomInset: extraBottomInset)
            }
        }
        .animation(DSMotion.toast, value: presenter.visibleID)
        .onAppear {
            presenter.didAppear(owner.id)
            register(message)
        }
        .onChange(of: message) { _, newValue in register(newValue) }
        .onChange(of: extraBottomInset) { register(message) }
        .onDisappear { presenter.didDisappear(owner.id) }
        .task(id: presenter.visibleID) {
            guard isDrawingHere, let message = presenter.visibleMessage else { return }
            AccessibilityNotification.Announcement(message.text).post()
        }
        .hapticFeedback(.error, trigger: presenter.visibleID) { _, newValue in
            newValue != nil && isDrawingHere && presenter.visibleMessage?.isPersistent == false
                && presenter.visibleMessage?.isSuccess == false
        }
        .hapticFeedback(.success, trigger: presenter.visibleID) { _, newValue in
            newValue != nil && isDrawingHere && presenter.visibleMessage?.isSuccess == true
        }
    }

    private func register(_ message: DSToastMessage?) {
        presenter.set(
            message,
            owner: owner.id,
            placement: placement,
            inset: extraBottomInset,
            dismiss: { self.message = nil }
        )
    }
}

/// Draws the toasts that asked for the host, above the navigation stacks and everything they push: a card
/// stays where it is while folders slide in and out, and only the card itself takes touches.
private struct DSToastHostOverlay: View {
    let clearance: CGFloat
    private let presenter = DSToastPresenter.shared

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .allowsHitTesting(false)
            if presenter.isDrawnByHost, let message = presenter.visibleMessage {
                DSToastCardView(
                    message: message,
                    extraBottomInset: max(clearance, presenter.panelHeight) + presenter.visibleInset
                )
            }
        }
        .animation(DSMotion.toast, value: presenter.visibleID)
        .onAppear { presenter.hostAppeared() }
        .onDisappear { presenter.hostDisappeared() }
        .task(id: presenter.visibleID) {
            guard presenter.isDrawnByHost, let message = presenter.visibleMessage else { return }
            AccessibilityNotification.Announcement(message.text).post()
        }
        .hapticFeedback(.error, trigger: presenter.visibleID) { _, newValue in
            newValue != nil && presenter.isDrawnByHost && presenter.visibleMessage?.isPersistent == false
                && presenter.visibleMessage?.isSuccess == false
        }
        .hapticFeedback(.success, trigger: presenter.visibleID) { _, newValue in
            newValue != nil && presenter.isDrawnByHost && presenter.visibleMessage?.isSuccess == true
        }
    }
}

private struct DSToastCardView: View {
    let message: DSToastMessage
    let extraBottomInset: CGFloat
    private let presenter = DSToastPresenter.shared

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
        .padding(.bottom, .space16 + extraBottomInset)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityElement(children: message.action == nil ? .combine : .contain)
        .accessibilityAddTraits(message.action == nil ? .isStaticText : [])
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in presenter.hold(true) }
                .onEnded { _ in presenter.hold(false) }
        )
    }
}

public extension View {
    /// Shows `message` as a bottom toast while not `nil`, auto clearing the binding after a
    /// few seconds. Set `message` to `nil` yourself to dismiss early. `extraBottomInset` lifts
    /// the toast above any of the screen's own bottom chrome (e.g. a breadcrumb bar) that a
    /// plain overlay wouldn't otherwise know to clear.
    func dsToast(
        _ message: Binding<DSToastMessage?>,
        extraBottomInset: CGFloat = 0,
        placement: DSToastPlacement = .screen
    ) -> some View {
        modifier(DSToastModifier(message: message, extraBottomInset: extraBottomInset, placement: placement))
    }

    /// Draws the toasts raised with `placement: .host`. Apply it once, above the navigation stacks;
    /// `clearance` lifts the card above chrome that sits over them, such as the tab bar.
    func dsToastHost(clearance: CGFloat = 0) -> some View {
        overlay(alignment: .bottom) { DSToastHostOverlay(clearance: clearance) }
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
    @Previewable @State var message: DSToastMessage? = .notice(
        "You're signed out",
        reason: "Add the account again to open its files.",
        style: .warning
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
