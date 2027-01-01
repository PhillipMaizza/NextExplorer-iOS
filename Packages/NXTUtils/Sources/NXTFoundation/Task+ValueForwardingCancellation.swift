public extension Task where Failure == Never {
    var valueForwardingCancellation: Success {
        get async {
            await withTaskCancellationHandler { await value } onCancel: { cancel() }
        }
    }
}
