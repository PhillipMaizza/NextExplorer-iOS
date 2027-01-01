public extension String {
    var firstWord: String {
        split(whereSeparator: \.isWhitespace).first.map(String.init) ?? self
    }
}
