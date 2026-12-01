// Plain values that many tests share, defined once so a name or credential is never retyped.
// Only strings and URLs live here: TestUtils must not depend on the app's models.

public enum TestValue {
    /// A stale value a test replaces.
    public static let outdated = "old"
    /// A string of spaces that counts as empty after trimming.
    public static let blank = "   "
}

public enum TestUpload {
    /// The identifier of a staged upload batch.
    public static let batchID = "BATCH"
    /// The account a batch belongs to, as the notification carries it.
    public static let accountID = "\(TestHost.serverURLString)|\(TestAccount.username)"
}
