#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    struct LoginServerAddressField<HostField: View>: View {
        @Binding var scheme: LoginFormFeature.URLScheme
        let showInfo: () -> Void
        @Binding var isSchemeMenuOpen: Bool
        let isFocused: Bool
        let isInvalid: Bool
        let shakeTrigger: CGFloat
        @ViewBuilder let hostField: () -> HostField
        @State private var fieldHeight: CGFloat = 0
        @Environment(\.screen) private var screen

        private var isPopoverOpen: Binding<Bool> {
            screen.usesPadDesign ? $isSchemeMenuOpen : .constant(false)
        }

        var body: some View {
            VStack(alignment: .leading, spacing: .space8) {
                fieldLabel
                DSFieldContainer(
                    label: L10n.Login.serverAddressLabel,
                    shakeTrigger: shakeTrigger,
                    isInvalid: isInvalid,
                    isFocused: isFocused
                ) {
                    HStack(spacing: .space8) {
                        LoginSchemeButton(scheme: scheme, isOpen: $isSchemeMenuOpen)
                        hostField()
                            .textFieldStyle(.plain)
                    }
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { fieldHeight = $0 }
                .dsPopover(isPresented: isPopoverOpen, attachmentAnchor: .point(.leading)) {
                    LoginSchemeOptions(scheme: $scheme, isOpen: $isSchemeMenuOpen)
                        .frame(width: .dialogWidthSmall)
                }
                .overlay(alignment: .topLeading) {
                    if isSchemeMenuOpen, !screen.usesPadDesign {
                        LoginSchemeMenu(scheme: $scheme, isOpen: $isSchemeMenuOpen)
                            .offset(y: fieldHeight + .space4)
                    }
                }
            }
            .zIndex(1)
            .animation(DSMotion.pop, value: isSchemeMenuOpen)
            .onChange(of: isFocused) { _, focused in
                if focused {
                    isSchemeMenuOpen = false
                }
            }
        }

        private var fieldLabel: some View {
            Button(action: showInfo) {
                HStack(spacing: .space4) {
                    DSFieldLabel(L10n.Login.serverAddressLabel)
                    IconKit.help
                        .iconFrame(.size12)
                        .foregroundStyle(Color.secondaryDS)
                }
                .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Login.serverInfoTitle)
            .accessibilityHint(L10n.Login.serverInfoAccessibility)
        }
    }

    extension View {
        func closesSchemeMenuOnTap(_ isOpen: Binding<Bool>) -> some View {
            background {
                if isOpen.wrappedValue {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { isOpen.wrappedValue = false }
                }
            }
        }
    }

    #Preview("Address field") {
        @Previewable @State var isOpen = false
        LoginServerAddressField(
            scheme: .constant(.https),
            showInfo: {},
            isSchemeMenuOpen: $isOpen,
            isFocused: true,
            isInvalid: false,
            shakeTrigger: 0
        ) {
            Text(verbatim: "other.example.com")
        }
        .padding(.space24)
        .frame(width: LoginDialogMetrics.width)
        .background(Color.regularCard)
    }
#endif
