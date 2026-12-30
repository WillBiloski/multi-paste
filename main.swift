import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let timerKey = "deleteAfterSeconds"
    private static let timerChoices: [(title: String, seconds: Int)] = [
        ("1 Minute", 60), ("5 Minutes", 5 * 60), ("15 Minutes", 15 * 60), ("30 Minutes", 30 * 60), ("1 Hour", 60 * 60),
        ("Never (Until Quit)", 0),
    ]

    private let history = ClipHistory(
        pasteboard: .general,
        pinsFile: URL.applicationSupportDirectory.appending(path: "MultiPaste/pins.plist")
    )
    private let menu = NSMenu()
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var hotKey: EventHotKeyRef?
    private var endLoan: DispatchWorkItem?
    private var returnKeys: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [Self.timerKey: 5 * 60])
        history.lifetime = UserDefaults.standard.double(forKey: Self.timerKey)

        // New icons go to the far left, which on a full menu bar means hidden. Ask for a spot 300 points from the
        // right edge the first time. After that macOS remembers wherever you ⌘-drag it. (The key is undocumented.)
        let position = "NSStatusItem Preferred Position MultiPaste"
        if UserDefaults.standard.object(forKey: position) == nil { UserDefaults.standard.set(300, forKey: position) }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "MultiPaste"
        statusItem.button?.image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Multi Paste")
        statusItem.button?.toolTip = "Multi Paste (⇧⌘V)"
        menu.delegate = self
        statusItem.menu = menu

        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.checkClipboard() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        registerHotKey()
    }

    // MARK: Keyboard shortcut

    /// ⇧⌘V from any app. To change it, edit the key and modifiers here.
    private func registerHotKey() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            let delegate = Unmanaged<AppDelegate>.fromOpaque(context!).takeUnretainedValue()
            // Return from the handler first. Showing a menu doesn't finish until the menu closes.
            DispatchQueue.main.async { delegate.showMenuAtMouse() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)

        let status = RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(cmdKey | shiftKey),
                                         EventHotKeyID(signature: 0x4D50_5354, id: 1), GetApplicationEventTarget(), 0, &hotKey)
        if status != noErr { NSLog("Multi Paste: couldn't register ⇧⌘V (%d)", status) }
    }

    /// At the mouse rather than under the icon, because a full menu bar can hide the icon.
    private func showMenuAtMouse() {
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    // MARK: Clipboard access

    /// Newer macOS versions can ask before an app reads what other apps copied. In "Ask" mode that would mean
    /// an alert on every single copy, so hold off and point to the setting from the menu instead.
    private var clipboardBlocked: Bool {
        #if compiler(>=6.1) // Older Xcodes don't know about this setting.
        if #available(macOS 15.4, *) {
            let access = NSPasteboard.general.accessBehavior
            return access == .ask || access == .alwaysDeny
        }
        #endif
        return false
    }

    private func checkClipboard() {
        history.expire()
        if !clipboardBlocked { history.poll() }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        checkClipboard()
        fillMenu()
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        for other in menu.items { (other.view as? ClipRow)?.isHighlighted = other === item }
        // Return picks the highlighted row. Everywhere else in the menu, leave Return to macOS.
        let row = item?.view is ClipRow ? item : nil
        for key in returnKeys {
            key.keyEquivalent = row == nil ? "" : "\r"
            if let row { key.representedObject = row.representedObject }
        }
    }

    private func fillMenu() {
        menu.removeAllItems()

        if clipboardBlocked {
            addWarning("Allow clipboard access to save copies…", pane: "Privacy_Pasteboard")
        }
        if !AXIsProcessTrusted() {
            addWarning("Allow Accessibility to paste on click…", pane: "Privacy_Accessibility")
        }

        if history.pins.isEmpty && history.clips.isEmpty {
            menu.addItem(.sectionHeader(title: "Nothing copied recently"))
        } else {
            menu.addItem(.sectionHeader(title: "Click to paste, ⇧-click for plain text, ⌥-click to only copy"))
        }
        // Pins come first so their numbers stay the same as you copy other things.
        if !history.pins.isEmpty {
            menu.addItem(.sectionHeader(title: "Pinned"))
            for (index, clip) in history.pins.enumerated() { addRow(clip, number: index + 1, pinned: true) }
            if !history.clips.isEmpty { menu.addItem(.sectionHeader(title: "Recent")) }
        }
        for (index, clip) in history.clips.enumerated() {
            addRow(clip, number: history.pins.count + index + 1, pinned: false)
        }

        returnKeys = addHiddenKeys("", clip: nil)

        menu.addItem(.separator())
        if !history.clips.isEmpty { add("Clear Recent", #selector(clearRecent)) }
        let timers = NSMenu()
        for choice in Self.timerChoices {
            let item = NSMenuItem(title: choice.title, action: #selector(setTimer), keyEquivalent: "")
            item.target = self
            item.tag = choice.seconds
            item.state = Int(history.lifetime) == choice.seconds ? .on : .off
            timers.addItem(item)
        }
        let timerItem = NSMenuItem(title: "Delete Copies After", action: nil, keyEquivalent: "")
        timerItem.submenu = timers
        menu.addItem(timerItem)
        add("Open at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        addShortcutList()
        add("Quit Multi Paste", #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    private func addRow(_ clip: Clip, number: Int, pinned: Bool) {
        let item = add(clip.title, #selector(pickByKey))
        item.representedObject = clip
        item.view = ClipRow(
            clip: clip, icon: icon(for: clip), number: number <= 9 ? number : nil, pinned: pinned,
            // The checkmark on Open at Login pushes the text of ordinary items to the right. Line up with them.
            indent: SMAppService.mainApp.status == .enabled ? 30 : 16,
            onPick: { [weak self] modifiers in
                self?.menu.cancelTracking()
                self?.pick(clip, modifiers)
            },
            onPin: { [weak self] in self?.change { try pinned ? $0.unpin(clip) : $0.pin(clip) } },
            onDelete: { [weak self] in self?.change { try $0.delete(clip) } }
        )
        if number <= 9 { addHiddenKeys("\(number)", clip: clip) }
    }

    /// macOS ignores keys on items that draw themselves, so invisible ordinary items handle them instead:
    /// one for the key alone, one with ⇧ and one with ⌥.
    @discardableResult
    private func addHiddenKeys(_ key: String, clip: Clip?) -> [NSMenuItem] {
        [[], .shift, .option].map { (modifiers: NSEvent.ModifierFlags) in
            let item = add("", #selector(pickByKey), key: key)
            item.keyEquivalentModifierMask = modifiers
            item.representedObject = clip
            item.isHidden = true
            item.allowsKeyEquivalentWhenHidden = true
            return item
        }
    }

    /// A submenu, so hovering over it is enough to see every shortcut.
    private func addShortcutList() {
        let shortcuts = [
            ("⇧⌘V", "Open this list from any app"),
            ("⌘V", "Paste the last thing you copied"),
            ("1 – 9", "Paste the item with that number"),
            ("↑ ↓  ↩", "Choose an item, then paste it"),
            ("⇧", "Hold while picking to paste plain text"),
            ("⌥", "Hold while picking to copy without pasting"),
            ("esc", "Close this list"),
            ("⌘Q", "Quit Multi Paste, while this list is open"),
        ]
        let grid = NSGridView(views: shortcuts.map { keys, meaning in
            let keys = NSTextField(labelWithString: keys), meaning = NSTextField(labelWithString: meaning)
            keys.font = .systemFont(ofSize: NSFont.menuFont(ofSize: 0).pointSize, weight: .semibold)
            meaning.font = .menuFont(ofSize: 0)
            return [keys, meaning]
        })
        grid.column(at: 0).xPlacement = .trailing
        grid.columnSpacing = 14
        grid.rowSpacing = 7
        let size = grid.fittingSize
        grid.frame = NSRect(x: 16, y: 8, width: size.width, height: size.height)
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: size.width + 32, height: size.height + 16))
        panel.addSubview(grid)

        let content = NSMenuItem()
        content.view = panel
        let submenu = NSMenu()
        submenu.addItem(content)
        let item = NSMenuItem(title: "Keyboard Shortcuts", action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
    }

    private func addWarning(_ title: String, pane: String) {
        let item = add(title, #selector(openPrivacySettings))
        item.representedObject = pane
        item.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning")
        // Since macOS 27, menus hide images unless told otherwise.
        #if compiler(>=6.4)
        if #available(macOS 27.0, *) { item.preferredImageVisibility = .visible }
        #endif
    }

    private func icon(for clip: Clip) -> NSImage? {
        if let preview = clip.preview { return preview }
        guard let file = clip.files.first else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: file.path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    // MARK: Actions

    @objc private func pickByKey(_ sender: NSMenuItem) {
        guard let clip = sender.representedObject as? Clip else { return }
        pick(clip, sender.keyEquivalentModifierMask)
    }

    /// Takes the modifiers from the click or key itself. Asking what's held right now can still see the ⇧ of ⇧⌘V.
    private func pick(_ clip: Clip, _ modifiers: NSEvent.ModifierFlags) {
        let clip = modifiers.contains(.shift) ? clip.plain : clip

        // Without permission to press ⌘V, leave the clip on the clipboard so pasting by hand works.
        guard !modifiers.contains(.option), askForAccessibility() else {
            history.select(clip)
            return
        }

        endLoan?.cancel()
        history.lend(clip)

        // Opening the menu never takes focus from the app you were in. Just let it finish closing.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cghidEventTap)
            }
        }

        // Then ⌘V goes back to pasting the latest copy. Nothing says when the other app has finished reading the
        // clipboard, so give it a second. Too soon and a slow app would paste the wrong thing.
        let endLoan = DispatchWorkItem { [weak self] in self?.history.endLoan() }
        self.endLoan = endLoan
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: endLoan)
    }

    /// Whether we're allowed to press ⌘V. If not, macOS shows its own prompt and adds the app to the Settings list.
    @discardableResult
    private func askForAccessibility() -> Bool {
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        return AXIsProcessTrustedWithOptions(prompt as CFDictionary)
    }

    /// Pins, unpins or deletes something, then redraws the menu while it's still open.
    private func change(_ edit: (ClipHistory) throws -> Void) {
        do {
            try edit(history)
        } catch {
            menu.cancelTracking()
            show(error)
        }
        fillMenu()
    }

    @objc private func clearRecent() { history.clear() }

    @objc private func setTimer(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.tag, forKey: Self.timerKey)
        history.lifetime = TimeInterval(sender.tag)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            show(error)
        }
    }

    private func show(_ error: Error) {
        NSApp.activate()
        NSAlert(error: error).runModal()
    }

    @objc private func openPrivacySettings(_ sender: NSMenuItem) {
        guard let pane = sender.representedObject as? String,
              let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        if pane == "Privacy_Accessibility" { askForAccessibility() }
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
