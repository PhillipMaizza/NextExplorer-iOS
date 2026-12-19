import CoreModels
import DesignSystem
import Localization
import NXTFoundation
import SwiftUI

/// The name cell while renaming: Return or clicking away commits, Esc cancels. An unchanged
/// or empty name cancels; an invalid one goes on so the screen can say why it was refused.
public struct InlineRenameField: View {
    public enum Placement {
        case tableCell
        case inspectorTitle
    }

    let originalName: String
    let isDirectory: Bool
    let placement: Placement
    let onCommit: (String) -> Void
    let onCancel: () -> Void

    @State private var name: String
    @State private var selection: TextSelection?
    @State private var isFinished = false
    @FocusState private var isFocused: Bool
    let showsExtension: Bool

    public init(
        originalName: String,
        isDirectory: Bool,
        showsExtension: Bool,
        placement: Placement = .tableCell,
        onCommit: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.originalName = originalName
        self.isDirectory = isDirectory
        self.showsExtension = showsExtension
        self.placement = placement
        self.onCommit = onCommit
        self.onCancel = onCancel
        _name = State(initialValue: displayFileName(
            originalName,
            isDirectory: isDirectory,
            showExtension: showsExtension
        ))
    }

    private var hiddenExtension: String {
        hiddenFileExtension(originalName, isDirectory: isDirectory, showExtension: showsExtension)
    }

    public var body: some View {
        chromedField
            .settledFocus(
                $isFocused,
                onGain: { DispatchQueue.main.async { selection = TextSelection(range: stemRange) } },
                onLoss: { finish(commit: true) }
            )
            .onSubmit { finish(commit: true) }
            .onEscape { finish(commit: false) }
    }

    @ViewBuilder
    private var chromedField: some View {
        let field = TextField(L10n.Browse.renameNamePlaceholder, text: $name, selection: $selection)
            .labelsHidden()
            .textFieldStyle(.plain)
        switch placement {
        case .tableCell:
            field
                .padding(.horizontal, .space8)
                .regularFieldChrome(isFocused: isFocused, size: .compact)
        case .inspectorTitle:
            field
                .type(.headline4)
                .padding(.horizontal, .space4)
                .regularFieldChrome(isFocused: isFocused, size: .flexible)
                .padding(.horizontal, -.space4)
        }
    }

    private var stemRange: Range<String.Index> {
        let stem = displayFileName(originalName, isDirectory: isDirectory, showExtension: false)
        let end = name.index(name.startIndex, offsetBy: stem.count, limitedBy: name.endIndex) ?? name.endIndex
        return name.startIndex ..< end
    }

    private func finish(commit: Bool) {
        guard !isFinished else { return }
        isFinished = true
        let trimmed = name.trimmed
        let newName = renamedFileName(typed: trimmed, hiddenExtension: hiddenExtension)
        if commit, newName != originalName, !trimmed.isEmpty {
            onCommit(newName)
        } else {
            onCancel()
        }
    }
}

#Preview("Renaming") {
    InlineRenameField(
        originalName: SampleName.reportPDF,
        isDirectory: false,
        showsExtension: true,
        onCommit: { _ in },
        onCancel: {}
    )
    .padding(.space16)
    .previewCanvasWidth(.control)
}

#Preview("Renaming, inspector title") {
    InlineRenameField(
        originalName: SampleName.reportPDF,
        isDirectory: false,
        showsExtension: true,
        placement: .inspectorTitle,
        onCommit: { _ in },
        onCancel: {}
    )
    .padding(.space16)
    .previewCanvasWidth(.control)
}
