import CoreModels

extension UserManagementFeature.State {
    var createEmail: String {
        get { createSheet?.email ?? "" }
        set { createSheet?.email = newValue }
    }

    var createUsername: String {
        get { createSheet?.username ?? "" }
        set { createSheet?.username = newValue }
    }

    var createPassword: String {
        get { createSheet?.password ?? "" }
        set { createSheet?.password = newValue }
    }

    var isNewUserAdmin: Bool {
        get { createSheet?.isAdmin ?? false }
        set { createSheet?.isAdmin = newValue }
    }

    var newPassword: String {
        get { passwordSheet?.password ?? "" }
        set { passwordSheet?.password = newValue }
    }
}
