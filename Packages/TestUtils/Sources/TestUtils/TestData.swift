// Plain values that many tests share, defined once so a name or credential is never retyped.
// Only strings and URLs live here: TestUtils must not depend on the app's models.

public enum TestValue {
    public static let outdated = "old"
    /// A string of spaces that counts as empty after trimming.
    public static let blank = "   "
    public static let htmlPage = "<html><script>alert(1)</script></html>"
}

public enum TestUpload {
    public static let batchID = "BATCH"
    /// The account a batch belongs to, as the notification carries it.
    public static let accountID = "\(TestHost.serverURLString)|\(TestAccount.username)"
}

public enum TestImage {
    public static let onePixelPNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
}
