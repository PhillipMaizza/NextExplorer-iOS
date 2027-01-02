import SwiftUI

@MainActor
public extension Color {
    func contrast(on fill: Color, in scheme: ColorScheme) -> Double {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let luminances = [self, fill].map { color in
            let resolved = color.resolve(in: environment)
            return 0.2126 * Double(resolved.linearRed)
                + 0.7152 * Double(resolved.linearGreen)
                + 0.0722 * Double(resolved.linearBlue)
        }.sorted()
        return (luminances[1] + 0.05) / (luminances[0] + 0.05)
    }
}
