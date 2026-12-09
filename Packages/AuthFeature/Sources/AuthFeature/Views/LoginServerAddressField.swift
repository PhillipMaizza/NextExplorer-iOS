import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

enum LoginSchemeMenuPlacement {
    case belowField
    case popover
}

struct LoginServerAddressField<HostField: View>: View {
    let store: StoreOf<LoginFormFeature>
    var menuPlacement = LoginSchemeMenuPlacement.belowField
    @Binding var isSchemeMenuOpen: Bool
    let isFocused: Bool
    let isInvalid: Bool
    let shakeTrigger: CGFloat
    @ViewBuilder let hostField: () -> HostField
    @State private var fieldHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(L10n.Login.serverAddressLabel, uppercased: false)
                .accessibilityHidden(true)
            DSFieldContainer(
                label: L10n.Login.serverAddressLabel,
                shakeTrigger: shakeTrigger,
                isInvalid: isInvalid,
                isFocused: isFocused
            ) {
                HStack(spacing: .space8) {
                    schemeControl
                    hostField()
                        .textFieldStyle(.plain)
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { fieldHeight = $0 }
            #if os(iOS)
                .overlay(alignment: .topLeading) {
                    if isSchemeMenuOpen, menuPlacement == .belowField {
                        LoginSchemeMenu(store: store, isOpen: $isSchemeMenuOpen)
                            .offset(y: fieldHeight + .space4)
                    }
                }
            #endif
        }
        .zIndex(1)
        .animation(DSMotion.pop, value: isSchemeMenuOpen)
        .onChange(of: isFocused) { _, focused in
            if focused {
                isSchemeMenuOpen = false
            }
        }
    }

    private var popoverBinding: Binding<Bool> {
        Binding(
            get: { menuPlacement == .popover && isSchemeMenuOpen },
            set: { isSchemeMenuOpen = $0 }
        )
    }

    private var schemeControl: some View {
        #if os(iOS)
            LoginSchemeButton(store: store, isOpen: $isSchemeMenuOpen)
                .dsPopover(isPresented: popoverBinding, arrowEdge: .top) {
                    LoginSchemeMenu(store: store, isOpen: $isSchemeMenuOpen)
                        .frame(width: LoginDialogMetrics.schemeMenuWidth)
                }
        #else
            Picker(selection: Binding(get: { store.scheme }, set: { store.send(.schemeChanged($0)) })) {
                ForEach(LoginFormFeature.URLScheme.allCases, id: \.self) { scheme in
                    Text(scheme.displayName).tag(scheme)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        #endif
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
        store: Store(initialState: LoginFormFeature.State(host: "other.example.com")) { LoginFormFeature() },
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
