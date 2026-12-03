class_name RoofSign
extends GBSetPiece
## The sign (Grand Bank set piece 12; stage 4, #354; spec section 5): big
## letters on the belvedere's south parapet, read from the street. Each letter
## can be shoved off (SHOVE_TIME): it lands on the pavement with a crash
## (LAND_NOISE; anyone in the street turns to look). The results screen's
## blooper reel shows what the sign says now.
##
## Blooper event: `sign_edited` {by, letter, reads}.
##
## Host-authoritative: which letters are gone is synced; every peer drops its
## own copy of a letter from the moment it sees it go.

const TEXT := "PROSPEROUS BANK"  # i18n-ignore (big letters on a sign: the bank's name)
const Y := 11.1
## The letters' line (unmirrored z) and their spacing. Proud of the parapet,
## in front of the pavilion's drum (r 2.4 round z 0.8, its ring to 3.5): at
## the parapet's own line (3.0) the drum hid "ROU" from the street (the
## owner's review of the final shots).
const Z := 3.75
const STEP := 0.85
const LETTER_Y := 1.75
const PAVEMENT_Z := 6.8
const FALL_TIME := 1.2
const SHOVE_TIME := 0.8
const LAND_NOISE := 15.0

# Synced
var gone := PackedInt32Array()

var _letters: Array[Label3D] = []
var _fall := {}   # every peer: index -> seconds falling


func _ready() -> void:
	super._ready()
	NetUtil.add_sync(self, [".:gone"])


func reset() -> void:
	gone = PackedInt32Array()
	gone.resize(TEXT.length())
	_fall.clear()
	for i in _letters.size():
		if _letters[i] != null:
			_letters[i].position = m(_home(i))
			_letters[i].rotation = Vector3.ZERO


func build_look() -> void:
	gone.resize(TEXT.length())
	for i in TEXT.length():
		if TEXT[i] == " ":
			_letters.append(null)
			continue
		var l := Label3D.new()
		l.name = "SignLetter%d" % i
		l.text = TEXT[i]  # i18n-ignore (one letter of the bank's name)
		l.font_size = 160
		l.pixel_size = 0.008
		l.outline_size = 18
		l.modulate = Color(0.95, 0.8, 0.3)
		l.outline_modulate = Color(0.25, 0.15, 0.05)
		l.double_sided = true
		l.position = m(_home(i))
		l.visibility_range_end = 120.0
		add_child(l, true)
		_letters.append(l)
		target_body("sign_%d" % i, "SignLetterGrip%d" % i, _home(i) + Vector3(0, -0.6, -0.35), Vector3(0.7, 0.9, 0.5))
	var frame := [[Vector3(0, Y + 1.15, Z + 0.05), Vector3(TEXT.length() * STEP + 0.4, 0.12, 0.12)]]
	for x in [-6.0, -3.0, 3.0, 6.0]:  # brackets back to the parapet
		frame.append([Vector3(x, Y + 1.15, (3.0 + Z) / 2.0 + 0.05), Vector3(0.1, 0.1, Z - 3.0 + 0.1)])
	boxes("SignFrame", frame, Color(0.3, 0.3, 0.32), false, 120.0)


func _home(i: int) -> Vector3:
	return Vector3((i - (TEXT.length() - 1) / 2.0) * STEP, Y + LETTER_Y, Z)


# --- Pure (tested) ----------------------------------------------------------------------------

## What the sign says with `gone_now` letters knocked off (a space each). Pure.
static func reads(gone_now: PackedInt32Array) -> String:
	var out := ""
	for i in TEXT.length():
		out += " " if (i < gone_now.size() and gone_now[i] != 0) else TEXT[i]
	return out.strip_edges()


# --- Interaction ---------------------------------------------------------------------------------

func _offer(target: String, _peer: int) -> Dictionary:
	var i := int(target.trim_prefix("sign_"))
	if gone[i] != 0:
		return {}
	return {"prompt": I18n.t("Shove the \"%s\" off the roof") % TEXT[i], "time": SHOVE_TIME, "hint": "It'll land in the street. Loudly"}


func _use(target: String, peer: int) -> void:
	var i := int(target.trim_prefix("sign_"))
	if i < 0 or i >= TEXT.length() or gone[i] != 0 or TEXT[i] == " ":
		return
	var g := gone.duplicate()
	g[i] = 1
	gone = g
	var now := reads(gone)
	print("[setpiece] %d shoved the %s off the sign: it reads \"%s\"" % [peer, TEXT[i], now])
	heist.heist_event.emit("sign_edited", {"by": peer, "letter": TEXT[i], "reads": now})


# --- Every peer: letters fall; the host makes the crash -------------------------------------------

func _process(delta: float) -> void:
	for i in _letters.size():
		var l := _letters[i]
		if l != null and _fall.has(i) and (i >= gone.size() or gone[i] == 0):
			# Back up: reset() runs on the host only; a client sees `gone` cleared
			# (QA, gb-grand: the letters stayed on the pavement on clients).
			_fall.erase(i)
			l.position = m(_home(i))
			l.rotation = Vector3.ZERO
		if l == null or i >= gone.size() or gone[i] == 0:
			continue
		var t := float(_fall.get(i, 0.0))
		if t > FALL_TIME:
			continue
		t += delta
		_fall[i] = t
		var k := clampf(t / FALL_TIME, 0.0, 1.0)
		var home := _home(i)
		var y := lerpf(home.y, 0.15, k * k)
		var z := lerpf(home.z, PAVEMENT_Z, k)
		l.position = m(Vector3(home.x, y, z))
		l.rotation.x = -PI / 2.0 * k
		if t > FALL_TIME and multiplayer.is_server() and heist != null:
			var at := lvl.to_global(l.position)
			heist.make_noise(at, LAND_NOISE)
			for c in heist.get_civilians():
				if is_instance_valid(c) and near(c.global_position, at, LAND_NOISE):
					c.startle(at, 4.0)
