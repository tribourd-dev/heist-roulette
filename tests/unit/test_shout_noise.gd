extends GutTest
## Shouting draws guards (#340): the host already relays every voice chunk, so
## it measures how loud it is (loudness only, never what's said). A shout makes
## a noise where the speaker stands: guards within SHOUT_RADIUS turn to look,
## and a safe being cracked by ear nearby loses its click. At most one per
## speaker per COOLDOWN; a host setting turns it off.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var sh: ShoutNoise
var noises: Array


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	sh = heist.get_shouts()
	me.global_position = Vector3(3, 0.1, 3)
	noises = []
	heist.noise_made.connect(func(p: Vector3, r: float, _walls: bool) -> void: noises.append([p, r]))
	Settings.set_value("voice_draws_guards", true)


func after_each() -> void:
	Settings.set_value("voice_draws_guards", true)


func _id() -> int:
	return me.name.to_int()


## Shout (or talk) at `loudness` for `chunks` voice chunks (~20 ms each).
func _say(loudness: float, chunks := ShoutNoise.WINDOW) -> void:
	for i in chunks:
		sh.on_voice(_id(), loudness)


func _tone(amp: float, n := 160) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = amp * sin(TAU * 440.0 * float(i) / 8000.0)
	return out


# --- Pure rules -----------------------------------------------------------------

func test_loudness_is_the_rms() -> void:
	assert_almost_eq(ShoutNoise.rms(_tone(0.2)), 0.2 / sqrt(2.0), 0.01)
	assert_eq(ShoutNoise.rms(PackedFloat32Array()), 0.0)


func test_talking_is_fine_shouting_isnt() -> void:
	assert_false(ShoutNoise.is_shout(ShoutNoise.rms(_tone(0.2))), "the quiet test tone (talking)")
	assert_true(ShoutNoise.is_shout(ShoutNoise.rms(_tone(0.8))), "a shout")


func test_the_radius_reaches_guards_and_the_safe() -> void:
	assert_eq(ShoutNoise.SHOUT_RADIUS, 5.0, "within 5 m of a guard")
	assert_gte(ShoutNoise.SHOUT_RADIUS, SafeEar.MIN_NOISE, "loud enough to mask a safe's click")


# --- On the host -------------------------------------------------------------------

func test_a_shout_makes_a_noise_where_you_stand() -> void:
	_say(ShoutNoise.rms(_tone(0.8)))
	assert_eq(noises.size(), 1)
	assert_lt((noises[0][0] as Vector3).distance_to(me.global_position), 0.01)
	assert_eq(float(noises[0][1]), ShoutNoise.SHOUT_RADIUS)


func test_talking_makes_none() -> void:
	_say(ShoutNoise.rms(_tone(0.2)))
	assert_eq(noises.size(), 0)


func test_one_per_speaker_per_cooldown() -> void:
	_say(0.6, ShoutNoise.WINDOW * 3)
	assert_eq(noises.size(), 1, "a long shout is one noise")
	sh.tick(ShoutNoise.COOLDOWN + 0.05)
	_say(0.6)
	assert_eq(noises.size(), 2)


func test_the_setting_turns_it_off() -> void:
	Settings.set_value("voice_draws_guards", false)
	_say(0.6)
	assert_eq(noises.size(), 0)


func test_nobody_without_a_body_and_not_outside_a_heist() -> void:
	for i in ShoutNoise.WINDOW:
		sh.on_voice(4242, 0.6)  # a spectator: no body
	assert_eq(noises.size(), 0)
	heist.reset_state()  # staging
	_say(0.6)
	assert_eq(noises.size(), 0)


func test_a_guard_close_by_turns_to_look() -> void:
	var g = heist._guards[0]
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.global_position = me.global_position + Vector3(3, 0, 0)
	await wait_physics_frames(1)
	_say(0.6)
	await wait_physics_frames(2)
	assert_not_null(g._investigate_point, "he turns to look where the shout came from")
	await wait_process_frames(2)
	assert_eq(g._label.text, "?", "and a \"?\" over his head (the issue's acceptance)")


func test_voice_feeds_it_and_settings_has_it() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/voice.gd"), "on_voice(")
	assert_true(Settings.DEFAULTS.has("voice_draws_guards"))
	assert_true(Settings.DEFAULTS.voice_draws_guards, "on by default")


# --- Review fixes (#340) ------------------------------------------------------------

## One loud 20 ms chunk (a laugh, a plosive) isn't a shout: it has to last.
func test_a_blip_isnt_a_shout() -> void:
	sh.on_voice(_id(), 0.9)
	for i in ShoutNoise.WINDOW:
		sh.on_voice(_id(), 0.05)
	assert_eq(noises.size(), 0)
	assert_false(ShoutNoise.sustained([true, false, false, false]))
	var long: Array[bool] = []
	for i in ShoutNoise.WINDOW:
		long.append(true)
	assert_true(ShoutNoise.sustained(long))


## Nobody to hear (no guard in earshot, no safe being cracked): no need to decode.
func test_only_worth_measuring_with_someone_in_earshot() -> void:
	for g in heist._guards:
		g.global_position = me.global_position + Vector3(40, 0, 40)
	assert_false(sh.wants(_id()), "nobody near")
	heist._guards[0].global_position = me.global_position + Vector3(3, 0, 0)
	assert_true(sh.wants(_id()), "a guard in earshot")
	assert_false(sh.wants(4242), "no body")


## A safe on the other side of a wall doesn't hear a muffled noise.
func test_a_wall_keeps_a_shout_off_the_safe() -> void:
	var ear: SafeEar = heist.get_safe_ear()
	var safe: Node3D = heist.level.obstacles.get("safe")
	assert_not_null(safe, "the bank's safe")
	me.global_position = safe.global_position + Vector3(0, -0.5, 1.3)
	ear.start(_id(), "listen:safe")
	assert_eq(int(ear.safes.get("safe", {}).get("by", 0)), _id(), "listening at the dial")
	var wall := StaticBody3D.new()
	wall.collision_layer = DoorSwing.SIGHT_MASK
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 4.0)
	cs.shape = box
	wall.add_child(cs)
	add_child_autofree(wall)
	wall.global_position = safe.global_position + Vector3(1.5, 0, 0)
	await wait_physics_frames(2)
	var beyond: Vector3 = safe.global_position + Vector3(3.0, -1.0, 0)
	ear.on_noise(beyond, ShoutNoise.SHOUT_RADIUS, false)
	assert_false(bool(ear.safes.safe.get("masked", false)), "muffled by the wall")
	ear.on_noise(beyond, ShoutNoise.SHOUT_RADIUS, true)
	assert_true(bool(ear.safes.safe.get("masked", false)), "a noise that carries through walls still masks it")


func test_the_setting_is_the_hosts() -> void:
	assert_false(SettingsMenu.host_setting_locked(), "offline or hosting: yours to change")
