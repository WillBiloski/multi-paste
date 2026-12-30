import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let history = ClipHistory(pasteboard: .general)
    private var statusItem: NSStatusItem!
    private var timer: Timer?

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
        guard #available(macOS 15.4, *) else { return false }
        let access = NSPasteboard.general.accessBehavior
        return access == .ask || access == .alwaysDeny
    }

    private func checkClipboard() {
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
            menu.addItem(.sectionHeader(title: "Nothing copied yet"))
        } else {
            menu.addItem(.sectionHeader(title: "Click to paste, ⌥-click to only copy"))
            for (index, clip) in history.clips.enumerated() {
                // The first nine can also be picked by pressing 1–9 while the menu is open.
                let item = add(clip.title, #selector(pick), key: index < 9 ? "\(index + 1)" : "", to: menu)
                item.keyEquivalentModifierMask = []
                item.representedObject = clip
                item.image = icon(for: clip)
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
        item.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning")
    }

    private func icon(for clip: Clip) -> NSImage? {
        let source: NSImage?
        if let file = clip.files.first {
            source = NSWorkspace.shared.icon(forFile: file.path)
        } else if clip.text == nil {
            source = clip.image
        } else {
            source = nil
        }
        guard let source, source.size.width > 0, source.size.height > 0 else { return nil }

        let box = clip.files.isEmpty ? NSSize(width: 64, height: 36) : NSSize(width: 16, height: 16)
        let scale = min(box.width / source.size.width, box.height / source.size.height, 1)
        let size = NSSize(width: source.size.width * scale, height: source.size.height * scale)
        return NSImage(size: size, flipped: false) { rect in
            source.draw(in: rect)
            return true
        }
    }

    // MARK: Actions

    @objc private func pick(_ sender: NSMenuItem) {
        guard let clip = sender.representedObject as? Clip else { return }
        history.select(clip)
        if NSEvent.modifierFlags.contains(.option) { return }

        // Without permission the clip is still on the clipboard, so ⌘V by hand works.
        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        guard AXIsProcessTrustedWithOptions(prompt as CFDictionary) else { return }

        // Opening the menu never takes focus from the app you were in. Just let it finish closing.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cghidEventTap)
            }
        }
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
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
