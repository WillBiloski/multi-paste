# Multi Paste

Copy several things on your Mac, then choose which one to paste.

## About

A Mac normally remembers only the last thing you copied. Multi Paste adds a clipboard icon to the menu bar that remembers the last 20 things you copied, plus anything you pin. Click the icon or press ⇧⌘V, pick one, and it's pasted where you were typing.

* **⌘V works as it always has.** It pastes the last thing you copied. Picking something from the list is for that one paste only.
* **Saves more than text.** Formatted text, links, images and files work too, and screenshots show a preview.
* **Pins.** Keep things you paste often, like an address or a snippet, at the top of the list.
* **Private.** Copies are kept in memory, never sent anywhere, and forgotten after 5 minutes or a time you choose. Only what you pin is saved to a file.
* **Small.** Three Swift files, no dependencies.

## Download

You need a Mac with macOS 14 or later. It was built and tested on macOS 27.

**With git:**

```bash
git clone https://github.com/WillBiloski/multi-paste.git
cd multi-paste
```

**Without git:** open [github.com/WillBiloski/multi-paste](https://github.com/WillBiloski/multi-paste), choose **Code → Download ZIP**, and double-click the ZIP to unpack it. Then open Terminal and run:

```bash
cd ~/Downloads/multi-paste-main
```

## Install

1. If you've never installed Apple's free command line tools, run this and follow the prompts:

   ```bash
   xcode-select --install
   ```

2. Build and start Multi Paste:

   ```bash
   bash install.sh
   ```

   A clipboard icon appears in the menu bar. The app itself is in the `Applications` folder inside your home folder.

3. Click the icon and choose **Allow Accessibility to paste on click…**, then switch on Multi Paste. It needs this to press ⌘V for you.

4. To start it automatically, click the icon and choose **Open at Login**.

**Update:** run `git pull` in the folder, or download the ZIP again, then run `bash install.sh`. Your pins, settings and permissions are kept.

**Uninstall:** run `bash uninstall.sh`. This deletes your pins too.

## Use

| Do this | To |
| --- | --- |
| Copy as usual | Save it |
| Click the icon, then an item | Paste that item, this once |
| Click the pin that appears when you point at an item | Keep it at the top of the list, even after a restart. Click again to unpin |
| Click the ✕ in the item's corner | Delete just that item |
| Clear Recent | Delete everything that isn't pinned |
| Delete Copies After | Choose how long copies are kept: 1 minute to 1 hour, or until you quit |

### Keyboard shortcuts

Point at **Keyboard Shortcuts** in the list to see these at any time.

| Keys | What they do |
| --- | --- |
| ⇧⌘V | Open the list from any app |
| ⌘V | Paste the last thing you copied |
| 1–9 | Paste the item with that number |
| ↑ ↓, then ↩ | Choose an item, then paste it |
| ⇧ | Hold while picking or clicking to paste plain text, without fonts, colors or links |
| ⌥ | Hold while picking or clicking to copy without pasting. ⌘V then pastes that item until you copy something else |
| esc | Close the list |
| ⌘Q | Quit Multi Paste, while the list is open |

## Good to know

* **Can't see the icon?** On a full menu bar, macOS hides icons that don't fit. ⌘-drag icons to reorder them, or press ⇧⌘V, which works even when the icon is hidden.
* **Passwords:** copies that password managers mark as private are not saved. Passwords copied from anywhere else are, until they expire or you delete them.
* **Deleted or expired copies** leave the list, but the last thing you copied stays on the normal clipboard, so ⌘V still pastes it.
* **Pins** are saved, unencrypted, in `~/Library/Application Support/MultiPaste/pins.plist`, which only your account can read. Don't pin passwords.
* **⇧⌘V already does something in some apps,** such as pasting without formatting in Chrome. Multi Paste takes it over everywhere. To use another shortcut, edit `registerHotKey` in `main.swift` and install again.
* **After picking an item,** your last copy is back on the clipboard one second later.
* **Without the Accessibility permission,** picking an item puts it on the clipboard and you press ⌘V yourself.
* **Signing:** the first install makes a certificate, only on your Mac, and signs the app with it. That's how macOS knows an update is still the same app. It's in the same folder as the pins. Any program running under your account could use it to pass itself off as Multi Paste, so treat it like your other private files.
* To preview an image file from your Desktop, Documents or Downloads, macOS may ask once to allow access to that folder.
* Pasting presses the V key of a QWERTY layout. On other layouts, ⌥-click and paste yourself.

## Files

| File | What it is |
| --- | --- |
| `main.swift` | The menu bar icon, the menu and pasting |
| `ClipRow.swift` | How one item in the list looks and reacts to the mouse |
| `ClipHistory.swift` | Saving, pinning and restoring copies |
| `test.sh`, `tests/` | Tests for `ClipHistory.swift` |
| `install.sh`, `uninstall.sh` | Set up, remove |

## License

[MIT](LICENSE). Free to use, change and share.
