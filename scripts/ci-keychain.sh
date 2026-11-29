#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# CI only. `import`: puts the release signing identity ($OG_SIGNING_P12 base64, $OG_SIGNING_PASSWORD) into a
# temporary keychain that codesign can use without prompts. `delete`: removes that keychain again.
set -eu
keychain="$RUNNER_TEMP/og-release.keychain-db"
case "${1:-}" in
import)
    password=$(openssl rand -base64 24)
    p12="$RUNNER_TEMP/og-release.p12"
    trap 'rm -f "$p12"' EXIT
    (umask 077; printf '%s' "$OG_SIGNING_P12" | base64 --decode > "$p12")
    security create-keychain -p "$password" "$keychain"
    security set-keychain-settings -lut 3600 "$keychain"
    security unlock-keychain -p "$password" "$keychain"
    security import "$p12" -k "$keychain" -P "$OG_SIGNING_PASSWORD" -T /usr/bin/codesign
    security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" >/dev/null
    security list-keychains -d user -s "$keychain" $(security list-keychains -d user | tr -d '"')
    rm -f "$p12"
    # Self-signed and not trusted: codesign signs with it anyway; find-identity lists it without -v.
    security find-identity -p codesigning "$keychain"
    ;;
delete)
    security delete-keychain "$keychain" 2>/dev/null || true
    ;;
*) echo "usage: ci-keychain.sh import|delete" >&2; exit 2 ;;
esac
