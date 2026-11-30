#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularPickerCard: View {
        let store: StoreOf<DestinationPickerFeature>
        let title: String
        let confirmTitle: String
        @Environment(\.layoutSize) private var layoutSize

        private var size: CGSize {
            let margin = 2 * PickerMetrics.screenMargin
            let window = ActiveWindowScene.bounds?.size ?? layoutSize
            let target = window.width > window.height
                ? PickerMetrics.landscapeHeight
                : PickerMetrics.portraitHeight
            return CGSize(
                width: min(PickerMetrics.width, layoutSize.width - margin),
                height: max(min(target, layoutSize.height - margin), PickerMetrics.minimumHeight)
            )
        }

        var body: some View {
            DestinationPickerSheet(store: store, title: title, confirmTitle: confirmTitle)
                .ignoresSafeArea(.keyboard)
                .frame(width: size.width, height: size.height)
                .macPalette()
                .macSheetSurface()
                .presentationSizing(CardSizing(size: size))
        }
    }

    private struct CardSizing: PresentationSizing {
        let size: CGSize

        func proposedSize(for _: PresentationSizingRoot, context _: PresentationSizingContext) -> ProposedViewSize {
            ProposedViewSize(size)
        }
    }

    #Preview("iPad portrait") {
        cardPreview(layoutSize: CGSize(width: 1032, height: 1376))
    }

    #Preview("iPad landscape, keyboard up") {
        cardPreview(layoutSize: CGSize(width: 1376, height: 502))
    }

    @MainActor
    private func cardPreview(layoutSize: CGSize) -> some View {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                RegularPickerCard(
                    store: previewStore(DestinationPickerFeature.State(
                        serverURL: previewServer,
                        uploadStartingAt: "Documents"
                    )),
                    title: L10n.Uploads.destinationTitle,
                    confirmTitle: L10n.Uploads.destinationConfirm
                )
            }
            .environment(\.layoutSize, layoutSize)
    }
#endif
