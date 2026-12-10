import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let glyphSize: CGFloat = .iconSmall
}

enum LoginButtonGlyph: CaseIterable {
    case idle
    case busy
    case success
    case failure
}

extension LoginFormFeature.SubmitPhase {
    var glyph: LoginButtonGlyph {
        switch self {
        case .idle: .idle
        case .submitting: .busy
        case .success, .codeRequired: .success
        case .failure: .failure
        }
    }
}

extension LoginFormFeature.ConnectionPhase {
    var glyph: LoginButtonGlyph {
        switch self {
        case .idle: .idle
        case .testing: .busy
        case .success: .success
        case .failure: .failure
        }
    }
}

struct LoginPhaseGlyph: View {
    let glyph: LoginButtonGlyph
    let idleTitle: String
    let successColor: Color

    var body: some View {
        ZStack {
            switch glyph {
            case .idle:
                Text(idleTitle)
                    .type(.label3)
                    .foregroundStyle(Color.onAccent)
            case .busy:
                DSSpinner(color: .onAccent)
            case .success:
                mark(IconKit.checkmark, color: successColor)
            case .failure:
                mark(IconKit.close, color: .white)
            }
        }
    }

    private func mark(_ icon: Image, color: Color) -> some View {
        icon
            .resizable()
            .frame(width: Constants.glyphSize, height: Constants.glyphSize)
            .foregroundStyle(color)
            .bold()
    }
}

#Preview("Every glyph") {
    HStack(spacing: .space12) {
        ForEach(LoginButtonGlyph.allCases, id: \.self) { glyph in
            LoginPhaseGlyph(
                glyph: glyph,
                idleTitle: L10n.Login.codeSubmit,
                successColor: .onAccent
            )
            .padding(.space12)
            .background(Color.accent, in: Capsule())
        }
    }
    .padding(.space16)
}
