#!/bin/bash
# Removes Multi Paste: stops it, deletes the app, your pins, its settings, its signing certificate and its
# Accessibility permission.
set -uo pipefail
pkill -x MultiPaste >/dev/null 2>&1 || true
rm -rf "$HOME/Applications/MultiPaste.app"
DATA="$HOME/Library/Application Support/MultiPaste"
security delete-keychain "$DATA/signing.keychain-db" >/dev/null 2>&1 || true
rm -rf "$DATA"
defaults delete com.multipaste.app >/dev/null 2>&1 || true
tccutil reset Accessibility com.multipaste.app >/dev/null 2>&1 || true
echo "Multi Paste has been removed. (This folder is untouched.)"
