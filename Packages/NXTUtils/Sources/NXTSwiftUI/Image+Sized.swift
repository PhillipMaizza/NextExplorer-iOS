import SwiftUI

public extension Image {
    func sized(_ side: CGFloat, width canvasWidth: CGFloat? = nil) -> Image {
        let canvas = CGSize(width: canvasWidth ?? side, height: side)
        return Image(size: canvas) { context in
            let image = context.resolve(self)
            let scale = side / max(image.size.width, image.size.height)
            let width = image.size.width * scale
            let height = image.size.height * scale
            context.draw(
                image,
                in: CGRect(x: (canvas.width - width) / 2, y: (side - height) / 2, width: width, height: height)
            )
        }
        .renderingMode(.template)
    }
}
