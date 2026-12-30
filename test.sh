#!/bin/bash
# Checks the clipboard logic. Doesn't touch your real clipboard.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
swiftc -swift-version 5 -o "$BUILD/tests" ClipHistory.swift tests/main.swift
"$BUILD/tests"
