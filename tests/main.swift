import AppKit

// Uses private pasteboards, so running the tests never touches your real clipboard.
var failures = 0
func check(_ condition: Bool, _ name: String) {
    print(condition ? "ok    \(name)" : "FAIL  \(name)")
    if !condition { failures += 1 }
}

func fresh() -> (NSPasteboard, ClipHistory) {
    let pasteboard = NSPasteboard.withUniqueName()
    return (pasteboard, ClipHistory(pasteboard: pasteboard))
}

func copy(_ string: String, to pasteboard: NSPasteboard, tag: String? = nil) {
    pasteboard.clearContents()
    let item = NSPasteboardItem()
    item.setString(string, forType: .string)
    if let tag { item.setString("", forType: .init(tag)) }
    pasteboard.writeObjects([item])
}

do {
    let (pasteboard, history) = fresh()
    for word in ["one", "two", "three"] { copy(word, to: pasteboard); history.poll(); history.poll() }
    check(history.clips.map(\.title) == ["three", "two", "one"], "saves several copies once each, newest first")

    history.select(history.clips[2])
    check(pasteboard.string(forType: .string) == "one", "picking an old copy puts it on the clipboard")
    history.poll()
    check(history.clips.map(\.title) == ["three", "two", "one"], "picking doesn't add or reorder anything")

    copy("two", to: pasteboard); history.poll()
    check(history.clips.map(\.title) == ["two", "three", "one"], "copying something again moves it to the top")

    history.clear(); history.poll()
    check(history.clips.isEmpty, "clear empties the list and the current clipboard doesn't come back")
}

do {
    let (pasteboard, history) = fresh()
    for n in 1...30 { copy("\(n)", to: pasteboard); history.poll() }
    check(history.clips.count == ClipHistory.limit && history.clips[0].title == "30", "keeps only the newest \(ClipHistory.limit)")
}

do {
    let (pasteboard, history) = fresh()
    copy("hunter2", to: pasteboard, tag: "org.nspasteboard.ConcealedType"); history.poll()
    check(history.clips.isEmpty, "skips copies marked as passwords")
}

do {
    let (pasteboard, history) = fresh()
    pasteboard.clearContents(); history.poll()
    pasteboard.setString("late", forType: .string); history.poll()
    check(history.clips.map(\.title) == ["late"], "catches a copy that was still being written")
}

do {
    let (pasteboard, history) = fresh()
    let bold = NSAttributedString(string: "bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 12)])
    pasteboard.clearContents(); pasteboard.writeObjects([bold]); history.poll()
    let rtf = pasteboard.data(forType: .rtf)
    copy("other", to: pasteboard); history.poll()
    history.select(history.clips[1])
    check(rtf != nil && pasteboard.data(forType: .rtf) == rtf, "keeps text formatting")
}

do {
    let (pasteboard, history) = fresh()
    let image = NSImage(size: NSSize(width: 40, height: 20), flipped: false) { NSColor.red.setFill(); $0.fill(); return true }
    pasteboard.clearContents(); pasteboard.writeObjects([image]); history.poll()
    check(history.clips.first?.title == "Image, 40 × 20", "saves images")
    copy("other", to: pasteboard); history.poll()
    history.select(history.clips[1])
    check(NSImage(pasteboard: pasteboard)?.size == image.size, "pastes images back")
}

do {
    let (pasteboard, history) = fresh()
    let files = ["/etc/hosts", "/etc/shells"].map { NSURL(fileURLWithPath: $0) }
    pasteboard.clearContents(); pasteboard.writeObjects(files); history.poll()
    check(history.clips.first?.title == "2 files: hosts, shells", "saves several files as one copy")
    copy("other", to: pasteboard); history.poll()
    history.select(history.clips[1])
    let back = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL]
    check(back?.map(\.path) == ["/etc/hosts", "/etc/shells"], "pastes files back")
}

do {
    let (pasteboard, history) = fresh()
    copy("  first\n\n\tsecond  ", to: pasteboard); history.poll()
    check(history.clips[0].title == "first second", "shows multi-line text on one line")
    copy(String(repeating: "x", count: 500), to: pasteboard); history.poll()
    check(history.clips[0].title.count == 60, "shortens long text")
    copy(" \n ", to: pasteboard); history.poll()
    check(history.clips[0].title == "(blank space)", "labels blank text")
}

print(failures == 0 ? "All passed." : "\(failures) failed.")
exit(failures == 0 ? 0 : 1)
