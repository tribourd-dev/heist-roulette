class_name Scenarios
extends RefCounted
## The input-driven scenarios run by ScenarioRunner (`--scenario=NAME`).
## Each one starts at the main menu and plays through normal controls: menu
## clicks, WASD/mouse, hold E, the mask key. See docs/TESTING.md for the list.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")

## From the front door to the office door: up the hall's east side to the
## counter, west along its front, round its end and into the office door's
## recess (#384). #843: not straight across the hall, which the janitor watches.
const TO_OFFICE_DOOR: Array[Vector3] = [Vector3(0, 0, -1.5), Vector3(0, 0, -5.6), Vector3(-4.5, 0, -5.6), Vector3(-4.5, 0, -7.6), Vector3(-8, 0, -8.4), Vector3(-8, 0, -10.3)]

const DEFS := {
	"new_game": {"timeout": 20.0, "about": "Main menu -> Host game -> spawned at the van in staging"},  # i18n-ignore
	"movement": {"timeout": 40.0, "about": "Walk, sprint, crouch and jump speeds through WASD/Shift/C/Space"},  # i18n-ignore
	"bank_stealth": {"timeout": 480.0, "about": "Bank, quiet: lockpicks from the van, wait for the hall guard, pick the office door with no alarm"},  # i18n-ignore
	"jewelry_heist": {"timeout": 200.0, "about": "Jewellers, start to finish: job board, bolt cutters on the gate, stash a pistol by the van, smash the case by the back door, sprint the jewels to the van, a warning shot while the flooded engine starts, escape short, play again"},  # i18n-ignore
	"crowd_read": {"timeout": 60.0, "about": "Casing unmasked in the bank hall: looking at a customer reads their temperament"},  # i18n-ignore
	"temperament_tells": {"timeout": 70.0, "about": "Bank casing (#276), layout 2 (one customer of each temperament): the four stand in a row in the hall; each idles in its own way (calm coffee or standing, nervous head shakes and glances, bold leaning, nosy peering and turning to watch the unmasked player)"},  # i18n-ignore
	"npc_life": {"timeout": 150.0, "about": "Casing unmasked in the bank: NPC bodies animate, chat up a customer and the hall guard with E (speech bubbles, the guard stops), then wait for two NPCs to chat by themselves"},  # i18n-ignore
	"level_soak": {"timeout": 160.0, "about": "Stability: the job board through every target four times; nodes, orphans and memory per cycle"},  # i18n-ignore
	"tutorial_then_heist": {"timeout": 60.0, "about": "Main menu -> Tutorial (the warehouse), Esc -> Leave game, then Host game: a normal session on the job board's target, not the warehouse, and the job board opens (#406)"},  # i18n-ignore
	"pause_settings": {"timeout": 25.0, "about": "Esc pauses, the settings menu opens and closes, Esc resumes"},  # i18n-ignore
	"bank_grab": {"timeout": 200.0, "about": "Bank smash-and-grab, solo, measured: break the office door (loud), a cash drawer, sprint to the van, try to leave; notes the time, the outcome and the payout (loud balance)"},  # i18n-ignore
	"loud_fail": {"timeout": 240.0, "about": "Break the office door (loud), the alarm rings, the police timer runs out, the heist fails, play again"},  # i18n-ignore
	"held_items": {"timeout": 180.0, "about": "Bank van rack: the generated tool models on the rack, then each tool taken in turn shows in the corner of the view (#262)"},  # i18n-ignore
	"holdup_lines": {"timeout": 150.0, "about": "Bank: pistol from the van, aim down sights (RMB), pick hold-up lines with the wheel and number keys and say them with F; a crowd line; walk with me; then the taser aimed and fired with LMB (#267)"},  # i18n-ignore
	"heist_start_hud": {"timeout": 60.0, "about": "Bank heist start (#278): the role card shrinks into the objective corner on the first shot, used keys leave the status line, at most 4 text blocks 10 s in, Tab recalls the card"},  # i18n-ignore
	"talk_text": {"timeout": 60.0, "about": "Bank (#383): face the Teller, tap the talk key (Y): a text box; W does not walk while typing; Enter sends to the Teller (direct); Esc cancels; Shift+Y sends to everyone nearby (group)"},  # i18n-ignore
	"ping": {"timeout": 60.0, "about": "Bank (#275): stand by a guard, press the ping key (MMB) at him: a guard ping for the crew; turn round: the marker becomes an edge arrow; the pings fade within 8 s"},  # i18n-ignore
	"skill_beats": {"timeout": 140.0, "about": "Bank (#279), guards on hold: the laptop's password at the panel (#630), tonight's tape off the shelf (#634), then tying two held customers: the knot tied over, under, through by mouse flicks (#635), then a slipped knot by wrong arrows (a yelp, the tie still finishes); then the cut pay phone spliced through the wires puzzle (#628)"},  # i18n-ignore
	"puzzle_password": {"timeout": 120.0, "about": "Bank, guards on hold (#630): a sticky note near the security panel shows tonight's password; E with the laptop opens the password puzzle; a wrong guess beeps (keys locked 0.5 s, no noise); the rest worked out from the marks: cameras off. Back on by typing the note's password in one go; off again with the pad (stick and A)"},  # i18n-ignore
	"puzzle_pump": {"timeout": 150.0, "about": "Jewellers, guards, staff and cameras on hold (#632): bolt cutters at the back gate; E opens the pump (no hold); one snap shut squeaks (a 6 m noise, no alarm, the gate still chained); one steady squeeze bites; Esc, E again within 10 s keeps the bite; three more steady squeezes cut the chain. Then the cellar hatch's padlock with the pad's right trigger, pulled smoothly four times"},  # i18n-ignore
	"puzzle_circle": {"timeout": 150.0, "about": "Jewellers, guards and cameras on hold (#631): the glass cutter at a display case; E opens the circle (no hold); the wheel dragged off the line fills the crack meter: a crack (an 8 m noise; never the alarm, the glass holds, the cut lost); half traced, Esc, E again within 10 s: the half kept; round the rest, click the suction cup: the case opens quietly. The next case with the pad (left stick round, right trigger down, A pops)"},  # i18n-ignore
	"puzzle_pins": {"timeout": 120.0, "about": "Bank, guards on hold (#629): lockpicks at the office door; E opens the pins puzzle (no hold); a loose pin goes nowhere; one pin set; the next pushed too far: boing (no noise), the set pin pops out; Esc keeps the rest; E reopens and the pins are pushed home: the door opens. Shut it again: picked with the pad (stick and right trigger)"},  # i18n-ignore
	"puzzle_phone": {"timeout": 150.0, "about": "Jewellers, guards, staff and cameras on hold (#633): bolt cutters at the pay phone; E opens the tangle (no hold); a wrong snip rings the phone (an 8 m noise, no alarm, still working) and that wire stays gone through Esc and E; the right snip cuts the line. Ripped out: the rewire, 6 wires dragged in, the handset let go short (a clatter, 3 m), then hung on its cradle: taped together, with the rewire's clunk. Cut again with the pad: a fresh tangle, the stick and A"},  # i18n-ignore
	"puzzle_tapes": {"timeout": 120.0, "about": "Bank, guards and civilians on hold (#634): E at the tape recorder opens the shelf (no hold); a wrong tape plays its clip (no noise, no alarm, the panel locked a moment, still recording) and is crossed off, kept through Esc and E; tonight's tape (read off the display) stops the recording. Again with Easier timing (5 tapes) and the pad: the stick and A"},  # i18n-ignore
	"puzzle_jammer": {"timeout": 120.0, "about": "Bank, guards and civilians on hold, cameras off (#636): the jammer from the van, aimed at a camera 5 m off; E opens the jammer's screen (no hold, the target locked); the two knobs dragged onto the camera's wave and held: jammed. Recharged (set-up): left alone for 4 s, the feedback whine (a 3 m noise, 15 s more recharge, the screen closed). Recharged again: Easier timing and the pad: the D-pad for speed, the stick held for height"},  # i18n-ignore
	"puzzle_rock": {"timeout": 150.0, "about": "Depot, guards and staff on hold, cameras off (#637): the drill on a truck's lock that jammed (set-up: at its jam); E opens the jam (no hold); a flick across clanks (a 6 m noise, nothing loosened); three steady swings by mouse drag free it and the drilling carries on. Jammed again: Easier timing and the pad (the stick side to side), two swings"},  # i18n-ignore
	"puzzle_wires": {"timeout": 120.0, "about": "Bank, guards on hold (#628): the pay phone's line is cut; E opens the wires puzzle (the mouse freed, the world around it); a wrong drag sparks (a small noise, no alarm); one right wire, Esc closes and keeps it; E reopens, the rest dragged in: spliced. Cut again: solved with the pad (stick and A); then a movement key closes it"},  # i18n-ignore
	"guard_catch": {"timeout": 90.0, "about": "Bank, alarm, one guard (guard-catch): he grabs you (no instant cuffs: a NABBED prompt and the cuffs closing), Jump taps wriggle free and he pinwheels; he grabs again, nobody helps, the cuffs click and (solo) the heist is lost"},  # i18n-ignore
	"slip_trip": {"timeout": 70.0, "about": "Bank basement, guards on hold (slip and trip): sprint over the mop bucket's spill with the lockpicks and slip (a ragdoll for 1.5 s, the lockpicks drop close by, up where you land); sprint back too soon and nothing happens; walk over it safely; sprint again and trip"},  # i18n-ignore
	"lemon_tools": {"timeout": 130.0, "about": "Bank, guards on hold (a lemon tool each run): the lemon laptop has its sticker, blue-screens at the panel, LMB smacks it back and the hack finishes; then the lemon lockpicks snap on the third missed pin at the office door and a spare set is back on the van rack 30 s later"},  # i18n-ignore
	"slapstick": {"timeout": 90.0, "about": "Bank, guards on hold, the host is the saboteur (slapstick sabotage): hold T on the drill at the rack: it's the lemon now and the sticker stays on the laptop; hold T on a loot bag to rig it, pick it up, throw it: it bursts into confetti a short way off"},  # i18n-ignore
	"lineup": {"timeout": 90.0, "about": "Bank, the host plus two stand-in bots, one bot forced to be the saboteur (the Lineup): the heist ends, the Lineup opens before the reveal, the host clicks the saboteur's mugshot in the line-up, the vote ends (the bots don't vote: time runs out), and the reveal shows the ballot and the verdict and the payout the right-guess line"},  # i18n-ignore
	"hot_drill": {"timeout": 150.0, "about": "Bank, guards on hold (tools with personality): hold E with the drill on the vault door: the heat meter, the drill's loop, ease off and it cools; hold through the red and it jumps out of your hands; then the manager's safe by ear, three clicks in the gold"},  # i18n-ignore
	"body_motion": {"timeout": 120.0, "about": "Bank (the jiggle): a stand-in crew member moved like a remote copy (snapshots at the send rate) walks up the staff stairs and sprints down (no landing squash), jumps (one landing squash, not flat), walks and stops three times (a little jiggle); then every guard and civilian watched for 12 s (a little jiggle at most)"},  # i18n-ignore
	"punch": {"timeout": 90.0, "about": "Bank (#332), masked with empty hands: LMB at nothing (a whiff), at a customer (knocked out, a bonk and stars), at a guard (knocked out, guards nearby come to look)"},  # i18n-ignore
	"limp_guard": {"timeout": 120.0, "about": "Bank, guards on hold but the hall guard (#409): punch him out (LMB): a limp body lies where he fell; walk into it (it's shoved), punch it (it flies), then he comes round and gets up where the body lay, and moves again"},  # i18n-ignore
	"knock_downs": {"timeout": 150.0, "about": "Bank (#416): pick up a cafe chair (hold E) and throw it (Q) at the hall guard's back: he's knocked flat (limp, not out), gets up within 3.5 s and goes to look where it came from, and the clatter is loud; then punch a customer out, carry her (T) and throw her at a second customer: she goes down and gets up"},  # i18n-ignore
	"limp_throw": {"timeout": 120.0, "about": "Bank, guards on hold but the hall guard (#410): punch a customer out, hold T on her body (over the shoulder: hands full), walk 3 m, Q at the hall guard 3 m off: she flies, he's bonked (dizzy) but not out, and she gets up where she landed"},  # i18n-ignore
	"bonk": {"timeout": 120.0, "about": "Bank, guards on hold (#335): throw a tool (Q) at the hall guard: he staggers a second and isn't out; knock over the bin, pick it up (hold E) and throw it at a customer: she falls over, then gets up"},  # i18n-ignore
	"loose_things": {"timeout": 120.0, "about": "Bank, guards on hold (#413-#415): throw the drill down the hall (Q): it flies, tumbles and lies where it came to rest; pick it up there (hold E); throw a vault bag up the grand stair: it comes to rest somewhere reachable"},  # i18n-ignore
	"achievements": {"timeout": 30.0, "about": "Main menu (#277): this week's challenges in the corner; the Achievements button opens the list (every achievement, progress, the challenges); Back closes it"},  # i18n-ignore
	"talk_lobby": {"timeout": 300.0, "about": "Bank lobby, talking to NPCs (#383), played by a client joined to a --dev-talk-host host: tell the concierge one story (the host tells another), tell the janitor something out of the teller's earshot (the host talks to the teller), a group shout, then mask up and lift the Founder's Statue while the concierge faces away"},  # i18n-ignore
	"talk_orders": {"timeout": 340.0, "about": "Bank lobby, spoken orders (#383), played by a client joined to a --dev-orders-host host: unarmed, announce a robbery and 'everybody get on the ground'; then the pistol aimed down sights, 'get on the floor' at a customer, 'go stand over there' at a floor point, a bold customer refusing once, an unsure order for the brain, then 'everybody down'"},  # i18n-ignore
	"random_input": {"timeout": 60.0, "about": "Seeded random inputs for 40 s in the bank heist: no errors, no falling out, no stuck state"},  # i18n-ignore
	# On foot through each way into the bank (#385, way_in_runs.gd): van to loot and back, real input, the goal checked.
	"way_in_inside": {"timeout": 600.0, "about": "Bank on foot, the inside job: grab the teller, walk her to the vault, haul bags home until the score line, leave (goal: a win, escaped with the score)"},  # i18n-ignore
	"way_in_roof": {"timeout": 600.0, "about": "Bank on foot, the roof: glass cutter to the skylight, back for the drill, drop in, drill the vault, bags home through the hall, leave (goal: a win with no alarm)"},  # i18n-ignore
	"way_in_vent": {"timeout": 600.0, "about": "Bank on foot, the janitor's vent: unscrew both grates, crawl into the office, the drawers home the same way, leave (goal: a win with no alarm)"},  # i18n-ignore
	"way_in_cafe": {"timeout": 600.0, "about": "Bank on foot, through the cafe: drill the stockroom wall into the office, the drawers home the same way, leave (goal: a win with no alarm)"},  # i18n-ignore
	"way_in_dock": {"timeout": 600.0, "about": "Bank on foot, the loading dock: take the drill, force the dock door with it in hand, drill the vault, haul bags home until the score line, leave (goal: a win)"},  # i18n-ignore
	"way_in_utility": {"timeout": 600.0, "about": "Bank on foot, the utility steps: bolt cutters on the shed gate, back for the thermal charge, blow the vault floor, haul bags home until the score line, leave (goal: a win, escaped with the score)"},  # i18n-ignore
	"way_in_mezzanine": {"timeout": 600.0, "about": "Bank on foot, the mezzanine: clone the barista's keycard, the staff door (when the layout has it), back for the drill, the vault, bags home, leave (goal: a win with no alarm)"},  # i18n-ignore
	"way_in_inside_calm": {"timeout": 420.0, "about": "Bank on foot, the inside job, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_roof_calm": {"timeout": 420.0, "about": "Bank on foot, the roof, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_vent_calm": {"timeout": 420.0, "about": "Bank on foot, the janitor's vent, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_cafe_calm": {"timeout": 420.0, "about": "Bank on foot, through the cafe, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_dock_calm": {"timeout": 420.0, "about": "Bank on foot, the loading dock, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_utility_calm": {"timeout": 420.0, "about": "Bank on foot, the utility steps, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_mezzanine_calm": {"timeout": 420.0, "about": "Bank on foot, the mezzanine, guards, cameras and customers on hold: every gate opened with real input, a bag home, the van leaves (the way's mechanics end to end)"},  # i18n-ignore
	"way_in_inside_crew": {"timeout": 720.0, "about": "Bank on foot, the inside job, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_roof_crew": {"timeout": 720.0, "about": "Bank on foot, the roof, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_vent_crew": {"timeout": 720.0, "about": "Bank on foot, the janitor's vent, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_cafe_crew": {"timeout": 720.0, "about": "Bank on foot, through the cafe, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_dock_crew": {"timeout": 720.0, "about": "Bank on foot, the loading dock, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_utility_crew": {"timeout": 720.0, "about": "Bank on foot, the utility steps, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
	"way_in_mezzanine_crew": {"timeout": 720.0, "about": "Bank on foot, the mezzanine, with crew tactics (#393): the panel first (laptop through the vent), waits for guards, cameras and customers, takes down and ties the guard where it works; the goal as the live run"},  # i18n-ignore
}


static func names() -> Array:
	return DEFS.keys() + GrandScenarios.DEFS.keys() + HSScenarios.DEFS.keys()


static func has(n: String) -> bool:
	return DEFS.has(n) or GrandScenarios.DEFS.has(n) or HSScenarios.DEFS.has(n)


static func timeout_of(n: String) -> float:
	if HSScenarios.DEFS.has(n):
		return HSScenarios.DEFS[n].timeout
	return DEFS[n].timeout if DEFS.has(n) else GrandScenarios.DEFS[n].timeout


static func run(n: String, r: ScenarioRunner) -> void:
	if HSScenarios.DEFS.has(n):  # the High Street Branch's (hs_scenarios.gd, #863)
		r.note(HSScenarios.DEFS[n].about)
		await HSScenarios.run(n, r)
		return
	if GrandScenarios.DEFS.has(n):  # the Head Office's (grand_scenarios.gd, stage 6)
		r.note(GrandScenarios.DEFS[n].about)
		await GrandScenarios.run(n, r)
		return
	r.note(DEFS[n].about)
	match n:
		"new_game":
			await _new_game(r)
		"movement":
			await _movement(r)
		"bank_stealth":
			await _bank_stealth(r)
		"slip_trip":
			await _slip_trip(r)
		"lemon_tools":
			await _lemon_tools(r)
		"slapstick":
			await _slapstick(r)
		"lineup":
			await _lineup(r)
		"hot_drill":
			await _hot_drill(r)
		"jewelry_heist":
			await _jewelry_heist(r)
		"crowd_read":
			await _crowd_read(r)
		"temperament_tells":
			await _temperament_tells(r)
		"npc_life":
			await _npc_life(r)
		"level_soak":
			await _level_soak(r)
		"pause_settings":
			await _pause_settings(r)
		"loud_fail":
			await _loud_fail(r)
		"bank_grab":
			await _bank_grab(r)
		"random_input":
			await _random_input(r)
		"way_in_inside":
			await _way_in(r, n)
		"way_in_inside_calm":
			await _way_in(r, n)
		"way_in_roof":
			await _way_in(r, n)
		"way_in_roof_calm":
			await _way_in(r, n)
		"way_in_vent":
			await _way_in(r, n)
		"way_in_vent_calm":
			await _way_in(r, n)
		"way_in_cafe":
			await _way_in(r, n)
		"way_in_cafe_calm":
			await _way_in(r, n)
		"way_in_dock":
			await _way_in(r, n)
		"way_in_dock_calm":
			await _way_in(r, n)
		"way_in_utility":
			await _way_in(r, n)
		"way_in_utility_calm":
			await _way_in(r, n)
		"way_in_mezzanine":
			await _way_in(r, n)
		"way_in_mezzanine_calm":
			await _way_in(r, n)
		"way_in_inside_crew":
			await _way_in(r, n)
		"way_in_roof_crew":
			await _way_in(r, n)
		"way_in_vent_crew":
			await _way_in(r, n)
		"way_in_cafe_crew":
			await _way_in(r, n)
		"way_in_dock_crew":
			await _way_in(r, n)
		"way_in_utility_crew":
			await _way_in(r, n)
		"way_in_mezzanine_crew":
			await _way_in(r, n)
		"bonk":
			await _bonk(r)
		"loose_things":
			await _loose_things(r)
		"guard_catch":
			await _guard_catch(r)
		"heist_start_hud":
			await _heist_start_hud(r)
		"ping":
			await _ping(r)
		"talk_text":
			await _talk_text(r)
		"achievements":
			await _achievements(r)
		"held_items":
			await _held_items(r)
		"holdup_lines":
			await _holdup_lines(r)
		"skill_beats":
			await _skill_beats(r)
		"puzzle_wires":
			await _puzzle_wires(r)
		"puzzle_pins":
			await _puzzle_pins(r)
		"puzzle_circle":
			await _puzzle_circle(r)
		"puzzle_pump":
			await _puzzle_pump(r)
		"puzzle_phone":
			await _puzzle_phone(r)
		"puzzle_tapes":
			await _puzzle_tapes(r)
		"puzzle_jammer":
			await _puzzle_jammer(r)
		"puzzle_rock":
			await _puzzle_rock(r)
		"puzzle_password":
			await _puzzle_password(r)
		"punch":
			await _punch(r)
		"body_motion":
			await _body_motion(r)
		"talk_lobby":
			await _talk_lobby(r)
		"talk_orders":
			await _talk_orders(r)
		"limp_guard":
			await _limp_guard(r)
		"limp_throw":
			await _limp_throw(r)
		"knock_downs":
			await _knock_downs(r)
		"tutorial_then_heist":
			await _tutorial_then_heist(r)


# --- Shared steps ----------------------------------------------------------------

## Main menu: decline the first-launch training offer if it's up, then click "Host game".
static func host_from_menu(r: ScenarioRunner) -> bool:
	await r.wait(0.5)
	if await r.click_button("Not now"):
		r.note("declined the first-launch training offer")  # windowed: it covers the menu
	var clicked := await r.click_button("Host game")
	r.check("clicked Host game", true, clicked)
	var spawned := await r.wait_for(func() -> bool: return r.player() != null, 5.0)
	r.check("player spawned", true, spawned)
	if not spawned:
		r.shot("no_spawn")  # what the menu shows instead
	await r.frames(10)
	return spawned


## In staging: walk to the van's back door and hold E until the heist starts.
## Walk to the job board, press E and pick target `id` in the JobPicker: with a
## mouse click (`mouse`) or with the arrow / D-pad actions and Enter / A from the
## card that has focus. True once the level is `id`.
static func pick_job(r: ScenarioRunner, id: String, mouse: bool) -> bool:
	var h := r.heist()
	var board: Node3D = h._job_board
	# It hangs on the dispatch van's bulkhead (#395): in at the open back, up the cargo.
	var stand := Vector3(board.global_position.x, 0, board.global_position.z - 1.3)
	await r.walk_to(stand, van_via(r, stand), 0.4, 12.0)
	await r.aim_at(board.global_position)
	var picker := r.get_tree().get_first_node_in_group("job_picker") as JobPicker
	await r.tap("interact")
	if not await r.wait_for(func() -> bool: return picker.visible, 2.0):
		return false
	await r.frames(3)  # laid out, focus on the current card
	var card := picker.card(id)
	if card == null:
		return false
	if mouse:
		await r.click_control(card, "job:" + id)
	else:
		# From the focused card to `id`'s, a row and a column at a time.
		var cols := picker.columns()
		var from := picker.ids().find(picker.focused_id())
		var to := picker.ids().find(id)
		for i in absi(to / cols - from / cols):
			await r.ui("ui_down" if to > from else "ui_up")
		for i in absi(to % cols - from % cols):
			await r.ui("ui_right" if to % cols > from % cols else "ui_left")
		if picker.focused_id() != id:
			return false
		await r.ui("ui_accept")
	return await r.wait_for(func() -> bool: return h.level_id == id and not picker.visible, 8.0)


static func start_heist_at_van(r: ScenarioRunner) -> bool:
	var h := r.heist()
	if h.ride_enabled():
		# The ride (#400): hold E on the crew radio in the moving van; it brakes, the
		# doors open at the target. Then out of the back to where the parked-van start
		# left everyone (the green zone), so the rest of each scenario reads the same.
		var radio := Vector3(HeistScript.VAN_RADIO.x - 0.95, 0, HeistScript.VAN_RADIO.z)
		await r.walk_to(radio, van_via(r, radio), 0.4, 8.0)
		await r.aim_at(HeistScript.VAN_RADIO)
		var arrived := await r.hold("interact", func() -> bool: return h.state != HeistScript.State.STAGING, 7.0)
		r.check("heist started from the radio in the moving van (hold E, the van brakes)", true, arrived)
		if not arrived:
			return false
		r.check("arrived in the cargo at the target", true, Ride.in_cargo(r.player().global_position))
		await r.walk_to(Vector3(0, 0, 6.0), [Vector3(0, 0, 9.5)], 0.5)
		return true
	await r.walk_to(Vector3(0, 0, 6.0), [], 0.5)
	await r.aim_at(Vector3(0, 1.2, 7.5))
	var started := await r.hold("interact", func() -> bool: return h.state != HeistScript.State.STAGING, 4.0)
	return r.check("heist started from the van (hold E)", true, started)


static func mask_up(r: ScenarioRunner) -> bool:
	var h := r.heist()
	var me := r.player()
	if not h.is_unmasked(me.name.to_int()):
		return r.check("masked (casing off)", true, true)
	var ok := await r.hold("mask", func() -> bool: return not h.is_unmasked(me.name.to_int()), 3.0)
	return r.check("masked up (hold the mask key)", true, ok)


## The waypoints from where the player stands to `to` in the dispatch van's
## cargo (#395): from outside, round to its open back first, then in.
static func van_via(r: ScenarioRunner, to: Vector3) -> Array:
	var at: Vector3 = r.player().global_position
	if HeistScript.VAN_CARGO.has_point(at + Vector3(0, 0.5, 0)):
		return []
	var via: Array = []
	if at.z > DispatchVan.REAR_Z - 0.8:  # beside the van: back to the street behind it
		via.append(Vector3((1.0 if at.x >= 0.0 else -1.0) * maxf(absf(at.x), 3.2), 0, DispatchVan.REAR_Z - 1.0))
	via.append(Vector3(clampf(to.x, -1.0, 1.0), 0, DispatchVan.REAR_Z - 0.8))
	return via


## Walk to the van rack and hold E on `tool_id` until it's in hand.
static func take_tool(r: ScenarioRunner, tool_id: String) -> bool:
	var h := r.heist()
	var me := r.player()
	var tool: Node3D = null
	for t in h.get_tools():
		if t.tool_id == tool_id:
			tool = t
	if tool == null:
		return r.check("%s on the rack" % tool_id, true, false)
	# Both rows are reached square-on from the aisle down the dispatch van's cargo
	# (#395), so the aim crosses no other tool's pick-up sphere.
	var stand := Vector3(HeistScript.rack_aisle_x(), 0, tool.global_position.z)
	await r.walk_to(stand, van_via(r, stand), 0.35, 10.0)
	await r.aim_at(tool.global_position)
	var ok := await r.hold("interact", func() -> bool: return h.carried_tool(me.name.to_int()) == tool_id, 3.0)
	return r.check("picked up %s (hold E)" % tool_id, true, ok)


## Hold E on a tool's target until `done`: the puzzles it opens are solved
## (the pins, the password, the tapes); the safe by ear's dial is turned by
## hand and at each click, when the HUD gauge shows a needle and a gold zone,
## it lets go and presses again as the needle crosses the middle of the gold.
## Returns whether `done` became true. `shot_label`: a screenshot the first
## time the gauge is up (#279).
## `abort`: stop early (let go) when it says so, e.g. a hold arrow (#380).
## Eject tonight's tape (#634) with a real click on its spine, read off the
## view as a player reads the display; `wrong_first` ejects a wrong one first.
static func solve_tapes(r: ScenarioRunner, panel: PuzzlePanel, done: Callable, max_s: float, wrong_first := false) -> bool:
	var v: TapesView = panel.view() as TapesView
	if v == null:
		return false
	await r.frames(3)  # laid out
	var at := v.get_global_rect().position
	if wrong_first:
		for i in v.shown():
			if int(i) != int(v.state.right):
				await r.click_at(at + v.tape_center(int(i)), "tape %d (wrong)" % int(i))
				break
		await r.wait(PuzzleTapes.WRONG_LOCK + 0.1)
	await r.click_at(at + v.tape_center(int(v.state.right)), "tape %d (tonight's)" % int(v.state.right))
	return await r.wait_for(done, max_s)


static func pick_lock(r: ScenarioRunner, done: Callable, max_s: float, shot_label := "", abort := Callable()) -> bool:
	r.press("interact")
	await r.frames(3)
	var me0 := r.player()
	var panel: PuzzlePanel = me0.puzzle_panel() if me0 != null else null
	if panel != null and panel.is_open() and panel.view() is PinsView:
		r.release("interact")  # the lockpicks are a puzzle now (#629): push the pins
		return await solve_pins(r, panel, done, max_s, 0, shot_label, abort)
	if panel != null and panel.is_open() and panel.view() is PasswordView:
		r.release("interact")  # the laptop is a puzzle now (#630): guess the password
		if shot_label != "":
			await r.shot(shot_label)
		return await solve_password(r, panel, done, max_s)
	if panel != null and panel.is_open() and panel.view() is TapesView:
		r.release("interact")  # the tapes are a puzzle now (#634): find tonight's
		if shot_label != "":
			await r.shot(shot_label)
		return await solve_tapes(r, panel, done, max_s)
	var t := 0.0
	var presses := 0
	while t < max_s and not done.call():
		if abort.is_valid() and abort.call():
			break
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
		var me := r.player()
		if me == null:
			break
		if me.has_method("dial_panel") and me.dialing():
			_turn_dial(r, me.dial_panel())  # the safe's dial turns by hand (#637)
		var g: Dictionary = me.interact_gauge
		if g.is_empty():
			continue
		if shot_label != "":
			await r.shot(shot_label)
			shot_label = ""
		var mid: float = (g.lo + g.hi) / 2.0
		if absf(g.needle - mid) < (g.hi - g.lo) * 0.25:
			r.release("interact")
			await r.get_tree().process_frame
			await r.get_tree().physics_frame
			r.press("interact")
			presses += 1
			for i in 6:  # let the pin register before looking again
				await r.get_tree().physics_frame
	r.release("interact")
	await r.frames(2)
	r.note("gauge presses (the safe's clicks): %d" % presses)
	return done.call()


## One frame of turning the safe's dial (#637) the way its arrow says: real
## mouse motion (the panel swallows it; the view holds still).
static func _turn_dial(r: ScenarioRunner, dial: SafeDialPanel) -> void:
	if dial.clicking:
		return
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(6.0 * dial.dir, 0)
	r.get_tree().root.push_input(m, true)


## The lockpicks' pins (#629) with mouse drags, like a player who knows the
## feel: drag the binding pin up to its height and let go. `overshoots` pins
## pushed too far first (each a *boing*). Stops early when `abort` says so
## (closes the panel: the set pins stay set). True once `done`.
static func solve_pins(r: ScenarioRunner, panel: PuzzlePanel, done: Callable, max_s: float, overshoots := 0,
		shot_label := "", abort := Callable()) -> bool:
	var t0 := Time.get_ticks_msec()
	var drags := 0
	while not done.call() and (Time.get_ticks_msec() - t0) / 1000.0 < max_s:
		if abort.is_valid() and abort.call():
			if panel.is_open():
				await r.tap("interact")
			break
		var v: PinsView = panel.view() if panel.is_open() else null
		if v == null:
			await r.frames(2)
			continue
		var pin := PuzzlePins.binding(v.state)
		if pin < 0:
			await r.frames(2)  # all set: the host is checking the time spent
			continue
		if shot_label != "":
			await r.shot(shot_label)
			shot_label = ""
		var to := float(v.state.heights[pin])
		if overshoots > 0:
			to = minf(1.0, to + float(v.state.band) + 0.1)
			overshoots -= 1
		var at := v.get_global_rect().position
		await r.drag(at + v.grab_point(pin), at + Vector2(v.grab_point(pin).x, v.aim_y(pin, to)), "pin %d -> %.2f" % [pin, to])
		drags += 1
		if is_instance_valid(v) and (v.locked or v.state.last == "boing"):
			await r.wait(PuzzlePins.MISS_COST + 0.1)
	r.note("lockpick pins pushed: %d" % drags)
	await r.frames(2)
	return done.call()


## Every password the laptop could have (PuzzlePassword: 3 different symbols).
static func _all_passwords() -> Array:
	var out := []
	var n := PuzzlePassword.SYMBOLS.size()
	for a in n:
		for b in n:
			for c in n:
				if a != b and b != c and a != c:
					out.append([a, b, c])
	return out


## The laptop's password (#630) with mouse clicks, like a player who never
## saw the note: each guess is the first password that fits everything shown
## so far (the marks of every earlier guess). `wrong_first`: open with a guess
## known to be wrong. Returns once `done` (or `max_s`); notes the guesses.
static func solve_password(r: ScenarioRunner, panel: PuzzlePanel, done: Callable, max_s: float, wrong_first := false,
		typed := [], guesses := [0]) -> bool:
	var t0 := Time.get_ticks_msec()
	while not done.call() and (Time.get_ticks_msec() - t0) / 1000.0 < max_s:
		var v: PasswordView = panel.view() if panel.is_open() else null
		if v == null:
			await r.frames(2)
			continue
		if PuzzlePassword.solved(v.state):
			await r.frames(2)  # the host is checking the time spent
			continue
		if v.locked:
			await r.wait(0.1)
			continue
		var guess: Array = typed if not typed.is_empty() else []
		if guess.is_empty():
			for cand: Array in _all_passwords():
				var fits := true
				for g: Dictionary in v.state.guesses:
					if PuzzlePassword.feedback(g.entry, cand) != g.marks:
						fits = false
						break
				if wrong_first and fits and v.state.guesses.is_empty() and cand == v.state.password:
					fits = false  # (a scripted fumble: not the right one first)
				if fits:
					guess = cand
					break
		typed = []
		wrong_first = false
		var at := v.get_global_rect().position
		for i in PuzzlePassword.LENGTH:
			if not v.state.locked[i]:
				await r.click_at(at + v.key_pos(guess[i]), "key %s" % PuzzlePassword.SYMBOLS[guess[i]])
		if is_instance_valid(v):
			guesses[0] = v.state.guesses.size()
	r.note("laptop password guesses: %d" % guesses[0])
	await r.frames(2)
	return done.call()


## Like a careful player: is any standing guard looking at `point`, or a camera at me?
static func watched(r: ScenarioRunner, point: Vector3) -> bool:
	var h := r.heist()
	for g in h.get_guards():
		if not g.is_down() and g.sees(point):
			return true
	if h.cameras_on:
		for c in r.get_tree().get_nodes_in_group("security_cameras"):
			if c.in_view(r.player()):
				return true
	return false


## Waits (up to `max_s`) until nobody watches me for `calm_s` seconds in a row.
static func wait_unwatched(r: ScenarioRunner, calm_s: float, max_s: float) -> bool:
	var t := 0.0
	var calm := 0.0
	while t < max_s:
		var me := r.player()
		calm = calm + r.get_physics_process_delta_time() if not watched(r, me.global_position + Vector3(0, 1.2, 0)) else 0.0
		if calm >= calm_s:
			return true
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
	return false


## Like a player peeking round a corner: no standing guard within 7 m of the
## route or able to see any point on it, and no camera covering it.
## The last point is where we'll stand and work, so a guard must be 12 m from it.
static func route_clear(r: ScenarioRunner, points: Array, spot_dist := 12.0) -> bool:
	var h := r.heist()
	for g in h.get_guards():
		if g.is_down():
			continue
		var spot: Vector3 = points[-1]
		if Vector2(g.global_position.x, g.global_position.z).distance_to(Vector2(spot.x, spot.z)) < spot_dist and not _walled_off(r, g, spot):
			return false
		for p in points:
			var at: Vector3 = p + Vector3(0, 1.2, 0)
			if g.global_position.distance_to(p) < minf(7.0, spot_dist + 1.0) or g.sees(at):
				return false
	return true


## `v` on this layout: odd seeds mirror the target's x (level.gd `_m`).
static func _mx(r: ScenarioRunner, v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if r.heist().level.mirrored else v


## TO_OFFICE_DOOR on this layout.
static func _office_route(r: ScenarioRunner) -> Array:
	return TO_OFFICE_DOOR.map(func(p: Vector3) -> Vector3: return _mx(r, p))


## Is a guard near `at` walking towards it (the hold arrows' rule, #379)?
## `last` keeps each guard's position from the previous call; a guard seen for
## the first time counts if he faces us (we can't tell yet if he's moving).
static func _guard_coming(r: ScenarioRunner, at: Vector3, last: Dictionary) -> bool:
	var coming := false
	for g in r.heist().get_guards():
		var known: bool = last.has(g)
		var before: Vector3 = last.get(g, g.global_position)
		last[g] = g.global_position
		if g.is_down() or not HoldWatch.coming(g.global_position, g.global_rotation.y, at):
			continue
		if not known or HoldWatch.approaching(g.global_position, before, at):
			coming = true
	return coming


## A wall between the guard and `spot` (different rooms): his distance doesn't matter.
static func _walled_off(r: ScenarioRunner, g: Node3D, spot: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(g.global_position + Vector3(0, 1.6, 0), spot + Vector3(0, 1.2, 0), 1)
	return not r.player().get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Could any camera see `point` at some angle of its sweep (range, cone, walls)?
static func camera_covers(r: ScenarioRunner, point: Vector3, ignore: Node = null) -> bool:
	if not r.heist().cameras_on:
		return false
	for c in r.get_tree().get_nodes_in_group("security_cameras"):
		if c == ignore or c.is_jammed():
			continue
		var eye: Vector3 = c._head.global_position
		var to := point - eye
		if to.length() > c.RANGE:
			continue
		var yaw: float = c.base_yaw
		var forward := Vector2(-sin(yaw), -cos(yaw))
		if absf(rad_to_deg(forward.angle_to(Vector2(to.x, to.z)))) > c.HALF_ANGLE + c.SWEEP:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, point, 1)
		if r.player().get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


static func wait_clear(r: ScenarioRunner, points: Array, max_s: float, spot_dist := 12.0) -> bool:
	return await r.wait_for(func() -> bool: return route_clear(r, points, spot_dist), max_s)


static func _xz(v: Vector3) -> String:
	return "(%.1f, %.1f)" % [v.x, v.z]


## #843: the first free civilian who can see a crook at one of `points` (or
## anywhere along the legs between them) right now, and what: a tool in hand
## there would be witnessed. "" if nobody.
static func _civilian_watching(r: ScenarioRunner, points: Array) -> String:
	var spots: Array[Vector3] = []
	for i in points.size():
		spots.append(points[i])
		if i + 1 < points.size():
			var leg: Vector3 = points[i + 1] - points[i]
			for k in range(1, int(leg.length())):
				spots.append(points[i] + leg * (float(k) / leg.length()))
	for c: Civilian in r.heist().get_civilians():
		if c.cstate != Civilian.CState.IDLE and c.cstate != Civilian.CState.WITNESS:
			continue  # held, tied, out cold or already running: no fresh witness
		for p in spots:
			if c.can_see_point(p + Vector3(0, 1.2, 0)):
				return "%s (sees %s)" % [c.name, _xz(p)]
	return ""


# --- Scenarios -------------------------------------------------------------------

## A way-in run (#385): way_in_<id>, way_in_<id>_calm with the guards on hold, or
## way_in_<id>_crew with crew tactics (#393).
static func _way_in(r: ScenarioRunner, n: String) -> void:
	await WayInRuns.run(r, n.trim_prefix("way_in_").trim_suffix("_calm").trim_suffix("_crew"), n.ends_with("_calm"), n.ends_with("_crew"))


static func _new_game(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	r.check("state is STAGING", "STAGING", HeistScript.State.keys()[h.state])
	var me := r.player()
	r.check("spawned in the moving van's cargo (#400)", true, Ride.in_cargo(me.global_position))
	r.check("riding: the target hidden, the street moving", [true, false, true],
		[h.riding(), h.level.visible, h.get_ride().speed() > 1.0])
	await r.shot("staging")


static func _movement(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	# The ride's cargo (#400) is 4 m wide: drive to the job and measure on its street.
	if not await start_heist_at_van(r):
		return
	var me := r.player()
	# Face west (open street) and measure each gait over 1 s after a 0.3 s ramp.
	await r.look(PI / 2 - me.global_rotation.y, 0.0)
	await r.frames(3)
	var walk := await _speed(r, [])
	r.check("walk speed m/s", PlayerScript.WALK_SPEED, snappedf(walk, 0.1), absf(walk - PlayerScript.WALK_SPEED) < 0.5)
	await r.look(PI, 0.0)  # turn round so the next run stays on the street
	var sprint := await _speed(r, ["sprint"])
	r.check("sprint speed m/s", PlayerScript.SPRINT_SPEED, snappedf(sprint, 0.1), absf(sprint - PlayerScript.SPRINT_SPEED) < 0.6)
	# Camera feel (Phase 5): a sprint widens the view and walking bobs the camera.
	var cam := r.get_viewport().get_camera_3d()
	var base_fov: float = Settings.get_value("fov")
	await r.look(PI, 0.0)
	r.press("sprint")
	r.press("move_up")
	var widest := 0.0
	var lowest := 0.0
	for i in 60:
		await r.frames(1)
		widest = maxf(widest, cam.fov - base_fov)
		lowest = minf(lowest, cam.position.y)
	r.release("move_up")
	r.release("sprint")
	await _sim_wait(r, 0.8)
	r.check("sprinting widens the view (degrees)", ">3", snappedf(widest, 0.1), widest > 3.0)
	r.check("the camera bobs while moving (lowest offset m)", "<-0.01", snappedf(lowest, 0.001), lowest < -0.01)
	r.check("view back to normal after stopping", base_fov, snappedf(cam.fov, 0.1), absf(cam.fov - base_fov) < 0.5)
	await r.tap("crouch")
	r.check("C toggles crouch on", true, me.crouching)
	await r.look(PI, 0.0)
	var crouch := await _speed(r, [])
	r.check("crouch speed m/s", PlayerScript.CROUCH_SPEED, snappedf(crouch, 0.1), absf(crouch - PlayerScript.CROUCH_SPEED) < 0.4)
	await r.tap("crouch")
	r.check("C toggles crouch off", false, me.crouching)
	var y0 := me.global_position.y
	r.press("jump")
	var peak := y0
	for i in 30:
		await r.frames(1)
		peak = maxf(peak, me.global_position.y)
	r.release("jump")
	r.check("Space jumps (peak rise m)", ">0.5", snappedf(peak - y0, 0.01), peak - y0 > 0.5)
	await r.wait(1.0)
	r.check("landed again", true, me.is_on_floor())
	# Jump buffer (Phase 5): a press 0.08 s before touching down still jumps.
	await r.tap("jump")
	var y_land := me.global_position.y
	await _sim_wait(r, 0.52)  # airtime is 2 x 6 / 20 = 0.6 s
	await r.tap("jump")
	var second_peak := y_land
	for i in 50:
		await r.frames(1)
		second_peak = maxf(second_peak, me.global_position.y)
	r.check("an early jump press is buffered (second peak m)", ">0.5", snappedf(second_peak - y_land, 0.01), second_peak - y_land > 0.5)
	await r.wait(1.0)


## Holds W (plus `extra`) for 1.3 s of game time; returns the speed over the
## last 1 s. Game time, not the wall clock, so forced frame rates measure right.
static func _speed(r: ScenarioRunner, extra: Array) -> float:
	var me := r.player()
	for a in extra:
		r.press(a)
	r.press("move_up")
	await _sim_wait(r, 0.3)
	var p0 := me.global_position
	var secs := await _sim_wait(r, 1.0)
	var dist := (me.global_position - p0) * Vector3(1, 0, 1)
	r.release("move_up")
	for a in extra:
		r.release(a)
	await _sim_wait(r, 0.6)
	return dist.length() / secs


static func _sim_wait(r: ScenarioRunner, seconds: float) -> float:
	var t := 0.0
	while t < seconds:
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
	return t


## #262: the generated models on the rack, and each one held in view.
static func _held_items(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var id := r.player().name.to_int()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var mid := HeistScript.rack_rect().get_center()  # the rack, inside the van (#395)
	var stand := Vector3(HeistScript.rack_aisle_x(), 0, mid.y - 1.5)
	await r.walk_to(stand, van_via(r, stand), 0.35, 8.0)
	await r.aim_at(Vector3(mid.x, 1.1, mid.y))
	await r.wait(0.5)
	await r.shot("rack")
	var view: HeldView = r.player().find_child("HeldView", true, false)
	r.check("the held view is under the camera", true, view != null)
	for tool_id: String in ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer",
			"keycard_cloner", "spreader", "emp", "smoke"]:
		if not await take_tool(r, tool_id):
			continue
		await r.aim_at(Vector3(0.0, 1.3, -10.0))  # towards the bank, as when walking off
		await r.wait(0.4)
		r.check("%s shown in view" % tool_id, tool_id, view.shown() if view else "")
		await r.shot("held_" + tool_id)
		# Drop it clear of the rack, so dropped tools don't catch the aim at the next
		# one: out of the van's open back (#395) onto the green zone.
		await r.walk_to(Vector3(2.0, 0, 5.2), [Vector3(0.5, 0, 7.0)], 0.5, 8.0)
		for attempt in 3:  # a tap mid-walk can be eaten; a full hand would fail every later pick-up
			await r.tap("drop")
			if await r.wait_for(func() -> bool: return h.carried_tool(id) == "", 1.0):
				break
		await r.wait(0.3)
		r.check("%s dropped: view empty" % tool_id, "", view.shown() if view else "?")
	r.check("still holding nothing", "", h.carried_tool(id))


## #267: aim down sights and the hold-up lines, through real inputs. Guards and
## cameras are paused (a pistol in the open would bring them and end the run
## early; their own rules are unit-tested): this plays the lines on the crowd.
static func _holdup_lines(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	r.note("guards and cameras paused for this scenario")
	if not await take_tool(r, "pistol"):
		return
	var view: HeldView = me.find_child("HeldView", true, false)
	var cam: Camera3D = r.get_viewport().get_camera_3d()
	r.check("pistol model in view", "pistol", view.shown() if view else "")
	await r.walk_to(Vector3(0, 0, -1.5), [Vector3(0, 0, 3)], 0.5)
	var civ: Civilian = null
	var best := INF
	for c in h.get_civilians():
		var d: float = c.global_position.distance_to(me.global_position)
		if not c.staff and not c.inert and d < best:
			best = d
			civ = c
	await r.walk_to(civ.global_position + (me.global_position - civ.global_position).normalized() * 4.0, [], 0.6, 8.0)
	civ.process_mode = Node.PROCESS_MODE_DISABLED  # stand still for the photos
	await r.aim_at(civ.global_position + Vector3(0, 1.2, 0))
	await r.wait(0.4)
	await r.shot("pistol_hip")
	var base_fov := cam.fov
	r.press("aim")
	await r.wait(0.4)
	r.check("aiming (RMB held)", true, me.aiming)
	r.check("gun on the sights", true, view.aim_amount() >= 0.99)
	r.check("view zoomed to x0.7", true, absf(cam.fov - base_fov * CameraFeel.ADS_FOV) < 1.0)
	for i in 3:  # aiming turns slower: settle on them
		await r.aim_at(civ.global_position + Vector3(0, 1.2, 0))
	await r.wait(0.3)
	r.note("lines: %s" % [me.holdup_lines])
	r.check("Hands up! is offered for the customer", true, "hands_up" in me.holdup_lines)
	await r.shot("pistol_aimed_lines")
	r.check("Hands up! highlighted first", 0, me.holdup_pick)
	await r.tap("takedown")
	var up := await r.wait_for(func() -> bool: return civ.surrendered, 2.0)
	r.check("F says it: the customer puts their hands up", true, up)
	await r.wait(0.5)
	await r.shot("hands_up_answer")
	# Count to a hundred, by its number key.
	await r.wait(HoldupLines.LINE_COOLDOWN)
	var count_at: int = me.holdup_lines.find("count")
	r.check("Count to a hundred is offered now", true, count_at >= 0)
	if count_at >= 0:
		var before: float = civ.down_left
		await r.key(KEY_1 + count_at)
		await r.wait(0.3)
		r.check("number key says it: they stay down longer", true, civ.down_left > before + 1.0)
	# Walk with me: pick it with the wheel, say it with F, back off.
	await r.wait(HoldupLines.LINE_COOLDOWN)
	var walk_at: int = me.holdup_lines.find("walk")
	r.check("Walk with me is offered", true, walk_at >= 0)
	for i in posmod(walk_at - me.holdup_pick, maxi(me.holdup_lines.size(), 1)):
		await r.wheel(true)
	r.check("the wheel moved the highlight to Walk with me", "walk", me.holdup_lines[me.holdup_pick] if me.holdup_pick < me.holdup_lines.size() else "")
	await r.tap("takedown")
	await r.wait(0.3)
	r.check("they walk with you", str(civ.name), h.get_holdup_lines().walkers.get(id, ""))
	civ.process_mode = Node.PROCESS_MODE_INHERIT
	var start := civ.global_position
	var p0 := me.global_position
	r.press("move_down")
	await r.wait(1.2)
	r.release("move_down")
	var speed := (me.global_position - p0).length() / 1.2
	r.note("aimed walking speed %.2f m/s" % speed)
	r.check("aiming walks slower (x0.55)", true, speed <= PlayerScript.WALK_SPEED * PlayerScript.ADS_SPEED + 0.3)
	await r.wait(0.8)
	r.check("the customer followed", true, civ.global_position.distance_to(start) > 0.5)
	await r.shot("walk_with_me")
	# A crowd line at whoever else is around.
	await r.wait(HoldupLines.LINE_COOLDOWN)
	var other: Civilian = null
	best = INF
	for c in h.get_civilians():
		var d: float = c.global_position.distance_to(me.global_position)
		if c != civ and not c.inert and not c.is_out() and not c.is_restrained() and d < best:
			best = d
			other = c
	if other != null:
		other.process_mode = Node.PROCESS_MODE_DISABLED
		await r.walk_to(other.global_position + (me.global_position - other.global_position).normalized() * 5.0, [], 0.8, 10.0)
		for i in 3:
			await r.aim_at(other.global_position + Vector3(0, 1.2, 0))
	await r.wait(0.3)
	var crowd_at: int = me.holdup_lines.find("crowd_freeze")
	r.note("crowd lines: %s" % [me.holdup_lines])
	var free_in_front := 0
	for n in h.get_holdup_lines().crowd(id, me.get_node("Head").global_position, -me.get_node("Head").global_basis.z):
		if n is Civilian and not n.is_out() and not n.is_restrained():
			free_in_front += 1
	if crowd_at >= 0 and free_in_front > 0:
		var held := 0
		for c in h.get_civilians():
			held += 1 if c.surrendered else 0
		await r.key(KEY_1 + crowd_at)
		await r.wait(0.5)
		var after := 0
		for c in h.get_civilians():
			after += 1 if c.surrendered else 0
		r.check("Nobody move: more people freeze", true, after > held)
		await r.shot("crowd_freeze")
	else:
		r.note("nobody else in front: crowd line skipped")
	r.release("aim")
	await r.wait(0.4)
	r.check("let go of RMB: sights down", true, view.aim_amount() <= 0.01)
	r.check("view back to the normal FOV", true, absf(cam.fov - base_fov) < 1.0)
	r.check("no hold-up lines without aiming", 0, me.holdup_lines.size())
	# The taser: aimed and fired with LMB.
	await r.tap("drop")
	await r.wait(0.3)
	await r.walk_to(Vector3(0, 0, 3), [Vector3(0, 0, -1.5)], 0.6, 15.0)
	if not await take_tool(r, "taser"):
		return
	r.check("taser model in view", "taser", view.shown())
	await r.walk_to(Vector3(0, 0, -1.5), [Vector3(0, 0, 3)], 0.5)
	# The customers are all down by now: the nearest guard (paused at his post).
	var target: Node3D = null
	best = INF
	for g in h.get_guards():
		var d: float = g.global_position.distance_to(me.global_position)
		if not g.is_out() and d < best:
			best = d
			target = g
	r.check("a guard to tase", true, target != null)
	r.press("aim")
	await r.wait(0.3)
	await r.shot("taser_aimed")
	if target != null:
		target.process_mode = Node.PROCESS_MODE_DISABLED
		await r.walk_to(target.global_position + (me.global_position - target.global_position).normalized() * 4.0, [], 0.6, 15.0)
		for i in 3:
			await r.aim_at(target.global_position + Vector3(0, 1.0, 0))
		var kick := [0.0]
		var tased := await r.hold("fire", func() -> bool:
			kick[0] = maxf(kick[0], view.kick_amount())
			return target.is_out(), 2.0)
		for i in 5:
			await r.frames(1)
			kick[0] = maxf(kick[0], view.kick_amount())
		r.note("taser target %s at %.1f m, prompt '%s'" % [target.name, target.global_position.distance_to(me.global_position), me.interact_prompt.replace("\n", " | ")])
		r.check("LMB fires the taser (target out cold)", true, tased)
		r.check("the gun kicked", true, kick[0] > 0.1)
		await r.shot("taser_fired")
	r.release("aim")
	await r.wait(0.3)


## #379: note when the hold arrows first show and when the alarm rings.
static func _watch_hold_cues(r: ScenarioRunner, seen: Dictionary) -> void:
	var h := r.heist()
	var t0 := r._now()
	while h != null and is_instance_valid(h) and h.is_active():
		var me := r.player()
		if me != null and seen.cue < 0.0 and not (me.get("hold_cues") as Array).is_empty():
			seen.cue = r._now() - t0
			r.note("a hold arrow showed at %.1f s (%d guard(s) coming)" % [seen.cue, (me.get("hold_cues") as Array).size()])
		if seen.alarm < 0.0 and h.is_alarm():
			seen.alarm = r._now() - t0
			r.note("the alarm rang at %.1f s" % seen.alarm)
		await r.get_tree().physics_frame


static func _bank_stealth(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var id := r.player().name.to_int()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)  # the rack's tools need a mask (customers can't take them)
	if not await take_tool(r, "lockpicks"):
		return
	# Odd seeds mirror the bank (the office on the east side); the street doesn't.
	var route := _office_route(r)
	var door_aim := _mx(r, Vector3(-8, 1.3, -10.9))
	var seen := {"cue": -1.0, "alarm": -1.0}
	_watch_hold_cues(r, seen)  # #379: does the edge arrow come before the alarm?
	# Masked, wait on the rack's side, against the front wall well clear of the
	# doorway (#384: the hall sees out of it at a slant). The door's
	# recess hides the picker from anyone more than a few metres off, so the hall
	# only needs to be clear along the way there and around the door.
	await r.walk_to(Vector3(-4.5, 0, 0.6), [Vector3(-3.5, 0, 4.0)], 0.4)
	# #843: and until no customer or lobby post can see the way there right now
	# (lockpicks in view is a report). A customer can still turn our way mid-run.
	var walk: Array = [Vector3(-4.5, 0, 0.6), Vector3(-0.3, 0, 0.8)] + route
	var hall_clear := await r.wait_for(func() -> bool:
		return route_clear(r, route, 6.0) and _civilian_watching(r, walk) == "", 120.0)
	var watcher := _civilian_watching(r, walk)
	if watcher != "":
		r.note("still in view of %s after the wait" % watcher)
	r.check("hall clear to run for the office door", true, hall_clear)
	await r.walk_to(route[-1], [Vector3(-0.3, 0, 0.8)] + route.slice(0, -1), 0.4, 14.0, true)
	await r.aim_at(door_aim)
	# Play it quietly (#380): an arrow while picking means a guard is walking at
	# us, so let go and wait it out (the pins we set stay set).
	var picked := false
	var backed_off := 0
	var arrow := [false]
	for attempt in 5:  # the hall patrol passes the door often
		arrow[0] = false
		picked = await pick_lock(r, func() -> bool: return h.office_door_open, 20.0, "",
			func() -> bool:
				var me := r.player()
				arrow[0] = me != null and not (me.get("hold_cues") as Array).is_empty()
				return arrow[0])
		if picked or h.is_alarm() or not arrow[0]:
			break  # open, caught, or the pick just ran out (not an arrow): no backing off
		# Someone's walking at us: let go, crouch in the alcove's shadow until the
		# footsteps pass (#384), then carry on (the pins stay set).
		backed_off += 1
		await r.tap("crouch")
		# The arrows only show while holding, so listen instead (a player hears
		# the footsteps too): wait until nobody near is walking our way (he's
		# passed, or turned back).
		var heard := {}
		await r.wait_for(func() -> bool:
			var me := r.player()
			return me == null or not _guard_coming(r, me.global_position, heard) or h.is_alarm(), 20.0)
		await r.wait(1.5)
		await r.tap("crouch")
		await r.aim_at(door_aim)
	r.note("backed off %d time(s) for a hold arrow" % backed_off)
	r.check("office door picked open (hold E with lockpicks)", true, picked)
	await r.tap("drop")
	r.check("G drops the lockpicks", "", h.carried_tool(id))
	await r.shot("office_door_open")
	# Slip away at once (#384 review): the open doorway looks straight into the
	# office guard's patrol, 1.6 m in. Back out to the street the way we came.
	var back: Array = route.duplicate()
	back.reverse()
	back.append(Vector3(-0.3, 0, 0.8))
	await r.walk_to(Vector3(-4.5, 0, 0.6), back.slice(1), 0.5, 15.0, true)
	await r.wait(3.0)  # the last glimpse of us has time to turn into a warning
	# The goal (#380): the door open and the crew back outside with no alarm,
	# checked here so the long watch below can't time it out.
	seen.door = seen.alarm
	r.check("the quiet run stayed quiet: no alarm through the office door and back out (#380)", -1.0, seen.alarm, seen.alarm < 0.0)
	r.check("no alarm after picking the lock", false, h.is_alarm())
	# Watch the office guard for a while from the street: does he stay on his route?
	var g: Node3D = null
	for gg in h.get_guards():
		if gg.name == "GuardOffice":
			g = gg
	var still := 0.0
	var last := g.global_position
	var worst := 0.0
	var watched_s := 0.0
	for i in 40:
		await r.wait(0.5)
		if h.state != HeistScript.State.CASING:
			break  # an alarm: everyone chases, so "off duty" doesn't apply any more
		watched_s += 0.5
		if g.global_position.distance_to(last) < 0.2 and not g.is_investigating():
			still += 0.5
			worst = maxf(worst, still)
			if still == 1.5:
				r.note("office guard still at (%.1f, %.1f) yaw %d, state %s" % [g.global_position.x, g.global_position.z, int(rad_to_deg(g.global_rotation.y)), DebugOverlay.state_of(g)])
		else:
			still = 0.0
		last = g.global_position
	# K11 (fixed in Phase 6; test_guard_return.gd proves it): he used to follow
	# noise out of the office and then press into a wall.
	if watched_s >= 10.0:
		r.check("office guard never stands still off-duty after the door opens (longest, s)", "<3", worst, worst < 3.0)
	else:
		r.note("K11 watch cut short by an alarm after %.1f s: not measured this run" % watched_s)
	if seen.get("door", -1.0) >= 0.0:  # #379: the patrol came back while we picked: the arrow came first
		r.check("a hold arrow showed before the alarm", true, seen.cue >= 0.0 and seen.cue < seen.alarm)


## Pure (#344): the most a lone escape short of the score line pays in cut and
## finish line: the short share of the cash secured (a quarter with the job
## missed, a half with no job) plus the finish line pro-rated by time, both
## times the difficulty's payout. The secret objective is a bonus on top
## (cut_and_finish() leaves it out).
static func pocket_money_cap(cash: int, heist_seconds: float, mult := 1.0, job_missed := true) -> int:
	var share := Progression.SHORT_SHARE * (Progression.JOB_MISSED_SHARE if job_missed else 1.0)
	return int(cash * share * mult) + int(Progression.JOB_DONE * mult * Progression.time_scale(heist_seconds))


## Pure (#344): a payout's lines added up, without the secret objective's.
static func cut_and_finish(lines: Array) -> int:
	var total := 0
	for l in lines:
		if not (l[0] is String and str(l[0]).begins_with("Objective:")):
			total += int(l[1])
	return total


## A whole heist at the jewellers, quietly: pick it on the job board, bolt
## cutters on the gate, the glass cutter on a case, the jewels to the van, escape.
static func _jewelry_heist(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # a post-launch target: on the board for this run
	if not await host_from_menu(r):
		return
	var h := r.heist()
	h.crew_size = 4  # this run checks the loud balance at the base tuning: a full crew's flooded engine (#377)
	var id := r.player().name.to_int()
	# The job board, by the van: press E, click the jewellers in the list.
	var picked_job := await pick_job(r, "jewelry", true)
	r.check("picked the jewellers on the job board (E, then a click)", true, picked_job)
	await r.frames(10)
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var obstacles: Dictionary = h.level.obstacles
	if not r.check("the jewellers' gate exists", true, obstacles.has("gate")):
		return
	if not await take_tool(r, "bolt_cutters"):
		return
	await r.walk_to(Vector3(0, 0, 1.3), [Vector3(0, 0, 3)], 0.35)
	await r.aim_at(obstacles.gate.global_position)
	await r.tap("interact")  # the cutters' pump (#632)
	var cut := await solve_pump(r, r.player().puzzle_panel(), func() -> bool: return obstacles.gate.open, 6.0)
	r.check("gate chain cut (E with bolt cutters, the handles pumped)", true, cut)
	await r.tap("drop")
	# Loud balance: the alarm floods the van's engine (ENGINE_WARMUP) and the
	# guards jog. A solo smash-and-grab plans for it: a pistol stashed by the
	# van for a warning shot while the engine catches.
	if not await take_tool(r, "pistol"):
		return
	var pistol: Node3D = null
	for t in h.get_tools():
		if t.tool_id == "pistol":
			pistol = t
	await r.walk_to(Vector3(1.6, 0, 4.6), [Vector3(1.6, 0, 3.6)], 0.4)
	await r.tap("drop")
	await r.wait(0.3)
	# Every case is on camera (by design), so this run goes loud: the case by the
	# back door, smashed (no tool), jewels in hand (light: full sprint), out.
	var case_i := 1
	var case_node: Node3D = obstacles.get("case:%d" % case_i)
	if not r.check("the case by the back door exists", true, case_node != null):
		return
	var stand := Vector3(case_node.global_position.x, 0, case_node.global_position.z + 0.9)
	var route := [Vector3(0, 0, 3), Vector3(0, 0, 0), Vector3(0, 0, -3), Vector3(0, 0, -4.8), stand]
	await r.walk_to(Vector3(0, 0, -2.5), route.slice(0, 2), 0.4)
	r.check("guard away from the case", true, await wait_clear(r, route.slice(3), 90.0, 12.0))
	await r.walk_to(stand, route.slice(2, -1), 0.3, 6.0, true)
	await r.aim_at(case_node.global_position + Vector3(0, 0.3, 0))
	var opened := await r.hold("interact", func() -> bool: return case_node.open, 8.0)
	r.check("case smashed (hold E, no tool)", true, opened)
	var jewel: Node3D = null
	for it in h.get_items():
		if it.name == "Jewel%d" % case_i:
			jewel = it
	await r.aim_at(jewel.global_position)
	var got := await r.hold("interact", func() -> bool: return h.carried_item(id) == jewel, 5.0)  # slack for a loaded machine
	r.check("took the jewels (hold E)", true, got)
	await r.shot("jewels")
	var out: Array = route.duplicate()
	out.reverse()
	await r.walk_to(Vector3(0, 0, 3.0), out.slice(1), 0.5, 20.0, true)
	# Like a player under pursuit: look at the van door and hold E while
	# running into the green zone, so the 2 s count starts on arrival.
	await r.aim_at(Vector3(0, 1.2, 7.5))
	r.press("interact")
	await r.walk_to(Vector3(0, 0, 5.4), [], 0.5, 4.0, true)
	r.release("interact")
	var secured := await r.wait_for(func() -> bool: return h.cash > 0, 3.0)
	r.check("jewels secured at the van (cash > 0)", true, secured)
	r.note("alarm: %s (%s)" % [h.is_alarm(), h.alarm_reason])
	var pay := watch_payout(r)
	# Loud balance: the alarm flooded the engine, so the van can't leave yet.
	await r.aim_at(Vector3(0, 1.2, 7.5))
	await r.frames(3)
	var prompt: String = r.player().interact_prompt
	r.check("the van waits for the flooded engine after the alarm", true,
		h.engine_left > 0.0 and prompt.contains("flooded"))
	# Standing at the van alone is a bust (they jog faster than a walk): grab
	# the stashed pistol and fire a warning shot as they close, so they duck.
	await r.aim_at(pistol.global_position)
	var armed := await r.hold("interact", func() -> bool: return h.carried_tool(id) == "pistol", 2.0)
	r.check("picked up the stashed pistol (hold E)", true, armed)
	await r.wait_for(func() -> bool:
		for g in h.get_guards():
			if not g.is_out() and g.global_position.distance_to(r.player().global_position) < 9.0:
				return true
		return h.engine_left <= 0.0, 6.0)
	var shots := [0]
	var on_event := func(kind: String, _d: Dictionary) -> void:
		if kind == "warning_shot":
			shots[0] += 1
	h.heist_event.connect(on_event)
	if h.engine_left > 0.0 and not h.is_cuffed(id):
		await r.aim_at(r.player().global_position + Vector3(0, 12, -2))  # at the sky
		await r.hold("takedown", func() -> bool: return shots[0] > 0, 1.5)
		r.check("a warning shot sends the chasing guards into cover", true, shots[0] > 0)
	h.heist_event.disconnect(on_event)
	await r.wait_for(func() -> bool: return h.engine_left <= 0.0 or h.is_cuffed(id), 6.0)
	await r.aim_at(Vector3(0, 1.2, 7.5))
	var escaped: bool = not h.is_cuffed(id) and await r.hold("interact",
		func() -> bool: return h.state == HeistScript.State.ESCAPED, 2.5)
	# K10 still holds in spirit: once the engine runs the van leaves 0.75 s
	# after E, so you don't stand still under a guard's hand.
	r.check("escaped in the van once the engine caught (hold E)", true, escaped)
	r.note("heist over %.1f s after it started" % h.heist_seconds)
	await r.wait_for(func() -> bool: return not pay.is_empty(), 3.0)
	if not pay.is_empty():
		var lines := PackedStringArray()
		for l in pay[0].lines:
			lines.append("%s %d" % [I18n.show(str(l[0])), int(l[1])])
		r.note("payout: $%d, +%d XP: %s" % [pay[0].total, pay[0].xp, ", ".join(lines)])
		# Out short of the score line, solo: pocket money, the short share of what
		# was secured plus the finish line pro-rated by time (#344: a fixed $1,000
		# failed when a slow run or another layout stretched the heist, or the
		# secret objective dealt was one this run completes).
		var job_missed: bool = h.get_job() != null and not h.get_job().current.is_empty() and not h.job_done()
		var most := pocket_money_cap(h.cash, h.heist_seconds, Difficulty.value(Difficulty.of(h), "payout"), job_missed)
		var cut_fin := cut_and_finish(pay[0].lines)
		r.check("a lone smash-and-grab pays pocket money (short, quick)", "<=%d" % most, cut_fin,
			not h.haul_ok() and cut_fin <= most)
	await r.wait(1.0)
	await r.shot("results")
	await _play_again(r)


## The payout this machine gets at the reveal, in a one-element array once it lands.
static func watch_payout(r: ScenarioRunner) -> Array:
	var got: Array = []
	var roles := r.get_tree().get_first_node_in_group("roles")
	if roles != null:
		roles.payout_received.connect(func(s: Dictionary) -> void: got.append(s), CONNECT_ONE_SHOT)
	return got


## Casing, unmasked: walk into the bank hall, look at a customer, and the prompt
## reads their temperament (Phase 6, crowd_read.gd).
static func _crowd_read(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not await start_heist_at_van(r):
		return
	var id := r.player().name.to_int()
	r.check("still unmasked (casing)", true, h.is_unmasked(id))
	await r.walk_to(Vector3(0, 0, -1.5), [Vector3(0, 0, 3)], 0.5)
	var civ: Node3D = null
	var best := INF
	for c in h.get_civilians():
		var d: float = c.global_position.distance_to(r.player().global_position)
		if not c.staff and d < best:
			best = d
			civ = c
	# Into the hall first, around the concierge's post by the door (#848: a
	# customer can stroll on the far side of it).
	var mid := Vector3(signf(civ.global_position.x) * 3.0, 0, -3.2)
	await r.walk_to(mid, [], 0.6, 6.0)
	await r.walk_to(civ.global_position + (mid - civ.global_position).normalized() * 2.0, [], 0.5, 6.0)
	var read := ""
	for i in 90:  # keep looking at them as they wander
		await r.aim_at(civ.global_position + Vector3(0, 1.2, 0))
		var p: String = r.player().interact_prompt
		if p.find("—") >= 0 and (p.find("Calm") >= 0 or p.find("Nervous") >= 0 or p.find("Bold") >= 0 or p.find("Nosy") >= 0):
			read = p
			break
	r.note("prompt: " + read.replace("\n", " | "))
	r.check("looking at a customer while casing reads them", true, read != "")
	r.check("the read matches their temperament", true, read.to_lower().find(civ.temperament) >= 0)
	r.note("layout %d: %s" % [h.layout_seed, civ.temperament])


## Temperament tells (#276): with --seed=2 the bank's four customers are one of
## each temperament. They're stood in a row in the hall (no route, so they stay)
## facing the player, who watches unmasked; each shows only its own tells.
static func _temperament_tells(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not await start_heist_at_van(r):
		return
	var id := r.player().name.to_int()
	r.check("still unmasked (casing)", true, h.is_unmasked(id))
	var civs: Array = h.get_civilians().filter(func(c: Civilian) -> bool: return not c.staff)
	civs.sort_custom(func(a: Civilian, b: Civilian) -> bool: return Civilian.TEMPERAMENTS.find(a.temperament) < Civilian.TEMPERAMENTS.find(b.temperament))
	var kinds := {}
	for c: Civilian in civs:
		kinds[c.temperament] = true
	if not r.check("one customer of each temperament (layout 2)", 4, kinds.size()):
		return
	# No NPC-to-NPC chats here: stood together they'd talk (a shared pose that
	# turns them to each other), which isn't a tell.
	h.get_node("NpcTalk").process_mode = Node.PROCESS_MODE_DISABLED
	# Left to right: calm, nervous, bold, nosy, 1.6 m apart, 4 m in front of the player's spot.
	var stand := Vector3(0, 0.1, -2.0)
	r.player().global_position = stand
	for i in civs.size():
		var c: Civilian = civs[i]
		var spot := Vector3(-2.4 + 1.6 * i, 0.05, -5.0)
		c.wander = [spot]  # a one-point route, as a level gives one standing customer
		c._wp = 0
		c.global_position = spot
		c.rotation.y = PI
		c.home_yaw = PI  # a one-point route is a post: they turn back to its facing (#383, #883)
	await r.wait(0.5)
	await r.aim_at(Vector3(0, 1.0, -5.0))
	var card := r.get_tree().root.find_child("RoleCard", true, false) as RoleCard
	if card != null:
		card.visible = false  # out of the way for the shots (it waits for a captured mouse)
	var turned := {}
	var poses := {}
	var start := {}
	var facing_moved := false
	for c: Civilian in civs:
		start[c] = c.rotation.y
	for k in 160:  # 8 s of idling: glances, looks and pose changes
		await r.get_tree().physics_frame
		await r.get_tree().physics_frame
		for c: Civilian in civs:
			poses[c.temperament + ":" + c.activity] = true
			if absf(c.look_yaw) > 0.4:
				turned[c.temperament] = true  # the body model turned (a tell)
			if absf(angle_difference(start[c], c.rotation.y)) > 0.01:
				facing_moved = true
		if k == 40 or k == 100:
			await r.shot("tells_%d" % k)
	r.note("poses seen: %s; turned: %s" % [poses.keys(), turned.keys()])
	for c: Civilian in civs:
		r.check("%s only shows its own poses" % c.temperament, true,
			poses.keys().all(func(p: String) -> bool: return not p.begins_with(c.temperament + ":") or ("pose:" + (p.get_slice(":", 1) if p.get_slice(":", 1) != "" else "stand")) in Civilian.tells(c.temperament)))
	r.check("the nervous one glanced about", true, turned.has("nervous"))
	r.check("the nosy one turned to watch the unmasked player", true, turned.has("nosy"))
	r.check("the calm and bold ones didn't turn", false, turned.has("calm") or turned.has("bold"))
	r.check("no tell turned what anyone sees (their facing)", false, facing_moved)


## NPC life: cartoon bodies (ToonNpc), chatting NPCs up, NPC-to-NPC chats (NpcTalk).
static func _npc_life(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not await start_heist_at_van(r):
		return
	var windowed := DisplayServer.get_name() != "headless"
	var built := 0
	for n in h.get_guards() + h.get_civilians():
		if n.npc_body != null and n.npc_body.is_built():
			built += 1
	if windowed:
		r.check("every guard and civilian has a cartoon body", h.get_guards().size() + h.get_civilians().size(), built)
	else:
		r.note("headless: no models built (by design); poses still run")
	await r.walk_to(Vector3(0, 0, -1.5), [Vector3(0, 0, 3)], 0.5)
	# Chat up the nearest customer.
	var civ: Node3D = null
	var best := INF
	for c in h.get_civilians():
		var d: float = c.global_position.distance_to(r.player().global_position)
		if not c.staff and d < best:
			best = d
			civ = c
	var talked := false
	for attempt in 4:
		await r.walk_to(civ.global_position + (r.player().global_position - civ.global_position).normalized() * 2.0, [], 0.5, 6.0)
		await r.aim_at(civ.global_position + Vector3(0, 1.2, 0))
		if r.player().interact_prompt.find("Chat") < 0:
			continue
		talked = await r.hold("interact", func() -> bool: return _chatted(r, civ), 3.0)
		if talked:
			break
	r.check("holding E on a customer starts a chat", true, talked and _said(civ))
	if talked:
		r.note("%s (%s): %s" % [civ.name, civ.temperament, (civ.get_node("SpeechBubble") as Label3D).text])
		r.check("they stop to talk", "talk", civ.activity)
		r.shot("customer_chat")
	# Chat up the hall guard (he patrols the public hall).
	var guard: Node3D = null
	for g in h.get_guards():
		if g.name == "GuardHall":
			guard = g
	var stopped := false
	for attempt in 8:
		# He patrols: close in by short steps until he's within chatting range.
		for step in 30:
			if r.player().global_position.distance_to(guard.global_position) < NpcTalk.CHAT_RANGE - 1.0:
				break
			await r.walk_to(guard.global_position, [], 2.0, 0.6)
		await r.aim_at(guard.global_position + Vector3(0, 1.4, 0))
		if r.player().interact_prompt.find("Chat with the guard") < 0:
			r.note("no chat prompt yet: '%s', %.1f m from %s" % [r.player().interact_prompt.replace("\n", " | "),
				r.player().global_position.distance_to(guard.global_position), guard.name])
			continue
		# Hold E and keep him in the crosshair as he walks, as a player would.
		r.press("interact")
		var until := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < until and not _chatted(r, guard):
			await r.aim_at(guard.global_position + Vector3(0, 1.4, 0))
		r.release("interact")
		await r.frames(2)
		if _chatted(r, guard):
			stopped = guard.chatting
			break
	r.check("holding E on a guard: he answers", true, _chatted(r, guard) and _said(guard))
	r.check("and stops to talk", true, stopped)
	if _said(guard):
		r.note("%s: %s" % [guard.name, (guard.get_node("SpeechBubble") as Label3D).text])
		r.shot("guard_chat")
	r.check("chatting is still casing (no alarm)", false, h.is_alarm())
	# NPCs chat among themselves (not on layout seed 0, which stays scripted).
	var talk: NpcTalk = h.get_node("NpcTalk")
	if not NpcTalk.meets_allowed(h.layout_seed, h.level_id):
		r.note("layout %d: NPC-to-NPC chats are off by design" % h.layout_seed)
		return
	# Any chat since the heist began counts (guards only meet in sight of each
	# other, so on some layouts it's customers who do the talking).
	var met := await r.wait_for(func() -> bool: return talk.chats_started > 0, 90.0)
	r.check("two NPCs strike up a chat by themselves", true, met)
	if met and talk.chat_count() == 0:
		await r.wait_for(func() -> bool: return talk.chat_count() > 0, 60.0)
	if talk.chat_count() > 0:
		var pair: Array = talk._chats[0].members
		await r.wait(1.0)
		await r.aim_at(pair[0].global_position + Vector3(0, 1.4, 0))
		r.note("%s and %s are chatting" % [pair[0].name, pair[1].name])
		r.shot("npc_chat")


## Did the crew chat `npc` up (the host's "npc_chat" event)?
static func _chatted(r: ScenarioRunner, npc: Node3D) -> bool:
	for e in r.events:
		if e.kind == "npc_chat" and e.data.contains(str(npc.name)):
			return true
	return false


static func _said(npc: Node3D) -> bool:
	var b := npc.get_node_or_null("SpeechBubble") as Label3D
	return b != null and b.text != "" and b.modulate.a > 0.5


## Stability (Phase 9): cycle the job board through every target three times
## (each swap frees one level and builds the next), then check the bank comes
## back with the same node count and memory hasn't crept up: leaks show here.
static func _level_soak(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # soak every target (post-launch ones too) for leaks
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var picker := r.get_tree().get_first_node_in_group("job_picker") as JobPicker
	# Esc / B closes the list without a rebuild.
	var board: Node3D = h._job_board
	var stand := Vector3(board.global_position.x, 0, board.global_position.z - 1.3)
	await r.walk_to(stand, van_via(r, stand), 0.4, 12.0)  # on the van's bulkhead (#395)
	await r.aim_at(board.global_position)
	await r.tap("interact")
	var opened := await r.wait_for(func() -> bool: return picker.visible, 2.0)
	r.check("E on the job board opens the list", true, opened)
	r.check("the list shows every target on the board", Levels.available(), picker.ids())
	await r.frames(5)
	await r.shot("job_picker")  # windowed runs only
	await r.ui("ui_cancel")
	r.check("Esc / B closes it, same job", ["bank", false, false], [h.level_id, picker.visible, r.game._pause.visible])
	await r.frames(30)
	var start_level: String = h.level_id
	var nodes0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var swaps := 0
	var targets := Levels.available().size()
	var cycle_mem: Array[float] = []  # static memory after each full cycle
	var cycles := 4
	var orphans0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in targets * cycles:
		# The next target, picked with the arrows / D-pad and Enter / A: one rebuild each.
		# (A new layout respawns the crew by the van: pick_job walks back to the board.)
		var order := Levels.available()
		var next: String = order[(order.find(h.level_id) + 1) % order.size()]
		if await pick_job(r, next, false):
			swaps += 1
		await r.frames(20)
		if (i + 1) % targets == 0:
			cycle_mem.append(Performance.get_monitor(Performance.MEMORY_STATIC))
	await r.frames(60)
	r.check("swapped levels through the job board", targets * cycles, swaps)
	r.check("back on the first target", start_level, h.level_id)
	var nodes1 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem1 := Performance.get_monitor(Performance.MEMORY_STATIC)
	r.note("nodes %d -> %d, static memory %.1f -> %.1f MB" % [nodes0, nodes1, mem0 / 1048576.0, mem1 / 1048576.0])
	r.check("node count back where it was (leaked nodes)", 0, nodes1 - nodes0, absi(nodes1 - nodes0) <= 5)
	# The first cycle loads every target once (its materials, navmesh, sounds);
	# after that, growth per cycle is what a leak would look like.
	var per_cycle := PackedStringArray()
	for m in cycle_mem:
		per_cycle.append("%.2f" % (m / 1048576.0))
	r.note("static memory after each cycle: %s MB" % ", ".join(per_cycle))
	var slope := (cycle_mem[-1] - cycle_mem[0]) / maxf(1.0, cycle_mem.size() - 1.0) / 1048576.0
	r.note("growth after the first cycle: %.2f MB per cycle (%d swaps a cycle)" % [slope, targets])
	r.check("memory growth after the first cycle under 0.5 MB a cycle", "<0.5", snappedf(slope, 0.01), slope < 0.5)
	var orphans1 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	r.check("no orphaned nodes left by the swaps", orphans0, orphans1, orphans1 <= orphans0)


static func _play_again(r: ScenarioRunner) -> void:
	var h := r.heist()
	var cap := r.get_tree().get_first_node_in_group("captions")
	if cap != null:  # K12: never over the results buttons
		r.check("captions sit at the top over the results screen", true, cap.is_docked_top)
		var play := r._find_button(r.get_tree().root, "Play again")
		if play != null:
			r.check("captions don't overlap the Play again button", false,
				cap.get_global_rect().intersects(play.get_global_rect()))
	var clicked := await r.click_button("Play again")
	r.check("clicked Play again", true, clicked)
	var back := await r.wait_for(func() -> bool: return h.state == HeistScript.State.STAGING, 5.0)
	r.check("back in staging after Play again", true, back)
	var respawned := await r.wait_for(func() -> bool: return r.player() != null, 3.0)
	r.check("player respawned", true, respawned)
	if respawned and h.ride_enabled():  # back in the moving van (#400)
		await r.frames(3)
		r.check("back on the ride: in the cargo, the target hidden", [true, true, false],
			[Ride.in_cargo(r.player().global_position), h.riding(), h.level.visible])


static func _heist_start_hud(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	var t0 := Time.get_ticks_msec()
	var card: RoleCard = r.game.get_node("UI/RoleCard")
	var hud: Hud = r.game.get_node("UI/Hud")
	var ui: Node = r.game.get_node("UI")
	var got_role := await r.wait_for(func() -> bool: return card.is_showing(), 3.0)
	r.check("the role card is up", true, got_role)
	r.check("the corner waits for the card", false, hud.is_secret_visible())
	r.check("holding E at the van counted as using it", true, HudDeclutter.used.has("interact"))
	var hints: Array = hud.status_bar().hints
	r.check("the status bar no longer hints E", false, hints.has(HudDeclutter.hint_pairs(["interact"] as Array[String])[0]))
	r.note("status hints: %s" % str(hints))
	await r.shot("card")
	await r.wait(RoleCard.SPIN_TIME + 0.2)
	await r.tap("fire")  # the first interaction (a click)
	var gone := await r.wait_for(func() -> bool: return not card.is_showing(), 1.0)
	r.check("the first shot collapses the card", true, gone)
	r.check("the corner appears as it lands", true, hud.is_secret_visible())
	await r.wait(maxf(0.0, 10.0 - (Time.get_ticks_msec() - t0) / 1000.0))
	var blocks := HudDeclutter.visible_blocks(ui)
	r.note("text blocks at 10 s: %d" % blocks)
	r.check("at most 4 text blocks 10 s in", true, blocks <= 4)
	await r.shot("ten_seconds")
	await r.tap("toggle_secret")
	r.check("Tab hides the corner", false, hud.is_secret_visible())
	await r.tap("toggle_secret")
	r.check("Tab shows it again", true, hud.is_secret_visible())
	var back := await r.wait_for(func() -> bool: return card.is_showing(), 0.5)
	r.check("...and recalls the card", true, back)


## Talking to NPCs by text (#383) through real input: the box, typing, sending.
static func _talk_text(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	var h := r.heist()
	var me := r.player()
	var net: TalkNet = h.get_node("TalkNet")
	var box: TalkInput = h.get_node("TalkInput")
	var teller: Node3D = h.level.keyholder
	var said: Array = []
	net.say_requested.connect(func(peer: int, text: String, path: NodePath, mode: int, _delivery: String) -> void:
		said.append({"peer": peer, "text": text, "path": path, "mode": mode}))
	# 2.5 m in front of the Teller, looking at her face.
	var spot := teller.global_position + teller.global_basis.z * 2.5
	me.global_position = Vector3(spot.x, teller.global_position.y + 0.1, spot.z)
	await r.wait(0.3)
	await r.aim_at(teller.global_position + Vector3(0, NpcVoice.HEAD_Y, 0))
	await r.tap("talk_to_npc")
	if not r.check("a tap opens the text box", true, box.is_open()):
		return
	var before := me.global_position
	r.press("move_up")
	await r.wait(0.5)
	r.release("move_up")
	r.check("W doesn't walk while typing", true, me.global_position.distance_to(before) < 0.05)
	await _type(r, "Is the manager in?")
	await _type_key(r, KEY_ENTER)
	await r.wait_for(func() -> bool: return not said.is_empty(), 2.0)
	r.check("Enter sends it", 1, said.size())
	if said.size() == 1:
		r.check("to the Teller, direct", [h.get_path_to(teller), TalkNet.MODE_DIRECT], [said[0].path, said[0].mode])
		r.check("the typed text", "Is the manager in?", said[0].text)
	r.check("the box closes", false, box.is_open())
	await r.tap("talk_to_npc")
	await _type(r, "never mind")
	await _type_key(r, KEY_ESCAPE)
	await r.wait(0.3)
	r.check("Esc cancels: closed, nothing sent", [false, 1], [box.is_open(), said.size()])
	var pause: Control = r.get_tree().current_scene.get_node_or_null("UI/PauseMenu")
	r.check("Esc doesn't pause", [true, false], [pause != null, pause != null and pause.visible])
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await r.tap("talk_to_npc")
	shift = shift.duplicate()
	shift.pressed = false
	Input.parse_input_event(shift)
	await _type(r, "Hello everyone")
	await _type_key(r, KEY_ENTER)
	await r.wait_for(func() -> bool: return said.size() >= 2, 2.0)
	if r.check("Shift+Y sends too", 2, said.size()):
		r.check("to everyone nearby (group)", [NodePath(), TalkNet.MODE_GROUP], [said[1].path, said[1].mode])


## Types `text` into whatever has the keyboard focus, as key events with characters.
static func _type(r: ScenarioRunner, text: String) -> void:
	for c in text:
		for pressed in [true, false]:
			var ev := InputEventKey.new()
			ev.unicode = c.unicode_at(0)
			ev.keycode = OS.find_keycode_from_string(c.to_upper()) if c != " " else KEY_SPACE
			ev.pressed = pressed
			r.get_viewport().push_input(ev, true)
		await r.frames(1)


static func _type_key(r: ScenarioRunner, k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		r.get_viewport().push_input(ev, true)
		await r.frames(2)


static func _ping(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	var h := r.heist()
	var pings: Node = r.get_tree().get_first_node_in_group("pings")
	var me := r.player()
	# The guard nearest the van, and a clear spot 5 m from him (the host's own
	# player: it may stand anywhere).
	var guard: Node3D = null
	for g: Node3D in h.level.guards:
		if guard == null or g.global_position.distance_to(me.global_position) < guard.global_position.distance_to(me.global_position):
			guard = g
	if not r.check("the bank has a guard", true, guard != null):
		return
	var space := me.get_world_3d().direct_space_state
	var placed := false
	for i in 16:
		var off := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * 5.0
		var spot := guard.global_position + off
		var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.4, 0), guard.global_position + Vector3(0, 1.4, 0), DoorSwing.SIGHT_MASK)
		q.exclude = [me.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == guard:
			me.global_position = Vector3(spot.x, guard.global_position.y + 0.1, spot.z)
			placed = true
			break
	if not r.check("found a clear spot 5 m from the guard", true, placed):
		return
	await r.wait(0.5)
	await r.aim_at(guard.global_position + Vector3(0, 1.2, 0))
	await r.tap("ping")
	var got := await r.wait_for(func() -> bool: return pings.live.any(func(p: Dictionary) -> bool: return p.kind == "guard"), 2.0)
	r.check("a guard ping (MMB at the guard)", true, got)
	await r.shot("ping_guard")
	await r.look(PI, 0.0)  # turn round: the guard is behind you
	await r.wait(0.3)
	await r.shot("ping_offscreen")
	var faded := await r.wait_for(func() -> bool: return pings.live.is_empty(), Pings.LIFE_S + 1.0)
	r.check("the ping fades within 8 s", true, faded)


## The jiggle (2026-12-03): body_motion_scenario.gd.
static func _body_motion(r: ScenarioRunner) -> void:
	await BodyMotionScenario.run(r)


## Punching (#332) through real input: LMB with empty hands, masked.
static func _punch(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var events: Array = []
	h.heist_event.connect(func(kind: String, d: Dictionary) -> void:
		if kind == "punched":
			events.append(d.result))
	# A whiff: at the empty street.
	me.global_position = Vector3(0, 0.1, 5.0)
	await r.wait(0.3)
	await r.aim_at(Vector3(0, 1.2, 12.0))
	await r.tap("fire")
	var whiffed := await r.wait_for(func() -> bool: return "none" in events, 2.0)
	r.check("LMB at nothing: a whiff", true, whiffed)
	await r.wait(Punches.COOLDOWN + 0.1)
	# A customer, standing about, out of every other civilian's sight: a punch
	# in view sends the witness running for a guard (#332), and a lobby post
	# can look over a customer's spot (#383), so his report would beat the
	# guard punch below (#446).
	var civ: Civilian = null
	for c: Civilian in h.get_civilians():
		if not c.staff and c.cstate == Civilian.CState.IDLE and not _seen_by_civilians(h, c):
			civ = c
			break
	if not r.check("a customer to punch, out of other civilians' sight", true, civ != null):
		return
	me.global_position = civ.global_position + Vector3(0, 0.1, 1.1)
	await r.wait(0.2)
	await r.aim_at(civ.global_position + Vector3(0, 1.3, 0))
	await r.tap("fire")
	var civ_out := await r.wait_for(func() -> bool: return civ.is_out(), 2.0)
	r.check("a punch knocks the customer out", true, civ_out)
	await r.frames(3)
	await r.shot("punch_bonk")
	await r.wait(Punches.COOLDOWN + 0.1)
	# A guard, not alarmed.
	var guard: Node3D = null
	for g: Node3D in h.level.guards:
		if not g.is_out() and (guard == null or g.global_position.distance_to(me.global_position) < guard.global_position.distance_to(me.global_position)):
			guard = g
	if not r.check("a guard to punch", true, guard != null and not h.is_alarm()):
		return
	guard.process_mode = Node.PROCESS_MODE_DISABLED  # stand still for the swing
	me.global_position = guard.global_position + guard.global_basis.z * 1.1 + Vector3(0, 0.1, 0)
	await r.wait(0.2)
	guard.process_mode = Node.PROCESS_MODE_INHERIT
	await r.aim_at(guard.global_position + Vector3(0, 1.3, 0))
	await r.tap("fire")
	var g_out := await r.wait_for(func() -> bool: return guard.is_out(), 2.0)
	r.check("a punch knocks the guard out", true, g_out)
	await r.wait(0.6)
	await r.shot("punch_stars")
	r.check("both knock-outs reported as punches", true, events.count("ko") >= 2)


## Whether any other awake, free civilian can see `who` right now (the same
## sight check a loud takedown's witnesses use, Takedowns.take_down).
static func _seen_by_civilians(h: Node, who: Civilian) -> bool:
	for o: Civilian in h.get_civilians():
		if o != who and not o.inert and not o.is_restrained() and not o.is_out() \
				and o.can_see_point(who.global_position + Vector3.UP):
			return true
	return false


## Knocked-out bodies go limp (#409), with real input: LMB on the hall guard,
## W into his body, LMB on the body. Setup shortcuts: the other guards and the
## customers are on hold, and his knock-out is cut short at the end (the real
## one lasts Takedowns.OUT_TIME).
static func _limp_guard(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var limp: LimpBodies = h.get_limp_bodies()
	var g: Node3D = h.level.find_child("GuardHall", true, false)
	if not r.check("the hall guard is here", true, g != null and limp != null):
		return
	for o: Node3D in h.get_guards():
		o.set_physics_process(false)
	for c: Node3D in h.get_civilians():
		c.global_position = Vector3(14, 0, -18)
	# Punch him out: he stands still for the swing.
	g.global_position = Vector3(-3, 0, -5)
	g.rotation = Vector3.ZERO
	await place(r, Vector3(-3, 0.1, -3.9), false)
	await r.aim_at(g.global_position + Vector3(0, 1.3, 0))
	await r.tap("fire")
	var out := await r.wait_for(func() -> bool: return limp.body_for(g) != null, 2.0)
	if not r.check("a limp body stands in for him", true, out):
		return
	g.set_physics_process(true)  # his own clock runs (he's parked while limp)
	var b := limp.body_for(g)
	await r.wait_for(func() -> bool: return b.at_rest(), 4.0)
	await r.wait(0.3)
	await r.shot("limp_guard_down")
	# Walk into it (W), straight through it.
	var from := b.global_position
	var flat_from := Vector3(from.x, 0.1, from.z)
	await place(r, flat_from + Vector3(-1.6, 0, 0), false)
	await r.walk_to(flat_from + Vector3(1.8, 0, 0), [], 0.4, 4.0)
	await r.wait(0.5)
	var shoved := Vector2(b.global_position.x - from.x, b.global_position.z - from.z).length()
	r.note("walked into it: it moved %.2f m" % shoved)
	r.check("walking into it shoved it (moved > 0.3 m)", true, shoved > 0.3)
	await r.wait_for(func() -> bool: return b.at_rest(), 4.0)
	# Punch it, from the side with the most open floor beyond it (the shove may
	# have left it by a counter).
	var before := b.global_position
	var me := r.player()
	var best := Vector3.FORWARD
	var best_room := -1.0
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var q := PhysicsRayQueryParameters3D.create(before, before + d * 4.0, 1)
		var hit := me.get_world_3d().direct_space_state.intersect_ray(q)
		var room: float = 4.0 if hit.is_empty() else before.distance_to(hit.position)
		if room > best_room:
			best_room = room
			best = d
	await place(r, Vector3(before.x, 0.1, before.z) - best * 1.1, false)
	await r.aim_at(b.global_position)
	await r.wait(Punches.COOLDOWN)
	await r.tap("fire")
	await r.wait_for(func() -> bool: return b.global_position.distance_to(before) > 1.0, 2.0)
	await r.wait_for(func() -> bool: return b.at_rest(), 5.0)
	var sent := b.global_position.distance_to(before)
	r.note("punched: it went %.2f m" % sent)
	r.check("the punch sent it (moved > 1 m)", true, sent > 1.0)
	r.check("still out cold, no more than before", true, g.is_down())
	await r.shot("limp_guard_punched")
	me.global_position = Vector3(0, 0.1, 4)  # out of his way
	# He comes round (shortcut: the knock-out cut to 1 s).
	var rest := [b.rest_point()]
	g.down_left = minf(g.down_left, 1.0)
	var up := await r.wait_for(func() -> bool:
		var now := limp.body_for(g)  # not `b`: a lambda mustn't capture the body it outlives
		if now != null:
			rest[0] = now.rest_point()
		return not g.is_limp(), 6.0)
	r.check("he came round", true, up)
	var woke: Vector3 = g.global_position
	var off := Vector2(woke.x - rest[0].x, woke.z - rest[0].z).length()
	r.note("woke %.2f m from where the body lay" % off)
	r.check("he got up where it lay (within 1.5 m of the body's last rest point)", true, off <= 1.5)
	var moves := await r.wait_for(func() -> bool: return g.global_position.distance_to(woke) > 0.5, 5.0)
	r.check("he walks again within 5 s", true, moves)
	for o: Node3D in h.get_guards():
		o.set_physics_process(true)


## Knock-downs (#416), with real input: E, Q, LMB, T. Setup shortcuts: the
## other guards on hold and out of the way, people placed in an open lane.
static func _knock_downs(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	var limp: LimpBodies = h.get_limp_bodies()
	var g: Node3D = h.level.find_child("GuardHall", true, false)
	var chair: Node3D = h.level.find_child("CafeChair0", true, false)
	if not r.check("the hall guard and a cafe chair are here", true, g != null and chair != null):
		return
	for o: Node3D in h.get_guards():
		if o != g:
			o.set_physics_process(false)
			o.global_position = Vector3(14, 0, -20)
	for c: Node3D in h.get_civilians():
		c.global_position = Vector3(14, 0, -18)
	var noises: Array = []
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	# The chair, picked up for real.
	await place(r, Vector3(chair.global_position.x, 0.1, chair.global_position.z + 1.0), false)
	await r.aim_at(chair.global_position + Vector3(0, 0.3, 0))
	var held := await r.hold("interact", func() -> bool: return h.carried_item(id) == chair, 3.0)
	if not r.check("picked up a cafe chair (hold E)", true, held):
		return
	# The guard, back turned, in an open lane of the cafe; thrown at from 3 m behind.
	g.set_physics_process(false)
	g.global_position = Vector3(-22.5, 0.0, -6.0)
	g.rotation = Vector3.ZERO  # facing -z, away from us
	await place(r, Vector3(-22.5, 0.1, -3.0), false)
	g.set_physics_process(true)
	await r.aim_at(g.global_position + Vector3(0, 1.1, 0))
	var thrown_from := me.global_position
	noises.clear()
	await r.tap("throw")
	var down := await r.wait_for(func() -> bool: return g.is_limp(), 2.0)
	r.check("he went down (limp)", true, down)
	r.check("he isn't knocked out (down_left 0)", true, g.down_left == 0.0)
	r.check("the clatter was loud (a knock-down's noise)", true, KnockDowns.NOISE in noises)
	await r.shot("knocked_down")
	var t0 := r._now()
	var up := await r.wait_for(func() -> bool: return not g.is_limp(), 6.0)
	r.note("down for %.1f s" % (r._now() - t0))
	r.check("he got up within 3.5 s", true, up and r._now() - t0 <= 3.5)
	var looked := await r.wait_for(func() -> bool: return g.curious or g.is_investigating() or g.alerted, 1.0)
	r.check("he went to look where the chair came from", true, looked and (g.curious or g.is_investigating()))
	r.note("he looks towards %s (thrown from %s)" % [g.get("_investigate_point"), thrown_from])
	g.set_physics_process(false)
	g.global_position = Vector3(14, 0, -20)
	# A customer, punched out, carried and thrown at a second customer.
	var civs: Array = h.get_civilians().filter(func(c: Civilian) -> bool: return not c.staff and not c.inert)
	if not r.check("two customers", true, civs.size() >= 2):
		return
	var a: Civilian = civs[0]
	var b2: Civilian = civs[1]
	for c: Civilian in [a, b2]:
		c.cstate = Civilian.CState.IDLE  # shortcut: calm again after the clatter
		c.witness = 0.0
	a.set_physics_process(false)  # she stands still for the swing
	b2.set_physics_process(false)
	a.global_position = Vector3(-22.5, 0, -5.0)
	await place(r, Vector3(-22.5, 0.1, -3.9), false)
	await r.aim_at(a.global_position + Vector3(0, 1.3, 0))
	await r.wait(Punches.COOLDOWN)
	await r.tap("fire")
	if not r.check("she's out cold, limp", true, await r.wait_for(func() -> bool: return limp.body_for(a) != null, 2.0)):
		return
	a.set_physics_process(true)  # her own clock runs (she's parked while limp)
	var body := limp.body_for(a)
	await r.wait_for(func() -> bool: return body.at_rest(), 4.0)
	await place(r, Vector3(body.global_position.x, 0.1, body.global_position.z + 1.0), false)
	await r.aim_at(body.global_position)
	var carried := await r.hold("take", func() -> bool: return limp.carried_by(id) == body, 3.0)
	if not r.check("carried her (hold T)", true, carried):
		return
	b2.global_position = me.global_position + Vector3(0, -0.1, -2.6)
	await r.wait(0.2)
	await r.aim_at(b2.global_position + Vector3(0, 1.0, 0))
	b2.set_physics_process(true)
	await r.tap("throw")
	var b2_down := await r.wait_for(func() -> bool: return b2.is_limp(), 2.0)
	r.check("the second customer went down", true, b2_down)
	r.check("knocked down, not just tumbling", true, h.get_knock_downs().is_down(b2))
	var b2_up := await r.wait_for(func() -> bool: return not b2.is_limp(), 7.0)
	r.check("and got up", true, b2_up)
	for o: Node3D in h.get_guards():
		o.set_physics_process(true)


## Carry and throw a body (#410), with real input: LMB, hold T, W, Q. Setup
## shortcuts: the other guards on hold, the customer's knock-out cut short at the end.
static func _limp_throw(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	var limp: LimpBodies = h.get_limp_bodies()
	var g: Node3D = h.level.find_child("GuardHall", true, false)
	var civ: Civilian = h.level.find_child("Customer1", true, false)
	if not r.check("the hall guard and a customer are here", true, g != null and civ != null):
		return
	for o: Node3D in h.get_guards():
		o.set_physics_process(false)
	for c: Node3D in h.get_civilians():
		if c != civ:
			c.global_position = Vector3(14, 0, -18)
	civ.global_position = Vector3(-3, 0, -2)
	civ.set_physics_process(false)
	await place(r, Vector3(-3, 0.1, -0.9), false)
	civ.set_physics_process(true)
	await r.aim_at(civ.global_position + Vector3(0, 1.3, 0))
	await r.tap("fire")
	if not r.check("the punch knocks her out: a limp body", true, await r.wait_for(func() -> bool: return limp.body_for(civ) != null, 2.0)):
		return
	var b := limp.body_for(civ)
	await r.wait_for(func() -> bool: return b.at_rest(), 4.0)
	await place(r, Vector3(b.global_position.x, 0.1, b.global_position.z + 1.0), false)
	await r.aim_at(b.global_position)
	var got := await r.hold("take", func() -> bool: return limp.carried_by(id) == b, 3.0)
	r.check("carried her (hold T: hands full)", true, got and h.hands_full(id))
	if not got:
		return
	await r.shot("limp_carried")
	# Walk 3 m, then face the hall guard 3 m off and throw.
	var start := me.global_position
	await r.walk_to(start + Vector3(0, 0, -3.0), [], 0.4, 5.0)
	r.check("walked 3 m with her", true, me.global_position.distance_to(start) > 2.5)
	g.global_position = me.global_position + Vector3(0, -0.1, -3.0)
	g.rotation = Vector3.ZERO  # a still target: awake, he'd see the masked carrier and grab them first
	await r.aim_at(g.global_position + Vector3(0, 1.0, 0))
	var thrown_from := me.global_position  # from the thrower: she's held 0.65 m in front since the pick-up (#859, #875)
	await r.tap("throw")
	var dizzy := await r.wait_for(func() -> bool: return g.dizzy, 2.0)
	await r.wait_for(func() -> bool: return b.at_rest(), 5.0)
	var flew := Vector2(b.global_position.x - thrown_from.x, b.global_position.z - thrown_from.z).length()
	r.note("thrown: she landed %.2f m from the thrower" % flew)
	r.check("thrown: she flew > 2 m", true, flew > 2.0)
	r.check("the guard was bonked (dizzy) but not knocked out", true, dizzy and not g.is_down())
	await r.shot("limp_thrown")
	var rest := [b.rest_point()]
	civ.down_left = minf(civ.down_left, 0.5)
	var up := await r.wait_for(func() -> bool:
		var now := limp.body_for(civ)
		if now != null:
			rest[0] = now.rest_point()
		return not civ.is_limp(), 6.0)
	var off := Vector2(civ.global_position.x - rest[0].x, civ.global_position.z - rest[0].z).length()
	r.note("she woke %.2f m from where she lay" % off)
	r.check("she woke where she landed (within 1.5 m)", true, up and off <= 1.5)
	for o: Node3D in h.get_guards():
		o.set_physics_process(true)


## A lemon tool each run (#336), with real input: E holds, LMB, missed pins.
## Setup shortcut: the lemon is forced (Network.dev_lemon), and re-chosen for
## the lockpicks part instead of a Play again.
static func _lemon_tools(r: ScenarioRunner) -> void:
	Network.dev_lemon = "laptop"
	if not await host_from_menu(r):
		Network.dev_lemon = ""
		return
	if not await start_heist_at_van(r):
		Network.dev_lemon = ""
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	var lt: LemonTools = h.get_lemons()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var laptop: Node3D = null
	var picks: Node3D = null
	for t in h.get_tools():
		if t.tool_id == "laptop":
			laptop = t
		elif t.tool_id == "lockpicks":
			picks = t
	await r.wait(0.2)
	r.check("tonight's lemon is the laptop", "laptop", lt.lemon, lt.lemon == "laptop")
	r.check("it has a sticker", true, laptop.get_node_or_null(LemonTools.STICKER) != null)
	if not await take_tool(r, "laptop"):
		Network.dev_lemon = ""
		return
	await place(r, Vector3(-8, 0.1, -20.4), false)
	await r.aim_at(Vector3(-8, 1.3, -21.75))
	r.press("interact")
	var blue := await r.wait_for(func() -> bool: return lt.bluescreen, 3.0)
	await r.wait(0.3)
	r.check("the lemon laptop blue-screens at the panel", true, blue)
	r.check("the prompt says to smack it", true, "Blue screen" in me.interact_prompt)
	r.check("the hack can't finish while it's blue", true, h.cameras_on)
	r.release("interact")
	await r.shot("bluescreen")
	await r.tap("fire")
	var fixed := await r.wait_for(func() -> bool: return not lt.bluescreen, 1.5)
	r.check("LMB smacks it back to life", true, fixed)
	await r.wait(0.3)
	var hacked := await pick_lock(r, func() -> bool: return not h.cameras_on, 15.0)
	r.check("then the hack finishes (cameras off)", true, hacked)
	await r.tap("drop")
	await r.wait(0.3)
	# The lockpicks: tonight's lemon now (re-chosen), three missed pins.
	Network.dev_lemon = "lockpicks"
	lt.choose()
	Network.dev_lemon = ""
	await r.wait(0.2)
	r.check("the lockpicks are the lemon now, sticker and all", true,
		lt.lemon == "lockpicks" and picks.get_node_or_null(LemonTools.STICKER) != null)
	await place(r, Vector3(0, 0.1, 3.0), false)  # back by the van (the office walls are in the way)
	await r.wait(0.3)
	if not await take_tool(r, "lockpicks"):
		return
	await r.walk_to(Vector3(0, 0, -1.5), [], 0.4, 8.0)
	await r.walk_to(TO_OFFICE_DOOR[-1], TO_OFFICE_DOOR.slice(0, -1), 0.4, 15.0)
	await r.aim_at(Vector3(-8, 1.3, -10.9))
	var snaps := []
	h.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "lemon_snapped":
			snaps.append(k))
	# The pins (#629): push each binding pin too far, *boing*, three times.
	var boings := [0]
	h.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "pin_boing":
			boings[0] += 1)
	await r.tap("interact")
	var pp: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the lockpicks' pins", true, pp != null and pp.is_open() and pp.view() is PinsView):
		return
	await solve_pins(r, pp, func() -> bool: return not snaps.is_empty() or not pp.is_open(), 20.0, 3)
	var misses: int = boings[0]
	r.note("pins pushed too far: %d" % misses)
	r.check("the lemon picks snap on the third pin pushed too far", 3, misses, snaps.size() == 1 and misses == 3)
	r.check("the snap closed the pins panel", false, pp.is_open())
	r.check("snapped out of your hands", "", h.carried_tool(id), h.carried_tool(id) == "")
	r.check("the office door is still shut (another answer: a spare, or break it)", false, h.office_door_open)
	r.check("gone from the floor", false, picks.visible)
	var spare := await r.wait_for(func() -> bool: return picks.visible, LemonTools.SPARE_TIME + 3.0)
	r.check("a spare set is back on the van rack", true, spare and picks.position.distance_to(picks.home) < 0.05)
	r.check("the spare isn't a lemon", "", lt.lemon, lt.lemon == "")


## Slapstick sabotage (#341), with real input: T holds, E, Q. Setup shortcuts:
## the host is forced to be the saboteur and tonight's lemon the laptop, and the
## player is put next to a bag (the vault is locked).
static func _slapstick(r: ScenarioRunner) -> void:
	Network.dev_lemon = "laptop"
	var was_sab := Network.dev_saboteur
	Network.dev_saboteur = 1
	var ok := await host_from_menu(r)
	if ok:
		# A stand-in crew member (a bot body): with only a saboteur, "the whole
		# crew got caught" would be true at once.
		Network.bot_ids.append(4242)
		r.get_tree().current_scene.spawn_bot(4242)
		await r.wait(0.3)
		ok = await start_heist_at_van(r)
	Network.dev_lemon = ""
	Network.dev_saboteur = was_sab
	if not ok:
		Network.bot_ids.erase(4242)
		return
	await mask_up(r)  # tricks, like every crew action, need a mask
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var lt: LemonTools = h.get_lemons()
	await r.wait(0.5)
	r.check("the host is the saboteur", true, h.get_levers().is_saboteur(id))
	var drill: Node3D = null
	for t in h.get_tools():
		if t.tool_id == "drill":
			drill = t
	# Walk to the rack as take_tool does, but hold T on the drill instead of E.
	var stand := Vector3(HeistScript.rack_aisle_x(), 0, drill.global_position.z)
	await r.walk_to(stand, van_via(r, stand), 0.35, 10.0)
	await r.aim_at(drill.global_position)
	await r.wait(0.3)
	r.check("the T prompt (only the saboteur sees it)", true, "lemon" in str(me.get("interact_prompt")))
	var swapped := await r.hold("take", func() -> bool: return lt.lemon == "drill", SlapstickSabotage.SWAP_HOLD + 2.0)
	r.check("hold T: the drill is the lemon now", true, swapped)
	r.check("the sticker still says the laptop", "laptop", lt.sticker, lt.sticker == "laptop")
	r.check("nothing announced (no lever banner)", 0, h.get_levers().banner_lines().size(), h.get_levers().banner_lines().is_empty())
	# A loot bag: the petty cash upstairs (put next to it).
	var bag: Node3D = null
	for b in h.get_bags():
		if b.kind == "petty":
			bag = b
	if not r.check("a bag to rig", true, bag != null):
		return
	await place(r, bag.global_position + Vector3(0, -0.9, 1.1), false)
	await r.aim_at(bag.global_position)
	await r.wait(0.3)
	if "tracker" in str(me.get("_take_prompt")):
		# Tonight's missions include the tracker (#514): T on a loose bag slips
		# it in first, and T on the tagged bag is the confetti rig.
		var tagged := await r.hold("take", func() -> bool: return bag.has_meta(Informant.TAGGED), Informant.TAG_HOLD + 2.0)
		r.check("hold T: the tracker first (tonight's mission)", true, tagged)
		await r.wait(0.5)
		await r.aim_at(bag.global_position)
		await r.wait(0.3)
	var rigged := await r.hold("take", func() -> bool: return SlapstickSabotage.rigged(bag), SlapstickSabotage.RIG_HOLD + 2.0)
	r.check("hold T: the bag is rigged", true, rigged)
	var took := await r.hold("interact", func() -> bool: return bag.carried_by == id, 3.0)
	r.check("picked it up (hold E)", true, took)
	var bursts := []
	h.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "bag_burst":
			bursts.append(k))
	await r.aim_at(me.global_position + Vector3(0, 1.4, 0) - me.global_basis.z * 4.0)
	await r.tap("throw")
	await r.wait(0.4)
	r.check("thrown: it bursts into confetti", 1, bursts.size(), bursts.size() == 1)
	var d := Vector2(bag.global_position.x - me.global_position.x, bag.global_position.z - me.global_position.z).length()
	r.check("the loot spills a short way, out of your hands", "<=2", snappedf(d, 0.01),
		bursts.size() == 1 and bag.carried_by == 0 and d <= SlapstickSabotage.BURST_DIST + 0.5)
	await r.shot("confetti")
	Network.bot_ids.erase(4242)


## The Lineup (#376), with a real mouse click on the ballot. Setup shortcuts:
## two bot bodies as crew (bots don't vote), one forced to be the saboteur,
## and the heist ended by script (Heist._escape) once it's under way.
static func _lineup(r: ScenarioRunner) -> void:
	var was_sab := Network.dev_saboteur
	Network.dev_saboteur = 4243
	var ok := await host_from_menu(r)
	if ok:
		for b in [4242, 4243]:
			Network.bot_ids.append(b)
			r.get_tree().current_scene.spawn_bot(b)
		await r.wait(0.3)
		ok = await start_heist_at_van(r)
	Network.dev_saboteur = was_sab
	if not ok:
		Network.bot_ids.erase(4242)
		Network.bot_ids.erase(4243)
		return
	var h := r.heist()
	var roles := r.get_tree().get_first_node_in_group("roles")
	var lu: Lineup = r.get_tree().get_first_node_in_group("lineup")
	r.check("the saboteur is a bot", 4243, roles.saboteur_id(), roles.saboteur_id() == 4243)
	var reveals := []
	roles.reveal_received.connect(func(rv: Dictionary) -> void: reveals.append(rv))
	var pays := []
	roles.payout_received.connect(func(p: Dictionary) -> void: pays.append(p))
	await r.wait(1.0)
	h._escape()
	var opened := await r.wait_for(func() -> bool: return lu.active and lu.get_node_or_null("LineupScreen") != null, 3.0)
	r.check("the Lineup opens when the heist ends", true, opened)
	r.check("no reveal yet", 0, reveals.size(), reveals.is_empty())
	await r.wait(0.5)
	await r.shot("lineup")
	# The ballot is a mugshot line-up (#424): point at the saboteur by clicking them.
	var ballot: LineupScreen = lu.get_node_or_null("LineupScreen")
	var at := ballot.point_of(4243) if ballot != null else Vector2(-1, -1)
	r.check("the saboteur stands in the line-up", true, at.x >= 0.0)
	if ballot != null and at.x >= 0.0:
		await r.click_at(ballot.picture().get_global_rect().position + at, "mugshot 4243")
	r.check("clicked the saboteur's mugshot: the ballot closes (I'm the only voter)", true, not lu.active)
	var revealed := await r.wait_for(func() -> bool: return not reveals.is_empty(), Lineup.LINEUP_TIME + 3.0)
	r.check("the reveal comes after the vote", true, revealed)
	if not revealed:
		return
	var lineup: Dictionary = reveals[0].get("lineup", {})
	r.check("the reveal carries my ballot", 4243, int(lineup.get("ballots", {}).get(r.player().name.to_int(), -9)),
		int(lineup.get("ballots", {}).get(r.player().name.to_int(), -9)) == 4243)
	r.check("the verdict: caught (I'm the whole voting crew)", "caught", str(lineup.get("verdict", {}).get("kind", "")),
		str(lineup.get("verdict", {}).get("kind", "")) == "caught")
	await r.wait_for(func() -> bool: return not pays.is_empty(), 3.0)
	var lines := ""
	if not pays.is_empty():
		for l in pays[0].get("lines", []):
			lines += I18n.show(str(l[0])) + "; "
	r.note("payout lines: %s" % lines)
	r.check("the payout has the right-guess line", true, "lineup" in lines)
	await r.wait(1.0)
	await r.shot("reveal")
	Network.bot_ids.erase(4242)
	Network.bot_ids.erase(4243)


## Skill beats (#279) through real input. The guards stand still (process off)
## and the player is placed by each spot: the beats are what's checked, not
## the sneaking there (bank_stealth covers that).
##
## Played by a client (`--join`, against a host with --dev-beats-host
## --start-heist-in), the same steps go through the network: the host checks
## the holds (HoldGate) and owns the knot. A client waits out MoveGuard's
## pause after each placement (#255).
static func _skill_beats(r: ScenarioRunner) -> void:
	var client := not r.multiplayer.is_server()
	if client:
		var joined := await r.wait_for(func() -> bool: return r.player() != null and r.heist().is_active(), 60.0)
		if not r.check("joined the host's heist as a client", true, joined):
			return
	else:
		if not await host_from_menu(r):
			return
		if not await start_heist_at_van(r):
			return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	if not client:
		for g: Node3D in h.level.guards:
			g.process_mode = Node.PROCESS_MODE_DISABLED
	if not await take_tool(r, "laptop"):
		return
	# The panel, on the office's north wall (mirrored on odd seeds).
	await place(r, _mx(r, Vector3(-8, 0.1, -20.4)), client)
	await r.aim_at(_mx(r, Vector3(-8, 1.3, -21.75)))
	var heard := [false]
	_watch_using(r, "laptop", heard, 15.0)  # the laptop's loop runs during the hack
	var hacked := await pick_lock(r, func() -> bool: return not h.cameras_on, 15.0, "beat_hack")
	r.check("cameras off through the laptop's password (#630)", true, hacked)
	r.check("the laptop is in use during the hack (its sound loop)", true, heard[0])
	await r.tap("drop")
	# The tapes, upstairs by the monitors.
	var rec: Node3D = h.level.obstacles.get("tapes")
	if not r.check("the bank has a tape recorder", true, rec != null):
		return
	var at: Vector3 = rec.global_position
	await place(r, Vector3(at.x, at.y - 0.5, at.z + 1.3), client)
	await r.aim_at(at)
	var took := await pick_lock(r, func() -> bool: return not rec.recording(), 12.0, "beat_tapes")
	r.check("tapes taken: tonight's tape off the shelf (#634)", true, took)
	# Tying: two customers, each held by a stand-in crew member.
	var civs: Array = h.get_civilians()
	if not r.check("two civilians to tie", true, civs.size() >= 2):
		return
	var events: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	for i in 2:
		var civ: Civilian = civs[i]
		if not client:
			civ.set_held(4242)  # a crew member holds them (not us); held, they stay put
		await place(r, civ.global_position + Vector3(1.1, 0.1, 0), client)
		await r.aim_at(civ.global_position + Vector3(0, 1.0, 0))
		var hit := i == 0
		var tied := await tie_with_knot(r, civ, hit, "beat_knot" if hit else "")
		r.check("customer tied through the knot (%s)" % ("tied tight" if hit else "wrong moves: it slipped"), true, tied)
	await _splice_phone(r, true)  # the wires puzzle (#628), a spark first
	if client:
		return  # heist events fire on the host: its log shows the yelp ("[heist] the knot slipped")
	r.check("the slipped knot made the hostage yelp", true, "hostage_yelped" in events)
	r.check("no yelp from the knot tied tight", 1, events.count("hostage_yelped"))


## Where to stand to work the pay phone: a step out from its wall (its sign faces out).
static func phone_front(phone: PayPhone) -> Vector3:
	var lp := phone.label().position
	var out := phone.global_basis * Vector3(lp.x, 0, lp.z)
	out = out.normalized() if out.length() > 0.01 else Vector3(-signf(phone.global_position.x), 0, 0)
	return Vector3(phone.global_position.x, phone.global_position.y - 1.2, phone.global_position.z) + out * 1.05


## The pay phone's own puzzles (#633) at the jewellers, solo: the tangle with the
## mouse (a ring, kept through Esc), the rewire (6 wires, a clatter, the
## handset hung), and a fresh tangle after the repair with the pad.
static func _puzzle_phone(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # a post-launch target: on the board for this run
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not r.check("picked the jewellers", true, await pick_job(r, "jewelry", true)):
		return
	await r.frames(10)
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	var phone: PayPhone = h.get_pay_phone()
	if not r.check("the jewellers' pay phone", true, phone != null):
		return
	if not await take_tool(r, "bolt_cutters"):
		return
	var rings := [0]
	var clatters := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "phone_ring":
			rings[0] += 1
		elif kind == "handset_clatter":
			clatters[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	await place(r, phone_front(phone), false)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	r.check("the prompt offers the cut as a press", true, "Cut the phone line" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the tangle", true, panel != null and panel.is_open() and panel.view() is TangleView):
		return
	await r.frames(3)
	await r.shot("puzzle_tangle_open")
	var tv: TangleView = panel.view()
	var at := tv.get_global_rect().position
	var right := PuzzleTangle.answer(tv.state)
	var wrong := (right + 1) % PuzzleTangle.WIRES
	noises.clear()  # footsteps on the way
	await r.click_at(at + tv.snip_pos(wrong), "snip %d (wrong)" % wrong)
	await r.wait(0.3)
	r.note("noises after the snip: %s" % str(noises))
	r.check("a wrong snip: the phone rings (8 m), no alarm, still working", [1, true, false, true],
		[rings[0], PayPhone.NOISE_RADIUS in noises, h.is_alarm(), phone.works()])
	await r.key(KEY_ESCAPE)
	await r.wait(0.4)
	await r.tap("interact")
	tv = panel.view()
	if not r.check("E reopened it with that wire still gone", [true, true], [panel.is_open(), tv != null and bool(tv.state.snipped[wrong])]):
		return
	await r.frames(3)  # laid out
	at = tv.get_global_rect().position
	await r.click_at(at + tv.snip_pos(right), "snip %d (the phone's)" % right)
	var cut := await r.wait_for(func() -> bool: return not phone.works() and not panel.is_open(), 6.0)
	r.check("the right snip cut the line quietly", [true, "cut", "solved", 1], [cut, phone.how, panel.last_close, rings[0]])
	# Ripped out: the rewire.
	phone.how = "ripped"  # set-up: as if ripped out (the cutters in hand cut instead)
	await r.wait(0.5)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	await r.tap("interact")
	var rv: RewireView = panel.view() as RewireView
	if not r.check("E opened the rewire", true, panel.is_open() and rv != null):
		return
	await r.frames(3)
	at = rv.get_global_rect().position
	for i in PuzzleRewire.PAIRS:
		await r.drag(at + rv.stub_pos(i), at + rv.slot_pos(PuzzleWires.partner_slot(rv.state, i)), "wire %d" % i)
	r.check("six wires in", true, PuzzleRewire.wired(rv.state))
	await r.shot("puzzle_rewire_wired")
	noises.clear()
	var start := rv.handset_pos()
	await r.drag(at + start, at + start.lerp(rv.cradle_pos(), 0.5), "handset, let go short")
	await r.wait(0.3)
	r.check("let go short: a clatter (3 m), still dangling", [1, true, false],
		[clatters[0], PuzzleRewire.CLATTER_NOISE in noises, bool(rv.state.clipped)])
	await r.wait(PuzzleRewire.CLATTER_LOCK + 0.6)  # the lock, and the swing back
	await r.drag(at + rv.handset_pos(), at + rv.cradle_pos(), "handset onto the cradle")
	var fixed := await r.wait_for(func() -> bool: return phone.works() and not panel.is_open(), 8.0)
	r.check("hung up: taped together, with the rewire's clunk", [true, "taped", true],
		[fixed, phone.repaired, PayPhone.REWIRE_NOISE in noises])
	# Cut again with the pad: a fresh tangle (the repair rewired it).
	await r.wait(0.5)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	tv = panel.view() as TangleView
	if not r.check("the pad's X opened a fresh tangle", [true, false], [tv != null, tv != null and true in tv.state.snipped]):
		return
	await r.frames(3)
	right = PuzzleTangle.answer(tv.state)
	var guard := 0
	while tv._pad_j != right and guard < 8:
		await r.joy_flick(JOY_AXIS_LEFT_X, 1.0)
		guard += 1
	await r.joy_button(JOY_BUTTON_A)
	cut = await r.wait_for(func() -> bool: return not phone.works() and not panel.is_open(), 6.0)
	r.check("cut with the pad (stick and A), no ring", [true, 1], [cut, rings[0]])


## The security tapes (#634) at the bank, solo: a wrong tape and its clip, kept
## through Esc, tonight's tape; then Easier timing's short shelf with the pad.
static func _puzzle_tapes(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var rec: TapeRecorder = h.level.obstacles.get("tapes")
	if not r.check("the bank has a tape recorder", true, rec != null):
		return
	var wrongs := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "tape_wrong":
			wrongs[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	var at: Vector3 = rec.global_position
	await place(r, Vector3(at.x, at.y - 0.5, at.z + 1.3), false)
	await r.aim_at(at)
	await r.frames(3)
	r.check("the prompt offers the tapes as a press", true, "Take the security tapes" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the shelf", true, panel != null and panel.is_open() and panel.view() is TapesView):
		return
	var v: TapesView = panel.view()
	await r.frames(3)
	await r.shot("puzzle_tapes_open")
	r.check("8 tapes on the shelf, one of them tonight's", [8, true], [v.shown().size(), int(v.state.right) in v.shown()])
	var vat := v.get_global_rect().position
	var wrong := (int(v.state.right) + 1) % PuzzleTapes.TAPES
	noises.clear()
	await r.click_at(vat + v.tape_center(wrong), "tape %d (wrong)" % wrong)
	await r.wait(0.3)
	await r.shot("puzzle_tapes_clip")
	r.check("a wrong tape: its clip, crossed off, no noise, still recording", [1, true, [], true],
		[wrongs[0], bool(v.state.crossed[wrong]), noises.duplicate(), rec.recording()])
	r.check("the panel is locked a moment", true, v.locked)
	await r.key(KEY_ESCAPE)
	await r.wait(0.4)
	await r.tap("interact")
	v = panel.view()
	if not r.check("E reopened it with that tape still crossed off", [true, true], [panel.is_open(), v != null and bool(v.state.crossed[wrong])]):
		return
	var took := await solve_tapes(r, panel, func() -> bool: return not rec.recording() and not panel.is_open(), 6.0)
	r.check("tonight's tape stopped the recording", [true, "solved"], [took, panel.last_close])
	# Easier timing and the pad: a short shelf.
	Settings.set_value("easy_timing", true)
	rec.open = false  # set-up: a fresh recorder
	await r.wait(0.5)
	await r.aim_at(at)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view() as TapesView
	if not r.check("the pad's X opened a shelf of 5 (Easier)", [true, 5], [v != null, v.shown().size() if v != null else 0]):
		Settings.set_value("easy_timing", false)
		return
	await r.frames(3)
	var target := v.shown().find(int(v.state.right))
	var guard := 0
	while v._pad_k != target and guard < 10:
		await r.joy_flick(JOY_AXIS_LEFT_X, 1.0 if v._pad_k < target else -1.0)
		guard += 1
	await r.joy_button(JOY_BUTTON_A)
	took = await r.wait_for(func() -> bool: return not rec.recording() and not panel.is_open(), 6.0)
	Settings.set_value("easy_timing", false)
	r.check("ejected with the pad (stick and A)", true, took)


## The jammer (#636) at the bank, solo: a camera tuned by dragging the knobs;
## a whine left alone; then Easier timing with the pad.
static func _puzzle_jammer(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false  # nobody spotted while tuning: not what this run is about (the jam itself still counts)
	if not await take_tool(r, "jammer"):
		return
	var jammer: Jammer = null
	for p in r.get_tree().get_nodes_in_group("interaction_providers"):
		if p is Jammer:
			jammer = p
	var spot := _jam_spot(r, jammer)
	if not r.check("a camera with open floor 5 m in front", true, not spot.is_empty()):
		return
	var cam: Node3D = spot.cam
	var head: Vector3 = cam.get_node("Head").global_position
	var item = h.carried_item(me.name.to_int())
	var whines := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "jammer_whine":
			whines[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	await place(r, spot.at, false)
	await r.aim_at(head)
	await r.frames(3)
	r.check("the prompt offers the jam as a press", true, "Jam this camera" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the jammer's screen", true, panel != null and panel.is_open() and panel.view() is WaveView):
		return
	var v: WaveView = panel.view()
	await r.frames(3)
	await r.shot("puzzle_jammer_open")
	for k: String in PuzzleWave.KNOBS:
		var from := v.get_global_rect().position + v.knob_center(k)
		await r.drag(from, from + Vector2((float(v.state.want[k]) - float(v.state.knob[k])) * WaveView.KNOB_TRAVEL, 0), "knob %s" % k)
	r.check("both knobs on the camera's wave", true, PuzzleWave.matched(v.state))
	await r.shot("puzzle_jammer_matched")
	var jammed := await r.wait_for(func() -> bool: return cam.is_jammed() and not panel.is_open(), 4.0)
	r.check("held: the camera is jammed, the screen closed, no whine", [true, "solved", 0], [jammed, panel.last_close, whines[0]])
	# Left alone: the whine.
	item.recharge_left = 0.0  # set-up: charged again
	cam.jammed_left = 0.0
	await r.wait(0.4)  # past the panel's reopen gap
	await r.aim_at(head)
	await r.frames(3)
	await r.tap("interact")
	if not r.check("E opened it again", true, panel.is_open() and panel.view() is WaveView):
		return
	noises.clear()
	var whined := await r.wait_for(func() -> bool: return whines[0] > 0 and not panel.is_open(), PuzzleWave.WINDOW + 1.5)
	r.check("4 s untuned: the whine (3 m), 15 s more recharge, the screen closed, the camera not jammed",
		[true, [PuzzleWave.WHINE_NOISE], true, false], [whined, noises.duplicate(), float(item.recharge_left) > PuzzleWave.WHINE_RECHARGE - 1.0, cam.is_jammed()])
	await r.frames(3)
	r.check("recharging: no screen to open", true, "recharging" in str(me.interact_prompt))
	# Easier timing and the pad.
	Settings.set_value("easy_timing", true)
	item.recharge_left = 0.0
	panel._progress.clear()  # set-up: the recharge's 15 s and more went by (a whine back within moments comes straight back, #638)
	await r.wait(0.5)
	await r.aim_at(head)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view() as WaveView
	if not r.check("the pad's X opened a fresh screen (Easier)", [true, 0.0], [v != null, snappedf(float(v.state.t), 1.0) if v != null else -1.0]):
		Settings.set_value("easy_timing", false)
		return
	await r.frames(3)
	var guard := 0
	while absf(float(v.state.knob.speed) - float(v.state.want.speed)) > PuzzleWave.EASY_TOL * 0.5 and guard < 30:
		await r.joy_button(JOY_BUTTON_DPAD_RIGHT if float(v.state.knob.speed) < float(v.state.want.speed) else JOY_BUTTON_DPAD_LEFT)
		guard += 1
	guard = 0
	while absf(float(v.state.knob.height) - float(v.state.want.height)) > PuzzleWave.EASY_TOL * 0.5 and guard < 120:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_Y
		ev.axis_value = -0.4 if float(v.state.knob.height) < float(v.state.want.height) else 0.4  # up is higher
		Input.parse_input_event(ev)
		await r.frames(1)
		guard += 1
	var rest := InputEventJoypadMotion.new()
	rest.axis = JOY_AXIS_LEFT_Y
	rest.axis_value = 0.0
	Input.parse_input_event(rest)
	jammed = await r.wait_for(func() -> bool: return cam.is_jammed() and not panel.is_open(), 4.0)
	Settings.set_value("easy_timing", false)
	r.check("tuned with the pad (D-pad and stick): jammed", true, jammed)


## A camera of the level with open floor `dist` m in front of it (flat), in the
## jammer's sight: {"cam", "at"} or {}.
static func _jam_spot(r: ScenarioRunner, jammer: Jammer) -> Dictionary:
	var space := r.player().get_world_3d().direct_space_state
	for dist in [5.0, 4.0, 6.0, 3.5]:
		for cam: Node3D in r.get_tree().get_nodes_in_group("security_cameras"):
			var head: Vector3 = cam.get_node("Head").global_position
			var fwd := -(cam.get_node("Head") as Node3D).global_basis.z
			fwd.y = 0.0
			if fwd.length() < 0.1:
				continue
			var at: Vector3 = head + fwd.normalized() * dist
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 6, 0), 1))
			if down.is_empty() or head.y - float(down.position.y) < 2.0:
				continue
			var floor_at: Vector3 = down.position
			var eye := floor_at + Vector3(0, 1.6, 0)
			if jammer._wall_between(eye, head) or Jammer.pick_target(eye, (head - eye).normalized(), jammer._camera_list(), jammer._wall_between) != str(cam.name):
				continue
			var body := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.4
			cap.height = 1.6
			body.shape = cap
			body.transform = Transform3D(Basis(), floor_at + Vector3(0, 0.95, 0))
			body.collision_mask = 1
			if not space.intersect_shape(body, 1).is_empty():
				continue  # in a desk or a wall
			return {"cam": cam, "at": floor_at + Vector3(0, 0.1, 0)}
	return {}


## The drill's jam (#637) at the Depot, solo: a clank, then rocked free by
## mouse drags; jammed again, Easier with the pad.
static func _puzzle_rock(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # a post-launch target: on the board for this run
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not r.check("picked the Depot", true, await pick_job(r, "depot", true)):
		return
	await r.frames(10)
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	if not await take_tool(r, "drill"):
		return
	var truck: ArmoredTruck = h.level.obstacles.get("truck:" + DepotLevel.TRUCK_NAMES[0])
	var skill: SkillChecks = h.get_skill_checks()
	var clanks := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "drill_clank":
			clanks[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	var jam := func() -> void:  # set-up: the drill has run to its jam (12 s of drilling skipped)
		var d: Dictionary = skill.drills.duplicate(true)
		d[truck.interact_id] = {"jam_at": 0.5, "state": "jammed", "left": SkillChecks.JAM_WINDOW, "late": false, "since": 0.0}
		skill.drills = d
	jam.call()
	await place(r, Vector3(truck.global_position.x, 0.1, truck.global_position.z + 1.6), false)
	await r.aim_at(truck.global_position + Vector3(0, 0.8, 0))
	await r.frames(3)
	r.check("the prompt offers rocking it free as a press", true, "Rock it free" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the jam", true, panel != null and panel.is_open() and panel.view() is RockView):
		return
	var v: RockView = panel.view()
	await r.frames(3)
	await r.shot("puzzle_rock_open")
	var at := v.get_global_rect().position + v.handle_at(float(v.state.pos))
	at = await _rock_drag(r, at, -RockView.SWING_PX, 0.3, true)  # to the left end, steadily
	noises.clear()
	at = await _rock_drag(r, at, RockView.SWING_PX, 0.03, false)  # flung across
	await r.wait(0.2)
	r.check("a flick across: a clank (6 m), nothing loosened", [1, [PuzzleRock.CLANK_NOISE], 0], [clanks[0], noises.duplicate(), PuzzleRock.steps(v.state)])
	await r.wait(ToolPuzzles.lock_after("rock") + 0.1)
	for i in 3:
		at = await _rock_drag(r, at, RockView.SWING_PX * (-1.0 if i % 2 == 0 else 1.0), 0.35, false)
		if i == 1:
			await r.shot("puzzle_rock_swing")
	_rock_release(r, at)
	var freed := await r.wait_for(func() -> bool: return skill.drills[truck.interact_id].state == "resume" and not panel.is_open(), 4.0)
	r.check("three steady swings: free, the drilling carries on, the panel closed", [true, "solved", 1], [freed, panel.last_close, clanks[0]])
	# Easier timing and the pad.
	Settings.set_value("easy_timing", true)
	jam.call()
	await r.wait(0.5)
	await r.aim_at(truck.global_position + Vector3(0, 0.8, 0))
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)
	v = panel.view() as RockView
	if not r.check("the pad's X opened a fresh jam (Easier: two notches)", [true, 2], [v != null, int(v.state.need) if v != null else 0]):
		Settings.set_value("easy_timing", false)
		return
	for x in [-1.0, 1.0, -1.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_X
		ev.axis_value = x
		Input.parse_input_event(ev)
		await r.wait(0.45)
	var rest := InputEventJoypadMotion.new()
	rest.axis = JOY_AXIS_LEFT_X
	rest.axis_value = 0.0
	Input.parse_input_event(rest)
	freed = await r.wait_for(func() -> bool: return skill.drills[truck.interact_id].state == "resume" and not panel.is_open(), 4.0)
	Settings.set_value("easy_timing", false)
	r.check("rocked free with the stick, no clank", [true, 1], [freed, clanks[0]])


## Hold the button (pressing it first when `press`) and drag `dx` px sideways
## over `secs` s in real mouse events; returns where the mouse ends up.
static func _rock_drag(r: ScenarioRunner, from: Vector2, dx: float, secs: float, press: bool) -> Vector2:
	var vp := r.get_tree().root
	if press:
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = from
		down.global_position = from
		vp.push_input(down, true)
		await r.frames(1)
	var n := maxi(2, int(secs * 60.0))
	var at := from
	for i in n:
		var m := InputEventMouseMotion.new()
		at = from + Vector2(dx * (i + 1) / n, 0)
		m.position = at
		m.global_position = at
		m.relative = Vector2(dx / n, 0)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(m, true)
		if secs >= 0.1:
			await r.wait(secs / n)
	await r.frames(1)
	return at


static func _rock_release(r: ScenarioRunner, at: Vector2) -> void:
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	up.global_position = at
	r.get_tree().root.push_input(up, true)


## The wires view's ends in canvas coordinates.
static func _stub_at(v: WiresView, i: int) -> Vector2:
	return v.get_global_rect().position + v.stub_pos(i)


static func _slot_at(v: WiresView, j: int) -> Vector2:
	return v.get_global_rect().position + v.slot_pos(j)


## The cut pay phone spliced through the wires puzzle (#628) with mouse drags;
## a client waits for the host (--dev-beats-host) to cut it. With `fumble`, the
## first drag is a wrong wire. True once the line works again.
static func _splice_phone(r: ScenarioRunner, fumble: bool) -> bool:
	var client := not r.multiplayer.is_server()
	var h := r.heist()
	var phone: PayPhone = h.get_pay_phone()
	if not r.check("the bank has a pay phone", true, phone != null):
		return false
	if client:
		if not r.check("the host cut the line", true, await r.wait_for(func() -> bool: return not phone.works(), 10.0)):
			return false
	else:
		phone.open = true  # set-up: the line is cut (bolt cutters' job)
		phone.how = "cut"
	await place(r, phone_front(phone), client)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	var me := r.player()
	r.check("the prompt offers the splice as a press", true, "Splice the line" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the wires puzzle", true, panel != null and panel.is_open()):
		return false
	await r.frames(3)
	var v: WiresView = panel.view()
	r.shot("puzzle_wires_open")
	if fumble:
		var wrong := (PuzzleWires.partner_slot(v.state, 0) + 1) % PuzzleWires.PAIRS
		await r.drag(_stub_at(v, 0), _slot_at(v, wrong), "wire 0 -> wrong")
		r.check("a wrong wire sparked and sprang back", [1, 0], [int(v.state.mistakes), PuzzleWires.steps(v.state)])
		await r.wait(PuzzleWires.SPARK_LOCK + 0.15)
	for i in PuzzleWires.PAIRS:
		await r.drag(_stub_at(v, i), _slot_at(v, PuzzleWires.partner_slot(v.state, i)), "wire %d" % i)
	r.check("every wire in", PuzzleWires.PAIRS, PuzzleWires.steps(v.state))
	var fixed := await r.wait_for(func() -> bool: return phone.works() and not panel.is_open(), 6.0)
	r.check("the line is spliced (the host accepted the solve)", true, fixed and phone.repaired == "spliced")
	r.check("the panel closed itself, the mouse back in the game", [false, "solved"], [panel.is_open(), panel.last_close])
	return fixed


## The average process time a frame (ms) over `seconds`.
static func _process_ms(r: ScenarioRunner, seconds: float) -> float:
	var total := 0.0
	var n := 0
	var t := 0.0
	while t < seconds:
		await r.get_tree().process_frame
		t += r.get_process_delta_time()
		total += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	return total / maxf(1.0, n)


## The wires puzzle on the bank's pay phone (#628), solo: mouse, a spark, Esc
## and reopening, the pad, and a movement key closing it.
static func _puzzle_wires(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var phone: PayPhone = h.get_pay_phone()
	phone.open = true  # set-up: the line is cut
	phone.how = "cut"
	var sparks := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "wire_spark":
			sparks[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	await place(r, phone_front(phone), false)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	r.note("aiming at %s: %s" % [me.aim_target, str(me.interact_prompt).replace("\n", " / ")])
	# Open: on the frame after the press.
	r.press("interact")
	var frames := 0
	while frames < 10 and (me.puzzle_panel() == null or not me.puzzle_panel().is_open()):
		await r.get_tree().physics_frame
		frames += 1
	r.release("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the wires puzzle", true, panel != null and panel.is_open()):
		return
	r.check("within two physics steps of the press (%d)" % frames, true, frames <= 2)
	await r.frames(3)
	r.check("the mouse is freed while it's open", false, me._mouse_captured())
	r.shot("puzzle_wires_open")
	var vp := r.get_viewport().get_visible_rect().size
	var box := panel._box.get_global_rect()
	r.check("the panel leaves the world showing either side (at most 45 % wide)", true, box.size.x <= vp.x * 0.45 and box.position.x > 0)
	var v: WiresView = panel.view()
	var wrong := (PuzzleWires.partner_slot(v.state, 0) + 1) % PuzzleWires.PAIRS
	await r.drag(_stub_at(v, 0), _slot_at(v, wrong), "wire 0 -> wrong")
	r.check("a wrong wire sparks and springs back", [1, 0], [int(v.state.mistakes), PuzzleWires.steps(v.state)])
	await r.wait(0.2)
	r.check("the host made the spark's small noise (no alarm)", [1, true, false], [sparks[0], PuzzleWires.SPARK_NOISE in noises, h.is_alarm()])
	await r.wait(PuzzleWires.SPARK_LOCK)
	await r.drag(_stub_at(v, 0), _slot_at(v, PuzzleWires.partner_slot(v.state, 0)), "wire 0")
	r.check("the right wire clicks in", 1, PuzzleWires.steps(v.state))
	await r.key(KEY_ESCAPE)
	r.check("Esc closed it (not the pause menu), the mouse back", [false, "esc", true],
		[panel.is_open(), panel.last_close, me._mouse_captured()])
	await r.wait(0.4)
	await r.tap("interact")
	v = panel.view()
	if not r.check("E reopened it with the wire still in", [true, 1], [panel.is_open(), PuzzleWires.steps(v.state) if v != null else -1]):
		return
	for i in range(1, PuzzleWires.PAIRS):
		await r.drag(_stub_at(v, i), _slot_at(v, PuzzleWires.partner_slot(v.state, i)), "wire %d" % i)
	var fixed := await r.wait_for(func() -> bool: return phone.works() and not panel.is_open(), 6.0)
	r.check("spliced", [true, "spliced", "solved"], [fixed, phone.repaired, panel.last_close])
	# The pad: cut again, the stick snaps between ends, A picks.
	phone.open = true
	phone.how = "cut"
	await r.wait(0.5)
	await r.aim_at(phone.global_position)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view()
	if not r.check("the pad's X opened it", true, panel.is_open() and v != null):
		return
	for i in PuzzleWires.PAIRS:
		while v._pad_row != i:
			await r.joy_flick(JOY_AXIS_LEFT_Y, 1.0)
		await r.joy_button(JOY_BUTTON_A)
		var slot := PuzzleWires.partner_slot(v.state, i)
		while v._pad_row != slot:
			await r.joy_flick(JOY_AXIS_LEFT_Y, 1.0)
		await r.joy_button(JOY_BUTTON_A)
	fixed = await r.wait_for(func() -> bool: return phone.works() and not panel.is_open(), 6.0)
	r.check("spliced with the pad (stick and A), no sparks", [true, 1], [fixed, sparks[0]])
	# A movement key closes it. First what an open panel costs a frame (process
	# time, the same spot closed and open; windowed runs only mean much).
	phone.open = true
	phone.how = "cut"
	await r.wait(0.5)
	await r.aim_at(phone.global_position)
	var closed_ms := await _process_ms(r, 2.0)
	await r.tap("interact")
	r.check("open again", true, panel.is_open())
	var open_ms := await _process_ms(r, 2.0)
	r.note("process time a frame: %.3f ms closed, %.3f ms with the panel open" % [closed_ms, open_ms])
	if DisplayServer.get_name() != "headless":
		r.check("an open panel costs under 0.5 ms a frame", true, open_ms - closed_ms < 0.5)
	await r.key(KEY_W)
	r.check("a movement key closed it", [false, "move"], [panel.is_open(), panel.last_close])


## The lockpicks' pins at the bank's office door (#629), solo: mouse pushes, a
## loose pin, a *boing* that pops a set pin, Esc and reopening, then the pad.
static func _puzzle_pins(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if not await take_tool(r, "lockpicks"):
		return
	var boings := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "pin_boing":
			boings[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	await place(r, _mx(r, TO_OFFICE_DOOR[-1]) + Vector3(0, 0.1, 0), false)
	var door_aim := _mx(r, Vector3(-8, 1.3, -10.9))
	await r.aim_at(door_aim)
	await r.frames(3)
	r.check("the prompt offers the pick as a press", true, "Pick the lock" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the pins puzzle", true, panel != null and panel.is_open() and panel.view() is PinsView):
		return
	await r.frames(3)
	r.shot("puzzle_pins_open")
	var v: PinsView = panel.view()
	var at := v.get_global_rect().position
	var first := PuzzlePins.binding(v.state)
	var loose := (first + 1) % PuzzlePins.PINS
	await r.drag(at + v.grab_point(loose), at + Vector2(v.grab_point(loose).x, v.aim_y(loose, float(v.state.heights[loose]))), "loose pin %d" % loose)
	r.check("a loose pin goes nowhere", [0, 0], [PuzzlePins.steps(v.state), boings[0]])
	await r.drag(at + v.grab_point(first), at + Vector2(v.grab_point(first).x, v.aim_y(first, float(v.state.heights[first]))), "pin %d" % first)
	r.check("the binding pin, let go at its height, sets", 1, PuzzlePins.steps(v.state))
	var second := PuzzlePins.binding(v.state)
	await r.drag(at + v.grab_point(second), at + Vector2(v.grab_point(second).x, v.aim_y(second, 1.0)), "pin %d too far" % second)
	r.check("pushed too far: boing, and the set pin pops out", [0, 1, "boing"], [PuzzlePins.steps(v.state), int(v.state.mistakes), v.state.last])
	await r.wait(0.2)
	r.check("the host heard of the boing; no noise, no alarm", [1, [], false], [boings[0], noises, h.is_alarm()])
	await r.wait(PuzzlePins.MISS_COST)
	await r.drag(at + v.grab_point(first), at + Vector2(v.grab_point(first).x, v.aim_y(first, float(v.state.heights[first]))), "pin %d again" % first)
	r.check("set again", 1, PuzzlePins.steps(v.state))
	await r.key(KEY_ESCAPE)
	r.check("Esc closed it, the mouse back", [false, "esc", true], [panel.is_open(), panel.last_close, me._mouse_captured()])
	await r.wait(0.4)
	await r.tap("interact")
	v = panel.view()
	if not r.check("E reopened it with the pin still set", [true, 1], [panel.is_open(), PuzzlePins.steps(v.state) if v != null else -1]):
		return
	var picked := await solve_pins(r, panel, func() -> bool: return h.office_door_open, 10.0)
	r.check("the door is picked open (the host accepted the solve)", [true, "solved", false], [picked, panel.last_close, h.is_alarm()])
	# The pad: the door shut again; the stick picks a pin, the right trigger pushes it.
	h.office_door_open = false
	await r.wait(0.8)
	await place(r, _mx(r, TO_OFFICE_DOOR[-1]) + Vector3(0, 0.1, 0), false)
	await r.aim_at(door_aim)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view()
	if not r.check("the pad's X opened it", true, panel.is_open() and v is PinsView):
		return
	for k in PuzzlePins.PINS:
		var pin := PuzzlePins.binding(v.state)
		while v._pad_pin != pin:
			await r.joy_flick(JOY_AXIS_LEFT_X, 1.0)
		var hgt := float(v.state.heights[pin])
		for f in 5:  # pulled smoothly up to its height, then eased off
			await _trigger(hgt * float(f + 1) / 5.0)
		await _trigger(0.0)
		await r.frames(2)
	picked = await r.wait_for(func() -> bool: return h.office_door_open, 6.0)
	r.check("picked with the pad (stick and trigger), no boing", [true, 1], [picked, boings[0]])


## The laptop's password at the bank's security panel (#630), solo: the sticky
## note, a wrong guess, deduction, the note's password in one go, then the pad.
static func _puzzle_password(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if not await take_tool(r, "laptop"):
		return
	var beeps := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "laptop_beep":
			beeps[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	var notes: StickyNotes = h.get_puzzles().sticky_notes
	var note: WorldSign = notes.notes.get("panel")
	var pw := PuzzlePassword.password("panel", h.layout_seed)
	if not r.check("a sticky note by the panel", true, note != null):
		return
	var panel_at: Vector3 = h.level.obstacles.panel.global_position
	var flat := Vector2(note.global_position.x - panel_at.x, note.global_position.z - panel_at.z).length()
	r.check("it's near the panel (within 3 m) at about head height", true, flat <= StickyNotes.FAR + 0.3 and note.global_position.y > 1.0 and note.global_position.y < 2.0)
	r.check("it shows tonight's password", true, PuzzlePassword.words("panel", h.layout_seed, TranslationServer.translate) in note.text)
	r.note("the note says: %s" % note.text.replace("\n", " "))
	await place(r, _mx(r, Vector3(-8, 0.1, -20.4)), false)
	var aim := _mx(r, Vector3(-8, 1.3, -21.75))
	await r.aim_at(note.global_position)
	await r.shot("sticky_note")
	await r.aim_at(aim)
	await r.frames(3)
	r.check("the prompt offers the hack as a press", true, "Disable security cameras" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the password puzzle", true, panel != null and panel.is_open() and panel.view() is PasswordView):
		return
	await r.frames(3)
	r.shot("puzzle_password_open")
	var guesses := [0]
	var off := await solve_password(r, panel, func() -> bool: return not h.cameras_on, 20.0, true, [], guesses)
	r.check("worked out from the marks: cameras off", [true, "solved"], [off, panel.last_close])
	r.check("a wrong guess first, then at most 4 in all", true, guesses[0] >= 2 and guesses[0] <= 4)
	r.check("each wrong guess beeped on the host; no noise, no alarm", [guesses[0] - 1, [], false], [beeps[0], noises, h.is_alarm()])
	# Back on, with the note's password: one guess.
	await r.wait(0.5)
	await r.aim_at(aim)
	await r.frames(3)
	await r.tap("interact")
	var t0 := Time.get_ticks_msec()
	var one := [0]
	var on := await solve_password(r, panel, func() -> bool: return h.cameras_on, 10.0, false, pw, one)
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	r.note("with the note: %.2f s" % took)
	r.check("the note's password in one go: cameras back on", [true, 1], [on, one[0]])
	r.check("about the minimum with the note (under 3 s)", true, took < 3.0)
	# The pad: the stick moves along the keys, A picks.
	await r.wait(0.5)
	await r.aim_at(aim)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	var v: PasswordView = panel.view()
	if not r.check("the pad's X opened it", true, panel.is_open() and v != null):
		return
	for i in PuzzlePassword.LENGTH:
		while v._pad_key != pw[i]:
			await r.joy_flick(JOY_AXIS_LEFT_X, 1.0)
		await r.joy_button(JOY_BUTTON_A)
	var padded := await r.wait_for(func() -> bool: return not h.cameras_on, 6.0)
	r.check("typed with the pad (stick and A): cameras off", true, padded)


## The glass cutter's circle at the jewellers' display cases (#631), solo: a
## crack, half a circle kept over Esc, the rest and the cup; then the pad.
static func _puzzle_circle(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # a post-launch target: on the board for this run
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not r.check("picked the jewellers", true, await pick_job(r, "jewelry", true)):
		return
	await r.frames(10)
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED  # the staff would see a mask and run for the alarm
	h.cameras_on = false  # every case is on camera: not what this run is about
	var obstacles: Dictionary = h.level.obstacles
	if obstacles.has("gate") and not obstacles.gate.open:
		obstacles.gate._open()  # the chained gate is the bolt cutters' (#632), not this run's
	if not await take_tool(r, "glass_cutter"):
		return
	var cracks := [0]
	var cuts := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "glass_crack":
			cracks[0] += 1
		elif kind == "case_cut":
			cuts[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	var case_node: Node3D = obstacles.get("case:0")
	if not r.check("a display case", true, case_node != null):
		return
	await place(r, Vector3(case_node.global_position.x, 0.1, case_node.global_position.z + 1.2), false)
	await r.aim_at(case_node.global_position + Vector3(0, 0.3, 0))
	await r.frames(3)
	r.check("the prompt offers the cut as a press", true, "Cut the glass" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the circle", true, panel != null and panel.is_open() and panel.view() is CircleView):
		return
	await r.frames(3)
	await r.shot("puzzle_circle_open")
	var v: CircleView = panel.view()
	var at := v.get_global_rect().position
	# A wobbly hand: down on the line, then off it into the glass until it cracks.
	var a0: float = v.state.start
	await _mouse_path(r, at, v, [PuzzleCircle.point_at(v.state, a0)], true, false)
	var got_crack := await _wiggle_off(r, at, v, a0, 3.0)
	r.check("off the line: the meter filled and the glass cracked", [true, 1, 0.0], [got_crack, int(v.state.mistakes), PuzzleCircle.coverage(v.state)])
	await r.wait(0.3)
	r.check("the host's crack: 8 m, no alarm, the case still shut", [1, [PuzzleCircle.CRACK_NOISE], false, false],
		[cracks[0], noises, h.is_alarm(), case_node.open])
	await r.wait(PuzzleCircle.CRACK_LOCK)
	# Half way round, then step away and come back.
	v = panel.view()
	await _trace_arc(r, at, v, a0, PI, 0.8)
	var half := PuzzleCircle.coverage(v.state)
	await r.shot("puzzle_circle_half")
	r.check("half the circle scored", true, half > 0.4 and half < 0.6)
	await r.key(KEY_ESCAPE)
	r.check("Esc closed it", [false, "esc"], [panel.is_open(), panel.last_close])
	await r.wait(0.5)
	await r.tap("interact")
	v = panel.view()
	if not r.check("E within 10 s: the half cut is still there", [true, true], [panel.is_open(), v != null and absf(PuzzleCircle.coverage(v.state) - half) < 0.01]):
		return
	at = v.get_global_rect().position
	await _trace_arc(r, at, v, a0 + PI, PI + 0.2, 0.8)
	r.check("round the rest: the cup appears", true, bool(v.state.cut))
	await r.click_at(at + v.cup_pos(), "suction cup")
	var opened := await r.wait_for(func() -> bool: return case_node.open, 4.0)
	r.check("the cup pops the disc: the case opens quietly", [true, "solved", 1, false], [opened, panel.last_close, cuts[0], h.is_alarm()])
	# The pad, at the next case: the left stick goes round, the right trigger holds it down.
	var case2: Node3D = obstacles.get("case:2")
	if not r.check("another display case", true, case2 != null):
		return
	await r.wait(0.6)
	await place(r, Vector3(case2.global_position.x, 0.1, case2.global_position.z + 1.2), false)
	await r.aim_at(case2.global_position + Vector3(0, 0.3, 0))
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view()
	if not r.check("the pad's X opened it", true, panel.is_open() and v is CircleView):
		return
	var a: float = v.state.start
	await _stick(Vector2(cos(a), sin(a)))
	await _trigger(1.0)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(v) and panel.is_open() and not v.state.cut and Time.get_ticks_msec() - t0 < 8000:
		var dt := r.get_process_delta_time()
		a += PuzzleCircle.MAX_TURN * 0.8 * dt
		await _stick(Vector2(cos(a), sin(a)))
	await _trigger(0.0)
	if not r.check("round with the stick", true, is_instance_valid(v) and bool(v.state.cut)):
		return
	await r.joy_button(JOY_BUTTON_A)
	var padded := await r.wait_for(func() -> bool: return case2.open, 4.0)
	r.check("A pops the disc: the second case open, no alarm", [true, false], [padded, h.is_alarm()])
	r.check("no alarm all run", false, h.is_alarm())


## Cut the glass cutter's circle in an open `panel` with real mouse events:
## round once at 85 % of the wheel's top speed, then click the suction cup;
## true once `done` holds (the host took it). The roof's way in uses it too.
static func solve_circle(r: ScenarioRunner, panel: PuzzlePanel, done: Callable, max_s: float) -> bool:
	if panel == null or not await r.wait_for(func() -> bool: return panel.is_open() and panel.view() is CircleView, 2.0):
		return false
	await r.frames(2)
	var v: CircleView = panel.view()
	var at := v.get_global_rect().position
	await _trace_arc(r, at, v, float(v.state.start), TAU + 0.2, 0.85)
	if not is_instance_valid(v) or not v.state.cut:
		return false
	await r.click_at(at + v.cup_pos(), "suction cup")
	return await r.wait_for(done, max_s)


## The bolt cutters' pump in an open `panel` (#632) with real mouse events:
## steady squeezes at 85 % of the limit until it's cut; true once `done`
## holds (the host took it). The jewellers' run and the ways in use it.
static func solve_pump(r: ScenarioRunner, panel: PuzzlePanel, done: Callable, max_s: float) -> bool:
	if panel == null or not await r.wait_for(func() -> bool: return panel.is_open() and panel.view() is PumpView, 2.0):
		return false
	await r.frames(2)
	var v: PumpView = panel.view()
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(v) and panel.is_open() and not PuzzlePump.solved(v.state) and Time.get_ticks_msec() - t0 < 8000:
		await _squeeze(r, v, 0.85)
	return await r.wait_for(done, max_s)


## One squeeze of the cutters in `v` with the mouse: press on the handles,
## down at `pace` of the limit (by the real clock) past the bite point, let go.
static func _squeeze(r: ScenarioRunner, v: PumpView, pace: float) -> void:
	var vp := r.get_tree().root
	var at := v.get_global_rect().position
	var g := at + v.grab_point()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = g
	down.global_position = g
	vp.push_input(down, true)
	var h0 := float(v.state.handle)
	var h := h0
	var speed := PuzzlePump.limit(v.state, false) * pace
	var last := Time.get_ticks_usec()
	var y := g.y
	while h < 0.97 and is_instance_valid(v):
		await r.frames(1)
		if not is_instance_valid(v):
			break  # cut: the host took it and the panel closed
		var now := Time.get_ticks_usec()
		h = minf(0.97, h + speed * (now - last) / 1000000.0)
		last = now
		y = v.y_for(h, g.y - at.y, h0) + at.y
		var m := InputEventMouseMotion.new()
		m.position = Vector2(g.x, y)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(m, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(g.x, y)
	up.global_position = up.position
	vp.push_input(up, true)
	r.inputs.append({"t": r._now(), "squeeze": pace})
	await r.frames(3)  # let go: the handles spring open


## Grab the cutters in `v` and slam them shut in one mouse event (a squeak at
## any frame rate), then let go.
static func _snap_shut(r: ScenarioRunner, v: PumpView) -> void:
	var vp := r.get_tree().root
	var at := v.get_global_rect().position
	var g := at + v.grab_point()
	var shut := Vector2(g.x, v.y_for(1.0, g.y - at.y, float(v.state.handle)) + at.y)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = g
	down.global_position = g
	vp.push_input(down, true)
	var m := InputEventMouseMotion.new()
	m.position = shut
	m.global_position = shut
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(m, true)
	await r.frames(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = shut
	up.global_position = shut
	vp.push_input(up, true)
	r.inputs.append({"t": r._now(), "snap": "shut"})
	await r.frames(2)


## The bolt cutters' pump at the jewellers' back gate (#632), solo: a squeak,
## a bite kept over Esc, the rest; then the cellar hatch with the pad's trigger.
static func _puzzle_pump(r: ScenarioRunner) -> void:
	Levels.all_levels = true  # a post-launch target: on the board for this run
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not r.check("picked the jewellers", true, await pick_job(r, "jewelry", true)):
		return
	await r.frames(10)
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var me := r.player()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	h.cameras_on = false
	var obstacles: Dictionary = h.level.obstacles
	var gate: Node3D = obstacles.get("gate")
	if not r.check("the jewellers' gate", true, gate != null):
		return
	if not await take_tool(r, "bolt_cutters"):
		return
	var squeaks := [0]
	var noises: Array = []
	h.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "cutter_squeak":
			squeaks[0] += 1)
	h.noise_made.connect(func(_p: Vector3, radius: float, _w: bool) -> void: noises.append(radius))
	await r.walk_to(Vector3(0, 0, 1.3), [Vector3(0, 0, 3)], 0.35)
	await r.aim_at(gate.global_position)
	await r.frames(3)
	r.check("the prompt offers the cut as a press", true, "Cut the chain" in str(me.interact_prompt) and "Press" in str(me.interact_prompt))
	await r.tap("interact")
	var panel: PuzzlePanel = me.puzzle_panel()
	if not r.check("E opened the pump", true, panel != null and panel.is_open() and panel.view() is PumpView):
		return
	await r.frames(3)
	await r.shot("puzzle_pump_open")
	var v: PumpView = panel.view()
	var at := v.get_global_rect().position
	noises.clear()  # footsteps on the way
	await _snap_shut(r, v)
	r.check("snapped shut: a squeak, no bite", [1, 0.0], [int(v.state.mistakes), float(v.state.bite)])
	await r.wait(0.3)
	r.check("the host's squeak: 6 m, no alarm, the gate still chained", [1, [PuzzlePump.SQUEAK_NOISE], false, false],
		[squeaks[0], noises, h.is_alarm(), gate.open])
	await r.wait(PuzzlePump.SQUEAK_LOCK)
	await _squeeze(r, v, 0.85)
	await r.shot("puzzle_pump_bite")
	r.check("one steady squeeze bites", [1, 1], [PuzzlePump.steps(v.state), int(v.state.mistakes)])
	await r.key(KEY_ESCAPE)
	r.check("Esc closed it", [false, "esc"], [panel.is_open(), panel.last_close])
	await r.wait(0.5)
	await r.tap("interact")
	v = panel.view()
	if not r.check("E within 10 s: the bite is still there", [true, 1], [panel.is_open(), PuzzlePump.steps(v.state) if v != null else -1]):
		return
	var cut := await solve_pump(r, panel, func() -> bool: return gate.open, 6.0)
	r.check("three more steady squeezes: the chain is cut, quietly", [true, "solved", 1, false], [cut, panel.last_close, squeaks[0], h.is_alarm()])
	# The pad: the cellar hatch's padlock, the right trigger pulled smoothly.
	var hatch: Node3D = obstacles.get("cellar_hatch")
	if not r.check("the cellar hatch", true, hatch != null):
		return
	await r.wait(0.6)
	await place(r, hatch.global_position + Vector3(0, 0.1, 1.4), false)
	await r.aim_at(hatch.global_position)
	await r.frames(3)
	await r.joy_button(JOY_BUTTON_X)  # interact
	v = panel.view()
	if not r.check("the pad's X opened it", true, panel.is_open() and v is PumpView):
		return
	var limit := PuzzlePump.limit(v.state, false)
	for k in PuzzlePump.BITES:
		var pull := 0.0
		var last := Time.get_ticks_usec()
		while pull < 0.97:
			var now := Time.get_ticks_usec()
			pull = minf(0.97, pull + limit * 0.8 * (now - last) / 1000000.0)
			last = now
			await _trigger(pull)
		await _trigger(0.0)
		await r.frames(2)
	var padded := await r.wait_for(func() -> bool: return hatch.open, 4.0)
	r.check("four smooth pulls of the trigger: the hatch's padlock cut, no squeak", [true, 1, false], [padded, squeaks[0], h.is_alarm()])


## The left stick at `v` (both axes, a pad event each), then a frame.
static func _stick(v: Vector2) -> void:
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = v.x if axis == JOY_AXIS_LEFT_X else v.y
		Input.parse_input_event(ev)
	await Engine.get_main_loop().process_frame


## Real mouse events along `points` (the circle's unit space in `v`, whose
## panel is at `at` on screen), one a frame; `press`/`release` the left button.
static func _mouse_path(r: ScenarioRunner, at: Vector2, v: CircleView, points: Array, press: bool, release: bool) -> void:
	var vp := r.get_tree().root
	for i in points.size():
		var px: Vector2 = at + v.to_px(points[i])
		var m := InputEventMouseMotion.new()
		m.position = px
		m.global_position = px
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if (press or i > 0) else 0
		vp.push_input(m, true)
		if i == 0 and press:
			var down := InputEventMouseButton.new()
			down.button_index = MOUSE_BUTTON_LEFT
			down.pressed = true
			down.position = px
			down.global_position = px
			vp.push_input(down, true)
		await r.frames(1)
	if release:
		var px: Vector2 = at + v.to_px(points[-1])
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = px
		up.global_position = px
		vp.push_input(up, true)
		await r.frames(1)
	r.inputs.append({"t": r._now(), "mouse_path": points.size()})


## Off the line (into the glass, a third of the way in) until it cracks.
static func _wiggle_off(r: ScenarioRunner, at: Vector2, v: CircleView, a: float, max_s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	var k := 0
	while Time.get_ticks_msec() - t0 < max_s * 1000.0:
		if v.state.last == "crack" or int(v.state.mistakes) > 0:
			return true
		k += 1
		var p := PuzzleCircle.point_at(v.state, a + 0.01 * (k % 2)) * 0.65
		await _mouse_path(r, at, v, [p], false, false)
	return int(v.state.mistakes) > 0


## Hold the wheel down on the line at `from` and go round `arc` radians at
## `pace` of the wheel's top speed (by the real clock), then let go.
static func _trace_arc(r: ScenarioRunner, at: Vector2, v: CircleView, from: float, arc: float, pace: float) -> void:
	await _mouse_path(r, at, v, [PuzzleCircle.point_at(v.state, from)], true, false)
	var done := 0.0
	var last := Time.get_ticks_usec()
	while done < arc and not v.state.cut:
		await r.frames(1)
		var now := Time.get_ticks_usec()
		done = minf(arc, done + PuzzleCircle.MAX_TURN * pace * (now - last) / 1000000.0)
		last = now
		await _mouse_path(r, at, v, [PuzzleCircle.point_at(v.state, from + done)], false, false)
	await _mouse_path(r, at, v, [PuzzleCircle.point_at(v.state, from + done)], false, true)


## The right trigger at `value` (a pad event, like the runner's joy helpers).
static func _trigger(value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_TRIGGER_RIGHT
	ev.axis_value = value
	Input.parse_input_event(ev)
	await Engine.get_main_loop().process_frame
	await Engine.get_main_loop().process_frame


## Talk to anyone (#383), the client's half (the host runs --dev-talk-host).
## Talking goes through TalkNet.say (the typing UI is separate); walking and
## the statue lift are real input.
static func _talk_lobby(r: ScenarioRunner) -> void:
	var h := r.heist()
	var joined := await r.wait_for(func() -> bool: return r.player() != null and h.is_active() and h.level != null 		and h.level.find_child("Concierge", true, false) != null, 60.0)
	if not r.check("joined the host's talk lobby", true, joined):
		return
	var net: TalkNet = h.get_node("TalkNet")
	var heard := {}  # npc name -> [texts]
	var startled := {}  # npc name -> still owes a line after a mask reflex (#383 playtest 5)
	net.line_received.connect(func(_u: int, path: NodePath, _v: String, text: String, a: String, t: String) -> void:
		if a == "filler":
			return  # a stopgap while the model thinks, not an answer
		var who := TalkLog.npc_name(path)
		if not heard.has(who):
			heard[who] = []
		heard[who].append(text)
		if t == "reflex:masked_up":
			startled[who] = true
		elif text != "":
			startled.erase(who))
	var count := func(who: String) -> int: return heard.get(who, []).size()
	var con: Node3D = h.level.find_child("Concierge", true, false)
	var jan: Node3D = h.level.find_child("Janitor", true, false)
	await r.wait(1.0)
	# (a) One story to the concierge; the host tells him another.
	r.note("[talk-lobby] client phase=a")
	await r.walk_to(Vector3(1.0, 0.1, -3.3))
	await r.aim_at(con.global_position + Vector3(0, 1.5, 0))
	net.say("Hi! I'm from the statue polishing union, here to polish the Founder's Statue.", con.get_path(), TalkNet.MODE_DIRECT)
	r.check("the concierge answered me", true, await r.wait_for(func() -> bool: return count.call("Concierge") >= 1, 40.0))
	r.check("the concierge answered the host's other story", true, await r.wait_for(func() -> bool: return count.call("Concierge") >= 2, 60.0))
	# (b) The janitor, out of the teller's earshot (the host is at the teller).
	r.note("[talk-lobby] client phase=b")
	await r.walk_to(Vector3(-7.5, 0.1, -3.5), [Vector3(-3.0, 0.1, -3.6)])
	await r.aim_at(jan.global_position + Vector3(0, 1.5, 0))
	await r.wait(1.6)  # the per-player gap
	net.say("Nice mopping! I'm the floor inspector, here to check the shine.", jan.get_path(), TalkNet.MODE_DIRECT)
	r.check("the janitor answered me", true, await r.wait_for(func() -> bool: return count.call("Janitor") >= 1, 40.0))
	r.check("the teller answered the host", true, await r.wait_for(func() -> bool: return count.call("Teller") >= 1, 60.0))
	# (c) A group shout from the middle of the hall.
	r.note("[talk-lobby] client phase=c")
	await r.walk_to(Vector3(-1.0, 0.1, -3.6))
	await r.wait(1.6)
	net.say("Everybody stay calm, the statue is just going out for polishing!", NodePath(), TalkNet.MODE_GROUP)
	var spoke := func() -> int:
		var n := 0
		for k in heard:
			for t: String in heard[k]:
				if t != "":
					n += 1
		return n
	var spoken_before: int = spoke.call()
	r.check("someone answered the shout", true, await r.wait_for(func() -> bool: return spoke.call() > spoken_before, 40.0))
	# (d) Back at their posts (the concierge's back to the statue), mask up and lift it.
	r.note("[talk-lobby] client phase=d")
	var at_post := func(c: Civilian) -> bool:
		var home: Vector3 = c.wander[0] if c.wander.size() == 1 else c.global_position
		return Vector2(c.global_position.x - home.x, c.global_position.z - home.z).length() < 0.7 			and absf(wrapf(c.rotation.y - c.home_yaw, -PI, PI)) < 0.35
	r.check("concierge and janitor back at their posts", true,
		await r.wait_for(func() -> bool: return at_post.call(con) and at_post.call(jan), 60.0))
	await r.walk_to(Vector3(-3.4, 0.1, -2.0), [], 0.3)
	var statue := FounderStatue.of(h)
	await r.aim_at(statue.global_position + Vector3(0, 0.6, 0))
	await mask_up(r)
	var me_id := r.multiplayer.get_unique_id()
	var lifted := await r.hold("interact", func() -> bool: return statue.carried_by == me_id, 4.0)
	r.check("lifted the Founder's Statue (hold E)", true, lifted)
	if lifted:
		await r.hold("move_down", func() -> bool: return false, 1.0)
		await r.tap("drop")
		r.check("put it down (G)", true, await r.wait_for(func() -> bool: return statue.carried_by == 0, 4.0))
	await r.wait(4.0)
	# Everyone the mask startled says their piece (a model turn each) before we leave.
	await r.wait_for(func() -> bool: return startled.is_empty(), 15.0)
	r.note("[talk-lobby] client done: lines %s" % JSON.stringify(heard.keys()))


## Spoken orders at gunpoint (#383), the client's half (the host runs
## --dev-orders-host). Aiming down sights is real input (RMB held); the talking
## goes through TalkNet.say with the aim point captured as it starts (the typing
## and push-to-talk UI is separate). Every check reads this peer's synced copy.
static func _talk_orders(r: ScenarioRunner) -> void:
	var h := r.heist()
	var me_id := r.multiplayer.get_unique_id()
	var joined := await r.wait_for(func() -> bool: return r.player() != null and h.is_active() and h.level != null 		and h.level.find_child("Customer2", true, false) != null, 90.0)
	if not r.check("joined the orders lobby", true, joined):
		return
	var net: TalkNet = h.get_node("TalkNet")
	var got: Array = []  # [npc, action, order, text]
	net.line_received.connect(func(_u: int, path: NodePath, _v: String, text: String, a: String, t: String) -> void:
		if a == "filler":
			return
		got.append([TalkLog.npc_name(path), a, t, text])
		r.note("[orders] client recv npc=%s action=%s order=%s line=\"%s\"" % [TalkLog.npc_name(path), a, t, text]))
	var line_for := func(npc: String, from: int) -> Array:
		for i in range(from, got.size()):
			if got[i][0] == npc:
				return got[i]
		return []
	var c1: Civilian = h.level.find_child("Customer1", true, false)
	var c2: Civilian = h.level.find_child("Customer2", true, false)
	# (u) Unmasked and empty-handed: announce a robbery, then "everybody get on the ground".
	r.note("[orders] client phase=u unarmed")
	await r.wait(2.0)
	r.check("u. empty hands and unmasked", true, h.carried_tool(me_id) == "" and h.is_unmasked(me_id))
	await r.walk_to(Vector3(0.5, 0.1, -3.5))
	var n := got.size()
	net.say("I'm gonna rob this bank!", NodePath(), TalkNet.MODE_GROUP)
	await r.wait(2.5)
	var reacted := PackedStringArray()
	for i in range(n, got.size()):
		if str(got[i][2]).begins_with("reflex:"):
			reacted.append("%s:%s" % [got[i][0], got[i][1]])
	r.note("[orders] client robbery reflexes: %s" % ", ".join(reacted))
	r.check("u. the robbery announcement scared people at once", true, reacted.size() >= 2)
	net.say("Everybody get on the ground!", NodePath(), TalkNet.MODE_GROUP)
	var lobby: Array = []
	for name in ["Customer1", "Customer2", "Concierge", "Janitor"]:
		lobby.append(h.level.find_child(name, true, false))
	var lobby_down := func() -> bool:
		for c: Civilian in lobby:
			if not c.floored:
				return false
		return true
	r.check("u. Customer1, Customer2, the concierge and the janitor are on the ground (synced)", true, await r.wait_for(lobby_down, 5.0))
	for c: Civilian in lobby:
		r.note("[orders] client-state npc=%s floored=%s cstate=%d" % [c.name, c.floored, c.cstate])
	# The host hands over the pistol once everyone's back up.
	r.check("pistol in hand (the host's dev setup)", true, await r.wait_for(func() -> bool: return h.carried_tool(me_id) == "pistol", 30.0))
	if not await mask_up(r):
		return
	await r.wait_for(func() -> bool: return Vector2(c1.global_position.x + 0.5, c1.global_position.z + 4.0).length() < 0.8, 20.0)
	var chest := func(c: Node3D) -> Vector3: return c.global_position + Vector3(0, 1.0, 0)
	# (a) "Get on the floor!" at Customer1.
	r.note("[orders] client phase=a get_down")
	await r.walk_to(Vector3(2.5, 0.1, -4.2))
	r.press("aim")
	for i in 3:
		await r.aim_at(chest.call(c1))
	await r.wait(0.6)  # the host sees our aim a moment later (interpolation)
	n = got.size()
	net.say("Get on the floor!", c1.get_path(), TalkNet.MODE_DIRECT)
	var down := await r.wait_for(func() -> bool: return c1.floored and c1.cstate == Civilian.CState.OUT, 5.0)
	r.check("a. Customer1 is on the floor (synced)", true, down)
	r.check("a. Customer1's line: floor / get_down", ["floor", "get_down"], line_for.call("Customer1", n).slice(1, 3))
	# (b) "Go stand over there." aiming at a floor point (nobody under the sights).
	r.note("[orders] client phase=b go_there")
	await r.wait(1.3)
	var spot := Vector3(-2.5, 0.0, -2.8)
	for i in 3:
		await r.aim_at(spot)
	await r.wait(0.6)
	var aim := TalkNet.aim_point_of(r.player())  # captured as the talking starts
	r.note("[orders] client aim point (%.2f, %.2f, %.2f)" % [aim.x, aim.y, aim.z])
	n = got.size()
	net.say("Go stand over there.", NodePath(), TalkNet.MODE_DIRECT, aim)
	var sent_go := func() -> bool: return line_for.call("Customer1", n).slice(1, 2) == ["go_there"]
	r.check("b. Customer1's line: go_there", true, await r.wait_for(sent_go, 5.0))
	var at_spot := func() -> bool: return Vector2(c1.global_position.x - aim.x, c1.global_position.z - aim.z).length() < 1.2
	var there := await r.wait_for(at_spot, 15.0)
	r.check("b. Customer1 walked to the aim point (synced)", true, there)
	r.note("[orders] client Customer1 at (%.2f, %.2f), %.2f m from the point" % [c1.global_position.x, c1.global_position.z,
		Vector2(c1.global_position.x - aim.x, c1.global_position.z - aim.z).length()])
	r.check("b. and stays there held, on their feet", true, c1.surrendered and not c1.floored)
	# (c) Bold Customer2 refuses once, then gets down.
	r.note("[orders] client phase=c bold")
	await r.wait(1.3)
	for i in 3:
		await r.aim_at(chest.call(c2))
	await r.wait(0.6)
	n = got.size()
	net.say("Get down!", c2.get_path(), TalkNet.MODE_DIRECT)
	await r.wait_for(func() -> bool: return not line_for.call("Customer2", n).is_empty(), 5.0)
	var c2_line: Array = line_for.call("Customer2", n)
	r.check("c. bold Customer2 refuses the first time", "refuse", c2_line[1] if not c2_line.is_empty() else "")
	await r.wait(1.3)
	r.check("c. and is still standing", false, c2.cstate == Civilian.CState.OUT)
	net.say("I said get DOWN!", c2.get_path(), TalkNet.MODE_DIRECT)
	r.check("c. the second time they get down", true, await r.wait_for(func() -> bool: return c2.floored, 5.0))
	# (d) Something the matcher isn't sure of: the brain picks.
	r.note("[orders] client phase=d brain")
	await r.wait(1.3)
	for i in 3:
		await r.aim_at(chest.call(c1))
	await r.wait(0.6)  # the host sees our aim a moment later (interpolation)
	n = got.size()
	net.say("Make yourself comfy on the carpet, pal.", c1.get_path(), TalkNet.MODE_DIRECT)
	var answered := await r.wait_for(func() -> bool: return not line_for.call("Customer1", n).is_empty(), 8.0)
	r.check("d. Customer1 answered the unsure order", true, answered)
	# (e) "Everybody down!" at the crowd in front.
	r.note("[orders] client phase=e crowd")
	r.release("aim")
	await r.walk_to(Vector3(-1.5, 0.1, -5.5))
	r.press("aim")
	for i in 3:
		await r.aim_at(Vector3(-1.5, 1.0, -1.0))
	await r.wait(0.6)
	var me := r.player()
	var crowd: Array = h.get_holdup_lines().crowd(me_id, HoldupLines.eye_of(me), HoldupLines.aim_forward(me))
	var expect: Array = []
	for c in crowd:
		if c is Civilian and (h.get_weapons().can_hold_up(c) or (c.surrendered and c.is_out())):
			expect.append(c)
	r.note("[orders] client crowd in front: %s" % ", ".join(PackedStringArray(expect.map(func(c: Node) -> String: return str(c.name)))))
	net.say("Everybody down!", NodePath(), TalkNet.MODE_DIRECT)
	var everyone_down := func() -> bool:
		for c: Civilian in expect:
			if not c.floored:
				return false
		return true
	var all_down := await r.wait_for(everyone_down, 5.0)
	r.check("e. a crowd of at least two in front", true, expect.size() >= 2)
	r.check("e. everybody in front is down (synced)", true, all_down)
	r.release("aim")
	await r.wait(2.0)
	# (v) Interrogate the teller and have her open the vault (#383 playtest 7): from
	# behind the counter, "Teller, come with me." leads her; a question to her (now
	# a hostage) is answered, not dropped; "Open the vault." and the tools run's
	# route to the vault door, where she opens it.
	r.note("[orders] client phase=v vault")
	var teller: Node3D = h.get_teller()
	await place(r, Vector3(0.0, 0.1, -8.9), true)
	await r.aim_at(teller.global_position + Vector3(0, 1.4, 0))
	await r.wait(1.6)
	n = got.size()
	net.say("Teller, come with me.", NodePath(), TalkNet.MODE_GROUP)
	var led := func() -> bool: return int(teller.get("escorted_by")) == me_id
	r.check("v. 'Teller, come with me.' leads her (synced)", true, await r.wait_for(led, 5.0))
	var said_something := func() -> bool:
		for i in range(n, got.size()):
			if got[i][0] == "Teller" and str(got[i][3]) != "":
				return true
		return false
	await r.wait_for(said_something, 12.0)  # her reply to "come with me" (a model turn) first
	await r.wait(1.6)
	n = got.size()
	net.say("How do I get into the vault?", h.get_path_to(teller), TalkNet.MODE_DIRECT)  # heist-relative, as the talk box sends
	var answered_v := func() -> bool:
		var l: Array = line_for.call("Teller", n)
		return not l.is_empty() and str(l[3]) != ""
	r.check("v. the led teller answers a question (not dropped)", true, await r.wait_for(answered_v, 12.0))
	await r.wait(1.6)
	n = got.size()
	net.say("Who has the key?", h.get_path_to(teller), TalkNet.MODE_DIRECT)
	r.check("v. and a second one", true, await r.wait_for(answered_v, 12.0))
	await r.wait(1.6)
	net.say("Open the vault.", NodePath(), TalkNet.MODE_GROUP)
	for p in [Vector3(7, 0.1, -8.9), Vector3(7, 0.1, -11.0), Vector3(8, 0.1, -13.1)]:
		await r.walk_to(p)
	var opened := func() -> bool: return h.vault_open
	r.check("v. she opened the vault (synced)", true, await r.wait_for(opened, Teller.OPEN_TIME + 8.0))
	r.note("[orders] client vault_open=%s teller_escort=%d" % [h.vault_open, int(teller.get("escorted_by"))])
	await r.wait(2.0)
	r.note("[orders] client done: lines=%d" % got.size())


## The drill's heat meter and jump-off on the vault door, then the safe by ear,
## all through the real E key (DrillHeat, SafeEar).
static func _hot_drill(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	for g: Node3D in h.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if not await take_tool(r, "drill"):
		return
	var heat: DrillHeat = h.get_drill_heat()
	var door: Vector3 = h.vault_door_position()
	await place(r, Vector3(door.x, 0.1, door.z + 1.2), false)
	await r.aim_at(Vector3(door.x, 1.3, door.z))
	await r.frames(3)
	r.check("the vault door offers the drill, with a warning", true,
		me.interact_prompt.contains("Drill the vault door") and me.interact_prompt.contains("runs hot"))
	var heard := [false]
	_watch_using(r, "drill", heard, 6.0)
	r.press("interact")
	await r.wait(2.0)
	var job: Dictionary = heat.jobs.get("vault", {})
	r.check("the host is drilling for us", id, int(job.get("by", 0)))
	r.check("about 2 s drilled", true, absf(float(job.get("p", 0.0)) - 2.0) < 0.4)
	r.check("the heat meter is on the gauge, red zone marked", true,
		me.interact_gauge.get("hot", false) and float(me.interact_gauge.get("needle", 0.0)) > 0.3)
	r.check("the prompt says it is drilling", true, me.interact_prompt.contains("Drilling"))
	r.check("the bar shows the job", true, me.interact_progress > 0.15 and me.interact_progress < 0.45)
	r.check("the drill is in use (its sound loop)", true, heard[0])
	await r.shot("drill_heat")
	r.release("interact")
	await r.wait(1.5)
	job = heat.jobs.get("vault", {})
	r.check("eased off: nobody drilling, cooled, progress kept", true,
		int(job.get("by", 0)) == 0 and float(job.get("h", 1.0)) < 0.05 and float(job.get("p", 0.0)) > 1.6)
	# Now hold it through the red.
	r.press("interact")
	var in_red := await r.wait_for(func() -> bool: return me.interact_prompt.contains("bucking"), 6.0)
	r.check("in the red the prompt says to ease off", true, in_red)
	var feel := me.get_node_or_null("CameraFeel") as CameraFeel
	r.check("and the view shakes", true, feel != null and feel.drill_shake > 0.0)
	await r.shot("drill_red")
	var jumped := await r.wait_for(func() -> bool: return h.carried_tool(id) == "", 4.0)
	r.check("held in the red it jumps out of your hands", true, jumped)
	r.release("interact")
	var drill: Node3D = null
	for t in h.get_tools():
		if t.tool_id == "drill":
			drill = t
	await r.wait(1.2)
	await r.wait_for(func() -> bool: return not drill.flying, 3.0)  # a rigid body now (#413): it settles
	var away := Vector2(drill.global_position.x - me.global_position.x, drill.global_position.z - me.global_position.z).length()
	r.note("the drill lies %.1f m off at %s (flying %s)" % [away, drill.global_position, drill.flying])
	r.check("the drill lies a couple of metres off", true, away > 0.8 and away < 4.5 and not drill.flying)
	r.check("the vault is still shut, the progress kept", true,
		not h.vault_open and float(heat.jobs.get("vault", {}).get("p", 0.0)) > 1.0)
	await r.shot("drill_jumped")
	# The manager's safe, upstairs: by ear.
	var safe: Safe = h.level.obstacles.get("safe")
	if not r.check("the bank has the manager's safe", true, safe != null):
		return
	var at: Vector3 = safe.global_position
	await place(r, Vector3(at.x, at.y - 0.5, at.z + 1.3), false)
	await r.aim_at(at)
	await r.frames(3)
	r.check("the safe offers the dial", true, me.interact_prompt.contains("ear to the dial"))
	# By hand (#637): holding E with the mouse still, the dial doesn't turn.
	var ear: SafeEar = h.get_safe_ear()
	r.press("interact")
	await r.wait(SafeEar.TURN_TIME + 0.5)
	var still: Dictionary = ear.safes.get(safe.interact_id, {})
	r.check("the dial's panel is up, and a still hand turns nothing", [true, true, "turn", 0.0],
		[me.dialing(), bool(still.get("hand", false)), str(still.get("phase", "")), float(still.get("t", -1.0))])
	r.check("the prompt says which way", true, "Turn the dial right" in str(me.interact_prompt))
	var view_yaw: float = me.global_rotation.y
	for i in 20:
		_turn_dial(r, me.dial_panel())
		await r.get_tree().physics_frame
	r.check("dragging turns the dial, not the view", [true, true], [float(ear.safes.get(safe.interact_id, {}).get("t", 0.0)) > 0.0, is_equal_approx(me.global_rotation.y, view_yaw)])
	await r.shot("safe_dial_turning")
	r.release("interact")
	await r.frames(3)
	var open := await pick_lock(r, func() -> bool: return safe.open, 25.0, "safe_dial")
	r.check("three clicks caught in the gold open the safe", true, open)
	r.release("interact")


## Sets `seen[0]` once the player's `using_tool` is `tool_id` within `max_s` (not awaited).
static func _watch_using(r: ScenarioRunner, tool_id: String, seen: Array, max_s: float) -> void:
	var t := 0.0
	while t < max_s and not seen[0]:
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
		var me := r.player()
		if me != null and me.using_tool == tool_id:
			seen[0] = true


## Put the player at `to`: straight there on the host; a client glides at
## walking pace (through walls), so the host's MoveGuard sees an honest speed
## and the tool in hand stays in hand (#255).
static func place(r: ScenarioRunner, to: Vector3, client: bool) -> void:
	var me := r.player()
	if not client:
		me.global_position = to
		await r.wait(0.3)
		return
	var from := me.global_position
	var steps := maxi(1, ceili(from.distance_to(to) / (5.0 * r.get_physics_process_delta_time())))
	for i in steps:
		me.global_position = from.lerp(to, float(i + 1) / steps)
		me.velocity = Vector3.ZERO
		await r.get_tree().physics_frame
	await r.wait(0.5)


static func tie_with_knot(r: ScenarioRunner, civ: Civilian, hit: bool, shot_label: String) -> bool:
	r.press("interact")
	var t := 0.0
	var tied_knot := false
	while t < 15.0 and civ.cstate != Civilian.CState.TIED:
		await r.get_tree().physics_frame
		t += r.get_physics_process_delta_time()
		var me := r.player()
		if tied_knot or me == null or not me.knotting():
			continue
		tied_knot = true
		await pull_knot(r, hit, shot_label)
		r.release("interact")  # the tie carries on by itself after the knot
	r.release("interact")
	await r.frames(2)
	r.note("knot: reached=%s hit=%s after %.1f s" % [tied_knot, hit, t])
	return civ.cstate == Civilian.CState.TIED


## The knot (#635) with real input, once its panel is up: `hit` flicks the
## mouse over, under, through in the order shown (relative motion, as a
## captured mouse sends it); otherwise three wrong arrow keys fill the slack.
## Returns the panel's result ("tight", "slip").
static func pull_knot(r: ScenarioRunner, hit: bool, shot_label := "") -> String:
	var me := r.player()
	var panel: KnotPanel = me.knot_panel() if me != null else null
	if panel == null or not panel.is_open():
		return ""
	if shot_label != "":
		await r.shot(shot_label)
	var vp := r.get_tree().root
	await r.wait(KnotPanel.OPEN_REST + 0.05)  # as a person would: see it, then move
	if hit:
		for move: String in panel.state.seq:
			var v := PuzzleKnot.vector_of(move) * (PuzzleKnot.FLICK_PX * 0.5)
			for k in 3:  # a quick swipe, in three reports
				var m := InputEventMouseMotion.new()
				m.relative = v
				m.position = Vector2(640, 360)
				vp.push_input(m, true)
				await r.get_tree().process_frame
			r.inputs.append({"t": r._now(), "flick": move})
			await r.wait(KnotPanel.RETURN_REST + 0.05)
	else:
		var keys := {"over": KEY_UP, "under": KEY_DOWN, "through": KEY_RIGHT}
		for k in 3:
			var want: String = panel.state.seq[int(panel.state.done)] if not PuzzleKnot.over(panel.state) else ""
			for move: String in PuzzleKnot.MOVES:
				if move != want:
					await r.key(keys[move])
					break
	await r.frames(3)
	var res := panel.result()
	r.note("knot: %s (%d mistakes)" % [res, int(panel.state.mistakes)])
	return res


## The Achievements screen (#277) from the main menu.
static func _achievements(r: ScenarioRunner) -> void:
	await r.wait(0.5)
	await r.click_button("Not now")
	var menu := r.get_tree().root.find_child("WeeklyChallenges", true, false) as Label
	r.check("this week's challenges on the menu", true, menu != null and menu.text.contains("CHALLENGES"))
	await r.shot("menu")
	r.check("clicked Achievements", true, await r.click_button("Achievements"))
	await r.frames(5)
	var screen := r.get_tree().root.find_child("AchievementsScreen", true, false)
	r.check("the Achievements screen opened", true, screen != null)
	await r.shot("screen")
	r.check("Back closes it", true, await r.click_button("Back"))
	await r.frames(5)
	r.check("closed", true, r.get_tree().root.find_child("AchievementsScreen", true, false) == null)


## #406: after the tutorial, a hosted game used to start in the warehouse
## again (the heist node outlives a session), where the job board is off.
static func _tutorial_then_heist(r: ScenarioRunner) -> void:
	await r.wait(0.5)
	await r.click_button("Not now")
	r.check("clicked Tutorial", true, await r.click_button("Tutorial"))
	var h := r.heist()
	r.check("the tutorial is in the warehouse", "training",
		h.level_id if await r.wait_for(func() -> bool: return r.player() != null and h.level_id == "training", 8.0) else h.level_id)
	await r.wait(1.0)
	var forced = r.get_tree().get_first_node_in_group("roles").forced_saboteur
	r.note("the tutorial forced the saboteur: %s" % forced)
	await r.tap("ui_cancel")
	r.check("left the tutorial (Esc, Leave game)", true, await r.click_button("Leave game"))
	r.check("back at the main menu", true, await r.wait_for(func() -> bool: return r.player() == null, 5.0))
	await r.wait(0.5)
	if not await host_from_menu(r):
		return
	h = r.heist()
	r.check("a hosted game after the tutorial starts on the job board's target", Levels.DEFAULT, h.level_id)
	var me_id := r.player().name.to_int()
	r.check("the job board opens for the host", "Pick the job", str(h.get_interaction("job_board", me_id).get("prompt", "")))
	var roles := r.get_tree().get_first_node_in_group("roles")
	r.check("the tutorial's forced saboteur is gone", Roles.NOT_FORCED, roles.forced_saboteur if roles else null)


static func _pause_settings(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var pause: Control = r.game.get_node("UI/PauseMenu")
	await r.tap("ui_cancel")
	r.check("Esc opens the pause menu", true, pause.visible)
	await r.shot("paused")
	var opened := await r.click_button("Settings")
	r.check("clicked Settings in the pause menu", true, opened)
	var sm := r.get_tree().get_first_node_in_group("settings_menu")
	r.check("settings menu visible", true, sm != null and sm.visible)
	await r.shot("settings")
	await r.tap("ui_cancel")
	if sm != null and sm.visible:
		await r.click_button("Back")
	r.check("settings menu closed", false, sm != null and sm.visible)
	r.note("after closing settings: pause visible=%s" % pause.visible)
	if pause.visible:
		await r.tap("ui_cancel")
	r.note("after Esc: pause visible=%s, settings visible=%s" % [pause.visible, sm.visible])
	r.check("Esc resumes", false, pause.visible)
	var me := r.player()
	var p0 := me.global_position
	r.press("move_up")
	await r.wait(0.5)
	r.release("move_up")
	r.check("moving works after resume", true, me.global_position.distance_to(p0) > 1.0)


## The bank's smash-and-grab, solo and unprepared (loud balance): break the
## office door, grab a cash drawer, sprint to the van and hold E. A measurement:
## it passes whether the van gets away or the guards make the catch, as long as
## the heist ends, and notes how long it took, how and for how much.
## In the background while the heist runs: whenever a guard has hold of us,
## tap Jump the way a person mashes it (#377: a scripted player that never
## fights a grab measures nothing about how winnable a heist is).
static func struggle_when_grabbed(r: ScenarioRunner, id: int, count: Array) -> void:
	var h := r.heist()
	var was := false
	while h != null and is_instance_valid(h) and h.is_active():
		var nabbed: bool = h.has_method("is_nabbed") and h.is_nabbed(id)
		if nabbed and not was:
			count[0] += 1
		was = nabbed
		if nabbed:
			await r.tap("jump")
			await r.wait(0.08)
		else:
			await r.get_tree().physics_frame


static func _bank_grab(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var id := r.player().name.to_int()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var pay := watch_payout(r)
	var t0: float = h.heist_seconds
	var wriggles := [0]
	struggle_when_grabbed(r, id, wriggles)  # a person fights a guard's grab (#377)
	await r.walk_to(Vector3(0, 0, 1.4), [Vector3(0, 0, 3)], 0.4)
	await wait_clear(r, TO_OFFICE_DOOR, 90.0)
	await r.walk_to(TO_OFFICE_DOOR[-1], TO_OFFICE_DOOR.slice(0, -1), 0.4, 10.0, true)
	await r.aim_at(Vector3(-8, 1.3, -10.9))
	var broke := await r.hold("interact", func() -> bool: return h.office_door_open or h.is_cuffed(id), h.DOOR_BREAK_TIME + 3.0)
	r.check("office door broken open (or caught trying)", true, broke)
	var drawer: Node3D = null
	for it in h.get_items():
		if it.name == "Loot7":
			drawer = it
	var inside: Array = [Vector3(-8, 0, -11.5), Vector3(-7, 0, -13), Vector3(-6.8, 0, -15.4)]
	if h.office_door_open and not h.is_cuffed(id):
		await r.walk_to(inside[-1], inside.slice(0, -1), 0.35, 8.0, true)
		await r.aim_at(drawer.global_position)
		await r.hold("interact", func() -> bool: return h.carried_item(id) == drawer or h.is_cuffed(id), 3.0)
	if h.carried_item(id) == drawer:
		var out: Array = inside.duplicate()
		out.reverse()
		out.append_array([Vector3(-8, 0, -8.4), Vector3(-4.5, 0, -7.6), Vector3(-4.5, 0, -1.5), Vector3(0, 0, -1.5), Vector3(0, 0, 3)])
		await r.walk_to(out[-1], out.slice(1, -1), 0.5, 20.0, true)
		await r.aim_at(Vector3(0, 1.2, 7.5))
		r.press("interact")
		await r.walk_to(Vector3(0, 0, 5.4), [], 0.5, 4.0, true)
		await r.wait_for(func() -> bool: return not h.is_active(), 8.0)
		r.release("interact")
	var ended := await r.wait_for(func() -> bool: return not h.is_active(), 150.0)
	r.check("the heist ended (got away or caught)", true, ended)
	r.note("outcome %s: %s, $%d secured, %.1f s from mask-up (engine %.1f s left), grabs fought %d" % [
		HeistScript.State.keys()[h.state], I18n.show(h.result_text).replace("\n", " / "), h.cash, h.heist_seconds - t0, h.engine_left, wriggles[0]])
	await r.wait_for(func() -> bool: return not pay.is_empty(), 4.0)
	r.check("a payout arrived", true, not pay.is_empty())
	if not pay.is_empty():
		var lines := PackedStringArray()
		for l in pay[0].lines:
			lines.append("%s %d" % [I18n.show(str(l[0])), int(l[1])])
		r.note("payout: $%d, +%d XP: %s" % [pay[0].total, pay[0].xp, ", ".join(lines)])


static func _loud_fail(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	await r.walk_to(Vector3(0, 0, 1.4), [Vector3(0, 0, 3)], 0.4)
	await wait_clear(r, TO_OFFICE_DOOR, 90.0)
	await r.walk_to(TO_OFFICE_DOOR[-1], TO_OFFICE_DOOR.slice(0, -1), 0.4)
	await r.aim_at(Vector3(-8, 1.3, -10.9))
	var broke := await r.hold("interact", func() -> bool: return h.office_door_open, h.DOOR_BREAK_TIME + 3.0)
	r.check("office door broken open without lockpicks", true, broke)
	var alarm := await r.wait_for(func() -> bool: return h.is_alarm(), 20.0)
	r.check("the noise raises the alarm", true, alarm)
	# Guards grab, then cuff (GuardCatch): standing there, a guard grabs you; the
	# cuffs don't click at once, and real Jump taps wriggle you free.
	var id := r.player().name.to_int()
	var seen := {"cuffed_first": false}
	var nabbed := await r.wait_for(func() -> bool:
		if h.is_cuffed(id):
			seen.cuffed_first = true
		return h.is_nabbed(id) or h.state == HeistScript.State.FAILED or seen.cuffed_first, 200.0)
	r.check("never cuffed without a grab first", false, seen.cuffed_first)
	if nabbed and h.is_nabbed(id):
		r.note("nabbed: cuffs %d%%" % int(h.get_guard_catch().cuff_progress(id) * 100.0))
		r.check("the grab shows a wriggle prompt", true, "NABBED" in r.player().interact_prompt)
		var t := 0.0
		while h.is_nabbed(id) and t < 3.0:
			await r.tap("jump")
			t += 0.1
		r.check("real Jump taps wriggle free of the grab", true, not h.is_nabbed(id) and not h.is_cuffed(id))
	else:
		r.note("no guard reached the player before the end")
	var failed := await r.wait_for(func() -> bool: return h.state == HeistScript.State.FAILED, 200.0)
	r.check("heist fails (caught, or the police assault sealed the building)", true, failed)
	await r.wait(0.6)  # the results fade in and the BUSTED stamp lands first (#73)
	await r.shot("failed")
	await r.wait(0.4)
	await _play_again(r)


## Slip and trip (#337), with real movement input: Shift+W over the spill.
static func _slip_trip(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	if not await start_heist_at_van(r):
		return
	for g in h.get_guards():
		g.set_physics_process(false)
	var st: SlipTrip = h.get_slip_trip()
	var spill := {}
	for hz: Dictionary in st.current_hazards():
		if hz.kind == "spill":
			spill = hz
	if not r.check("the basement mop bucket leaves a spill", true, not spill.is_empty()):
		return
	var at: Vector3 = spill.pos
	var floor_y: float = at.y - 0.3
	var trips := []
	var trip_at := [0.0]
	h.heist_event.connect(func(k: String, d: Dictionary) -> void:
		if k == "tripped" and int(d.by) == id:
			trips.append(me.global_position)
			trip_at[0] = r._now())
	# Setup shortcut: the lockpicks handed over (the van's rack is upstairs).
	var picks: Node3D = null
	for t in h.get_tools():
		if t.tool_id == "lockpicks":
			picks = t
	picks.carried_by = id
	var east := Vector3(at.x + 3.0, floor_y, at.z)
	var west := Vector3(at.x - 3.0, floor_y, at.z)
	me.respawn(east + Vector3(0, 0.1, 0), PI / 2.0)  # facing west
	await r.wait(0.6)
	await r.aim_at(Vector3(at.x, floor_y, at.z))  # the puddle on the floor ahead
	await r.wait(3.5)  # the role card fades
	await r.shot("spill")
	await r.aim_at(Vector3(west.x, floor_y + 1.4, west.z))
	# Shift+W towards the spill until the trip (at most 2 s).
	r.press("move_up")
	r.press("sprint")
	await r.wait_for(func() -> bool: return not trips.is_empty(), 2.0)
	r.release("sprint")
	r.release("move_up")
	r.check("sprinting over the spill trips you", 1, trips.size(), trips.size() == 1)
	var limp: LimpBodies = h.get_limp_bodies()
	r.check("flat on the floor: a ragdoll, not just a tipped view", true, limp.body_for(me) != null)
	var tipped := await r.wait_for(func() -> bool: return absf(me.get_node("Head").rotation.z) > 0.2, 0.6)
	r.check("the view tips", true, tipped)
	r.check("the lockpicks dropped", "", h.carried_tool(id), h.carried_tool(id) == "")
	r.check("it says you slipped", true, "Slipped" in me.interact_prompt)
	if not trips.is_empty():
		var d := Vector2(picks.global_position.x - trips[0].x, picks.global_position.z - trips[0].z).length()
		r.check("they land within 1.5 m", "<1.5", snappedf(d, 0.01), d < 1.5)
	await r.shot("tripped")
	r.note("after the trip at %s" % me.global_position)
	var bucket: Node3D = null
	for p in h.level.props:
		if str(p.name).begins_with(SlipTrip.BUCKET):
			bucket = p
	var body := limp.body_for(me)
	var lay: Vector3 = body.global_position if body != null else me.global_position
	var up := await r.wait_for(func() -> bool: return limp.body_for(me) == null, 3.0)
	r.check("back on your feet after the fall", true, up)
	r.note("fell %.1f s; the body lay at %s, got up at %s" % [r._now() - trip_at[0], lay, me.global_position])
	r.check("you get up where you landed, not back at the spill", "<1.0",
		snappedf(Vector2(me.global_position.x - lay.x, me.global_position.z - lay.z).length(), 0.01),
		Vector2(me.global_position.x - lay.x, me.global_position.z - lay.z).length() < 1.0)
	# Back on your feet, under 3 s since the trip: walk out east, then sprint
	# back across the spill's middle at full speed.
	await r.aim_at(Vector3(east.x, floor_y + 1.4, east.z))
	r.press("move_up")
	await r.wait_for(func() -> bool: return me.global_position.x > at.x + 1.6, 1.5)
	r.release("move_up")
	await r.aim_at(Vector3(west.x, floor_y + 1.4, west.z))
	var mid := [false, 0.0]  # sprinting as it crossed the middle; seconds after the trip
	r.press("move_up")
	r.press("sprint")
	await r.wait_for(func() -> bool:
		# Well inside the spill (it sits against the corridor's end wall, so
		# its exact centre is out of reach): 0.3 m from the middle.
		if me.global_position.x <= at.x + 0.3 and mid[1] == 0.0:
			mid[0] = int(me.gait) == Footsteps.GAIT_SPRINT
			mid[1] = r._now() - trip_at[0]
		return mid[1] > 0.0, 1.5)
	r.release("sprint")
	r.release("move_up")
	r.note("crossed the middle %.1f s after the trip, sprinting: %s" % [mid[1], mid[0]])
	r.check("sprinting across the middle again under 3 s later: no second trip", 1, trips.size(),
		trips.size() == 1 and mid[0] and float(mid[1]) < SlipTrip.COOLDOWN)
	await r.wait_for(func() -> bool: return r._now() - trip_at[0] > SlipTrip.COOLDOWN + 0.2, 4.0)
	# Walking over it both ways: safe.
	await r.aim_at(Vector3(east.x, floor_y + 1.4, east.z))
	r.press("move_up")
	await r.wait_for(func() -> bool: return me.global_position.x > at.x + 1.6, 2.0)
	r.release("move_up")
	await r.aim_at(Vector3(west.x, floor_y + 1.4, west.z))
	r.press("move_up")
	await r.wait_for(func() -> bool: return me.global_position.x < at.x + 0.3, 2.0)
	r.release("move_up")
	await r.aim_at(Vector3(east.x, floor_y + 1.4, east.z))
	r.press("move_up")
	await r.wait_for(func() -> bool: return me.global_position.x > at.x + 1.6, 2.0)
	r.release("move_up")
	r.note("walk ended at %s" % me.global_position)
	r.check("walking over it both ways is safe", 1, trips.size(), trips.size() == 1)
	await r.aim_at(Vector3(west.x, floor_y + 1.4, west.z))
	r.press("move_up")
	r.press("sprint")
	await r.wait_for(func() -> bool: return trips.size() >= 2, 2.0)
	r.release("sprint")
	r.release("move_up")
	r.check("sprinting over it again trips you again", 2, trips.size(), trips.size() == 2)
	r.check("crossing the spill never knocked the bucket over", false, bucket.knocked)
	r.note("trips at: %s" % [trips])


static func _guard_catch(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	await r.walk_to(Vector3(0, 0, 1.4), [Vector3(0, 0, 3)], 0.4)
	await r.aim_at(Vector3(0, 1.4, -6))
	# One guard, a few metres in front, and the alarm: the rest stay put.
	var g: Node3D = h.get_guards()[0]
	for o in h.get_guards():
		if o != g:
			o.set_physics_process(false)
	g.global_position = Vector3(me.global_position.x, 0.0, me.global_position.z - 3.0)
	h.raise_alarm("scenario")
	var c: GuardCatch = h.get_guard_catch()
	var nabbed := await r.wait_for(func() -> bool: return h.is_nabbed(id) or h.is_cuffed(id), 10.0)
	r.check("the guard grabs you (no instant cuffs)", true, nabbed and h.is_nabbed(id))
	if not h.is_nabbed(id):
		return
	await r.wait(0.7)
	r.check("cuffs closing, not closed", true, c.cuff_progress(id) > 0.1 and not h.is_cuffed(id))
	r.check("a wriggle prompt", true, "NABBED" in me.interact_prompt)
	r.check("no giant GOTCHA in your own face (teammates see it)", "", str(g._label.text))
	await r.shot("nabbed")
	var t := 0.0
	while h.is_nabbed(id) and t < 3.0:
		await r.tap("jump")
		t += 0.1
	r.check("Jump taps wriggle free", true, not h.is_nabbed(id) and not h.is_cuffed(id))
	r.check("the guard pinwheels, dizzy", true, g.dizzy)
	await r.shot("wriggled")
	var again := await r.wait_for(func() -> bool: return h.is_nabbed(id) or h.is_cuffed(id), 8.0)
	r.check("grabbed again once the slip and the daze are over", true, again and h.is_nabbed(id))
	r.check("harder the second time", true, c._taps.get(id, 0) > CrewScale.taps(h.crew(), GuardCatch.STRUGGLE_TAPS))  # a solo crew's taps are scaled (#377)
	var t0 := r._now()
	var cuffed := await r.wait_for(func() -> bool: return h.is_cuffed(id), 4.0)
	r.check("nobody helps: the cuffs click", true, cuffed)
	r.note("cuffs closed %.1f s after the second grab" % (r._now() - t0))
	# Solo, the whole crew is cuffed: the heist is lost (a crewmate could free you).
	var over := await r.wait_for(func() -> bool: return h.state == HeistScript.State.FAILED, 3.0)
	r.check("solo and cuffed: the heist is lost", true, over)
	for o in h.get_guards():
		o.set_physics_process(true)


## Bonk and tumble (#335) with the real throw key.
static func _bonk(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	for o: Node3D in h.get_guards():
		o.set_physics_process(false)
	for c: Node3D in h.get_civilians():
		c.global_position = Vector3(14, 0, -18)
	if not await take_tool(r, "lockpicks"):
		return
	var g: Node3D = h.get_guards()[0]
	g.global_position = Vector3(-3, 0, -6)
	await place(r, Vector3(-3, 0.1, -2.5), false)
	await r.aim_at(g.global_position + Vector3(0, 1.3, 0))
	g.set_physics_process(true)  # this one guard lives (he runs his own daze)
	await r.tap("throw")
	var hit := await r.wait_for(func() -> bool: return g.dizzy, 2.0)
	r.check("the thrown lockpicks stagger the guard", true, hit)
	r.check("a stagger, not a takedown", false, g.is_out())
	await r.shot("guard_staggered")
	var t0 := r._now()
	await r.wait_for(func() -> bool: return not g.dizzy, 3.0)
	r.check("a short stagger (about a second)", true, r._now() - t0 < Bonk.STAGGER_TIME + 0.4)
	r.note("staggered for %.1f s" % (r._now() - t0))
	g.set_physics_process(false)
	# The bin: knocked over (a shortcut), then picked up and thrown for real.
	var bin: Prop = h.level.find_child("BinHall", true, false)
	bin.knock(id)
	await r.wait(0.6)
	var it: Node3D = bin.item
	await place(r, it.global_position + Vector3(0, -0.15, 1.6), false)
	await r.aim_at(it.global_position)
	var got := await r.hold("interact", func() -> bool: return h.carried_item(id) == it, 3.0)
	r.check("the knocked-over bin picks up (hold E)", true, got)
	r.check("the bin rides along", true, bin.global_position.distance_to(it.global_position) < 1.5)
	var civ: Node3D = h.get_civilians()[0]
	civ.global_position = me.global_position + Vector3(0, -0.1, -3.5)
	await r.wait(0.3)
	await r.aim_at(civ.global_position + Vector3(0, 1.3, 0))
	await r.tap("throw")
	var down := await r.wait_for(func() -> bool: return civ.tumbled, 2.0)
	r.check("the thrown bin knocks the customer over", true, down)
	await r.shot("civilian_tumbled")
	var up := await r.wait_for(func() -> bool: return not civ.tumbled, 4.0)
	r.check("and she gets back up", true, up and not civ.is_out())
	for o: Node3D in h.get_guards():
		o.set_physics_process(true)


## Loose things are physical (#413-#415): a thrown drill flies, tumbles and
## lies where physics put it; it picks up again there; a bag thrown up the
## grand stair comes to rest somewhere reachable.
static func _loose_things(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	if not await start_heist_at_van(r):
		return
	await mask_up(r)
	var h := r.heist()
	var me := r.player()
	var id := me.name.to_int()
	for o: Node3D in h.get_guards():
		o.set_physics_process(false)
		o.global_position = Vector3(14, 0, -20)
	for c: Node3D in h.get_civilians():
		c.global_position = Vector3(14, 0, -18)
	if not await take_tool(r, "drill"):
		return
	var drill: Node3D = h.carried_item(id)
	# Down the hall: the drill flies, tumbles and lies where it comes to rest.
	await place(r, Vector3(7, 0.1, -2), false)
	await r.aim_at(Vector3(7, 1.6, -12))
	var from := me.global_position
	await r.tap("throw")
	var was_up := await r.wait_for(func() -> bool: return drill.flying, 1.0)
	r.check("the drill is in the air", true, was_up)
	var tilt := 0.0
	var t0 := r._now()
	while drill.flying and r._now() - t0 < 6.0:
		tilt = maxf(tilt, drill.tumble.angle_to(Quaternion.IDENTITY))
		await r.wait(0.05)
	var away := Vector2(drill.global_position.x - from.x, drill.global_position.z - from.z).length()
	r.note("the drill came to rest %.1f m away at %s after %.1f s" % [away, drill.global_position, r._now() - t0])
	r.check("the drill flew and came to rest more than 4 m away", true, not drill.flying and away > 4.0)
	r.check("it tumbled on the way (not upright all along)", true, tilt > 0.5)
	r.note("lies at %.0f degrees from upright" % rad_to_deg(drill.tumble.angle_to(Quaternion.IDENTITY)))
	await r.shot("drill_at_rest")
	# Walk to it and pick it up where it lies.
	var lie: Vector3 = drill.global_position
	await place(r, Vector3(lie.x, 0.1, lie.z + 1.4), false)
	await r.aim_at(drill.global_position)
	var got := await r.hold("interact", func() -> bool: return h.carried_item(id) == drill, 3.0)
	r.check("picked up again where it lay", true, got)
	await r.tap("drop")
	await r.wait(0.8)
	# A vault bag (brought out to the hall) thrown up the grand stair.
	var bag: Node3D = null
	for b in h.get_bags():
		if b.get("kind") == "vault" and b.physical():
			bag = b
			break
	if bag == null:
		r.check("a vault bag", true, false)
		return
	bag.locked = false
	bag.global_position = Vector3(1.2, 0.25, -2.2)
	await r.wait(0.3)
	await place(r, Vector3(1.2, 0.1, -3.4), false)
	await r.aim_at(bag.global_position)
	var bag_got := await r.hold("interact", func() -> bool: return h.carried_item(id) == bag, 3.0)
	r.check("picked up a vault bag", true, bag_got)
	await place(r, Vector3(1.6, 0.1, -0.95), false)
	await r.aim_at(Vector3(7.5, 3.2, -0.95))
	await r.tap("throw")
	await r.wait_for(func() -> bool: return bag.flying, 1.0)
	await r.wait_for(func() -> bool: return not bag.flying, 7.0)
	var rest: Vector3 = bag.body.rest_point() if bag.body != null else bag.global_position
	var nav := Reach.nearest(h.level, rest)
	r.note("the bag came to rest at %s (nearest walkable %s)" % [bag.global_position, nav])
	r.check("the bag on the stairs came to rest and is reachable", true, not bag.flying and not Reach.needs_move(rest, nav))
	await r.shot("bag_on_the_stairs")
	# The cafe (#414): walk into a chair (it slides), pick it up, throw it at a customer.
	var chair: Node3D = h.level.find_child("CafeChair0", true, false)
	if not r.check("the cafe has loose chairs", true, chair != null):
		return
	await place(r, Vector3(chair.global_position.x, 0.1, chair.global_position.z + 1.0), false)  # walking north: the table is east of it
	await r.aim_at(chair.global_position + Vector3(0, 0.6, 0))
	var chair_was: Vector3 = chair.global_position
	r.press("move_up")
	await r.wait(0.7)
	r.release("move_up")
	await r.wait(1.0)
	var slid := chair.global_position.distance_to(chair_was)
	var tipped := rad_to_deg((Basis(chair.tumble) * Vector3.UP).angle_to(Vector3.UP))
	r.note("the chair slid %.2f m and tipped %.0f degrees" % [slid, tipped])
	r.check("walking into a cafe chair shoves it (it slides or tips over)", true, slid > 0.2 or tipped > 30.0)
	await r.aim_at(chair.global_position)
	var held := await r.hold("interact", func() -> bool: return h.carried_item(id) == chair, 3.0)
	r.check("the chair picks up (hold E)", true, held)
	var civ: Node3D = h.get_civilians()[0]
	await place(r, Vector3(-22.5, 0.1, -2.5), false)  # an open lane in the cafe
	civ.global_position = Vector3(-22.5, 0.0, -6.0)
	await r.wait(0.3)
	await r.aim_at(civ.global_position + Vector3(0, 1.3, 0))
	await r.tap("throw")
	var floored := await r.wait_for(func() -> bool: return civ.tumbled, 2.0)
	r.check("the thrown chair knocks the customer over", true, floored)
	await r.shot("chair_thrown")
	for o: Node3D in h.get_guards():
		o.set_physics_process(true)


static func _random_input(r: ScenarioRunner) -> void:
	if not await host_from_menu(r):
		return
	var h := r.heist()
	if not await start_heist_at_van(r):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	r.note("input seed 12345")
	var actions := ["move_up", "move_down", "move_left", "move_right", "sprint", "crouch", "jump",
		"interact", "drop", "throw", "mask", "takedown", "take"]
	var me := r.player()
	var t := 0.0
	var lowest := 99.0
	var bad_pos := false
	while t < 40.0:
		var a: String = actions[rng.randi() % actions.size()]
		r.press(a)
		r.look(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2))
		var dur := rng.randf_range(0.05, 0.6)
		await r.wait(dur)
		r.release(a)
		t += dur
		me = r.player()
		if me == null:
			break
		var p := me.global_position
		lowest = minf(lowest, p.y)
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			bad_pos = true
	r.check("position stayed finite", false, bad_pos)
	r.check("never fell below the floor (lowest y)", ">-1", snappedf(lowest, 0.01), lowest > -1.0)
	r.check("heist in a valid state", true, h.state in [HeistScript.State.CASING, HeistScript.State.ALARM, HeistScript.State.ASSAULT,
		HeistScript.State.ESCAPED, HeistScript.State.FAILED])
