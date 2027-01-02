import FilesClient
import ReducerLaws

public enum LawError {
    public static let refused = FilesClientError.serverMessage(statusCode: 409, message: LawFailure.text)
}
