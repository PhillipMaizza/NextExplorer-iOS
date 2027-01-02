@testable import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct CertificateLawTests {
    private nonisolated static func picked() -> ClientCertificateFeature.State {
        ClientCertificateFeature.State(
            origin: ClientCertificateOrigin(host: TestHost.server, port: 8443),
            status: .empty,
            pendingFile: .init(name: TestFile.binary, data: Data())
        )
    }

    @Test(arguments: [
        ChangeLaw<ClientCertificateFeature>(
            \.installResponse, state: picked(), path: [.installButtonTapped], shows: "storage"
        ) { values, held in
            values.clientCertificateClient.install = { _, _, _ in
                try await held()
                throw ClientCertificateImportError.storage
            }
        },
    ])
    func installing(_ law: ChangeLaw<ClientCertificateFeature>) async {
        await law.check(ClientCertificateFeature(), failure: ClientCertificateImportError.storage)
    }
}
