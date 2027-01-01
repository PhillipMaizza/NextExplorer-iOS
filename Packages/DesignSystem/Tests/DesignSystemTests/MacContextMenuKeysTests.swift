#if os(macOS)
    @testable import DesignSystem
    import Testing

    @MainActor
    @Suite("Mac context menu keys")
    struct MacContextMenuKeysTests {
        private func keys(enabled: [Int], disabled: [Int] = [], submenus: [Int] = []) -> MacContextMenuKeys {
            let keys = MacContextMenuKeys()
            for index in enabled {
                keys.register(index, isEnabled: true, isSubmenu: submenus.contains(index)) {}
            }
            for index in disabled {
                keys.register(index, isEnabled: false) {}
            }
            return keys
        }

        @Test("the arrows start at the near end and wrap past the far one", arguments: [(1, 0), (-1, 2)])
        func arrowsWrap(step: Int, start: Int) {
            let keys = keys(enabled: [0, 1, 2])
            keys.move(by: step)
            #expect(keys.highlighted == start)
            keys.move(by: step)
            keys.move(by: step)
            keys.move(by: step)
            #expect(keys.highlighted == start)
        }

        @Test("disabled rows are skipped, also from a hovered disabled row")
        func skipsDisabled() {
            let keys = keys(enabled: [0, 2, 4], disabled: [1, 3])
            keys.move(by: 1)
            keys.move(by: 1)
            #expect(keys.highlighted == 2)
            keys.hover(3, isOver: true)
            keys.move(by: 1)
            #expect(keys.highlighted == 4)
        }

        @Test("leaving a row clears it, leaving a submenu row keeps it")
        func hoverExit() {
            let keys = keys(enabled: [0, 1], submenus: [1])
            keys.hover(0, isOver: true)
            keys.hover(0, isOver: false)
            #expect(keys.highlighted == nil)
            keys.hover(1, isOver: true)
            keys.hover(1, isOver: false)
            #expect(keys.highlighted == 1)
            #expect(keys.isSubmenuHighlighted)
        }

        @Test("a new submenu highlights its first row once its rows register")
        func firstRowAfterRegister() {
            let keys = MacContextMenuKeys()
            keys.highlightFirstRow()
            keys.register(2, isEnabled: true) {}
            keys.register(1, isEnabled: true) {}
            #expect(keys.highlighted == 1)
        }

        @Test("return runs the highlighted row only")
        func activate() {
            var ran: [Int] = []
            let keys = MacContextMenuKeys()
            keys.register(0, isEnabled: true) { ran.append(0) }
            keys.register(1, isEnabled: true) { ran.append(1) }
            keys.activate()
            keys.move(by: -1)
            keys.activate()
            #expect(ran == [1])
        }
    }
#endif
