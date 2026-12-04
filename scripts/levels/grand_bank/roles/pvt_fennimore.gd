extends RefCounted
## The private banking lounge (PVT, first floor; vault routes #481, spec
## section 3a): Mr Fennimore, a VIP, dozes through his appointment (the
## population's "MrFennimore", who used to be Customer5, so the NPC budget is
## unchanged). Borrow his bowler hat (hold E 3 s, masked or not): key
## `vip_pass`, which cycles the man-trap like a badge.
##
## He sleeps through anything quieter than a noise within WAKE_RADIUS. Woken,
## he gets up; if his hat is gone he goes to complain to the nearest guard
## (the civilian report: whoever took it is reported). Event `vip_woke {hat}`.

const TAKE_TIME := 3.0
const WAKE_RADIUS := 6.0
## Noises quieter than this (heist.make_noise's radius) don't wake him: a step, a page turned.
const MIN_NOISE := 3.0
const VIP := "MrFennimore"  # i18n-ignore (a node name: GBPopulation's roster)
## His hat, on his head (GBPopulation places him at (22, 3.7, -3.5)).
const HAT := Vector3(22.0, 3.7 + 1.8, -3.5)
const SIZE := Vector3(0.4, 0.14, 0.4)


## The hat: masked or not, and only while he sleeps. Wakes him on a loud noise.
class Hat:
	extends GBRoomSpot

	# Synced
	var asleep := true
	## Host: who took the hat (0 = nobody yet).
	var taken_by := 0

	func _ready() -> void:
		super()
		NetUtil.add_sync(self, [".:asleep"])
		if heist != null:
			heist.noise_made.connect(on_noise)
			heist.heist_started.connect(_doze)

	func reset() -> void:
		super()
		taken_by = 0
		_doze()

	## Host and every peer: he's asleep again (a fresh heist).
	func _doze() -> void:
		asleep = true
		var v := vip()
		if v != null:
			v.inert = true

	func vip() -> Node3D:
		if lvl == null:
			return null
		for c in lvl.civilians:
			if is_instance_valid(c) and str(c.name) == VIP:
				return c
		return null

	## Masked or unmasked: a customer may lift a sleeping man's hat too.
	func get_interaction(target: String, peer: int) -> Dictionary:
		if target != interact_id or heist == null or not heist.is_active():
			return {}
		if not heist.can_act(peer) and not (heist.is_unmasked(peer) and _free(peer)):
			return {}
		return _offer(peer)

	func _free(peer: int) -> bool:
		return not (heist.is_cuffed(peer) or heist.is_nabbed(peer) or heist._is_tied(peer) or heist._is_held(peer))

	func _offer(peer: int) -> Dictionary:
		if not searched and not asleep:
			return {"prompt": I18n.t("Mr Fennimore is awake. Keep your hands to yourself."), "time": 0.0, "info_only": true}
		return super._offer(peer)

	func _use(peer: int) -> void:
		if searched or not asleep:
			return
		taken_by = peer
		super._use(peer)

	## Host: a noise. Close and loud enough, he wakes up.
	func on_noise(point: Vector3, radius: float, _through_walls := true) -> void:
		if not multiplayer.is_server() or not asleep or radius < MIN_NOISE:
			return
		var v := vip()
		if v == null or not Storey.near(point, v.global_position, WAKE_RADIUS):
			return
		wake()

	## Host: he wakes; missing his hat, he goes to tell a guard.
	func wake() -> void:
		asleep = false
		var v := vip()
		if v == null:
			return
		v.inert = false
		print("[heist] Mr Fennimore wakes up%s" % (" without his hat" if searched else ""))
		heist.heist_event.emit("vip_woke", {"hat": searched})
		if searched and taken_by != 0 and not heist.is_alarm() and not v.is_restrained() and not v.is_out():
			v.witness = 1.0
			v.reporting_on = taken_by
			v.cstate = Civilian.CState.RUN

	## Every peer: the hat stays on his head until it's taken.
	func _process(_delta: float) -> void:
		collision_layer = 0 if searched else 1
		var mesh := get_node_or_null("Mesh") as Node3D
		if mesh:
			mesh.visible = not searched


static func build(lvl: GrandBankLevel) -> void:
	var s := GBRoomSpot.add(lvl, Hat.new(), "pvt_hat", "PVTBowlerHat", HAT, SIZE, Color(0.12, 0.12, 0.12)) as Hat
	s.action_text = I18n.t("Borrow Mr Fennimore's bowler hat (don't wake him)")
	s.use_time = TAKE_TIME
	s.key_id = "vip_pass"
	s._doze()


## The scripted route run (--dev-vault-route-run): borrow the hat.
static func drive(run, _step: Dictionary) -> void:
	await GBRoomSpot.drive_use(run, "pvt_hat", "PVT")
