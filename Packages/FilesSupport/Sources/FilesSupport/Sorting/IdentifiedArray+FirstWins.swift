import ComposableArchitecture

public extension IdentifiedArrayOf where Element: Identifiable, ID == Element.ID {
    static func firstWins(_ elements: some Sequence<Element>) -> Self {
        IdentifiedArray(elements, id: \.id, uniquingIDsWith: { first, _ in first })
    }
}
