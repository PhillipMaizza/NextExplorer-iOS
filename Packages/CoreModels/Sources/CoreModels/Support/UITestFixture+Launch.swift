#if DEBUG
    public extension UITestFixture {
        enum Auth: String, Sendable {
            case loggedOut
            case loggedIn
            case expired
            case locked
        }

        enum Scenario: String, Sendable {
            case normal
            case empty
            case error
            /// Browse answers 401, tripping the mid session expiry path back to login.
            case sessionExpired
            /// Like `normal`, but the folder holds one file of every kind the gallery pages
            /// through, and text files read back `galleryNotesText`.
            case gallery
            /// Like `normal`, but a delete, copy or move reports 40 percent and then waits until it is cancelled,
            /// so the progress bar and its Cancel button stay on screen.
            case slowOperations
        }
    }
#endif
