#!/usr/bin/env bash
# Blender integration for Claude Code (owner, 2026-12-04: every visual asset is
# built in Blender with the blender-skills pack, zero exceptions). Safe to re-run.
# See docs/BLENDER_SETUP.md. Pinned versions; nothing piped into a shell.
#   1. uv (pinned, from PyPI) for uvx;
#   2. the MCP for Blender add-on (ahujasid/blender-mcp, the reviewed commit)
#      installed and enabled in Blender, with Blender's OWN preferences (never
#      --factory-startup with a preferences save: it would wipe them);
#   3. its update check switched off (BLENDERMCP_NO_UPDATE_CHECK=1, user env);
#   4. the blender-mcp MCP server registered with Claude Code (user scope).
# The skills themselves are in this repo (.claude/skills, MIT; see
# .claude/skills/BLENDER_SKILLS_LICENSE). BLENDER=/path/to/blender if it isn't on
# PATH or at D:/Blender/blender.exe.
set -euo pipefail

UV_VERSION="0.13.13"
BLENDER_MCP_VERSION="2.0.0"
ADDON_COMMIT="69efd711b98d028424098e6deeb77f0327e2dcd6"
ADDON_SHA256="$(cat "$(dirname "${BASH_SOURCE[0]}")/blender_addon.sha256" 2>/dev/null || true)"

BLENDER="${BLENDER:-$(command -v blender || echo D:/Blender/blender.exe)}"
[[ -x "$BLENDER" || -f "$BLENDER" ]] || { echo "Blender not found: set BLENDER=/path/to/blender (3.0 or later)"; exit 1; }
echo "Blender: $("$BLENDER" --version 2>/dev/null | head -n 1)"

# 1. uv, pinned.
PY="$(command -v python || command -v python3)"
"$PY" -m pip install --user -q "uv==$UV_VERSION"
SCRIPTS="$("$PY" -c "import sysconfig;print(sysconfig.get_path('scripts','nt_user' if __import__('os').name=='nt' else 'posix_user'))")"
UVX="$SCRIPTS/uvx"; [[ -f "$UVX.exe" ]] && UVX="$UVX.exe"
"$UVX" --version

# 2. The add-on, at the reviewed commit, checked against its hash.
TMP="$(mktemp -d)"
gh api "repos/ahujasid/blender-mcp/contents/addon.py?ref=$ADDON_COMMIT" --jq .content | base64 -d > "$TMP/blender_mcp.py"
if [[ -n "$ADDON_SHA256" ]]; then
	got="$("$PY" -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" "$TMP/blender_mcp.py")"
	[[ "$got" == "$ADDON_SHA256" ]] || { echo "addon.py hash mismatch ($got): not installing"; exit 1; }
fi
WIN_ADDON="$TMP/blender_mcp.py"; command -v cygpath >/dev/null && WIN_ADDON="$(cygpath -m "$WIN_ADDON")"
cat > "$TMP/install.py" <<EOF
import bpy, addon_utils
bpy.ops.preferences.addon_install(filepath=r"$WIN_ADDON", overwrite=True)
bpy.ops.preferences.addon_enable(module="blender_mcp")
bpy.ops.wm.save_userpref()
print("BLENDER_MCP_ENABLED", addon_utils.check("blender_mcp"))
EOF
INSTALL_PY="$TMP/install.py"; command -v cygpath >/dev/null && INSTALL_PY="$(cygpath -m "$INSTALL_PY")"
BLENDERMCP_NO_UPDATE_CHECK=1 "$BLENDER" --background --python "$INSTALL_PY" 2>&1 | grep BLENDER_MCP_ENABLED

# 3. No update check (the pinned, reviewed add-on stays).
if command -v powershell >/dev/null; then
	powershell -NoProfile -Command "[Environment]::SetEnvironmentVariable('BLENDERMCP_NO_UPDATE_CHECK','1','User')"
else
	grep -q BLENDERMCP_NO_UPDATE_CHECK ~/.profile 2>/dev/null || echo 'export BLENDERMCP_NO_UPDATE_CHECK=1' >> ~/.profile
fi

# 4. The MCP server, pinned, user scope (the path is this machine's).
UVX_JSON="$UVX"; command -v cygpath >/dev/null && UVX_JSON="$(cygpath -m "$UVX")"
claude mcp remove blender --scope user >/dev/null 2>&1 || true
claude mcp add-json blender "{\"type\":\"stdio\",\"command\":\"$UVX_JSON\",\"args\":[\"--python\",\"3.12\",\"blender-mcp==$BLENDER_MCP_VERSION\"],\"env\":{\"DISABLE_TELEMETRY\":\"true\"}}" --scope user
claude mcp list 2>&1 | grep -i "^blender" || true
rm -rf "$TMP"
echo "Blender integration ready. Start Blender, open the N-panel's BlenderMCP tab and press Connect; restart Claude Code to load the MCP tools."
