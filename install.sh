#!/bin/bash
#
# Builds Multi Paste, puts it in ~/Applications and starts it. Run it again to update.
# ./uninstall.sh removes it.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$HOME/Applications/MultiPaste.app"
BUNDLE_ID="com.multipaste.app"
DATA="$HOME/Library/Application Support/MultiPaste"
KEYCHAIN="$DATA/signing.keychain-db"
PASSWORD_FILE="$DATA/signing-password"

say() { printf '\033[1m==>\033[0m %s\n' "$*"; }

signing_identity() { security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -Eo '[0-9A-F]{40}' | head -1; }

# macOS remembers the Accessibility permission by who signed the app. This makes a certificate, once, that every
# later build is signed with, so updating doesn't lose the permission. It lives in its own keychain, only on this
# Mac. Your login keychain isn't touched and nothing is marked as trusted.
make_identity() {
  local work="$BUILD/identity" password
  mkdir -p "$DATA" "$work" && chmod 700 "$DATA" "$work" || return 1
  rm -f "$KEYCHAIN" "$PASSWORD_FILE"
  password="$(/usr/bin/openssl rand -hex 24)" || return 1
  (umask 077 && printf '%s' "$password" > "$PASSWORD_FILE") || return 1
  cat > "$work/cert.cnf" <<'CNF_EOF'
[req]
distinguished_name = name
x509_extensions = usage
prompt = no
[name]
CN = Multi Paste (made on this Mac)
[usage]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF_EOF
  # Apple's own openssl: files from newer versions can't be imported by the security command.
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -config "$work/cert.cnf" \
    -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null &&
  /usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" \
    -out "$work/identity.p12" -passout "file:$PASSWORD_FILE" &&
  security create-keychain -p "$password" "$KEYCHAIN" &&
  security set-keychain-settings "$KEYCHAIN" &&
  security import "$work/identity.p12" -k "$KEYCHAIN" -P "$password" -T /usr/bin/codesign >/dev/null &&
  security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$KEYCHAIN" >/dev/null 2>&1
}

sign() {
  if [ -z "$(signing_identity)" ]; then make_identity || return 1; fi
  security unlock-keychain -p "$(cat "$PASSWORD_FILE")" "$KEYCHAIN" &&
  codesign --force --keychain "$KEYCHAIN" --sign "$(signing_identity)" "$1"
}

# What macOS compares to decide whether this is still the app you gave permission to.
identity_of() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/.*designated => //p'; }

# (swiftc itself always exists: without the tools it's a stub that fails.)
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Apple's command line tools are missing. Run 'xcode-select --install', then run this script again." >&2
  exit 1
fi

say "Compiling…"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx14.0" \
  -o "$BUILD/MultiPaste" "$HERE/ClipHistory.swift" "$HERE/ClipRow.swift" "$HERE/main.swift"

say "Installing $APP"
pkill -x MultiPaste >/dev/null 2>&1 || true
BEFORE="$(identity_of "$APP" || true)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BUILD/MultiPaste" "$APP/Contents/MacOS/MultiPaste"
cat > "$APP/Contents/Info.plist" <<PLIST_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Multi Paste</string>
  <key>CFBundleDisplayName</key><string>Multi Paste</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>MultiPaste</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST_EOF
if ! sign "$APP" 2>/dev/null; then
  say "Couldn't make a signing certificate, so you'll have to allow Accessibility again after each update."
  codesign --force --sign - "$APP"
fi

# If the identity changed, the old Accessibility entry still looks switched on in System Settings but does
# nothing. Remove it and let the app ask again.
if [ "$BEFORE" != "$(identity_of "$APP")" ]; then
  tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
  say "Click the icon and allow Accessibility so Multi Paste can paste for you."
fi

open "$APP"
say "Done. Look for the clipboard icon in the menu bar."
