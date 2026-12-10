#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularPickerCard: View {
        let store: StoreOf<DestinationPickerFeature>
        let title: String
        let confirmTitle: String

        var body: some View {
            DestinationPickerSheet(store: store, title: title, confirmTitle: confirmTitle)
                .pickerCard()
        }
    }

    public extension View {
        func pickerCard() -> some View {
            modifier(PickerCard())
        }
    }

    private struct PickerCard: ViewModifier {
        @Environment(\.layoutSize) private var layoutSize

        private var size: CGSize {
            let margin = 2 * PickerMetrics.screenMargin
            let window = ActiveWindowScene.bounds?.size ?? layoutSize
            let isLandscape = window.width > window.height
            let target = isLandscape ? PickerMetrics.landscapeHeight : PickerMetrics.portraitHeight
            let width = isLandscape ? PickerMetrics.landscapeWidth : PickerMetrics.width
            return CGSize(
                width: min(width, layoutSize.width - margin),
                height: max(min(target, layoutSize.height - margin), PickerMetrics.minimumHeight)
            )
        }

        func body(content: Content) -> some View {
            content
                .ignoresSafeArea(.keyboard)
                .frame(maxWidth: size.width, maxHeight: size.height)
                .regularPalette()
                .regularSheetSurface()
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
                        uploadStartingAt: SampleName.documents
                    )),
                    title: L10n.Uploads.destinationTitle,
                    confirmTitle: L10n.Uploads.destinationConfirm
                )
            }
            .environment(\.layoutSize, layoutSize)
    }
#endif
