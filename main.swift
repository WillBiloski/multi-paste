import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let history = ClipHistory(pasteboard: .general)
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var endLoan: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // New icons go to the far left, which on a full menu bar means hidden. Ask for a spot 300 points from the
        // right edge the first time. After that macOS remembers wherever you ⌘-drag it. (The key is undocumented.)
        let position = "NSStatusItem Preferred Position MultiPaste"
        if UserDefaults.standard.object(forKey: position) == nil { UserDefaults.standard.set(300, forKey: position) }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "MultiPaste"
        statusItem.button?.image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Multi Paste")
        statusItem.button?.toolTip = "Multi Paste"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.checkClipboard() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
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
        menu.removeAllItems()

        if clipboardBlocked {
            addWarning("Allow clipboard access to save copies…", pane: "Privacy_Pasteboard", to: menu)
        }
        if !AXIsProcessTrusted() {
            addWarning("Allow Accessibility to paste on click…", pane: "Privacy_Accessibility", to: menu)
        }

        if history.clips.isEmpty {
            menu.addItem(.sectionHeader(title: "Nothing copied in the last 5 minutes"))
        } else {
            menu.addItem(.sectionHeader(title: "Click to paste, ⌥-click to only copy"))
            for (index, clip) in history.clips.enumerated() {
                // The first nine can also be picked by pressing 1–9 while the menu is open.
                let item = add(clip.title, #selector(pick), key: index < 9 ? "\(index + 1)" : "", to: menu)
                item.keyEquivalentModifierMask = []
                item.representedObject = clip
                setImage(icon(for: clip), on: item)
                item.toolTip = clip.text.map { String($0.prefix(1000)) }
            }
        }

        menu.addItem(.separator())
        if !history.clips.isEmpty { add("Clear All", #selector(clearAll), to: menu) }
        add("Open at Login", #selector(toggleLogin), to: menu).state = SMAppService.mainApp.status == .enabled ? .on : .off
        add("Quit Multi Paste", #selector(quit), key: "q", to: menu)
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "", to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    private func addWarning(_ title: String, pane: String, to menu: NSMenu) {
        let item = add(title, #selector(openPrivacySettings), to: menu)
        item.representedObject = pane
        setImage(NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning"), on: item)
    }

    private func setImage(_ image: NSImage?, on item: NSMenuItem) {
        item.image = image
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

    @objc private func pick(_ sender: NSMenuItem) {
        guard let clip = sender.representedObject as? Clip else { return }

        // Without permission to press ⌘V, leave the clip on the clipboard so pasting by hand works.
        guard !NSEvent.modifierFlags.contains(.option), askForAccessibility() else {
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

    @objc private func clearAll() { history.clear() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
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
