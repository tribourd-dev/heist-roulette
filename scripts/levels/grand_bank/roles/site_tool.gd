class_name GBSiteTool
extends "res://scripts/gameplay/tool_item.gd"
## A tool found on site (vault routes, the Grand Bank's TOOL rooms, spec
## section 3c): one of the van's tool kinds (Tools.DEFS) lying in the level, for
## a crew that brought the wrong one. It is an ordinary tool item: heist.gd
## counts it among its tools (Level.site_tools), so it works on every lock the
## van's does, counts for tool_master, and goes back where it lay on Play again.
## Only taking it can be slower (lost property's tray: 1 s).

## Seconds of hold to take it from where it lay (afterwards, as any tool).
var take_time := PICKUP_TIME


func pickup_time() -> float:
	return take_time if position.is_equal_approx(home) else PICKUP_TIME


## Put tool `tool_id` on floor point `at` (unmirrored), `surface` m up (a
## shelf, a tray), named `node_name`; `t`: a subclass instance to place instead. Returns it.
static func place(lvl: Level, tool_id: String, node_name: String, at: Vector3, surface := 0.0, take := PICKUP_TIME,
		t: GBSiteTool = null) -> GBSiteTool:
	if t == null:
		t = GBSiteTool.new()
	t.name = node_name
	t.tool_id = tool_id
	t.heist = lvl.heist
	t.take_time = take
	t.position = lvl._m(at + Vector3(0, surface + 0.2, 0))
	t.set_meta("site_tool", true)
	lvl.add_child(t, true)
	lvl.site_tools.append(t)
	# Drawn everywhere, like the van's rack: GBDistricts tracking a tool's visuals made
	# the game crash on quit (a segfault in the renderer's cleanup; cause not found), and a tool is a few draws.
	for c in t.find_children("*", "VisualInstance3D", true, false):
		c.set_meta("gb_vis", true)
	return t


## --dev-vault-route-run: the driving player walks to site tool `node_name`
## and takes it (host). Returns it, or null.
static func take_for_run(run, node_name: String) -> GBSiteTool:
	var lvl: Level = run._lvl()
	for t in lvl.site_tools:
		if is_instance_valid(t) and str(t.name) == node_name:
			run.teleport(lvl.to_local(t.global_position) + Vector3(0, -0.2, 0.8))
			await run._frames(2)
			if t.carried_by == 0:
				lvl.heist.drop_item_of(run._p.name.to_int())  # one hand: put down what they hold
				t.carried_by = run._p.name.to_int()
				lvl.heist.heist_event.emit("tool_picked", {"by": t.carried_by, "tool": t.tool_id})
			return t
	return null
