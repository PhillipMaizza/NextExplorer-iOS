#if os(macOS)
    @testable import FilesTransfers
    import Testing

    @MainActor
    struct MacDockStatusTests {
        struct DockStep: Sendable {
            let fraction: Double
            let stepped: Double
        }

        @Test(
            "The Dock bar moves in whole percents",
            arguments: [
                DockStep(fraction: 0.123_4, stepped: 0.12),
                DockStep(fraction: 0.125_1, stepped: 0.13),
                DockStep(fraction: 1, stepped: 1),
            ]
        )
        func theDockBarMovesInWholePercents(_ step: DockStep) {
            #expect(MacDockUploadStatus.stepped(step.fraction) == step.stepped)
        }
    }
#endif
