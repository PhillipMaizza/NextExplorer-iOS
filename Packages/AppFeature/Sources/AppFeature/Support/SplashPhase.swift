enum SplashPhase: Equatable {
    case covering
    case exiting
    case gone

    var isPresented: Bool {
        self != .gone
    }

    var shouldMountAuthenticatedTree: Bool {
        self != .covering
    }
}
