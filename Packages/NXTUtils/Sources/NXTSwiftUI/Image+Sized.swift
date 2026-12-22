import SwiftUI

public extension Image {
    func sized(_ side: CGFloat) -> Image {
        Image(size: CGSize(width: side, height: side)) { context in
            let image = context.resolve(self)
            let scale = side / max(image.size.width, image.size.height)
            let width = image.size.width * scale
            let height = image.size.height * scale
            context.draw(
                image,
                in: CGRect(x: (side - width) / 2, y: (side - height) / 2, width: width, height: height)
            )
        }
        .renderingMode(.template)
    }
}
