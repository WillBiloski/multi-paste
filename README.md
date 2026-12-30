# Multi Paste

A Mac menu bar app that remembers the last 20 things you copied. Click the clipboard icon, pick one, and it's pasted where you were typing.

## Install

```bash
./install.sh
```

This builds the app (it needs Apple's free command line tools), puts it in `~/Applications/MultiPaste.app` and starts it.

The first time you pick something, macOS asks for **Accessibility** permission. Multi Paste needs it to press ⌘V for you. Until you allow it, picking something only puts it on the clipboard, and you press ⌘V yourself.

## Use

| Do this | To |
| --- | --- |
| Copy as usual | Save it. Text, formatted text, links, images and files all work |
| Click the icon, then an item | Paste it |
| Click the icon, then press 1–9 | Paste one of the nine newest |
| ⌥-click an item | Put it on the clipboard without pasting |
| Clear All | Forget everything saved |
| Open at Login | Start automatically |

## Good to know

* The list is kept in memory only. Quitting or restarting your Mac clears it.
* Copies that password managers mark as private are not saved. Passwords copied from anywhere else are, so use Clear All.
* **Can't see the icon?** On a full menu bar, macOS hides icons that don't fit. ⌘-drag icons to reorder them.
* **Updating:** run `./install.sh` again. macOS treats each build as a new app, so you'll need to allow Accessibility again.
* Pasting presses the V key of a QWERTY layout. On other layouts, ⌥-click and paste yourself.

## Files

| File | What it is |
| --- | --- |
| `main.swift` | The menu bar icon, the menu and pasting |
| `ClipHistory.swift` | Saving and restoring copies |
| `test.sh`, `tests/` | Tests for `ClipHistory.swift` |
| `install.sh`, `uninstall.sh` | Set up, remove |
