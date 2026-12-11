import CoreModels

extension UserDetailFeature.State {
    var volumeLabel: String {
        get { volumeSheet?.label ?? "" }
        set { volumeSheet?.label = newValue }
    }

    var volumeAccessMode: ShareAccessMode {
        get { volumeSheet?.accessMode ?? .readwrite }
        set { volumeSheet?.accessMode = newValue }
    }
}
