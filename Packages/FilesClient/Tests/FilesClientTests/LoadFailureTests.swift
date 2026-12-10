import CoreModels
@testable import FilesClient
import NetworkClient
import Testing
import TestUtils

@Suite("Load failure reasons")
struct LoadFailureTests {
    @Test("Each client error maps to the reason a list screen explains", arguments: [
        (FilesClientError.offline, LoadFailure.unreachable),
        (.network(TestFailure.offline), .unreachable),
        (.timedOut, .unreachable),
        (.server(statusCode: HTTPStatus.insufficientStorage.rawValue), .serverProblem),
        (
            .serverMessage(statusCode: HTTPStatus.internalServerError.rawValue, message: TestFailure.serverDown),
            .serverProblem
        ),
        (.server(statusCode: HTTPStatus.conflict.rawValue), .other),
        (.forbidden(message: nil), .noAccess),
        (.decoding(TestFailure.badResponse), .other),
        (.sessionExpired, .other),
    ])
    func reason(error: FilesClientError, expected: LoadFailure) {
        #expect(error.loadFailure == expected)
    }
}
