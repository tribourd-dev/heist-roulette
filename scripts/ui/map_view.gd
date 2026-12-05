class_name MapView
extends Control
## The bank's map, unfolded in your hands (#575): a paper floor plan on the
## right of the reader's screen, only while they read it (MapItem.reading).
## It shows the floor the reader stands on (Storey.of): every room of
## the level's room table (Level.room_table(), #606: GrandBankRooms on the
## Grand Bank) outlined and named (names wrap, then shrink, then fall back
## to the room's code), open areas lighter, voids and shafts hatched, YOU ARE
## HERE as an arrow with the reader's facing, and the rest of the crew on that
## floor as dots. North (-z) is up; a mirrored layout draws mirrored, as built.
## It redraws every frame while open (the arrow moves); the plan itself is
## cheap (about 40 rects a floor). Built in code; hud.gd adds it with one line.

const HERE_TEXT := "YOU ARE HERE"
## How much of the screen the sheet may take.
const SCREEN_W := 0.5
const SCREEN_H := 0.86
const PAD := 18.0
const TITLE_H := 34.0
const NAME_SIZES: Array[int] = [13, 12, 11, 10, 9]
const PAPER := Color(0.95, 0.93, 0.85)
const PAPER_EDGE := Color(0.55, 0.47, 0.32)
const INK := Color(0.13, 0.2, 0.36)
const INK_DIM := Color(0.35, 0.4, 0.5)
const ROOM_FILL := Color(0.86, 0.88, 0.9)
const OPEN_FILL := Color(0.92, 0.92, 0.88)
const VOID_FILL := Color(0.7, 0.72, 0.76)
const HERE := Color(0.85, 0.12, 0.1)
const CREW := Color(0.15, 0.45, 0.85)

var _heist: Node
var _me := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func _process(_delta: float) -> void:
	_heist = get_tree().get_first_node_in_group("heist") if is_inside_tree() else null
	_me = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	var lvl = _heist.get("level") if _heist != null else null
	var on := lvl is Level and (lvl as Level).room_table() != null and MapItem.reading_by(_heist, _me)
	visible = on
	if on:
		queue_redraw()


## The sheet's rect on a `screen` this size (the viewport's by default; the
## HUD's own size isn't the screen's). The plan keeps its shape.
func sheet_rect(screen := Vector2.ZERO, table: Script = null) -> Rect2:
	if screen == Vector2.ZERO:
		screen = get_viewport_rect().size
	var tab: Variant = _table(table)
	var plan: Vector2 = (tab.PLAN as Rect2).size
	var max_size := screen * Vector2(SCREEN_W, SCREEN_H)
	var inner := max_size - Vector2(PAD * 2.0, PAD * 2.0 + TITLE_H)
	var s := minf(inner.x / plan.x, inner.y / plan.y)
	var sheet := plan * s + Vector2(PAD * 2.0, PAD * 2.0 + TITLE_H)
	return Rect2(Vector2(screen.x - sheet.x - screen.x * 0.03, (screen.y - sheet.y) / 2.0), sheet)


## Plan point (level x, z) -> screen, inside `sheet`. Pure.
static func to_screen(p: Vector2, sheet: Rect2, table: Script = null) -> Vector2:
	var tab: Variant = _table(table)
	var plan: Rect2 = tab.PLAN
	var s := (sheet.size.x - PAD * 2.0) / plan.size.x
	return sheet.position + Vector2(PAD, PAD + TITLE_H) + (p - plan.position) * s


## A room's rect (level x, z) on this layout: a mirror flips x. Pure.
static func plan_rect(r: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-r.position.x - r.size.x, r.position.y, r.size.x, r.size.y) if mirrored else r


## The floor `y` stands on, as the map shows it.
static func floor_of(y: float, table: Script = null) -> int:
	var t: Variant = _table(table)
	return clampi(Storey.of(y), t.LOWEST, t.HIGHEST)


## The room table to draw: `table`, or the Grand Bank's.
static func _table(table: Script) -> Script:
	return table if table != null else GrandBankRooms


## How a room's name fits a box `w` x `h` (pixels): [lines, font size], or
## [[code], smallest] when nothing fits. Pure but for the font's metrics.
static func fit_name(font: Font, name: String, code: String, w: float, h: float) -> Array:
	for fs in NAME_SIZES:
		if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w and fs * 1.2 <= h:
			return [[name], fs]
		var words := name.split(" ")
		if words.size() > 1 and fs * 2.4 <= h:
			var cut := words.size() / 2
			var a := " ".join(words.slice(0, cut))
			var b := " ".join(words.slice(cut))
			if maxf(font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x,
					font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) <= w:
				return [[a, b], fs]
	return [[code], NAME_SIZES[-1]]


func _draw() -> void:
	if _heist == null:
		return
	var lvl := _heist.get("level") as Level
	var me: Node3D = _heist.get_player(_me) if _me != 0 else null
	if lvl == null or me == null or lvl.room_table() == null:
		return
	var t: Variant = lvl.room_table()
	var font := ThemeDB.fallback_font
	var sheet := sheet_rect(Vector2.ZERO, t)
	draw_rect(sheet.grow(3.0), PAPER_EDGE)
	draw_rect(sheet, PAPER)
	var k := floor_of(me.global_position.y, t)
	var floor_name := lvl.floor_name(k)
	draw_string(font, sheet.position + Vector2(PAD, PAD + 18.0), lvl.map_title() + "  ·  " + floor_name,
		HORIZONTAL_ALIGNMENT_LEFT, sheet.size.x - PAD * 2.0, 18, INK)
	var s := (sheet.size.x - PAD * 2.0) / (t.PLAN as Rect2).size.x
	# Rooms first (fills and outlines), then their names on top.
	var names: Array = []
	for room: Dictionary in t.rooms_on(k):
		var style := lvl.map_style(room.kind)
		var fill := ROOM_FILL
		if style == "open":
			fill = OPEN_FILL
		elif style == "void" or style == "well":
			fill = VOID_FILL
		var biggest := Rect2()
		for r: Rect2 in room.rects:
			var pr := plan_rect(r, lvl.mirrored)
			var a := to_screen(pr.position, sheet, t)
			var box := Rect2(a, pr.size * s)
			draw_rect(box, fill)
			draw_rect(box, INK_DIM, false, 1.0)
			if pr.get_area() > biggest.get_area():
				biggest = box
		if style != "void" and biggest.get_area() > 0.0:
			names.append([room, biggest])
	for n: Array in names:
		var room: Dictionary = n[0]
		var box: Rect2 = n[1]
		var fit := fit_name(font, tr(room.name), room.code, box.size.x - 4.0, box.size.y - 2.0)
		var lines: Array = fit[0]
		var fs: int = fit[1]
		var top := box.get_center().y - lines.size() * fs * 0.6 + fs * 0.9
		for i in lines.size():
			var w := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(box.get_center().x - w / 2.0, top + i * fs * 1.15), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	# The crew on this floor, then you.
	var players_root: Node = _heist.get("players_root")
	if players_root != null:
		for p in players_root.get_children():
			if p is Node3D and p != me and floor_of((p as Node3D).global_position.y, t) == k:
				var g := (p as Node3D).global_position
				draw_circle(to_screen(Vector2(g.x, g.z), sheet, t), 5.0, CREW)
	_draw_here(font, me, sheet, t)


## YOU ARE HERE: an arrow along the reader's facing (they look down -z, turned by yaw).
func _draw_here(font: Font, me: Node3D, sheet: Rect2, table: Script) -> void:
	var g := me.global_position
	var c := to_screen(Vector2(g.x, g.z), sheet, table)
	var yaw := me.global_rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(PackedVector2Array([c + fwd * 11.0, c - fwd * 6.0 + side * 7.0, c - fwd * 3.0, c - fwd * 6.0 - side * 7.0]), HERE)
	draw_circle(c, 2.5, Color.WHITE)
	var t := tr(HERE_TEXT)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var at := c + Vector2(-w / 2.0, -16.0)
	draw_rect(Rect2(at + Vector2(-3, -12), Vector2(w + 6, 16)), Color(1, 1, 1, 0.85))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HERE)
