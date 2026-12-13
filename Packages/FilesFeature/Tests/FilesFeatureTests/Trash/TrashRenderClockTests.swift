import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import NXTFoundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashRenderClockTests {
    private let item = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true, shareCount: 1)

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    @Test
    func trashListReadsTheClockWhenAskedNotWhenBuilt() {
        let state = TrashFeature.State(serverURL: TestHost.serverURL)
        let first = MockDate.date
        let second = MockDate.date.addingTimeInterval(.hour)
        let calendar = utc

        withDependencies {
            $0.date = .constant(first)
            $0.calendar = calendar
        } operation: {
            #expect(state.now == first)
            #expect(state.calendar == calendar)
        }
        withDependencies {
            $0.date = .constant(second)
        } operation: {
            #expect(state.now == second)
        }
    }

    @Test
    func trashFolderReadsTheClockWhenAskedNotWhenBuilt() {
        let state = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: item)
        let first = MockDate.date
        let second = MockDate.date.addingTimeInterval(.hour)
        let calendar = utc

        withDependencies {
            $0.date = .constant(first)
            $0.calendar = calendar
        } operation: {
            #expect(state.now == first)
            #expect(state.calendar == calendar)
        }
        withDependencies {
            $0.date = .constant(second)
        } operation: {
            #expect(state.now == second)
        }
    }
}
