import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TwoFactorFeatureTests {
    typealias Store = TestStoreOf<TwoFactorFeature>

    let serverURL = SettingsTestSupport.serverURL
    let setup = TwoFactorSetup(
        secret: "JBSWY3DPEHPK3PXP",
        uri: "otpauth://totp/NextExplorer:alice?secret=JBSWY3DPEHPK3PXP"
    )
    let codes = ["2HSMP-G9ZSJ", "K3QWE-7RTYU"]
    let wrongCode = FilesClientError.serverMessage(statusCode: 401, message: "Invalid code")
    let wrongPassword = FilesClientError.serverMessage(statusCode: 401, message: TestFailure.incorrectPassword)
    let confirmCalls = LockIsolated<[String]>([])
    let replaceCalls = LockIsolated<[String]>([])
    let disableCalls = LockIsolated<[String]>([])
    let setupCalls = LockIsolated(0)

    func makeStore(
        phase: TwoFactorFeature.Phase = .loading,
        status: @escaping @Sendable () async throws -> TwoFactorStatus = { throw FilesClientError.offline },
        beginSetup: @escaping @Sendable () async throws -> TwoFactorSetup = { throw FilesClientError.offline },
        confirm: @escaping @Sendable () async throws -> [String] = { throw FilesClientError.offline },
        replace: @escaping @Sendable () async throws -> [String] = { throw FilesClientError.offline },
        disable: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        initial: (inout TwoFactorFeature.State) -> Void = { _ in }
    ) -> Store {
        var state = TwoFactorFeature.State(serverURL: serverURL, phase: phase)
        initial(&state)
        let confirmCalls = confirmCalls
        let replaceCalls = replaceCalls
        let disableCalls = disableCalls
        let setupCalls = setupCalls
        return TestStore(initialState: state) {
            TwoFactorFeature()
        } withDependencies: {
            $0.filesClient.fetchTwoFactorStatus = { _ in try await status() }
            $0.filesClient.beginTwoFactorSetup = { _ in
                setupCalls.withValue { $0 += 1 }
                return try await beginSetup()
            }
            $0.filesClient.confirmTwoFactorSetup = { _, code in
                confirmCalls.withValue { $0.append(code) }
                return try await confirm()
            }
            $0.filesClient.replaceRecoveryCodes = { _, password in
                replaceCalls.withValue { $0.append(password) }
                return try await replace()
            }
            $0.filesClient.disableTwoFactor = { _, password in
                disableCalls.withValue { $0.append(password) }
                try await disable()
            }
        }
    }

    // MARK: Loading

    @Test("The loaded status decides on or off; a setup never confirmed is still off", arguments: [
        (TwoFactorStatus(isEnabled: false), TwoFactorFeature.Phase.off),
        (TwoFactorStatus(isEnabled: false, isPending: true), .off),
        (
            TwoFactorStatus(isEnabled: true, confirmedAt: "2026-11-10", recoveryCodesLeft: 7),
            .on(recoveryCodesLeft: 7)
        ),
        (TwoFactorStatus(isEnabled: true, recoveryCodesLeft: 0), .on(recoveryCodesLeft: 0)),
    ])
    func theLoadedStatusSetsThePhase(status: TwoFactorStatus, phase: TwoFactorFeature.Phase) async {
        let store = makeStore(status: { status })

        await store.send(.task)
        await store.receive(\.statusResponse.success) { $0.phase = phase }
    }

    @Test
    func aFailedLoadShowsTheMessageAndRetryLoadsAgain() async {
        let attempts = LockIsolated(0)
        let store = makeStore(status: {
            if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                throw FilesClientError.rateLimited
            }
            return TwoFactorStatus(isEnabled: true, recoveryCodesLeft: 3)
        })

        await store.send(.task)
        await store.receive(\.statusResponse.failure) { $0.phase = .failed(L10n.Error.rateLimited) }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.statusResponse.success) { $0.phase = .on(recoveryCodesLeft: 3) }
        #expect(attempts.value == 2)
    }

    // MARK: Turning on

    @Test
    func turningOnShowsTheSecretAndAsksForACode() async {
        let store = makeStore(phase: .off, beginSetup: { [setup] in setup })

        await store.send(.turnOnButtonTapped) { $0.isWorking = true }
        await store.receive(\.setupResponse.success) {
            $0.isWorking = false
            $0.phase = .enrolling(setup)
        }
        await store.receive(\.qrCodeRendered) { $0.qrCode.png = TwoFactorFeature.qrCodePNG(for: setup.uri) }
        #expect(store.state.qrCode.png?.starts(with: Self.pngSignature) == true)
    }

    @Test
    func cancellingEnrolmentDropsTheRenderedCode() async {
        let store = makeStore(phase: .enrolling(setup), initial: { $0.qrCode.png = Data(Self.pngSignature) })

        await store.send(.cancelSetupButtonTapped) {
            $0.phase = .off
        }
    }

    @Test("Only an authenticator link can be opened from the set up page", arguments: [
        ("otpauth://totp/Demo?secret=ABC", true),
        ("OTPAUTH://totp/Demo?secret=ABC", true),
        ("https://example.com", false),
        ("", false),
    ])
    func onlyAnAuthenticatorLinkOpens(uri: String, opens: Bool) {
        #expect((TwoFactorSetup(secret: "ABC", uri: uri).authenticatorURL != nil) == opens)
    }

    @Test("A new set up starts with the QR code closed")
    func aNewSetUpStartsWithTheQRCodeClosed() async {
        let store = makeStore(phase: .off, beginSetup: { [setup] in setup }, initial: { $0.qrCode.display = .shown })

        await store.send(.turnOnButtonTapped) { $0.isWorking = true }
        await store.receive(\.setupResponse.success) {
            $0.isWorking = false
            $0.phase = .enrolling(setup)
        }
        await store.receive(\.qrCodeRendered) { $0.qrCode.png = TwoFactorFeature.qrCodePNG(for: setup.uri) }
    }

    @Test("Cancelling the set up closes the QR code, and one still being drawn stays out")
    func cancellingClosesTheQRCode() async {
        let store = makeStore(phase: .enrolling(setup), initial: { $0.qrCode.display = .shown })

        await store.send(.cancelSetupButtonTapped) {
            $0.phase = .off
        }
        await store.send(.qrCodeRendered(Data(Self.pngSignature)))
    }

    @Test("The QR code opens and closes")
    func theQRCodeOpensAndCloses() async {
        let store = makeStore(phase: .enrolling(setup))

        await store.send(.qrCodeToggled) { $0.qrCode.display = .shown }
        await store.send(.qrCodeToggled) { $0.qrCode.display = .hidden }
    }

    private static let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

    @Test
    func turningOnWithoutAPasswordSessionShowsTheServersMessageAndStaysOff() async {
        let store = makeStore(phase: .off, beginSetup: {
            throw FilesClientError.serverMessage(statusCode: 403, message: "Sign in with your password to set this up")
        })

        await store.send(.turnOnButtonTapped) { $0.isWorking = true }
        await store.receive(\.setupResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = "Sign in with your password to set this up"
        }
        #expect(store.state.phase == .off)
    }

    @Test("Turn on does nothing unless two factor is off and nothing is running", arguments: [
        (TwoFactorFeature.Phase.on(recoveryCodesLeft: 1), false),
        (.on(recoveryCodesLeft: 0), false),
        (.loading, false),
        (.failed(TestFailure.boom), false),
        (.off, true),
    ])
    func turnOnIsIgnored(phase: TwoFactorFeature.Phase, isWorking: Bool) async {
        let store = makeStore(phase: phase, beginSetup: { [setup] in setup }, initial: { $0.isWorking = isWorking })

        await store.send(.turnOnButtonTapped)
        #expect(setupCalls.value == 0)
    }

    // MARK: The code

    struct CodeCase: Sendable {
        let typed: String
        let kept: String
    }

    @Test(
        "The code keeps only ASCII digits and at most six",
        arguments: [
            CodeCase(typed: "12 34-5", kept: TestValue.shortCode),
            CodeCase(typed: "12a3b4c5", kept: TestValue.shortCode),
            CodeCase(typed: "abc", kept: ""),
            CodeCase(typed: "١٢٣٤٥٦", kept: ""),
            CodeCase(typed: "", kept: ""),
        ]
    )
    func theCodeKeepsOnlyDigits(_ testCase: CodeCase) async {
        let store = makeStore(phase: .enrolling(setup), initial: { $0.code = "99" })

        await store.send(.codeChanged(testCase.typed)) { $0.code = testCase.kept }
        #expect(confirmCalls.value.isEmpty)
    }

    @Test("A short code, or one typed while a confirmation is in flight, is not sent", arguments: [
        ("1", false),
        (TestValue.shortCode, false),
        (TestAccount.totpCode, true),
    ])
    func aCodeThatCannotBeConfirmedIsNotSent(code: String, isWorking: Bool) async {
        let store = makeStore(phase: .enrolling(setup), confirm: { [codes] in codes }, initial: {
            $0.isWorking = isWorking
        })

        await store.send(.codeChanged(code)) { $0.code = code }
        await store.send(.confirmButtonTapped)
        #expect(confirmCalls.value.isEmpty)
    }

    @Test("The sixth digit confirms, and only the first six digits are sent", arguments: [
        TestAccount.totpCode, "1234567890", "123 456", "123-456",
    ])
    func theSixthDigitConfirmsAndSendsTheCode(typed: String) async {
        let store = makeStore(phase: .enrolling(setup), confirm: { [codes] in codes })

        await store.send(.codeChanged(typed)) { $0.code = TestAccount.totpCode }
        await store.receive(\.confirmButtonTapped) { $0.isWorking = true }
        await store.receive(\.confirmResponse.success) {
            $0.isWorking = false
            $0.code = ""
            $0.phase = .showingRecoveryCodes(codes)
        }
        #expect(confirmCalls.value == [TestAccount.totpCode])
    }

    @Test
    func aWrongCodeIsClearedSoItCanBeTypedAgain() async {
        let failure = wrongCode
        let store = makeStore(phase: .enrolling(setup), confirm: { throw failure })

        await store.send(.codeChanged("111111")) { $0.code = "111111" }
        await store.receive(\.confirmButtonTapped) { $0.isWorking = true }
        await store.receive(\.confirmResponse.failure) {
            $0.isWorking = false
            $0.code = ""
            $0.errorMessage = "Invalid code"
        }
        #expect(store.state.phase == .enrolling(setup))
    }

    @Test
    func aDroppedConnectionKeepsTheTypedCode() async {
        let store = makeStore(phase: .enrolling(setup), confirm: { throw FilesClientError.rateLimited })

        await store.send(.codeChanged("111111")) { $0.code = "111111" }
        await store.receive(\.confirmButtonTapped) { $0.isWorking = true }
        await store.receive(\.confirmResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = L10n.Error.rateLimited
        }
        #expect(store.state.code == "111111")
    }

    @Test
    func theCodeFieldDoesNothingOutsideSetup() async {
        let store = makeStore(phase: .off, confirm: { [codes] in codes })

        await store.send(.codeChanged(TestAccount.totpCode)) { $0.code = TestAccount.totpCode }
        #expect(confirmCalls.value.isEmpty)
    }

    @Test
    func cancellingSetupGoesBackToOffAndDropsTheCode() async {
        let store = makeStore(phase: .enrolling(setup), initial: {
            $0.code = "123"
            $0.errorMessage = "x"
        })

        await store.send(.cancelSetupButtonTapped) {
            $0.phase = .off
            $0.code = ""
            $0.errorMessage = nil
        }
    }

    @Test
    func cancellingSetupWhileAConfirmationIsInFlightWaitsForItsAnswer() async {
        let gate = AsyncGate()
        let store = makeStore(phase: .enrolling(setup), confirm: { [codes] in
            try await gate.wait()
            return codes
        })

        await store.send(.codeChanged(TestAccount.totpCode)) { $0.code = TestAccount.totpCode }
        await store.receive(\.confirmButtonTapped) { $0.isWorking = true }
        await store.send(.cancelSetupButtonTapped)
        gate.open()
        await store.receive(\.confirmResponse.success) {
            $0.phase = .showingRecoveryCodes(codes)
            $0.code = ""
            $0.isWorking = false
        }
        #expect(confirmCalls.value == [TestAccount.totpCode])
    }

    // MARK: Recovery codes

    @Test
    func doneAfterTheCodesAreShownLandsOnOnWithTheirCount() async {
        let store = makeStore(phase: .showingRecoveryCodes(codes))

        await store.send(.recoveryCodesDoneButtonTapped) { $0.phase = .on(recoveryCodesLeft: 2) }
    }

    @Test
    func doneIsIgnoredWhenNoCodesAreShown() async {
        let store = makeStore(phase: .off)

        await store.send(.recoveryCodesDoneButtonTapped)
    }

    // MARK: Password prompt

    @Test
    func leavingTheRecoveryCodesAsksFirst() async {
        let store = makeStore(phase: .showingRecoveryCodes(codes))

        await store.send(.leaveCodesButtonTapped) { $0.leavingCodes = .asking }
        await store.send(.leaveCodesCancelled) { $0.leavingCodes = .notAsked }
        #expect(store.state.isShowingRecoveryCodes)

        await makeStore(phase: .off).send(.leaveCodesButtonTapped)
    }
}
