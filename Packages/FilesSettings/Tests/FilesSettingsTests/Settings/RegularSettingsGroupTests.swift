#if os(iOS)
    @testable import FilesSettings
    import Testing

    @MainActor
    struct RegularSettingsGroupTests {
        @Test("Every page is listed once; Info is spread over Support, Legal and the footer")
        func everyPageIsListedOnce() {
            let listed = RegularSettingsGroup.visible(isAdmin: true).flatMap(\.categories)

            #expect(listed.count == Set(listed).count)
            #expect(Set(listed) == Set(SettingsCategory.allCases).subtracting([.about]))
        }

        @Test("Someone who is not an admin sees no admin page")
        func adminPagesNeedAnAdmin() {
            let listed = RegularSettingsGroup.visible(isAdmin: false).flatMap(\.categories)

            #expect(Set(listed).isDisjoint(with: SettingsCategory.admin))
            #expect(listed.contains(.serverInfo))
        }
    }
#endif
