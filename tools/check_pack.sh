#!/usr/bin/env bash
# What would actually ship (Phase 9): export the Windows preset's .pck (no export
# templates needed) and fail if it holds anything dev-only or a secret. CI runs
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
bad_dirs = ("tests/", "tools/", ".claude/", ".smoke/", "addons/gut/gut", "build/")
bad = sorted(p for p in paths if p.startswith(bad_dirs) or p.endswith(".env"))
secrets = [s for s in (b"ingest.sentry.io", b"sntrys_", b"SENTRY_AUTH_TOKEN=") if s in data]
print("pack: %d paths, %.1f MB" % (len(paths), len(data) / 1048576))
if bad:
	print("PACK CHECK FAILED: dev-only files in the pack:", ", ".join(bad[:10]))
	sys.exit(1)
if secrets:
	print("PACK CHECK FAILED: secret-looking text in the pack:", secrets)
	sys.exit(1)
print("PACK CHECK PASSED")
PY
