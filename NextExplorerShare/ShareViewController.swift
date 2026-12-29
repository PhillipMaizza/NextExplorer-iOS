import ComposableArchitecture
import DesignSystem
import Foundation
import ShareExtensionFeature
import SwiftUI

#if os(iOS)
    import UIKit

    typealias PlatformViewController = UIViewController
    typealias PlatformHostingController = UIHostingController
#else
    import AppKit

    typealias PlatformViewController = NSViewController
    typealias PlatformHostingController = NSHostingController
#endif

#if os(macOS)
    private enum Metrics {
        /// The size before the form has measured itself (a zero size showed nothing at all). The
        /// form then reports its own height, which the sheet follows.
        static let initialSize = NSSize(width: 460, height: 320)
    }
#endif

/// The Share Extension's entry point: reads what the other app shared, then hosts
/// `ShareUploadView`, which hands the files to the background uploader.
final class ShareViewController: PlatformViewController {
    private var store: StoreOf<ShareUploadFeature>?
    private var sizeObservation: NSKeyValueObservation?

    #if os(macOS)
        override func loadView() {
            view = NSView(frame: NSRect(origin: .zero, size: Metrics.initialSize))
            preferredContentSize = Metrics.initialSize
        }
    #endif

    private var shouldFollowContentHeight: Bool {
        #if os(macOS)
            true
        #else
            traitCollection.userInterfaceIdiom != .phone
        #endif
    }

    private static func sheetSize(for content: CGSize) -> CGSize {
        #if os(macOS)
            content
        #else
            CGSize(width: .dialogWidthLarge, height: content.height)
        #endif
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        DesignSystemFonts.registerAll()
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        let store = Store(initialState: ShareUploadFeature.State()) {
            ShareUploadFeature()
                .onClose { [weak self] completed in self?.close(completed: completed) }
        } withDependencies: {
            ShareExtensionDependencies.configure(&$0)
            $0.sharedItems = .live(providers: providers)
        }
        self.store = store
        let host = PlatformHostingController(rootView: ShareUploadView(store: store))
        if shouldFollowContentHeight {
            host.sizingOptions = [.preferredContentSize]
            sizeObservation = host.observe(\.preferredContentSize, options: [.new]) { [weak self] _, change in
                guard let controller = self, let size = change.newValue, size.width > 0, size.height > 0 else { return }
                Task { @MainActor in controller.preferredContentSize = Self.sheetSize(for: size) }
            }
        }
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    #if os(iOS)
        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            store?.send(.viewDisappeared)
        }
    #else
        override func viewDidDisappear() {
            super.viewDidDisappear()
            store?.send(.viewDisappeared)
        }
    #endif

    private lazy var closer = ExtensionCloser(
        complete: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) },
        cancel: { [weak self] in self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled)) }
    )

    private func close(completed: Bool) {
        closer.close(completed: completed)
    }
}

private extension Reducer where State == ShareUploadFeature.State, Action == ShareUploadFeature.Action {
    func onClose(_ perform: @escaping @MainActor (Bool) -> Void) -> some ReducerOf<ShareUploadFeature> {
        CombineReducers {
            self
            Reduce { _, action in
                guard case let .delegate(.close(completed)) = action else { return .none }
                return .run { @MainActor _ in perform(completed) }
            }
        }
    }
}
