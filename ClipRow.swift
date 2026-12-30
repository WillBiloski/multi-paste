import AppKit

/// One saved copy in the menu. Ordinary menu items can't contain buttons, so this draws the whole row itself.
final class ClipRow: NSView {
    private static let width: CGFloat = 420
    private let onPick: (NSEvent.ModifierFlags) -> Void
    private let onPin: () -> Void
    private let onDelete: () -> Void
    private let title: NSTextField
    private let number: NSTextField
    private let pinButton: NSButton
    private let deleteButton: NSButton

    /// Set by the menu when the mouse or the arrow keys reach this row.
    var isHighlighted = false {
        didSet { if isHighlighted != oldValue { showHighlight() } }
    }

    init(clip: Clip, icon: NSImage?, number: Int?, pinned: Bool, indent: CGFloat,
         onPick: @escaping (NSEvent.ModifierFlags) -> Void, onPin: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.onPick = onPick
        self.onPin = onPin
        self.onDelete = onDelete
        title = NSTextField(labelWithString: clip.title)
        self.number = NSTextField(labelWithString: number.map(String.init) ?? "")
        pinButton = Self.button(pinned ? "pin.slash" : "pin", pinned ? "Unpin" : "Pin")
        deleteButton = Self.button("xmark", "Delete")

        let height = max(24, (icon?.size.height ?? 0) + 8)
        super.init(frame: NSRect(x: 0, y: 0, width: Self.width, height: height))
        autoresizingMask = .width
        toolTip = clip.text.map { String($0.prefix(1000)) }

        // The buttons sit in the top right corner, the number next to them.
        var right = Self.width - 12
        for (button, action) in [(deleteButton, #selector(deleteClicked)), (pinButton, #selector(pinClicked))] {
            button.frame = NSRect(x: right - 18, y: height - 21, width: 18, height: 18)
            button.autoresizingMask = .minXMargin
            button.target = self
            button.action = action
            addSubview(button)
            right -= 20
        }
        self.number.alignment = .right
        self.number.font = .menuFont(ofSize: 0)
        self.number.frame = NSRect(x: right - 18, y: height - 20, width: 14, height: 16)
        self.number.autoresizingMask = .minXMargin
        addSubview(self.number)
        right -= 24

        var left = indent
        if let icon {
            let view = NSImageView(image: icon)
            view.frame = NSRect(x: left, y: (height - icon.size.height) / 2, width: icon.size.width, height: icon.size.height)
            addSubview(view)
            left += icon.size.width + 8
        }
        title.font = .menuFont(ofSize: 0)
        left -= 2 // Labels have a small built-in margin.
        if height > 60 {
            // Next to a picture there's room below the buttons, so a long file name can wrap.
            title.maximumNumberOfLines = 3
            title.cell?.wraps = true
            title.cell?.truncatesLastVisibleLine = true
            let room = NSSize(width: Self.width - 14 - left, height: 48)
            let size = title.cell?.cellSize(forBounds: NSRect(origin: .zero, size: room)) ?? room
            title.frame = NSRect(x: left, y: (height - size.height) / 2, width: room.width, height: size.height)
        } else {
            title.lineBreakMode = .byTruncatingTail
            title.frame = NSRect(x: left, y: (height - 16) / 2, width: right - left, height: 16)
        }
        title.autoresizingMask = .width
        addSubview(title)

        setAccessibilityElement(true)
        setAccessibilityRole(.menuItem)
        setAccessibilityLabel(clip.title)
        showHighlight()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private static func button(_ symbol: String, _ label: String) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)!
            .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))!
        let button = NSButton(image: image, target: nil, action: nil)
        button.isBordered = false
        button.toolTip = label
        return button
    }

    private func showHighlight() {
        title.textColor = isHighlighted ? .selectedMenuItemTextColor : .labelColor
        number.textColor = isHighlighted ? .selectedMenuItemTextColor : .tertiaryLabelColor
        deleteButton.contentTintColor = isHighlighted ? .selectedMenuItemTextColor : .tertiaryLabelColor
        pinButton.contentTintColor = .selectedMenuItemTextColor
        pinButton.isHidden = !isHighlighted
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard isHighlighted else { return }
        NSColor.selectedContentBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 8, yRadius: 8).fill()
    }

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onPick(event.modifierFlags) }
    }

    override func accessibilityPerformPress() -> Bool { onPick([]); return true }

    @objc private func pinClicked() { onPin() }
    @objc private func deleteClicked() { onDelete() }
}
