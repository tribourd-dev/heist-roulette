class_name HSFireAlarm
extends GBLever
## The mezzanine's fire-alarm call point (The Fire Drill, #613): break the
## glass (hold E 1 s) and the bell rings: every customer and member of staff
## walking about files out to the street (NightFireDrill's assembly points) for
## WINDOW s, then back in; the staff side's four doors stand propped open for
## that minute (then swing shut, never on anyone in the doorway; GBDoor's staff
## swing); and the news van comes to cover it (HSNewsVan). Once a heist, and
## only while the crew is still sneaking (GBLever: in the alarm "Nobody's
## falling for that now"). The bell is heard 14 m off, and afterwards the
## nearest guard on duty, never the checkpoint's (he stands his post), comes
## to look at the call point.
##
## Host-authoritative (GBLever's synced window). Placed by HSRouteProps; Play
## again resets it (HighStreetLevel.reset_target) and sends everyone back.

const BREAK_TEXT := "Break the glass: the fire alarm"
## Its look: the painted props' call point (#725, hs_public_props_5.glb) when that file is in the build.
const LOOK := "fire_alarm"
const WINDOW := 60.0
## The staff side's doors (HSLayers.STAFF_SIDE): propped open as the staff file out.
const STAFF_SIDE_DOORS: Array[String] = ["teller_gate", "staff_door", "side_door", "glass_door", "hs_office_door", "hs_lounge_door",
	"hs_security_door", "hs_deposit_door"]  # and upstairs and the deposit hall's (HSDoors, #847)

var news: HSNewsVan
## Host: each civilian sent out, and the route to give back afterwards.
var _routes := {}


func _init() -> void:
	lever_id = "fire_alarm"
	use_time = 1.0
	window = WINDOW
	cooldown = 0.0
	uses = 1
	noise = 14.0
	checker = ""
	prompt = BREAK_TEXT


func build_look() -> void:
	if HSArtProps.available() and HSArtProps.has(LOOK):  # #725: the kit's call point; the target is as it was
		var mi := MeshInstance3D.new()
		mi.name = "CallPoint"  # i18n-ignore (node names)
		mi.mesh = HSArtProps.mesh_of(LOOK, Transform3D.IDENTITY, mirrored)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		target_body("fire_alarm", "CallPointTarget", Vector3(0, 1.4, 0.15), Vector3(0.5, 0.5, 0.3))  # i18n-ignore (node names)
		return
	# A red call point with its glass, on the wall (placeholder boxes).
	boxes("CallPoint", [[Vector3(0, 1.4, 0), Vector3(0.3, 0.3, 0.1)]], Color(0.85, 0.1, 0.1), false, 30.0)  # i18n-ignore (node names)
	boxes("CallPointGlass", [[Vector3(0, 1.4, 0.06), Vector3(0.2, 0.2, 0.02)]], Color(0.9, 0.95, 1.0), true, 30.0)  # i18n-ignore (node names)
	target_body("fire_alarm", "CallPointTarget", Vector3(0, 1.4, 0.15), Vector3(0.5, 0.5, 0.3))  # i18n-ignore (node names)


func _apply(by: int) -> void:
	for id: String in STAFF_SIDE_DOORS:
		var d = lvl.obstacles.get(id)
		if is_instance_valid(d) and d is GBDoor and not d.open:
			d.how = "fire_alarm"
			d.open = true
			d._staff_left = window  # propped open for the drill, then shut behind the last one out
	_routes.clear()
	var i := 0
	for c in lvl.civilians:
		if not is_instance_valid(c) or not c.has_method("send_to"):
			continue
		_routes[c] = c.wander.duplicate()
		var spot: Array[Vector3] = [lvl._m(NightFireDrill.ASSEMBLY[i % NightFireDrill.ASSEMBLY.size()])]
		c.send_to(spot)
		i += 1
	print("[fire] the fire alarm rings: %d people file out for %d s, the staff side stands open" % [i, int(window)])
	heist.heist_event.emit("night_fire_bell", {})  # the bell (Sfx)
	if news != null:
		news.call_van(by)


func _end() -> void:
	_send_home()


## The nearest guard on duty, never the checkpoint's: a fire drill doesn't empty layer 2.
func checker_guard() -> Node3D:
	return HSBreaker.nearest_but_the_post(lvl, spot())


func reset() -> void:
	super.reset()
	_routes.clear()


func _send_home() -> void:
	for c in _routes:
		if is_instance_valid(c):
			var route: Array[Vector3] = []
			route.assign(_routes[c])
			c.send_to(route)
	_routes.clear()


## Put the call point on High Street at unmirrored floor point `at`, facing +z.
static func place(lvl: HighStreetLevel, at: Vector3) -> HSFireAlarm:
	var f := HSFireAlarm.new()
	f.name = "FireAlarm"
	f.heist = lvl.heist
	f.lvl = lvl
	f.mirrored = lvl.mirrored
	f.clock = lvl.clock
	f.position = lvl._m(at)
	f.build_look()
	lvl.add_child(f, true)
	return f
