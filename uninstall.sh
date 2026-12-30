#!/bin/bash
# Removes Multi Paste: stops it, deletes the app, its saved icon position and its Accessibility permission.
set -uo pipefail
pkill -x MultiPaste >/dev/null 2>&1 || true
rm -rf "$HOME/Applications/MultiPaste.app"
defaults delete com.multipaste.app >/dev/null 2>&1 || true
tccutil reset Accessibility com.multipaste.app >/dev/null 2>&1 || true
echo "Multi Paste has been removed. (This folder is untouched.)"
