import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTFoundation
import SwiftUI

private enum Constants {
    static let contentSpacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
}

enum NameInputRule {
    case fileName
    case versionLabel
}

/// A one field name entry sheet shared by "Create Folder", "Create File" and "Rename": a `DSDynamicHeightSheet`
/// with a single text field and a confirm button, sizing to its own content. The draft lives
/// in this view's own `@State` rather than the store: a `TextField` bound through a TCA
/// `.sending` binding dropped keystrokes. `onConfirm` gets the raw text; the reducer trims and
/// decides whether the name actually changed.
struct NameInputSheet: View {
    let icon: Image
    let title: String
    let label: String
    let placeholder: String?
    let confirmTitle: String
    let isBusy: Bool
    let serverError: String?
    /// A rule on top of the file name rules, such as "an extension the editor opens" for a new
    /// file: returns why the trimmed name can't be used, or `nil`.
    let additionalRule: ((String) -> String?)?
    let hint: String?
    let shouldCapitalizeWords: Bool
    let rule: NameInputRule
    let shouldEditEnding: Bool
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    private let initialName: String
    private let isRenaming: Bool
    @State private var name: String
    @State private var refusal: Refusal?
    @State private var selection: TextSelection?
    @FocusState private var isFieldFocused: Bool
    @Environment(\.isRegularLayout) private var isRegularLayout

    init(
        icon: Image,
        title: String,
        label: String,
        placeholder: String? = nil,
        confirmTitle: String,
        initialName: String = "",
        isBusy: Bool,
        serverError: String? = nil,
        additionalRule: ((String) -> String?)? = nil,
        hint: String? = nil,
        shouldCapitalizeWords: Bool = true,
        rule: NameInputRule = .fileName,
        shouldEditEnding: Bool = false,
        onConfirm: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.label = label
        self.placeholder = placeholder
        self.confirmTitle = confirmTitle
        self.isBusy = isBusy
        self.serverError = serverError
        self.additionalRule = additionalRule
        self.hint = hint
        self.shouldCapitalizeWords = shouldCapitalizeWords
        self.rule = rule
        self.shouldEditEnding = shouldEditEnding
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        self.initialName = initialName
        isRenaming = !initialName.isEmpty
        _name = State(initialValue: initialName)
    }

    private struct Refusal: Equatable {
        let name: String
        let message: String
    }

    private var trimmedName: String {
        name.trimmed
    }

    /// Inline reason the current name can't be used (a path separator, a reserved name), or `nil`.
    private var validationError: String? {
        guard rule == .fileName else { return nil }
        if let error = FileNameValidation.errorMessage(forTrimmed: trimmedName) {
            return error
        }
        if trimmedName.isEmpty {
            return isRenaming ? L10n.Favorites.editNameErrorEmpty : nil
        }
        if let refusal, refusal.name == trimmedName {
            return refusal.message
        }
        let error = additionalRule?(trimmedName)
        return error == hint && !trimmedName.contains(".") ? nil : error
    }

    private var baseNameEnd: String.Index {
        guard shouldEditEnding else { return name.endIndex }
        return name.index(name.startIndex, offsetBy: (name as NSString).deletingPathExtension.count)
    }

    private var canSubmit: Bool {
        guard rule == .fileName else { return true }
        return FileNameValidation.isAcceptable(trimmed: trimmedName) && additionalRule?(trimmedName) == nil
            && refusal?.name != trimmedName && !(isRenaming && name == initialName)
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { name },
            set: { name = rule == .versionLabel ? FileVersion.cappedLabel($0) : $0 }
        )
    }

    var body: some View {
        Group {
            if isRegularLayout {
                dialogBody
            } else {
                phoneBody
            }
        }
        .onChange(of: serverError) { _, message in
            guard let message else { return }
            refusal = Refusal(name: trimmedName, message: message)
        }
    }

    /// The Mac dialog, also on iPad: the field, its error, then Cancel and the confirm button.
    private var dialogBody: some View {
        FormSheet(
            title: title,
            confirmTitle: confirmTitle,
            isConfirmEnabled: canSubmit,
            phase: FormSheetPhase(isWorking: isBusy),
            onCancel: onCancel,
            onConfirm: submit
        ) {
            FormSheetRow(label) {
                DSTextField(
                    label,
                    text: nameBinding,
                    prompt: Text(placeholder ?? ""),
                    error: validationError
                )
                .focused($isFieldFocused)
                .autocorrectionDisabled()
                .onSubmit(submit)
                if validationError == nil, let hint {
                    DSNote(hint, kind: .info)
                        .regularDialogReveal()
                }
            }
        }
        .task { isFieldFocused = true }
    }

    private var phoneBody: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
            VStack(alignment: .leading, spacing: Constants.contentSpacing) {
                DSSheetHeader(icon: icon, title: title, closeAccessibilityLabel: L10n.Common.close, onClose: onCancel)
                VStack(alignment: .leading, spacing: .space8) {
                    DSTextField(
                        label,
                        text: nameBinding,
                        prompt: Text(placeholder ?? ""),
                        error: validationError,
                        focused: $isFieldFocused,
                        selection: $selection
                    )
                    .textInputAutocapitalization(shouldCapitalizeWords ? .words : .never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(submit)
                    .animation(DSMotion.quickFade, value: validationError)
                    if validationError == nil, let hint {
                        DSNote(hint, kind: .info)
                    }
                }
                Button(confirmTitle, action: submit)
                    .buttonStyle(.ds(.primary, width: .full, isLoading: isBusy))
                    .disabled(!canSubmit)
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Constants.verticalPadding)
        }
        .task {
            isFieldFocused = true
            guard isRenaming else { return }
            selection = TextSelection(range: name.startIndex ..< baseNameEnd)
        }
    }

    private func submit() {
        guard canSubmit, !isBusy else { return }
        onConfirm(name)
    }
}

#Preview("Create folder") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NameInputSheet(
            icon: IconKit.folder,
            title: "New folder",
            label: "Folder name",
            confirmTitle: "Create",
            isBusy: false,
            onConfirm: { _ in },
            onCancel: {}
        )
    }
}

#Preview("Create file") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NameInputSheet(
            icon: IconKit.newFile,
            title: "New File",
            label: "File name",
            placeholder: SampleName.notesText,
            confirmTitle: "Create",
            initialName: "photo.jpg",
            isBusy: false,
            additionalRule: {
                EditableTextFiles
                    .isEditable(name: $0) ? nil : "Use a file type the editor can open, such as .txt, .md or .js."
            },
            shouldCapitalizeWords: false,
            onConfirm: { _ in },
            onCancel: {}
        )
    }
}

#Preview("Rename") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NameInputSheet(
            icon: IconKit.rename,
            title: "Rename",
            label: "Name",
            confirmTitle: "Save",
            initialName: SampleName.vacationJPG,
            isBusy: false,
            onConfirm: { _ in },
            onCancel: {}
        )
    }
}

#Preview("Invalid name") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NameInputSheet(
            icon: IconKit.folder,
            title: "New folder",
            label: "Folder name",
            confirmTitle: "Create",
            initialName: "Reports/2026",
            isBusy: false,
            onConfirm: { _ in },
            onCancel: {}
        )
    }
}
