import SwiftUI

public enum BrowseShortcut {
    public static let newFolder = KeyboardShortcut("n", modifiers: [.command, .shift])
    public static let newFile = KeyboardShortcut("n", modifiers: [.command, .option])
    public static let paste = KeyboardShortcut("v")
}
