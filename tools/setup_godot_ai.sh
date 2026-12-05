#!/usr/bin/env bash
# Godot AI (hi-godot/godot-ai) for Claude Code: lets Claude edit scenes and nodes in the
# OPEN Godot editor over MCP. Developer tool only (owner, 2026-12-05). Safe to re-run.
# See docs/GODOT_AI_SETUP.md. Pinned versions, hashes checked, nothing piped into a shell.
#   1. uv (pinned, from PyPI) for uvx, same pin as tools/setup_blender.sh;
#   2. the editor add-on at addons/godot_ai/ (git-ignored; never shipped: export presets
#      exclude it and tools/check_pack.sh fails if it is in the pack), from the v4.5.0
#      release zip, checked against a hard-coded SHA-256;
#   3. GODOT_AI_DISABLE_TELEMETRY=true as a user environment variable (the editor spawns
#      its own server, which reads the editor's environment);
#   4. the MCP server registered with Claude Code at user scope as `godot-ai`, with the
#      same command the add-on's dock writes (so the dock shows it as configured),
#      telemetry off.
# This script NEVER enables the plugin and never edits project.godot. Enabling it in the
# editor writes `autoload/_mcp_game_helper` and an [editor_plugins] entry into
# project.godot: do not commit those (tools/check_assets.sh fails if you do).
# `tools/setup_godot_ai.sh --remove` undoes steps 2-4. `--force` re-extracts the add-on.
set -euo pipefail

UV_VERSION="0.13.13"
GODOT_AI_VERSION="4.5.0"
GODOT_AI_TAG="v$GODOT_AI_VERSION"               # source commit 9804f2fd79ac3a00d964269803ca793f2fbf90c3
ZIP_ASSET="godot-ai-v4-plugin.zip"              # NOT godot-ai-plugin.zip (that is the v3 to v4 migration stub)
ZIP_SHA256="742ab937469db709c05637f64afdf2824b5c7e2eaccc7e09b1cc157ccb178a8e"
# PyPI godot_ai-4.5.0-py3-none-any.whl fb34e3288e50262c7f1eb0c404dce1c5a0463a2ab2a7a5b5f37d80571947f940
# (documented in docs/DEPENDENCIES.md; uvx fetches it itself, pinned by ==).
HTTP_PORT=8000
WS_PORT=9500

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/addons/godot_ai"
MODE="${1:-install}"
PY="$(command -v python || command -v python3)"
sha256() { "$PY" -I -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$1"; }

if [[ "$MODE" == "--remove" ]]; then
	claude mcp remove godot-ai --scope user >/dev/null 2>&1 || true
	rm -rf "$DEST"
	if command -v powershell >/dev/null; then
		powershell -NoProfile -Command "[Environment]::SetEnvironmentVariable('GODOT_AI_DISABLE_TELEMETRY',\$null,'User')"
	fi
	echo "Removed the add-on folder and the MCP registration."
	echo "By hand if you enabled the plugin: restore project.godot ('git checkout project.godot'), and delete the godot_ai/* editor settings (Editor > Editor Settings)."
	exit 0
fi
[[ "$MODE" == "install" || "$MODE" == "--force" ]] || { echo "usage: $0 [--force|--remove]"; exit 1; }

# 1. uv, pinned.
"$PY" -m pip install --user -q "uv==$UV_VERSION"
SCRIPTS="$("$PY" -c "import sysconfig;print(sysconfig.get_path('scripts','nt_user' if __import__('os').name=='nt' else 'posix_user'))")"
UVX="$SCRIPTS/uvx"; [[ -f "$UVX.exe" ]] && UVX="$UVX.exe"
"$UVX" --version

# 2. The add-on, from the release zip, checked against the pinned hash.
MARK="$DEST/.pinned_sha256"
if [[ "$MODE" != "--force" && -f "$MARK" && "$(cat "$MARK")" == "$ZIP_SHA256" ]] \
	&& grep -q "^version=\"$GODOT_AI_VERSION\"" "$DEST/plugin.cfg" 2>/dev/null; then
	echo "add-on $GODOT_AI_VERSION already in place"
else
	TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
	gh release download "$GODOT_AI_TAG" -R hi-godot/godot-ai -p "$ZIP_ASSET" -D "$TMP"
	got="$(sha256 "$TMP/$ZIP_ASSET")"
	[[ "$got" == "$ZIP_SHA256" ]] || { echo "$ZIP_ASSET hash mismatch ($got): not installing"; exit 1; }
	ZIPW="$TMP/$ZIP_ASSET"; OUTW="$TMP/out"
	if command -v cygpath >/dev/null; then ZIPW="$(cygpath -m "$ZIPW")"; OUTW="$(cygpath -m "$OUTW")"; fi
	"$PY" -I - "$ZIPW" "$OUTW" <<'PY'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
bad = [n for n in z.namelist() if not n.startswith("addons/godot_ai/") or ".." in n.split("/")]
if bad:
    sys.exit("unexpected paths in the zip: %s" % bad[:3])
z.extractall(sys.argv[2])
print("extracted %d files" % len(z.namelist()))
PY
	rm -rf "$DEST"
	mkdir -p "$ROOT/addons"
	mv "$TMP/out/addons/godot_ai" "$DEST"
	printf '%s' "$ZIP_SHA256" > "$MARK"
fi

# 3. Telemetry off for the editor-spawned server (restart Godot to pick it up).
if command -v powershell >/dev/null; then
	powershell -NoProfile -Command "[Environment]::SetEnvironmentVariable('GODOT_AI_DISABLE_TELEMETRY','true','User')"
else
	grep -q GODOT_AI_DISABLE_TELEMETRY ~/.profile 2>/dev/null || echo 'export GODOT_AI_DISABLE_TELEMETRY=true' >> ~/.profile
fi

# 4. The MCP server: the add-on's own attach command (pinned), user scope.
CFG="$DEST/plugin.cfg"; UVX_ARG="$UVX"
if command -v cygpath >/dev/null; then CFG="$(cygpath -m "$CFG")"; UVX_ARG="$(cygpath -m "$UVX")"; fi
JSON="$("$PY" -I - "$CFG" "$UVX_ARG" "$GODOT_AI_VERSION" "$HTTP_PORT" "$WS_PORT" <<'PY'
import json, re, sys
cfg, uvx, ver, http, ws = sys.argv[1:6]
text = open(cfg, encoding="utf-8").read()
def val(key):
    return re.search(r'^%s="([^"]*)"' % key, text, re.M).group(1)
args = ["--isolated", "--no-config", "--no-env-file", "--no-sources", "--no-build",
        "--index-strategy", "first-index", "--keyring-provider", "disabled",
        "--exclude-newer", val("dependency_cutoff"), "--exclude-newer-package", "godot-ai=false",
        "--python", val("python_request"),
        "--index", "https://pypi.org/simple", "--default-index", "https://pypi.org/simple",
        "--find-links", "https://pypi.org/simple/godot-ai/",
        "--link-mode", "copy", "--from", "godot-ai==" + ver, "godot-ai",
        "attach", "--port", http, "--ws-port", ws, "--disable-telemetry"]
print(json.dumps({"type": "stdio", "command": uvx, "args": args,
                  "env": {"GODOT_AI_DISABLE_TELEMETRY": "true", "DISABLE_TELEMETRY": "true"}}))
PY
)"
claude mcp remove godot-ai --scope user >/dev/null 2>&1 || true
claude mcp add-json godot-ai "$JSON" --scope user
claude mcp list 2>&1 | grep -i "^godot-ai" || true
echo "Godot AI $GODOT_AI_VERSION ready. NOT enabled: in the editor, Project > Project Settings > Plugins > Godot AI (never commit the project.godot lines it writes). Restart Godot and Claude Code so they see the telemetry variable and the MCP tools."
