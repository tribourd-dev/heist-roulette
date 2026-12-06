#!/usr/bin/env bash
# High Street clipping audit (tools/hs_clip_audit.gd): builds the level headless, prints every prop that cuts
# into a wall, a floor, a ceiling, a doorway, a stair run or another prop, or floats, and fails if a room
# outside the audit's IN_FLUX list has one. Log: .smoke/hs_clip_audit.log (lines start `[hs-clip]`).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"
mkdir -p .smoke
LOG=.smoke/hs_clip_audit.log
"$(godot_bin)" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= \
	-gtest=res://tests/unit/test_high_street_clipping.gd -glog=1 -gexit > "$LOG" 2>&1
rc=$?
grep "\[hs-clip\]" "$LOG" || true
if grep -q "SCRIPT ERROR" "$LOG"; then rc=1; fi
if [ "$rc" -eq 0 ]; then echo "HS CLIP AUDIT PASSED"; else echo "HS CLIP AUDIT FAILED (see $LOG)"; fi
exit "$rc"
