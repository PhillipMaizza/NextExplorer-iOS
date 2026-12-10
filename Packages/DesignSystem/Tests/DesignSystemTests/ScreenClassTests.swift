@testable import DesignSystem
import SwiftUI
import Testing

struct ScreenClassTests {
    @Test("Only the compact phone layout is not regular", arguments: [
        (ScreenClass.phone, false),
        (.phoneOpen, true),
        (.padPortrait, true),
        (.padLandscape, true),
        (.mac, true),
    ])
    func regularLayouts(screen: ScreenClass, isRegular: Bool) {
        #expect(screen.isRegular == isRegular)
    }

    @Test("The open phone draws the iPad design, the Mac does not", arguments: [
        (ScreenClass.phone, false),
        (.phoneOpen, true),
        (.padPortrait, true),
        (.padLandscape, true),
        (.mac, false),
    ])
    func padDesign(screen: ScreenClass, usesPadDesign: Bool) {
        #expect(screen.usesPadDesign == usesPadDesign)
    }

    @Test("Phone family and iPad shapes are told apart")
    func families() {
        #expect(ScreenClass.phoneOpen.isPhoneFamily)
        #expect(!ScreenClass.padPortrait.isPhoneFamily)
        #expect(ScreenClass.padLandscape.isLandscape)
        #expect(!ScreenClass.padPortrait.isLandscape)
        #expect(!ScreenClass.phoneOpen.isPad)
    }

    #if os(iOS)
        @Test("A compact window is the phone layout, a regular one follows the device and its shape")
        func resolvedFromTheWindow() {
            let landscape = CGSize(width: 1376, height: 1032)
            let portrait = CGSize(width: 1032, height: 1376)
            #expect(ScreenClass(sizeClass: .compact, size: landscape) == .phone)
            #expect(ScreenClass(sizeClass: nil, size: portrait) == .phone)
            if Device.isPhone {
                #expect(ScreenClass(sizeClass: .regular, size: landscape) == .phoneOpen)
            } else {
                #expect(ScreenClass(sizeClass: .regular, size: landscape) == .padLandscape)
                #expect(ScreenClass(sizeClass: .regular, size: portrait) == .padPortrait)
            }
        }
    #endif
}
