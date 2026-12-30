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
    let custom = NSPasteboard.PasteboardType("com.example.custom")
    copy("old", to: pasteboard); history.poll()
    copy("older app data", to: pasteboard, tag: "com.example.other"); history.poll()
    copy("latest", to: pasteboard, tag: custom.rawValue); history.poll()
    let titles = history.clips.map(\.title)

    history.lend(history.clips[2])
    check(pasteboard.string(forType: .string) == "old", "a picked copy is on the clipboard while it's pasted")
    history.poll(); history.endLoan(); history.poll()
    check(pasteboard.string(forType: .string) == "latest" && pasteboard.types?.contains(custom) == true, "then the latest copy is back, complete")
    check(history.clips.map(\.title) == titles, "and the list hasn't changed")

    history.lend(history.clips[2]); history.lend(history.clips[1]); history.endLoan()
    check(pasteboard.string(forType: .string) == "latest", "two quick picks still end on the latest copy")

    history.lend(history.clips[2]); copy("brand new", to: pasteboard); history.poll(); history.endLoan()
    check(pasteboard.string(forType: .string) == "brand new", "copying right after a pick isn't undone")

    copy("hunter2", to: pasteboard, tag: "org.nspasteboard.ConcealedType"); history.poll()
    history.lend(history.clips[1]); history.endLoan(); history.poll()
    check(pasteboard.string(forType: .string) == "hunter2" && !history.clips.contains { $0.title == "hunter2" }, "a private copy is put back but never listed")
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
    let start = Date()
    copy("old", to: pasteboard); history.poll(now: start)
    copy("new", to: pasteboard); history.poll(now: start + 60)
    history.expire(now: start + 299)
    check(history.clips.count == 2, "keeps copies for just under 5 minutes")
    history.expire(now: start + 300); history.poll(now: start + 300)
    check(history.clips.map(\.title) == ["new"], "forgets a copy after 5 minutes, but not newer ones")

    copy("new", to: pasteboard); history.poll(now: start + 301)
    history.expire(now: start + 400)
    check(history.clips.count == 1, "copying something again restarts its 5 minutes")
    history.select(history.clips[0]); history.expire(now: start + 601); history.poll(now: start + 601)
    check(history.clips.isEmpty, "pasting doesn't, and an expired copy doesn't come back")
}

do {
    let (pasteboard, history) = fresh()
    let shot = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2940, pixelsHigh: 1912, bitsPerSample: 8, samplesPerPixel: 4,
                                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let png = shot.representation(using: .png, properties: [:])!
    func fits(_ image: NSImage?) -> Bool { image.map { $0.size.width > 150 && $0.size.width <= 240 && $0.size.height <= 140 } ?? false }

    pasteboard.clearContents(); pasteboard.setData(png, forType: .png); history.poll()
    check(fits(history.clips[0].preview), "previews a copied screenshot")

    let file = FileManager.default.temporaryDirectory.appendingPathComponent("multipaste-\(UUID()).png")
    try! png.write(to: file); defer { try? FileManager.default.removeItem(at: file) }
    pasteboard.clearContents(); pasteboard.writeObjects([file as NSURL]); history.poll()
    check(fits(history.clips[0].preview) && history.clips[0].title.hasSuffix(".png"), "previews a copied screenshot file")

    copy("words", to: pasteboard); history.poll()
    check(history.clips[0].preview == nil, "text has no preview")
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
