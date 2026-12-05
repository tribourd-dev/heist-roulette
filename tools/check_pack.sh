#!/usr/bin/env bash
# What would actually ship (Phase 9): export the Windows preset's .pck (no export
# templates needed) and fail if it holds anything dev-only, a secret, or the
# offline AI's binaries (local_ai/ goes beside the .exe, #383). CI runs
# it after tools/check.sh. Code under scripts/dev/ ships on purpose: it is only
# ever created in debug builds (tests/unit/test_release_safety.gd).
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/lib.sh"
G="$(godot_bin)" || { echo "check_pack: no Godot $GODOT_VERSION"; exit 1; }
OUT="$ROOT/.smoke/pack"
rm -rf "$OUT"; mkdir -p "$OUT"
"$G" --headless --path "$ROOT" --export-pack "Windows" "$OUT/check.pck" > "$OUT/export.log" 2>&1
if [ ! -s "$OUT/check.pck" ]; then
	echo "PACK CHECK FAILED: no pack exported (see $OUT/export.log)"; exit 1
fi
"$(python_bin)" - "$OUT/check.pck" <<'PY'
import re, sys
data = open(sys.argv[1], "rb").read()
# File paths as stored in the pack directory.
paths = set(m.decode("utf-8", "ignore").replace("res://", "") for m in
	re.findall(rb"(?:res://)?(?:[\w.\-]+/)+[\w.\-]+\.(?:gdc|gd|tscn|scn|tres|res|import|po|png|ogg|wav|md|json|cfg|env|txt)", data))
bad_dirs = ("tests/", "tools/", ".claude/", ".smoke/", "addons/gut/gut", "addons/godot_ai", "build/")
# Text inside shipped files that merely names a file (not a file in the pack):
# best-tts's voice_levels.json says which of its own tests generated it.
mentions = {"tests/test_calibrate_voices.gd"}
bad = sorted(p for p in paths if (p.startswith(bad_dirs) or p.endswith(".env")) and p not in mentions)
secrets = [s for s in (b"ingest.sentry.io", b"sntrys_", b"SENTRY_AUTH_TOKEN=") if s in data]
print("pack: %d paths, %.1f MB" % (len(paths), len(data) / 1048576))
if bad:
	print("PACK CHECK FAILED: dev-only files in the pack:", ", ".join(bad[:10]))
	sys.exit(1)
# Offline AI (#383): local_ai/ ships beside the .exe (tools/export.sh), never inside the pack.
ai = sorted(set(m.decode("utf-8", "ignore") for m in
	re.findall(rb"(?:res://)?local_ai/(?:[\w.\-]+/)*[\w.\-]+", data)))
if b"!This program cannot be run in DOS mode" in data:
	ai.append("(a Windows executable or DLL)")
if ai:
	print("PACK CHECK FAILED: local_ai binaries in the pack:", ", ".join(ai[:10]))
	sys.exit(1)
if secrets:
	print("PACK CHECK FAILED: secret-looking text in the pack:", secrets)
	sys.exit(1)
print("PACK CHECK PASSED")
PY
