class_name BankNights
extends Node
## Bank nights: every heist on the bank has ONE event on the map, so no two
## runs of the same building are the same place. They replace the mid-heist
## surprises (surprises.gd: a banner and a number) on the bank.
##
## - delivery: a courier van out back, bonus cash on a cart, one more guard.
## - power_cut: a minute in the lights go out; cameras are down, guards see
##   less far, and nothing electric (the drill, the laptop) works.
## - party: staff and customers round a cake on the mezzanine; balloons bang.
## - fire_drill: a minute in everyone files out to the street; bare faces
##   blend in anywhere, masks stand out, guards sweep the building.
## Each is a BankNight (scripts/gameplay/nights/).
##
## Picked from the layout seed (pick()): the same seed is the same night on
## every peer; the original layout and its mirror (seeds 0 and 1) have none,
## so tests and scripted dev runs don't shift. `--night=ID|none` forces one.
##
## Host-authoritative. `key` ("bank/4821/party") says which night goes with
## which build of the level; a client builds the level with the night in it
## (rebuilding if its key was stale) before it acks the build to the host, so
## the night's guard and loot exist on every peer before they sync. `stage`,
## `left` and `marks` are the running state; visuals follow them on every peer.
## A child of heist.gd; an interaction provider (the balloons).

enum Stage { WAIT, WARN, ON, OVER }

const NetUtil := preload("res://scripts/net_util.gd")

const IDS: Array[String] = ["delivery", "power_cut", "party", "fire_drill"]
## The Grand Bank's eight (stage 6, #356; scripts/levels/grand_bank/nights/).
## Its fire drill keeps the id "fire_drill", so the crowd rules below apply.
const GB_IDS: Array[String] = ["armoured_car", "fire_drill", "founders_day", "night_shift", "audit", "mail_day", "president_in", "pest_control"]
const GB_SALT := "grand-bank-night"
## The High Street Branch's three (#623; scripts/levels/high_street/nights/).
const HS_IDS: Array[String] = ["delivery", "power_cut", "party"]
const HS_SALT := "high-street-night"
## Mixed into the seed's hash. Chosen so the first varied layout (seeds 2 and
## 3, which many tests and scenarios use) is the power cut: it moves nobody.
const SALT := "bank-night-f"
const INTERACT_RANGE := 3.5  # heist.gd's

var heist: Node

# --- Synced (host -> everyone) --------------------------------------------------------
## "<level>/<seed>/<night id>" for the level the host has built ("" id = none).
var key := ""
var stage: int = Stage.WAIT
## Seconds left of the current stage (WARN, ON).
var left := 0.0
## Things used up tonight (popped balloons), by index.
var marks := PackedInt32Array()

# --- Every peer -------------------------------------------------------------------------
## The night built into the current level, or null.
var night: BankNight
## The key this peer's level was built with.
var built_key := ""
## Client: `key` has come from the host (not left over from this peer's own
## offline build, before it joined).
var _from_host := false
## 0 = lit, 1 = blacked out (the power cut eases it; Lighting reads it).
var dark := 0.0


func _ready() -> void:
	add_to_group("interaction_providers")
	var sync := NetUtil.add_sync(self, [".:key", ".:stage", ".:left", ".:marks"])
	sync.synchronized.connect(func() -> void: _from_host = true)
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(_on_heist_started)


# --- Pure rules (unit-tested) -------------------------------------------------------------

## Tonight's night for a layout: "" off the bank, on the original layout and
## its mirror, or when forced to "none"; `forced` (--night) wins on the bank.
## An odd seed has its even neighbour's night (it's that layout mirrored).
static func pick(level_id: String, layout_seed: int, forced := "") -> String:
	var ids := ids_for(level_id)
	if ids.is_empty() or forced == "none":
		return ""
	if forced in ids:
		return forced
	@warning_ignore("integer_division")
	var k := layout_seed / 2
	if k == 0:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [{"bank": SALT, "high_street": HS_SALT}.get(level_id, GB_SALT), k])
	return ids[rng.randi_range(0, ids.size() - 1)]


## The nights target `level_id` has ([] = none).
static func ids_for(level_id: String) -> Array[String]:
	match level_id:
		"bank":
			return IDS
		"grand_bank":
			return GB_IDS
		"high_street":
			return HS_IDS
	return []


static func make(id: String, level_id := "bank") -> BankNight:
	if level_id == "high_street":
		match id:
			"delivery":
				return HSNightDelivery.new()
			"power_cut":
				return NightPowerCut.new()
			"party":
				return HSNightParty.new()
		return null
	if level_id == "grand_bank":
		match id:
			"armoured_car":
				return GBNightArmouredCar.new()
			"fire_drill":
				return GBNightFireDrill.new()
			"founders_day":
				return GBNightFoundersDay.new()
			"night_shift":
				return GBNightNightShift.new()
			"audit":
				return GBNightAudit.new()
			"mail_day":
				return GBNightMailDay.new()
			"president_in":
				return GBNightPresidentIn.new()
			"pest_control":
				return GBNightPestControl.new()
		return null
	match id:
		"delivery":
			return NightDelivery.new()
		"power_cut":
			return NightPowerCut.new()
		"party":
			return NightParty.new()
		"fire_drill":
			return NightFireDrill.new()
	return null


static func prefix_for(level_id: String, layout_seed: int) -> String:
	return "%s/%d/" % [level_id, layout_seed]


## Does a bank night stand in for the mid-heist surprise here? On the bank,
## on every layout but the original and its mirror, or whenever one is on.
func replaces_surprises() -> bool:
	return night != null or (heist != null and heist.level_id in ["bank", "grand_bank", "high_street"] and heist.layout_seed >= 2)


# --- Building (every peer) ----------------------------------------------------------------

func _is_host() -> bool:
	return not is_inside_tree() or multiplayer.is_server()


## Before the level builds: which night goes into it. The host decides (and
## publishes `key`); a client takes the host's, if it has it for this build.
func plan(level_id: String, layout_seed: int) -> void:
	if night != null and _is_host():
		night.cleanup()
	night = null
	dark = 0.0
	var prefix := prefix_for(level_id, layout_seed)
	var id := ""
	if _is_host():
		id = pick(level_id, layout_seed, Network.dev_night)
		key = prefix + id
		stage = Stage.WAIT
		left = 0.0
		marks = PackedInt32Array()
	elif key.begins_with(prefix):
		id = key.substr(prefix.length())
	built_key = prefix + id
	night = make(id, level_id)
	if night != null:
		night.nights = self


## From the bank's build_target(), once its own rooms, NPCs and loot exist.
func build_into(level: Level) -> void:
	if night != null:
		night.level = level
		night.setup()
		if _is_host():
			print("[night] tonight: %s (layout %d)" % [night.id(), level.built_seed])


## Host: would the level be built with another night now than it was? (--night
## is read after the first level is built.)
func replan_needed() -> bool:
	return heist != null and built_key != prefix_for(heist.level_id, heist.layout_seed) + pick(heist.level_id, heist.layout_seed, Network.dev_night)


## Client: is this peer's level built with the host's night? (It acks the
## build only then: the host starts syncing the night's guard and loot on the ack.)
func synced() -> bool:
	return _from_host and key == built_key


## Client: the level is the right target and layout but was built with another
## night than the host's (the key arrived after the build): rebuild it.
func stale() -> bool:
	return _from_host and key != built_key and heist != null 		and key.begins_with(prefix_for(heist.level_id, heist.layout_seed))


# --- Running --------------------------------------------------------------------------------

## Host: Play again. The level's own resets put NPCs, loot and cameras back.
func reset() -> void:
	if night != null and _is_host():
		night.cleanup()
	if _is_host():
		stage = Stage.WAIT
		left = 0.0
		marks = PackedInt32Array()


func _on_heist_started() -> void:
	if night == null or not _is_host():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("night-time:%d" % int(heist.layout_seed))
	night.start(rng)


func _physics_process(delta: float) -> void:
	if night == null or heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	night.tick(delta)


func _process(delta: float) -> void:
	if _from_host and multiplayer.is_server():
		_from_host = false  # left that session
	if night != null and is_instance_valid(night.level):
		night.show(delta)


# --- Queries (every peer) -------------------------------------------------------------------

func night_id() -> String:
	return night.id() if night != null else ""


func is_on(id: String) -> bool:
	return night != null and night.id() == id and stage == Stage.ON


func is_marked(i: int) -> bool:
	return i in marks


## The brief panel's line at staging: "TONIGHT: the armoured delivery — ...".
func brief_line() -> String:
	return night.brief() if night != null else ""


func banner_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if night != null and heist != null and heist.is_active():
		var line := night.banner()
		if line != "":
			out.append(line)
	return out


## An interaction offer, or "no power" in its place while the power is cut and
## it runs on electricity (the thermal drill, the laptop on the panel).
func powered(info: Dictionary) -> Dictionary:
	if info.is_empty() or not is_on("power_cut") or not str(info.get("tool", "")) in NightPowerCut.ELECTRIC:
		return info
	return {"prompt": tr("No power — it's dead for another %d s") % ceili(left), "time": 0.0, "info_only": true}


## Fire drill: does unmasked player `p` pass for one of the crowd, wherever
## they are? (Not while doing something a customer wouldn't.)
func blends_in(p: Node3D) -> bool:
	return is_on("fire_drill") and p != null and not heist.is_acting(p.name.to_int())


## How much more a MASKED player draws the eye right now (1 = as usual).
func masked_factor(p: Node3D) -> float:
	if is_on("fire_drill") and night.has_method("crowd_watching") and night.crowd_watching(p):
		return NightFireDrill.MASK_FACTOR
	return 1.0


## Lighting's settings with tonight's darkness applied.
func light_params(p: Dictionary) -> Dictionary:
	if dark <= 0.0:
		return p
	var keep := 1.0 - dark * (1.0 - NightPowerCut.DARK_LEVEL)
	p.sun_energy *= keep
	p.ambient_energy *= keep
	p.fittings_energy *= keep
	p.background = (p.background as Color).darkened(dark * 0.9)
	return p


# --- Interaction provider -------------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if night == null or heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	return night.offer(target, peer)


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if night == null or not multiplayer.is_server():
		return
	var sender: int = heist._sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender)
	var at = night.target_position(target)
	if p == null or at == null or info.is_empty() or info.get("info_only", false):
		return
	if p.global_position.distance_to(at) > INTERACT_RANGE + 1.0:
		return
	if not heist.hold_ok(sender, target, float(info.get("time", 0.0))):
		return  # the hold wasn't really held (K15)
	night.use(target, sender)
