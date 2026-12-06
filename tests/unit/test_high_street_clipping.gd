extends GutTest
## High Street's clipping audit (tools/hs_clip_audit.gd; the owner's rule,
## 2026-12-06): on layout 0 no placed prop crosses a wall, a floor, a ceiling,
## a railing, a door's way, a flight's walking space or another prop deeper
## than 2 cm, and none floats. The report is printed (and saved to
## user://hs_clip_audit.txt) whatever the result. Run it alone:
##   tools/hs_clip_audit.sh

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist


func after_each() -> void:
	HSClipAudit.end()
	if heist != null:
		remove_child(heist)
		heist.free()
		heist = null
	await wait_physics_frames(2)


func test_no_prop_clips_on_layout_0() -> void:
	HSClipAudit.begin()
	heist = HeistScript.new()
	heist.layout_seed = 0
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	await wait_physics_frames(6)  # the signs that look for their wall (WorldSign.on_wall) have found it
	var result := HSClipAudit.run(heist.level)
	var text := HSClipAudit.report(result)
	print(text)
	var f := FileAccess.open("user://hs_clip_audit.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
		f.close()
	assert_gt(int(result.props), 300, "the audit sees the level's props")
	var mine := 0
	for finding: Dictionary in result.findings:
		if not finding.flux:
			mine += 1
	assert_eq(mine, 0, "no clip outside the rooms in flux (%s): see the [hs-clip] lines" % ", ".join(HSClipAudit.IN_FLUX))
