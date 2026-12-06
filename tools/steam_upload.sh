#!/usr/bin/env bash
# Upload the exported builds to Steam with SteamPipe.
#
#   1. Export builds:   mkdir -p build/{web,windows,linux,macos} && touch build/.gdignore
#                       for p in Windows Linux macOS; do godot --headless --path . --export-release "$p"; done
#   2. Fill steam/steam.env (see steam/steam.env.example)
#   3. Install steamcmd (https://partner.steamgames.com/doc/sdk/uploading)
#   4. STEAM_USERNAME=your_builder_account tools/steam_upload.sh "v0.4 playtest"
#
# Use a dedicated Steam account with only build-upload permissions, as Valve recommends.
set -euo pipefail
cd "$(dirname "$0")/.."
DESC="${1:-$(git rev-parse --short HEAD 2>/dev/null || echo manual) build}"
: "${STEAM_USERNAME:?Set STEAM_USERNAME to your Steamworks build account}"
[ -f steam/steam.env ] || { echo "Missing steam/steam.env (copy steam/steam.env.example)"; exit 1; }
# shellcheck disable=SC1091
source steam/steam.env

ROOT="$(pwd)"
CONTENT="$ROOT/build/steam_content"
SCRIPTS="$ROOT/build/steam_scripts"
rm -rf "$CONTENT" "$SCRIPTS"
mkdir -p "$CONTENT/windows" "$CONTENT/linux" "$CONTENT/macos" "$SCRIPTS" "$ROOT/build/steam_output"

cp -r build/windows/. "$CONTENT/windows/"
cp -r build/linux/. "$CONTENT/linux/"
# Godot exports macOS as a zip containing the .app bundle; Steam wants the bundle.
unzip -q -o build/macos/*.zip -d "$CONTENT/macos/"
# Steam needs steam_appid.txt only for local testing, never in shipped depots.
find "$CONTENT" -name steam_appid.txt -delete

for f in steam/build/*.vdf; do
  sed -e "s|__APP_ID__|$APP_ID|g" -e "s|__DESC__|$DESC|g" \
      -e "s|__CONTENT_ROOT__|$CONTENT|g" -e "s|__BUILD_OUTPUT__|$ROOT/build/steam_output|g" \
      -e "s|__SET_LIVE__|${SET_LIVE:-}|g" -e "s|__DEPOT_WINDOWS__|$DEPOT_WINDOWS|g" \
      -e "s|__DEPOT_LINUX__|$DEPOT_LINUX|g" -e "s|__DEPOT_MACOS__|$DEPOT_MACOS|g" \
      "$f" > "$SCRIPTS/$(basename "$f")"
done

steamcmd +login "$STEAM_USERNAME" +run_app_build "$SCRIPTS/app_build.vdf" +quit
echo "Uploaded. Set the build live in Steamworks > SteamPipe > Builds."
