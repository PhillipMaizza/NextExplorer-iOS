import CoreModels
import NXTFoundation

extension APITokensFeature.State {
    var createName: String {
        get { dialog?.create?.name ?? "" }
        set { editCreateForm { $0.name = newValue } }
    }

    var createScope: APIToken.Scope {
        get { dialog?.create?.scope ?? .read }
        set { editCreateForm { $0.scope = newValue } }
    }

    var createExpiry: APITokensFeature.Expiry {
        get { dialog?.create?.expiry ?? .days90 }
        set { editCreateForm { $0.expiry = newValue } }
    }

    var createPassword: String {
        get { dialog?.create?.password ?? "" }
        set {
            editCreateForm {
                $0.password = newValue
                $0.passwordError = nil
            }
        }
    }

    mutating func editCreateForm(_ edit: (inout APITokensFeature.CreateForm) -> Void) {
        guard case var .create(form) = dialog else { return }
        edit(&form)
        dialog = .create(form)
    }

    var renameName: String {
        get { dialog?.rename?.name ?? "" }
        set {
            guard case var .rename(rename) = dialog else { return }
            rename.name = newValue
            dialog = .rename(rename)
        }
    }

    mutating func closeRename() {
        guard dialog?.rename != nil else { return }
        dialog = nil
    }

    var isRenameEnabled: Bool {
        guard let rename = dialog?.rename, !isWorking else { return false }
        let name = rename.name.trimmed
        return APITokensFeature.isValid(name: name) && tokens.first { $0.id == rename.id }?.name != name
    }
}
