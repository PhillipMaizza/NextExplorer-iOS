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
}

struct LoginStepRow<Mark: View>: View {
    let title: String
    let state: LoginStepState
    var shape: LoginStepShape = .row
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        HStack(spacing: .space12) {
            ZStack {
                Circle().fill(state == .current ? Color.accent : Color.macChromeButton)
                mark()
            }
            .frame(width: Constants.stepBadgeSize, height: Constants.stepBadgeSize)
            Text(title)
                .type(.body2(state == .current ? .semibold : .regular))
                .foregroundStyle(state == .upcoming ? Color.macChromeSecondary : Color.macChromeText)
                .lineLimit(1)
            if shape == .row {
                Spacer(minLength: .zero)
            }
        }
        .padding(.leading, shape == .row ? .space12 : .space4)
        .padding(.trailing, .space12)
        .frame(minHeight: shape == .row ? Constants.rowHeight : Constants.pillHeight)
        .background {
            if state == .current {
                selection
                    .fill(Color.macSelection)
                    .elevation(.level1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(state == .current ? .isSelected : [])
    }

    private var selection: AnyShape {
        switch shape {
        case .row: AnyShape(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
        case .pill: AnyShape(Capsule())
        }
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
                .foregroundStyle(state == .current ? Color.onAccent : Color.macChromeSecondary)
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
