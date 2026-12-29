#if os(iOS)
    import FilesSupport
    import SwiftUI
    import UIKit

    struct PreviewPrint: ViewModifier {
        let source: SystemShareSource
        let fileName: String?
        @State private var model = SystemShareModel()

        private var kind: PreviewPrintKind? {
            source.fileID == nil ? nil : fileName.flatMap(PreviewPrintKind.init(fileName:))
        }

        func body(content: Content) -> some View {
            content
                .focusedSceneValue(\.printPreview, kind == nil ? nil : FocusedMenuAction { model.prepare(source) })
                .onChange(of: model.shareURL?.id) {
                    guard let url = model.shareURL?.url else { return }
                    model.shareURL = nil
                    let printer = UIPrintInteractionController.shared
                    if kind == .text, let text = try? String(contentsOf: url, encoding: .utf8) {
                        printer.printFormatter = UISimpleTextPrintFormatter(text: text)
                    } else {
                        printer.printingItem = url
                    }
                    printer.present(animated: true)
                }
                .systemShareFailureToast(model)
                .onDisappear { model.cancel() }
        }
    }
#endif
