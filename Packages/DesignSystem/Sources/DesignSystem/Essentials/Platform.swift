public enum Platform {
    #if os(macOS)
        public static let isMac = true
    #else
        public static let isMac = false
    #endif
}
