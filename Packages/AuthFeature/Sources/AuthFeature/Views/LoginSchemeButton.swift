#if os(iOS)
    import ComposableArchitecture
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
            case .http: IconKit.warning
            }
        }

        var iconColor: Color {
            switch self {
            case .https: .secondaryText
            case .http: .accentText
            }
        }
    }

    struct LoginSchemeButton: View {
        let store: StoreOf<LoginFormFeature>
        @Binding var isOpen: Bool

        var body: some View {
            Button {
                isOpen.toggle()
            } label: {
                HStack(spacing: .space4) {
                    Text(store.scheme.prefix)
                        .type(.body2(.semibold))
                    IconKit.chevronDown
                        .resizable()
                        .scaledToFit()
                        .bold()
                        .frame(width: .size12, height: .size12)
                        .foregroundStyle(isOpen ? Color.accentText : Color.secondaryText)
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
            .accessibilityValue(store.scheme.prefix)
        }
    }

    struct LoginSchemeMenu: View {
        let store: StoreOf<LoginFormFeature>
        @Binding var isOpen: Bool

        var body: some View {
            VStack(spacing: .space4) {
                ForEach(LoginFormFeature.URLScheme.allCases, id: \.self) { scheme in
                    row(scheme)
                }
            }
            .padding(.space8)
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

        private func row(_ scheme: LoginFormFeature.URLScheme) -> some View {
            let isSelected = scheme == store.scheme
            return Button {
                store.send(.schemeChanged(scheme))
                isOpen = false
            } label: {
                HStack(spacing: .space12) {
                    IconKit.checkmark
                        .bold()
                        .foregroundStyle(Color.accentText)
                        .opacity(isSelected ? 1 : 0)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(scheme.prefix).type(.body1(.semibold))
                        Text(scheme.detail).type(.body3(.regular), style: .secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    scheme.icon
                        .foregroundStyle(scheme.iconColor)
                        .accessibilityHidden(true)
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
            LoginSchemeButton(
                store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
                isOpen: .constant(true)
            )
            LoginSchemeMenu(
                store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
                isOpen: .constant(true)
            )
        }
        .padding(.space24)
    }
#endif
