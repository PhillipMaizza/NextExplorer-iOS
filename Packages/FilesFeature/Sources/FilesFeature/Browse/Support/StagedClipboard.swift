import CoreModels

struct StagedClipboard: Equatable {
    let title: String
    let operation: TransferOperation
    let refusal: FileClipboard.Refusal?
}
