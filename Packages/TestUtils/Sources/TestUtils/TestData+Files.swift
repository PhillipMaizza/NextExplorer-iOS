public enum TestFolder {
    public static let docs = "Docs"
    public static let documents = "Documents"
    public static let photos = "Photos"
    public static let inbox = "Inbox"
    public static let archive = "Archive"
    public static let media = "Media"
    public static let files = "Files"
    public static let other = "other"
    public static let reports = "Reports"
    public static let trips = "Trips"
    public static let holiday = "Holiday"
}

public enum TestFile {
    public static let aText = "a.txt"
    public static let bText = "b.txt"
    public static let cText = "c.txt"
    public static let notes = "notes.txt"
    public static let aPhoto = "a.jpg"
    public static let bPhoto = "b.jpg"
    public static let vacationPhoto = "vacation.jpg"
    public static let photo = "photo.jpg"
    public static let report = "report.pdf"
    public static let aPDF = "a.pdf"
    /// A third photo name next to a.jpg and b.jpg.
    public static let cPhoto = "c.jpg"
    public static let clip = "clip.mp4"
    public static let byteCount: Int64 = 4_200_000
    public static let archive = "archive.zip"
    /// Photo and video names with the upper case extensions a camera writes, and a PNG.
    public static let cameraPhoto = "a.HEIC"
    public static let screenshot = "a.png"
    public static let cameraClip = "a.MOV"
    public static let dotFile = ".env"
    public static let letter = "letter.docx"
}

public enum TestPath {
    public static let root = ""
    /// A folder two levels below the root.
    public static let filesDocuments = "Files/Documents"
    /// The Docs folder as a lowercase cache path.
    public static let docsLowercase = "docs"
    /// A photo inside Photos, pinned on its own in the Offline tab tests.
    public static let photosPhoto = "Photos/a.jpg"
    public static let docsNote = "Docs/n.txt"
    public static let docsNotes = "Docs/notes.txt"
    /// A file inside Docs that does not exist yet.
    public static let docsNew = "Docs/new.txt"
    /// A nested photo folder.
    public static let photos2026 = "Photos/2026"
    /// A folder three levels deep.
    public static let mediaPhotos2024 = "Media/Photos/2024"
    /// A folder two levels deep.
    public static let mediaPhotos = "Media/Photos"
    /// A sibling folder under Documents.
    public static let documentsWork = "Documents/Work"
    /// A Docs folder under a Home root.
    public static let homeDocs = "Home/Docs"
    public static let documentsReports = "Documents/Reports"
    public static let docsTrips = "Docs/Trips"
    public static let docsAText = "Docs/a.txt"
    public static let personalSpace = "personal"
    public static let receivedShare = "share/CEDGWfwhCZ"
    public static let otherReceivedShare = "share/Other"
}
