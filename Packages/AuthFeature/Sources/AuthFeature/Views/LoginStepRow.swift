import DesignSystem
import SwiftUI

private enum Constants {
    #if os(macOS)
        static let rowHeight: CGFloat = .size40
    #else
        static let rowHeight: CGFloat = .size44
    #endif
    static let stepBadgeSize: CGFloat = .size24
    static let checkSize: CGFloat = .iconXSmall
}

struct LoginStepRow<Mark: View>: View {
    let title: String
    let state: LoginStepState
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        HStack(spacing: .space12) {
            ZStack {
                Circle().fill(state.badgeFill)
                mark()
            }
            .frame(width: Constants.stepBadgeSize, height: Constants.stepBadgeSize)
            Text(title)
                .type(.body2(state.titleTrait))
                .foregroundStyle(state.titleColor)
                .lineLimit(1)
            Spacer(minLength: .zero)
        }
        .padding(.horizontal, .space12)
        .frame(minHeight: Constants.rowHeight)
        .background {
            if state.isSelected {
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .fill(Color.macSelection)
                    .elevation(.level1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(state.accessibilityTraits)
    }
}

extension LoginStepRow where Mark == LoginStepMark {
    init(step: LoginStep, state: LoginStepState) {
        self.init(title: step.title, state: state) { LoginStepMark(step: step, state: state) }
    }
}

struct LoginStepMark: View {
    let step: LoginStep
    let state: LoginStepState

    var body: some View {
        switch state {
        case .done:
            IconKit.checkmark
                .resizable()
                .scaledToFit()
                .bold()
                .frame(width: Constants.checkSize, height: Constants.checkSize)
                .foregroundStyle(Color.accentText)
        case .current, .upcoming:
            Text(step.rawValue.formatted())
                .type(.caption(.bold))
                .foregroundStyle(state.numberColor)
        }
    }
}

#Preview("Steps") {
    VStack(alignment: .leading, spacing: .space4) {
        LoginStepRow(step: .server, state: .done)
        LoginStepRow(step: .logIn, state: .current)
        LoginStepRow(step: .code, state: .upcoming)
    }
    .padding(.space24)
    .background(Color.macChrome)
}
