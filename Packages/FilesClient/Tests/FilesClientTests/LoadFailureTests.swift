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
        (.clientCertificateRequired, .clientCertificate),
        (.clientCertificateRejected, .clientCertificate),
        (.decoding(TestFailure.badResponse), .other),
        (.sessionExpired, .sessionExpired),
    ])
    func reason(error: FilesClientError, expected: LoadFailure) {
        #expect(error.loadFailure == expected)
    }
}

@Suite("Not found errors")
struct NotFoundTests {
    @Test("Only a 404 from the server reads as not found", arguments: [
        (FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue), true),
        (.serverMessage(statusCode: HTTPStatus.notFound.rawValue, message: TestFailure.serverDown), true),
        (.server(statusCode: HTTPStatus.conflict.rawValue), false),
        (.forbidden(message: nil), false),
        (.offline, false),
    ])
    func notFound(error: FilesClientError, expected: Bool) {
        #expect(error.isNotFound == expected)
    }
}
