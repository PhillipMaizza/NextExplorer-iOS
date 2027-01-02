public enum TableCursor {
    public static func moved<ID: Equatable>(from id: ID?, by step: Int, in ids: [ID]) -> ID? {
        guard let index = ids.firstIndex(where: { $0 == id }) else {
            return step > 0 ? ids.first : ids.last
        }
        return ids[min(max(index + step, 0), ids.count - 1)]
    }
}
