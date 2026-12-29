import Foundation
import UniformTypeIdentifiers

enum PreviewPrintKind {
    case pdf, image, text

    init?(fileName: String) {
        guard let type = UTType(filenameExtension: (fileName as NSString).pathExtension) else { return nil }
        if type.conforms(to: .pdf) {
            self = .pdf
        } else if type.conforms(to: .image) {
            self = .image
        } else if type.conforms(to: .text) || type.conforms(to: .sourceCode) {
            self = .text
        } else {
            return nil
        }
    }
}
