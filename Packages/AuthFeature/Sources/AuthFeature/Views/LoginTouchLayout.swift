#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import SwiftUI

    private enum Constants {
        static let fadeOut = Duration.milliseconds(250)
        static let travel = Duration.milliseconds(400)
        static let rise = Duration.milliseconds(350)
        static let arrivalSpeed = 1.5
        static let returnSpeed = 2.5
    }

    enum LoginPageContent: Equatable {
        case shown
        case cleared
    }

    struct LoginTouchLayout<Pages: View>: View {
        let store: StoreOf<LoginFormFeature>
        let presentation: LoginPresentation
        @ViewBuilder let pages: (LoginFormFeature.Page) -> Pages
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.screen) private var screen
        @State private var width = LoginWidth.roomForSidebar
        @State private var logoPage: LoginFormFeature.Page
        @State private var shownPage: LoginFormFeature.Page
        @State private var content = LoginPageContent.shown

        init(
            store: StoreOf<LoginFormFeature>,
            presentation: LoginPresentation,
            @ViewBuilder pages: @escaping (LoginFormFeature.Page) -> Pages
        ) {
            self.store = store
            self.presentation = presentation
            self.pages = pages
            _logoPage = State(initialValue: store.currentPage)
            _shownPage = State(initialValue: store.currentPage)
        }

        var body: some View {
            Group {
                if !screen.usesPadDesign, presentation.isLock {
                    pages(store.currentPage)
                        .background(Color.regularCard.ignoresSafeArea())
                        .environment(\.regularInsetFill, .regularSegment)
                } else if !screen.usesPadDesign {
                    phone
                } else {
                    switch width {
                    case .roomForSidebar: shell(MacLoginSidebar(store: store))
                    case .narrow: shell(LoginStepRail(store: store))
                    }
                }
            }
            .background(Color.regularChrome.ignoresSafeArea())
            .tracksLoginWidth($width)
        }

        private var phone: some View {
            LoginBandPage {
                LoginPhoneHeader(
                    store: store,
                    onClose: presentation.onClose,
                    page: shownPage,
                    logoPage: logoPage,
                    content: content
                )
            } content: {
                pages(shownPage)
                    .opacity(content == .shown ? 1 : 0)
            }
            .environment(\.regularInsetFill, .regularSegment)
            .task(id: store.currentPage) { await turn(to: store.currentPage) }
        }

        private func turn(to page: LoginFormFeature.Page) async {
            guard page != shownPage else {
                withAnimation(DSMotion.pageTransition) { logoPage = page }
                content = .shown
                return
            }
            guard !reduceMotion else {
                logoPage = page
                shownPage = page
                return
            }
            let isReturning = page == .server || shownPage == .secondFactor
            let speed = isReturning ? Constants.returnSpeed : Constants.arrivalSpeed
            let fade = DSMotion.contentReveal.speed(speed)
            let move = DSMotion.pageTransition.speed(speed)
            do {
                withAnimation(fade) { content = .cleared }
                try await DSMotion.waitForStep(Constants.fadeOut / speed)
                withAnimation(move) { logoPage = page }
                try await DSMotion.waitForStep(Constants.travel / speed)
                withAnimation(move) { shownPage = page }
                try await DSMotion.waitForStep(Constants.rise / speed)
                withAnimation(fade) { content = .shown }
            } catch {}
        }

        private func shell(_ rail: some View) -> some View {
            MacLoginShell {
                rail
            } content: {
                pages(store.currentPage)
                    .macLoginColumn()
            }
        }
    }

    #Preview("iPhone") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            presentation: .firstLaunch
        ) { _ in
            Color.regularCard
        }
    }

    #Preview("iPhone, Add Account") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            presentation: .addAccount(onClose: {})
        ) { _ in
            Color.regularCard
        }
    }
#endif
