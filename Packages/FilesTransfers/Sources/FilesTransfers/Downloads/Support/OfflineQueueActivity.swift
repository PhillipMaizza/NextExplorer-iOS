#if os(macOS)
    import FilesSupport
    import Foundation

    public struct OfflineQueueActivity {
        let rowID: UUID
        let row: TransferQueueRow?
        let summary: TransferQueueSummary
        let fraction: Double?
        let isActive: Bool
        let cancelRow: () -> Void
        let retryRow: () -> Void

        public init(
            rowID: UUID,
            row: TransferQueueRow?,
            summary: TransferQueueSummary,
            fraction: Double?,
            isActive: Bool,
            cancelRow: @escaping () -> Void,
            retryRow: @escaping () -> Void
        ) {
            self.rowID = rowID
            self.row = row
            self.summary = summary
            self.fraction = fraction
            self.isActive = isActive
            self.cancelRow = cancelRow
            self.retryRow = retryRow
        }
    }
#endif
