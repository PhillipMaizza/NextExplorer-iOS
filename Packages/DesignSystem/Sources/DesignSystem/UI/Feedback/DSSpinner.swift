import CoreModels
import Localization
import SwiftUI

private enum Constants {
    static let trimEnd: CGFloat = 0.75
    static let trackOpacity: Double = 0.2
    static let rotationDuration: Double = 0.85
    static let fullRotation: Double = 360

    static let tinyLineWidth: CGFloat = 1.5
    static let smallLineWidth: CGFloat = 2
    static let largeLineWidth: CGFloat = 3.5
}

/// The app's indeterminate activity indicator: a three quarter (270°) circular arc with rounded
/// caps that spins continuously. Replaces the default `ProgressView()` everywhere an indeterminate
/// spinner is shown, on the Mac too. Determinate progress (`ProgressView(value:)`) keeps its own bar.
///
/// `color` defaults to `accent`; pass a contrasting color inside filled buttons (white on the
/// primary accent fill, black on inverted). Sizes map to the three `controlSize` footprints used
/// across the app.
public struct DSSpinner: View {
    public enum Size {
        case tiny
        case small
        case regular
        case large
    }

    private let size: Size
    private let color: Color
    private let accessibilityLabel: String

    /// `accessibilityLabel` defaults to the localized "Loading…"; a call site with something more
    /// specific to say passes its own.
    public init(size: Size = .regular, color: Color = .accent, accessibilityLabel: String = L10n.Common.loading) {
        self.size = size
        self.color = color
        self.accessibilityLabel = accessibilityLabel
    }

    @State private var isAnimating = false

    private var diameter: CGFloat {
        size.diameter
    }

    private var lineWidth: CGFloat {
        size.lineWidth
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(Constants.trackOpacity), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: Constants.trimEnd)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                // Scoped to the rotation alone: a value based animation also caught the spinner's
                // first placement in a still sizing window, sliding it in from the top left.
                .animation(DSMotion.loop(duration: Constants.rotationDuration)) {
                    $0.rotationEffect(.degrees(isAnimating ? Constants.fullRotation : 0))
                }
        }
        .frame(width: diameter, height: diameter)
        .onAppear { isAnimating = UITestEnvironment.fixedNow == nil }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

extension DSSpinner.Size {
    var diameter: CGFloat {
        switch self {
        case .tiny: .iconXSmall
        case .small: .iconSmall
        case .regular: .size20
        case .large: .iconLarge
        }
    }

    var lineWidth: CGFloat {
        switch self {
        case .tiny: Constants.tinyLineWidth
        case .small: Constants.smallLineWidth
        case .regular: .borderWidthStrong
        case .large: Constants.largeLineWidth
        }
    }
}

#Preview("Sizes") {
    HStack(spacing: .space24) {
        DSSpinner(size: .tiny)
        DSSpinner(size: .small)
        DSSpinner(size: .regular)
        DSSpinner(size: .large)
    }
    .padding()
}

#Preview("On accent") {
    ZStack {
        Color.accent
        DSSpinner(color: Color.onAccent)
    }
    .frame(width: 120, height: 120)
}
