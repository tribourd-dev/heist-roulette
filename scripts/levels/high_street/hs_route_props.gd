class_name HSRouteProps
extends RefCounted
## The things on High Street's vault routes (#610-#613) that no layer of the
## vault puts there (HSLayers, HSLoot), and what makes The Customer a customer's
## route (#611): the staff rota on a table in the café next door; the errands a
## customer runs unmasked (Obstacle.casual: the badge hook, the safe book, the
## security console); the head teller who lets the new starter on the rota
## through her gate, and the branch manager who walks a badge-wearer from head
## office down to the vault (Teller.trusts). The Night Shift's (#612): the time
## lock's schedule in the archive, the plant room's breaker on the roof and
## tonight's bolt cutters, in the boiler room or the old drift under the
## bank (#830). The Fire
## Drill's (#613): the mezzanine's fire-alarm call point (HSFireAlarm) and the
## news van it calls to the street (HSNewsVan). Every position is unmirrored;
## Level._add_scripted_obstacle mirrors it.

## The staff rota, left on a café table by the bank's staff on their break (CAF,
## the east wall, clear of the walk to the kitchen): who's new this week.
## (#855: on the café table by the window, the east wall's last: HSRoomLayouts; it was a 0.8 m box on the floor.)
const STAFF_ROTA := Vector3(-22.63, 0.78 + 0.05, -1.2)
const STAFF_ROTA_SIZE := Vector3(0.45, 0.1, 0.35)
## What a customer may do unmasked on the way (Obstacle.casual). The counting room's cage key too
## (#827): The Customer pockets it on the way to the viewing, not on a trip back up from the vault.
const CASUAL: Array[String] = ["staff_rota", "badge_hook", "safe_book", "security_console", "cage_key_hook"]
## The keyholders who trust a customer, and what they trust (Teller.trusts).
const TRUSTING := {
	"HeadTeller": {"trusts": "staff_rota", "prompt": "Tell the head teller you're the new starter on the rota"},
	"BranchManager": {"trusts": "staff_badge", "prompt": "Show the branch manager your badge: head office sent you"},
}
## The time lock's schedule, filed under T in the archive (ARC, B1, the north
## wall's cabinets): when tonight's windows open (The Night Shift's prep step).
const SCHEDULE := Vector3(-14, -3.7 + 0.5, -33.4)
## The breaker cabinet in the plant room (PLT, on the roof), on its north wall.
const BREAKER := Vector3(19.5, 7.4, -33.63)
## Tonight's bolt cutters (HSRoomRoles.CUTTER_ROOMS, choice "cutters"): on the
## boiler room's pipe rack, or in the old drift at the foot of the footing the
## bank's builders poured across it, where they left them (#830).
const CUTTERS := {
	"BOI": Vector3(24, -3.7, -33.3),
	"DRF": Vector3(2.32, -11.1, -33.0),
}
## (The boiler room has no rack to lie on: on its floor by the wall. A site tool's model starts 0.03 m under
## the height given.)
const CUTTERS_SURFACE := {"BOI": 0.03, "DRF": 0.03}
## The fire alarm's call point on the mezzanine's back wall (MEZ, first floor),
## clear of the staff door at x -6.
const FIRE_ALARM := Vector3(-2, 3.7, -17.79)
## Where the news van parks (its box's centre): the street, west of the crew's
## van and clear of the pavement's crowd and the ways in along it.
const NEWS_VAN := Vector3(-17, HSNewsVan.SIZE.y / 2.0, 9.5)
const C_PAPER := Color(0.92, 0.9, 0.8)


static func build(lvl: HighStreetLevel) -> void:
	var rota := HSNoteSpot.new()
	rota.keyring = lvl.keyring
	rota.note_id = "staff_rota"
	rota.use_time = 2.0
	rota.action_text = I18n.t("Read the bank's staff rota")
	rota.after_text = I18n.t("The staff rota: there's a new starter at the tellers' this week")
	lvl._add_scripted_obstacle(rota, "staff_rota", "StaffRota", STAFF_ROTA, STAFF_ROTA_SIZE, C_PAPER)
	for id: String in CASUAL:
		var o = lvl.obstacles.get(id)
		if is_instance_valid(o):
			o.casual = true
	for c in lvl.get_children():
		if TRUSTING.has(str(c.name)) and c is Teller:
			c.trusts = TRUSTING[str(c.name)].trusts
			c.trust_text = TRUSTING[str(c.name)].prompt
			c.keyring = lvl.keyring
	var sched := HSNoteSpot.new()
	sched.keyring = lvl.keyring
	sched.note_id = "timelock_window"
	sched.action_text = I18n.t("Search the files under T")
	sched.after_text = I18n.t("The time lock's schedule: tonight's windows are noted")
	lvl._add_scripted_obstacle(sched, "timelock_schedule", "TimeLockSchedule", SCHEDULE, Vector3(1.2, 1.0, 0.6), Color(0.4, 0.42, 0.45))
	lvl.breaker = HSBreaker.place(lvl, BREAKER)
	var room := cutters_room(lvl.built_seed)
	GBSiteTool.place(lvl, "bolt_cutters", "SiteCutters", CUTTERS[room], CUTTERS_SURFACE[room])
	lvl.news_van = HSNewsVan.new()
	lvl.news_van.clock = lvl.clock
	lvl._add_scripted_obstacle(lvl.news_van, "news_van", "NewsVan", NEWS_VAN, HSNewsVan.SIZE, Color(0.85, 0.85, 0.9))
	if HSYardArt.has(HSYardArt.NEWS_VAN):
		HSArtProps.dress(lvl.news_van, HSYardArt.NEWS_VAN, Basis.IDENTITY, lvl.mirrored)  # #801
	lvl.fire_alarm = HSFireAlarm.place(lvl, FIRE_ALARM)
	lvl.fire_alarm.news = lvl.news_van


## The room with tonight's bolt cutters for layout seed `seed` ("BOI" or "DRF").
static func cutters_room(seed: int) -> String:
	return HSRoomRoles.CUTTER_ROOMS[HSRoomRoles.choices_for_seed(seed).cutters]
