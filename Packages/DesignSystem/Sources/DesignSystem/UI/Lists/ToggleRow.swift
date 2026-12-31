import CoreModels
import SwiftUI

/// A labeled `Toggle` with a leading icon, the shape every settings style switch row in
/// the app shares (dark mode, show hidden files, show thumbnails, ...). `subtitle` adds a
/// secondary explanatory line under the title, for options whose effect isn't obvious from
/// the title alone.
public struct DSToggleRow: View {
    private let title: String
    private let subtitle: String?
    private let icon: Image?
    @Binding private var isOn: Bool
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.redactionReasons) private var redactionReasons

    public init(
        title: String,
        subtitle: String? = nil,
        icon: Image? = nil,
        isOn: Binding<Bool>
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        _isOn = isOn
    }

    @ViewBuilder
    private var glyph: some View {
        if let icon {
            icon
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .regularSquare(.size20)
                .glowsWhenRedacted()
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(title).type(.body2(.regular), style: .primaryOnSurface)
            if let subtitle {
                Text(subtitle).type(.body3(.regular), style: .secondary)
            }
        }
    }

    @ViewBuilder
    private var label: some View {
        if icon == nil {
            texts
        } else if subtitle == nil || !isRegularLayout {
            Label { texts } icon: { glyph }
        } else {
            HStack(alignment: .top, spacing: .space12) {
                glyph
                texts
            }
        }
    }

    public var body: some View {
        if redactionReasons.contains(.placeholder) {
            HStack {
                label.frame(maxWidth: .infinity, alignment: .leading)
                Toggle(title, isOn: $isOn)
                    .labelsHidden()
                    .capsuleWhenRedacted()
            }
        } else {
            toggle
        }
    }

    private var toggle: some View {
        Toggle(isOn: $isOn) {
            label
            #if os(iOS)
                .rowLabels()
            #elseif os(macOS)
                // Stretch the label so the switch sits at the trailing edge, as on iOS, and let a
                // click anywhere on it flip the switch: a Mac switch otherwise only takes clicks on
                // itself.
                .fullRowHitArea()
                .onTapGesture { isOn.toggle() }
            #endif
        }
        #if os(macOS)
        .toggleStyle(.switch)
        // The tappable label above is its own element on the Mac, which left the switch
        // itself without a name for VoiceOver.
        .accessibilityLabel(title)
        #endif
        .tint(Color.accent)
    }
}

#Preview {
    VStack(spacing: .space16) {
        DSToggleRow(title: "Dark Mode", icon: IconKit.darkMode, isOn: .constant(true))
        DSToggleRow(title: SampleName.showHiddenFiles, icon: IconKit.eye, isOn: .constant(false))
        DSToggleRow(title: "Show Thumbnails", icon: IconKit.photo, isOn: .constant(true))
        DSToggleRow(
            title: "Remove Archives After Download",
            subtitle: "Deletes the .zip created to download a folder from the server once it's saved.",
            icon: IconKit.delete,
            isOn: .constant(false)
        )
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
}
