extends Node
## --dev-route-run (#259): checks every way in of the current target in the
## running game (so it works on an exported build too). For each approach in
## Level.approaches() it opens the gates, sweeps a player capsule along the path
## (ApproachCheck) and prints "[route] <level>/<id> ok" or where it's blocked,
## then shuts the gates again. Ends "[dev-route] done: N/N ways in clear".
## Host only; use --level=ID and --seed=N to pick the layout.

var _heist: Node


static func start(parent: Node, heist: Node) -> void:
	var run: Node = load("res://scripts/gameplay/dev_route_run.gd").new()
	run.name = "DevRouteRun"
	run._heist = heist
	parent.add_child(run)
	run._run()


func _run() -> void:
	for i in 30:
		await get_tree().physics_frame
	var lvl: Level = _heist.level
	var ok := 0
	var aps := lvl.approaches()
	for a in aps:
		var missing := ApproachCheck.open_gates(lvl, a, true)
		for i in 2:
			await get_tree().physics_frame
		var leg := ApproachCheck.blocked_leg(lvl, a)
		if missing.is_empty() and leg < 0:
			ok += 1
			print("[route] %s/%s ok (%s, %d legs)" % [lvl.level_id(), a.id, a.kind, a.path.size() - 1])
		elif not missing.is_empty():
			print("[route] %s/%s missing gates %s" % [lvl.level_id(), a.id, missing])
		else:
			print("[route] %s/%s blocked on leg %d (%s -> %s)" % [lvl.level_id(), a.id, leg,
				ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])])
		ApproachCheck.open_gates(lvl, a, false)
	# The layers' alternative answers (the Grand Bank, #352), swept the same way.
	var layers := lvl.layer_routes()
	var layers_ok := 0
	for r in layers:
		ApproachCheck.open_gates(lvl, r, true)
		for i in 2:
			await get_tree().physics_frame
		var leg := ApproachCheck.blocked_leg(lvl, r)
		if leg < 0:
			layers_ok += 1
			print("[route] %s/layer%d/%s ok (%s)" % [lvl.level_id(), r.layer, r.id, r.answer])
		else:
			print("[route] %s/layer%d/%s blocked on leg %d (%s -> %s)" % [lvl.level_id(), r.layer, r.id, leg,
				ApproachCheck.point_of(r.path[leg - 1]), ApproachCheck.point_of(r.path[leg])])
		ApproachCheck.open_gates(lvl, r, false)
	if not layers.is_empty():
		print("[dev-route] layers: %d/%d answers clear (layout %d)" % [layers_ok, layers.size(), lvl.built_seed])
	print("[dev-route] done: %d/%d ways in clear (layout %d)" % [ok, aps.size(), lvl.built_seed])
