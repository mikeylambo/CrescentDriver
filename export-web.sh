#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

version="4.7.2"
release="https://github.com/godotengine/godot-builds/releases/download/$version-stable"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/share"
mkdir -p "$XDG_DATA_HOME/godot/export_templates/$version.stable" build/web

engine="${GODOT_BIN:-}"
if [[ -z "$engine" ]]; then
    curl -fsSL --retry 3 "$release/Godot_v$version-stable_linux.x86_64.zip" -o "$work/engine.zip"
    unzip -q "$work/engine.zip" -d "$work"
    engine="$work/Godot_v$version-stable_linux.x86_64"
fi

template="$XDG_DATA_HOME/godot/export_templates/$version.stable/web_nothreads_release.zip"
if [[ -n "${GODOT_WEB_TEMPLATE:-}" ]]; then
    cp "$GODOT_WEB_TEMPLATE" "$template"
else
    curl -fsSL --retry 3 "$release/Godot_v$version-stable_export_templates.tpz" -o "$work/templates.tpz"
    unzip -p "$work/templates.tpz" templates/web_nothreads_release.zip > "$template"
fi

"$engine" --headless --editor --import
"$engine" --headless --script res://tests/run_gates.gd
"$engine" --headless --fixed-fps 60 --script res://tests/feel/feel_harness.gd
"$engine" --headless --export-release Web build/web/index.html
for extension in html js wasm pck; do
    test -s "build/web/index.$extension"
done
"$engine" --headless --main-pack "$PWD/build/web/index.pck" --script "$PWD/tests/test_exported_player.gd"
