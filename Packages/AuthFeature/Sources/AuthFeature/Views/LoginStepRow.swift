import DesignSystem
import SwiftUI

private enum Constants {
    #if os(macOS)
        static let rowHeight: CGFloat = .size40
    #else
        static let rowHeight: CGFloat = .size44
    #endif
    static let pillHeight: CGFloat = .size36
    static let stepBadgeSize: CGFloat = .size24
    static let checkSize: CGFloat = .iconXSmall
}

enum LoginStepShape {
    case row
    case pill

    var leadingPadding: CGFloat {
        switch self {
        case .row: .space12
        case .pill: .space4
        }
    }

    var minHeight: CGFloat {
        switch self {
        case .row: Constants.rowHeight
        case .pill: Constants.pillHeight
        }
    }

    var shouldFillWidth: Bool {
        self == .row
    }

    var selection: AnyShape {
        switch self {
        case .row: AnyShape(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
        case .pill: AnyShape(Capsule())
        }
    }
}

struct LoginStepRow<Mark: View>: View {
    let title: String
    let state: LoginStepState
    var shape: LoginStepShape = .row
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
            if shape.shouldFillWidth {
                Spacer(minLength: .zero)
            }
        }
        .padding(.leading, shape.leadingPadding)
        .padding(.trailing, .space12)
        .frame(minHeight: shape.minHeight)
        .background {
            if state.isSelected {
                shape.selection
                    .fill(Color.macSelection)
                    .elevation(.level1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(state.accessibilityTraits)
    }
}

extension LoginStepRow where Mark == LoginStepMark {
    init(step: LoginStep, state: LoginStepState, shape: LoginStepShape = .row) {
        self.init(title: step.title, state: state, shape: shape) { LoginStepMark(step: step, state: state) }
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

#Preview("Pills") {
    HStack(spacing: .space4) {
        LoginStepRow(step: .server, state: .done, shape: .pill)
        LoginStepRow(step: .logIn, state: .current, shape: .pill)
        LoginStepRow(step: .code, state: .upcoming, shape: .pill)
    }
    .padding(.space24)
    .background(Color.macChrome)
}
