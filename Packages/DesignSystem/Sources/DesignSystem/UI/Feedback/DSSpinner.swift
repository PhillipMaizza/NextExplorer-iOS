import Localization
import SwiftUI

private enum Constants {
    static let trimEnd: CGFloat = 0.75
    static let trackOpacity: Double = 0.2
    static let rotationDuration: Double = 0.85
    static let fullRotation: Double = 360

    static let smallDiameter: CGFloat = .iconSmall
    static let regularDiameter: CGFloat = .size20
    static let largeDiameter: CGFloat = .iconLarge

    static let smallLineWidth: CGFloat = 2
    static let regularLineWidth: CGFloat = .borderWidthStrong
    static let largeLineWidth: CGFloat = 3.5
}

/// The app's indeterminate activity indicator: a three quarter (270°) circular arc with rounded
/// caps that spins continuously. Replaces the default `ProgressView()` everywhere an indeterminate
/// spinner is shown. Determinate progress (`ProgressView(value:)`) keeps its own bar.
///
/// `color` defaults to `accent`; pass a contrasting color inside filled buttons (white on the
/// primary accent fill, black on inverted). Sizes map to the three `controlSize` footprints used
/// across the app.
public struct DSSpinner: View {
    public enum Size {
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
        #if os(macOS)
            // The Mac uses its own spinner one control size down: AppKit's regular spinner is
            // 32pt, far bigger than the iOS ring it stands in for.
            ProgressView()
                .controlSize(size.macControlSize)
                .accessibilityLabel(accessibilityLabel)
        #else
            ringSpinner
        #endif
    }

    private var ringSpinner: some View {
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
        .onAppear { isAnimating = true }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

extension DSSpinner.Size {
    var diameter: CGFloat {
        switch self {
        case .small: Constants.smallDiameter
        case .regular: Constants.regularDiameter
        case .large: Constants.largeDiameter
        }
    }

    var lineWidth: CGFloat {
        switch self {
        case .small: Constants.smallLineWidth
        case .regular: Constants.regularLineWidth
        case .large: Constants.largeLineWidth
        }
    }

    #if os(macOS)
        var macControlSize: ControlSize {
            switch self {
            case .small: .mini
            case .regular: .small
            case .large: .regular
            }
        }
    #endif
}

#Preview("Sizes") {
    HStack(spacing: .space24) {
        DSSpinner(size: .small)
        DSSpinner(size: .regular)
        DSSpinner(size: .large)
    }
    .padding()
}

#Preview("On accent") {
    ZStack {
        Color.accent
        DSSpinner(color: .white)
    }
    .frame(width: 120, height: 120)
}
