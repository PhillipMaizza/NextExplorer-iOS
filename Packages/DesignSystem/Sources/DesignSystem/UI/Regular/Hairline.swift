import SwiftUI

public struct Hairline: View {
    private let axis: Axis

    public init(_ axis: Axis = .horizontal) {
        self.axis = axis
    }

    public var body: some View {
        Rectangle()
            .fill(Color.regularLine)
            .frame(
                width: axis == .vertical ? .borderWidthHairline : nil,
                height: axis == .horizontal ? .borderWidthHairline : nil
            )
    }
}

#Preview {
    HStack {
        Hairline(.vertical)
        VStack {
            Text(verbatim: "Above")
            Hairline()
            Text(verbatim: "Below")
        }
    }
    .frame(width: 240, height: 120)
    .padding()
}
