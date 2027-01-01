public extension Array {
    func separated(isDivider: (Element) -> Bool) -> [Element] {
        var kept: [Element] = []
        for row in self where !isDivider(row) || kept.last.map(isDivider) == false {
            kept.append(row)
        }
        while let last = kept.last, isDivider(last) {
            kept.removeLast()
        }
        return kept
    }
}
