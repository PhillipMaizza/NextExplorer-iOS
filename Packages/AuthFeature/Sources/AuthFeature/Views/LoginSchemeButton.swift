#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let rowMinHeight: CGFloat = .size56
        static let menuAnchor = UnitPoint.top
        static let openChevronRotation = Angle.degrees(180)
    }

    private extension LoginFormFeature.URLScheme {
        var prefix: String {
            "\(rawValue)://"
        }

        var detail: String {
            switch self {
            case .https: L10n.Login.schemeHttpsDetail
            case .http: L10n.Login.schemeHttpDetail
            }
        }

        var icon: Image {
            switch self {
            case .https: IconKit.lock
            case .http: IconKit.lockOpen
            }
        }
    }

    struct LoginSchemeButton: View {
        let scheme: LoginFormFeature.URLScheme
        @Binding var isOpen: Bool

        var body: some View {
            Button {
                isOpen.toggle()
            } label: {
                HStack(spacing: .space4) {
                    Text(scheme.prefix)
                        .type(.body2(.semibold))
                    IconKit.chevronDown
                        .resizable()
                        .scaledToFit()
                        .bold()
                        .frame(width: .size12, height: .size12)
                        .foregroundStyle(isOpen ? Color.accentText : Color.secondaryDS)
                        .rotationEffect(isOpen ? Constants.openChevronRotation : .zero)
                    Rectangle()
                        .fill(Color.regularLine)
                        .frame(width: .borderWidthHairline, height: .size24)
                        .padding(.leading, .space8)
                }
                .foregroundStyle(Color.primaryDS)
                .animation(DSMotion.quickFade, value: isOpen)
                .frame(minHeight: .size44)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Login.schemeAccessibility)
            .accessibilityValue(scheme.prefix)
        }
    }

    struct LoginSchemeMenu: View {
        @Binding var scheme: LoginFormFeature.URLScheme
        @Binding var isOpen: Bool

        var body: some View {
            LoginSchemeOptions(scheme: $scheme, isOpen: $isOpen)
                .background(
                    RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                        .fill(Color.regularCard)
                        .elevation(.level16)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                        .strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
                )
                .transition(.scale(scale: .zero, anchor: Constants.menuAnchor).combined(with: .opacity))
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
        }
    }

    struct LoginSchemeOptions: View {
        @Binding var scheme: LoginFormFeature.URLScheme
        @Binding var isOpen: Bool
        @Environment(\.screen) private var screen

        var body: some View {
            VStack(spacing: .space4) {
                ForEach(LoginFormFeature.URLScheme.allCases, id: \.self) { option in
                    row(option)
                }
            }
            .padding(.space8)
        }

        private func icon(of scheme: LoginFormFeature.URLScheme) -> some View {
            scheme.icon
                .foregroundStyle(Color.secondaryDS)
                .frame(width: .size16)
                .accessibilityHidden(true)
        }

        private func checkmark(isShown: Bool) -> some View {
            IconKit.checkmark
                .bold()
                .foregroundStyle(Color.accentText)
                .opacity(isShown ? 1 : 0)
                .accessibilityHidden(true)
        }

        private func row(_ option: LoginFormFeature.URLScheme) -> some View {
            let isSelected = option == scheme
            return Button {
                scheme = option
                isOpen = false
            } label: {
                HStack(spacing: .space12) {
                    if screen.usesPadDesign {
                        checkmark(isShown: isSelected)
                    } else {
                        icon(of: option)
                    }
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(option.prefix).type(.body1(.semibold))
                        Text(option.detail).type(.body3(.regular), style: .secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if screen.usesPadDesign {
                        icon(of: option)
                    } else {
                        checkmark(isShown: isSelected)
                    }
                }
                .foregroundStyle(Color.primaryDS)
                .padding(.horizontal, .space12)
                .frame(minHeight: Constants.rowMinHeight)
                .background(
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(isSelected ? Color.regularRow : .clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        }
    }

    #Preview("Scheme") {
        VStack(alignment: .leading, spacing: .space8) {
            LoginSchemeButton(scheme: .https, isOpen: .constant(true))
            LoginSchemeMenu(scheme: .constant(.https), isOpen: .constant(true))
        }
        .padding(.space24)
    }
#endif
