#!/usr/bin/env bash
# Installs the GodotSteam GDExtension (Godot 4.4+) into addons/godotsteam.
# The game runs fine without it; with it, Steam achievements, rich presence,
# the overlay and Remote Play Together invites light up.
# Source: Godot Asset Library entry "GodotSteam GDExtension 4.4+" (MIT).
set -euo pipefail
cd "$(dirname "$0")/.."
ASSET_ID=2445
URL=$(curl -sSL "https://godotengine.org/asset-library/api/asset/$ASSET_ID" | python3 -c "import json,sys; print(json.load(sys.stdin)['download_url'])")
echo "Downloading $URL"
TMP=$(mktemp -d)
curl -sSL -o "$TMP/godotsteam.zip" "$URL"
unzip -q "$TMP/godotsteam.zip" -d "$TMP/x"
SRC=$(find "$TMP/x" -type d -path '*addons/godotsteam' | head -1)
[ -n "$SRC" ] || { echo "addons/godotsteam not found in download"; exit 1; }
rm -rf addons/godotsteam
mkdir -p addons
cp -r "$SRC" addons/godotsteam
rm -rf "$TMP"
echo "Installed addons/godotsteam. Set steam/app_id in Project Settings (480 = Valve's test app)."
