# Multi Paste

Copy several things on your Mac, then choose which one to paste.

## About

A Mac normally remembers only the last thing you copied. Multi Paste adds a clipboard icon to the menu bar that remembers everything you copied in the last 5 minutes, up to 20 things. Click the icon, pick one, and it's pasted where you were typing.

* **⌘V works as it always has.** It pastes the last thing you copied. Picking something from the icon is for that one paste only.
* **Saves more than text.** Formatted text, links, images and files work too, and screenshots show a preview.
* **Private.** The list is kept in memory, never written to disk or sent anywhere, and each copy is forgotten after 5 minutes.
* **Small.** Two Swift files, nothing else to install.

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

**Update:** get the latest files and run `bash install.sh` again. macOS treats each build as a new app, so repeat step 3.

**Uninstall:** run `bash uninstall.sh`.

## Use

| Do this | To |
| --- | --- |
| Copy as usual | Save it |
| Press ⌘V | Paste the last thing you copied |
| Click the icon, then an item | Paste that item, this once |
| Click the icon, then press 1–9 | Paste one of the nine newest |
| ⌥-click an item | Put it on the clipboard without pasting, so ⌘V pastes it until you copy something else |
| Clear All | Forget everything saved |

## Good to know

* **Can't see the icon?** On a full menu bar, macOS hides icons that don't fit. ⌘-drag icons to reorder them.
* **Passwords:** copies that password managers mark as private are not saved. Passwords copied from anywhere else are, until they expire or you choose Clear All.
* **After 5 minutes** a copy leaves the list, but the last thing you copied stays on the normal clipboard. To change the time, edit `lifetime` in `ClipHistory.swift` and install again.
* **After picking an item,** your last copy is back on the clipboard one second later.
* **Without the Accessibility permission,** picking an item puts it on the clipboard and you press ⌘V yourself.
* To preview an image file from your Desktop, Documents or Downloads, macOS may ask once to allow access to that folder.
* Pasting presses the V key of a QWERTY layout. On other layouts, ⌥-click and paste yourself.

## Files

| File | What it is |
| --- | --- |
| `main.swift` | The menu bar icon, the menu and pasting |
| `ClipHistory.swift` | Saving and restoring copies |
| `test.sh`, `tests/` | Tests for `ClipHistory.swift` |
| `install.sh`, `uninstall.sh` | Set up, remove |

## License

[MIT](LICENSE). Free to use, change and share.
