import Foundation

public struct SettingsForm<Value: Equatable>: Equatable, ServerSettingsFormState {
    var loaded: Value?
    var draft: Value
    public var phase: SettingsFormPhase = .idle
    public var failure: SettingsFailure?

    public var hasLoaded: Bool {
        loaded != nil
    }

    mutating func begin() {
        phase.beginReload()
        failure = nil
    }

    mutating func received(_ value: Value?, isDirty: Bool) {
        guard let value else {
            phase = .unavailable
            return
        }
        phase = .loaded
        loaded = value
        if !isDirty {
            draft = value
        }
    }

    mutating func loadFailed(_ message: String) {
        if loaded == nil {
            phase.loadFailed(message)
        } else {
            failure = .load(message)
        }
    }

    mutating func edit(_ change: (inout Value) -> Void) {
        change(&draft)
        failure = nil
    }

    mutating func discard() {
        guard let loaded else { return }
        draft = loaded
        failure = nil
    }

    mutating func saving() {
        phase = .saving
        failure = nil
    }

    mutating func saved(_ value: Value) {
        phase = .loaded
        loaded = value
        draft = value
    }

    mutating func saveFailed(_ message: String) {
        phase = .loaded
        failure = .save(message)
    }
}
