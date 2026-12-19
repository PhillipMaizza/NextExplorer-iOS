import Foundation

/// Strips the extension from a file's display name when the "Show Filename Extensions"
/// setting is off. Directories never have a meaningful extension to strip, and
/// `NSString.deletingPathExtension` already leaves a bare dotfile like `.hidden` untouched
/// (Foundation doesn't treat the leading dot itself as an extension separator).
public func displayFileName(_ name: String, isDirectory: Bool, showExtension: Bool) -> String {
    guard !isDirectory, !showExtension else { return name }
    return (name as NSString).deletingPathExtension
}

public func renamedFileName(typed: String, hiddenExtension: String) -> String {
    guard !hiddenExtension.isEmpty, !typed.lowercased().hasSuffix(hiddenExtension.lowercased()) else { return typed }
    return typed + hiddenExtension
}

public func hiddenFileExtension(_ name: String, isDirectory: Bool, showExtension: Bool) -> String {
    let ext = (name as NSString).pathExtension
    guard !isDirectory, !showExtension, !ext.isEmpty else { return "" }
    return "." + ext
}
