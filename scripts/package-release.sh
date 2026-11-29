#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Packages build/OpenGestures.app for a GitHub release: OpenGestures-<version>.zip, its Ed25519 signature for the
# in-app updater (.sig) and a SHA-256 (.sha256). The signing key is read from the file in $OG_UPDATE_KEY_FILE.
# What is signed: "OpenGestures <version>\n<sha256 of the zip>\n", so a signature cannot move to another version.
# The signature is checked against the public key in Updater.swift before anything is published.
set -eu
PATH=/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin; export PATH
cd "$(dirname "$0")/.."

version=$(cat VERSION)
app=build/OpenGestures.app
out=build/release
zip="$out/OpenGestures-$version.zip"
[ -d "$app" ] || { echo "No $app; run scripts/build-app.sh first." >&2; exit 1; }
[ -n "${OG_UPDATE_KEY_FILE:-}" ] && [ -f "$OG_UPDATE_KEY_FILE" ] || { echo "Set OG_UPDATE_KEY_FILE to the Ed25519 key." >&2; exit 1; }

rm -rf "$out"
mkdir -p "$out"
ditto -c -k --keepParent "$app" "$zip"
hash=$(shasum -a 256 "$zip" | cut -d' ' -f1)
printf '%s  %s\n' "$hash" "OpenGestures-$version.zip" > "$zip.sha256"
# A stable name too, so https://github.com/.../releases/latest/download/OpenGestures.zip always works.
cp "$zip" "$out/OpenGestures.zip"
# macOS's /usr/bin/openssl (LibreSSL) has no Ed25519; sign with CryptoKit, which also checks the result.
swift scripts/sign-update.swift "$OG_UPDATE_KEY_FILE" "$version" "$zip" "$zip.sig" Sources/OpenGestures/Updater.swift
echo "Packaged $zip ($hash)"
