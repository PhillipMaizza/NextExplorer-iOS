import CoreModels
import DesignSystem
import SwiftUI

struct LoginStepList: View {
    let currentPage: LoginFormFeature.Page
    let onStepSelected: (LoginFormFeature.Page) -> Void

    var body: some View {
        let current = LoginStep(page: currentPage)
        ForEach(LoginStep.visible(on: currentPage), id: \.self) { step in
            Button { onStepSelected(step.page) } label: {
                LoginStepRow(step: step, state: step.state(current: current))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

#if os(iOS)
    private enum Constants {
        static let badgeSize: CGFloat = .size32
        static let titleMinimumScale: CGFloat = 0.8
    }

    struct LoginStepRail: View {
        let currentPage: LoginFormFeature.Page
        let isDiagnosticsOffered: Bool
        let onServerInfoTapped: () -> Void
        let onDiagnosticsTapped: () -> Void

        var body: some View {
            TouchRail {
                steps
                    .padding(.top, .space32)
                    .padding(.horizontal, .space8)
                Spacer(minLength: .space24)
                MacLoginFooterLinks(
                    isDiagnosticsOffered: isDiagnosticsOffered,
                    onServerInfoTapped: onServerInfoTapped,
                    onDiagnosticsTapped: onDiagnosticsTapped
                )
                .environment(\.loginFooterStyle, .icons)
            }
        }

        private var steps: some View {
            let current = LoginStep(page: currentPage)
            return VStack(spacing: .space12) {
                ForEach(LoginStep.visible(on: currentPage), id: \.self) { step in
                    LoginStepTile(step: step, state: step.state(current: current))
                }
            }
        }
    }

    private struct LoginStepTile: View {
        let step: LoginStep
        let state: LoginStepState

        var body: some View {
            VStack(spacing: .space8) {
                ZStack {
                    Circle().fill(state.badgeFill)
                    LoginStepMark(step: step, state: state)
                }
                .frame(width: Constants.badgeSize, height: Constants.badgeSize)
                Text(step.title)
                    .type(.caption(state.titleTrait))
                    .foregroundStyle(state.titleColor)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(Constants.titleMinimumScale)
            }
            .padding(.vertical, .space12)
            .padding(.horizontal, .space4)
            .frame(maxWidth: .infinity)
            .background {
                if state.isSelected {
                    RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                        .fill(Color.regularSelection)
                        .elevation(.level1)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(state.accessibilityTraits)
        }
    }

    #Preview("Rail, Log In") {
        LoginStepRail(
            currentPage: .credentials,
            isDiagnosticsOffered: false,
            onServerInfoTapped: {},
            onDiagnosticsTapped: {}
        )
        .frame(height: 900)
        .background(Color.regularChrome)
    }

    #Preview("Rail, Code, dark") {
        LoginStepRail(
            currentPage: .secondFactor,
            isDiagnosticsOffered: true,
            onServerInfoTapped: {},
            onDiagnosticsTapped: {}
        )
        .frame(height: 900)
        .background(Color.regularChrome)
        .environment(\.colorScheme, .dark)
    }
#endif
