import XCTest
import AppKit
import Carbon

@MainActor final class HotKeyTests: XCTestCase {
    func testNewAndUpgradedPreferencesDefaultToFnV() {
        for modifiers in [nil, optionKey, controlKey] as [Int?] {
            withStoredShortcut(modifiers: modifiers, title: nil) {
                XCTAssertEqual(Preferences.defaults.integer(forKey: "hotkeyCode"), kVK_ANSI_V)
                XCTAssertEqual(Preferences.defaults.integer(forKey: "hotkeyModifiers"), Int(kEventKeyModifierFnMask))
                XCTAssertEqual(ShortcutRecorder(frame: .zero).title, "Fn+V")
            }
        }
    }

    func testExplicitlyRecordedOptionVIsPreserved() {
        withStoredShortcut(modifiers: optionKey, title: "⌥V") {
            XCTAssertEqual(Preferences.defaults.integer(forKey: "hotkeyCode"), kVK_ANSI_V)
            XCTAssertEqual(Preferences.defaults.integer(forKey: "hotkeyModifiers"), optionKey)
            XCTAssertEqual(ShortcutRecorder(frame: .zero).title, "⌥V")
        }
    }

    func testRecorderAcceptsFnWithLetterKeys() throws {
        _ = NSApplication.shared
        let recorder = ShortcutRecorder(frame: .zero)
        let hotkey = HotKey()
        defer { hotkey.stop() }
        var captured: (UInt32, UInt32, String)?
        recorder.onRecorded = { captured = ($0, $1, $2) }

        func key(_ code: Int, _ characters: String, _ flags: NSEvent.ModifierFlags) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: 0, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code)))
        }

        for (letterCode, letter) in [(kVK_ANSI_V, "v"), (kVK_ANSI_J, "j"), (kVK_ANSI_Z, "z")] {
            captured = nil
            recorder.performClick(nil)
            recorder.keyDown(with: try key(letterCode, letter, []))
            XCTAssertNil(captured)
            recorder.keyDown(with: try key(kVK_LeftArrow, "\u{F702}", .function))
            XCTAssertNil(captured)
            recorder.keyDown(with: try key(letterCode, letter, .function))
            let (code, modifiers, title) = try XCTUnwrap(captured, "Fn+\(letter.uppercased()) should be recorded")
            XCTAssertEqual(code, UInt32(letterCode))
            XCTAssertEqual(modifiers, UInt32(kEventKeyModifierFnMask))
            XCTAssertEqual(title, "Fn+\(letter.uppercased())")
            XCTAssertTrue(hotkey.register(code: code, modifiers: modifiers))
        }
    }

    private func withStoredShortcut(modifiers: Int?, title: String?, check: () -> Void) {
        _ = NSApplication.shared
        let defaults = Preferences.defaults
        let keys = ["hotkeyCode", "hotkeyModifiers", "hotkeyTitle"]
        let saved = Bundle.main.bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) } ?? [:]
        defer { for key in keys { defaults.set(saved[key], forKey: key) } }
        defaults.set(modifiers.map { _ in kVK_ANSI_V }, forKey: "hotkeyCode")
        defaults.set(modifiers, forKey: "hotkeyModifiers")
        defaults.set(title, forKey: "hotkeyTitle")
        Preferences.register()
        check()
    }

    func testOptionVRegistrationConflictAndCustomization() {
        _ = NSApplication.shared
        let first = HotKey(), second = HotKey()
        defer { first.stop(); second.stop() }
        XCTAssertTrue(first.register(code: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey)))
        XCTAssertFalse(second.register(code: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey)))
        XCTAssertTrue(first.register(code: UInt32(kVK_ANSI_V), modifiers: UInt32(controlKey | optionKey)))
        XCTAssertTrue(second.register(code: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey)))
    }
}
