#!/bin/bash
set -euo pipefail

# Writes the winget manifests for one Sonare release, ready for a pull request to
# microsoft/winget-pkgs.
#
#   scripts/winget-manifest.sh 1.9.0                      # hashes the setup on the GitHub release
#   scripts/winget-manifest.sh 1.9.0 path/to/setup.exe    # hashes a local copy instead
#
# The local copy must be byte-for-byte the file on the release (the signed one, once SignPath
# signs releases), or winget's validation fails on the hash.
#
# Output: sonare-frontend/dist/releases/winget/manifests/r/rajankumar/sonare/<version>/, the same
# path as in winget-pkgs. Check it with `winget validate --manifest <that folder>` on Windows,
# then copy the folder into a winget-pkgs fork and open the pull request (or use
# `wingetcreate submit <that folder>`).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR/.."

VERSION="${1:-}"
LOCAL_SETUP="${2:-}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
  echo "Usage: scripts/winget-manifest.sh <version, e.g. 1.9.0> [setup.exe]" >&2
  exit 1
}

ID="rajankumar.sonare"
PUBLISHER="Rajan Kumar"
REPO="https://github.com/Rajan694/sonare"
URL="$REPO/releases/download/v$VERSION/sonare-v$VERSION-setup.exe"
MANIFEST_VERSION="1.10.0"
SCHEMA="https://aka.ms/winget-manifest"

if [ -n "$LOCAL_SETUP" ]; then
  [ -f "$LOCAL_SETUP" ] || { echo "No such file: $LOCAL_SETUP" >&2; exit 1; }
  SHA=$(sha256sum "$LOCAL_SETUP" | cut -d' ' -f1)
  echo "Hashed $LOCAL_SETUP"
else
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  curl -fsSL -o "$tmp" "$URL" || { echo "Couldn't download $URL (is v$VERSION released?)" >&2; exit 1; }
  SHA=$(sha256sum "$tmp" | cut -d' ' -f1)
  echo "Hashed $URL"
fi
SHA=${SHA^^}

# The release date: the tag's date when the tag is here, else today.
RELEASE_DATE=$(git log -1 --format=%cs "v$VERSION" 2>/dev/null || date +%F)

OUT="sonare-frontend/dist/releases/winget/manifests/r/rajankumar/sonare/$VERSION"
mkdir -p "$OUT"

cat > "$OUT/$ID.yaml" <<EOF
# yaml-language-server: \$schema=$SCHEMA.version.$MANIFEST_VERSION.schema.json

PackageIdentifier: $ID
PackageVersion: $VERSION
DefaultLocale: en-US
ManifestType: version
ManifestVersion: $MANIFEST_VERSION
EOF

# Sonare's setup is NSIS ("nullsoft": /S is its silent switch), installs per user without
# admin rights, and writes HKCU\...\Uninstall\Sonare, which is the ProductCode. The app is a
# WebView2 window, so winget installs the runtime first where it's missing.
cat > "$OUT/$ID.installer.yaml" <<EOF
# yaml-language-server: \$schema=$SCHEMA.installer.$MANIFEST_VERSION.schema.json

PackageIdentifier: $ID
PackageVersion: $VERSION
InstallerLocale: en-US
MinimumOSVersion: 10.0.17763.0
InstallerType: nullsoft
Scope: user
InstallModes:
- interactive
- silent
- silentWithProgress
UpgradeBehavior: install
ProductCode: Sonare
ReleaseDate: $RELEASE_DATE
Dependencies:
  PackageDependencies:
  - PackageIdentifier: Microsoft.EdgeWebView2Runtime
AppsAndFeaturesEntries:
- DisplayName: Sonare
  Publisher: $PUBLISHER
  ProductCode: Sonare
Installers:
- Architecture: x64
  InstallerUrl: $URL
  InstallerSha256: $SHA
ManifestType: installer
ManifestVersion: $MANIFEST_VERSION
EOF

cat > "$OUT/$ID.locale.en-US.yaml" <<EOF
# yaml-language-server: \$schema=$SCHEMA.defaultLocale.$MANIFEST_VERSION.schema.json

PackageIdentifier: $ID
PackageVersion: $VERSION
PackageLocale: en-US
Publisher: $PUBLISHER
PublisherUrl: https://github.com/Rajan694
PublisherSupportUrl: $REPO/issues
PrivacyUrl: https://sonare.vip/privacy
Author: $PUBLISHER
PackageName: Sonare
PackageUrl: https://sonare.vip
License: MIT
LicenseUrl: $REPO/blob/main/LICENSE
Copyright: Copyright (c) 2026 $PUBLISHER
ShortDescription: A free music player with synced lyrics, offline downloads and an equalizer.
Description: |-
  Sonare is a free music player for Windows, Linux, Android and the web, with no ads.
  Search millions of songs, albums and artists, or play the music files already on your PC.
  It has synced lyrics, offline downloads, an 8-band equalizer, gapless playback and crossfade.
  A free account syncs favourites, playlists and history across devices; no account is needed to start.
Moniker: sonare
Tags:
- music
- music-player
- lyrics
- equalizer
- offline
- playlists
ReleaseNotesUrl: $REPO/releases/tag/v$VERSION
ManifestType: defaultLocale
ManifestVersion: $MANIFEST_VERSION
EOF

echo "Wrote $OUT:"
ls -1 "$OUT"
