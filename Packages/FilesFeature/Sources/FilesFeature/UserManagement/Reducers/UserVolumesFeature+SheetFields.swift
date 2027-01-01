import CoreModels

extension UserVolumesFeature.State {
    var volumeLabel: String {
        get { sheet?.label ?? "" }
        set { sheet?.label = newValue }
    }

    var volumeAccessMode: ShareAccessMode {
        get { sheet?.accessMode ?? .readwrite }
        set { sheet?.accessMode = newValue }
    }
}
