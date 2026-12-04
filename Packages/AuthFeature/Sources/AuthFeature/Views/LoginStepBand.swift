import ComposableArchitecture
import CoreModels
import DesignSystem
import SwiftUI

struct LoginStepList: View {
    let store: StoreOf<LoginFormFeature>
    var shape: LoginStepShape = .row

    var body: some View {
        let current = LoginStep(page: store.currentPage)
        ForEach(LoginStep.visible(on: store.currentPage), id: \.self) { step in
            LoginStepRow(step: step, state: step.state(current: current), shape: shape)
        }
    }
}

#if os(iOS)
    private enum Constants {
        static let logoSize: CGFloat = .size48
    }

    struct LoginStepBand: View {
        let store: StoreOf<LoginFormFeature>

        var body: some View {
            VStack(alignment: .leading, spacing: .space16) {
                brand
                steps
            }
            .padding(.horizontal, .space32)
            .padding(.top, .space32)
            .padding(.bottom, .space24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var brand: some View {
            VStack(alignment: .leading, spacing: .space16) {
                IconKit.logo
                    .resizable()
                    .frame(width: Constants.logoSize, height: Constants.logoSize)
                    .accessibilityHidden(true)
                Text(AppIdentity.name)
                    .type(.headline2)
                    .foregroundStyle(Color.macChromeText)
                    .accessibilityAddTraits(.isHeader)
            }
        }

        private var steps: some View {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .space4) {
                    LoginStepList(store: store, shape: .pill)
                }
                LoginStepRow(step: LoginStep(page: store.currentPage), state: .current, shape: .pill)
            }
        }
    }

    #Preview("Band, Server") {
        LoginStepBand(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() }
        )
        .background(Color.macChrome)
    }

    #Preview("Band, Code, iPad, dark") {
        LoginStepBand(
            store: Store(initialState: LoginFormFeature.State(
                currentPage: .secondFactor,
                host: "nextexplorer.example.com"
            )) {
                LoginFormFeature()
            }
        )
        .background(Color.macChrome)
        .environment(\.colorScheme, .dark)
    }
#endif
