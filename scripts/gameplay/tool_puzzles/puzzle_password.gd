class_name PuzzlePassword
extends RefCounted
## The laptop's password (#630, spec #627): 3 different symbols out of SYMBOLS,
## seeded per target and night. Pick 3; the guess goes in as the third lands.
## A symbol in the right place locks in (green, a tick) and stays for the next
## guess; one in the password but elsewhere is marked (yellow, a dot); one not
## in it is ruled out (grey, a cross) and can't be picked again. A wrong guess
## beeps and the keys lock for WRONG_LOCK s (not with Easier timing). A
## consistent guesser needs at most 3 guesses, inside the spec's 4 (the tests
## measure every password).
## A sticky note near the terminal (StickyNote) shows the password.
## Pure: a state Dictionary in, a new one out; no nodes.

const LENGTH := 3
## The symbols, in the picker's order (drawn by PasswordView; named on the note).
const SYMBOLS: Array[String] = ["cat", "cactus", "duck", "donut", "sock"]
const CAT_TEXT := "cat"
const CACTUS_TEXT := "cactus"
const DUCK_TEXT := "duck"
const DONUT_TEXT := "donut"
const SOCK_TEXT := "sock"
## Each symbol's name (translated where shown).
const NAMES := {"cat": CAT_TEXT, "cactus": CACTUS_TEXT, "duck": DUCK_TEXT, "donut": DONUT_TEXT, "sock": SOCK_TEXT}
const WRONG_LOCK := 0.5


## A fresh password for `target` on the night `layout_seed`.
static func make(target: String, layout_seed: int) -> Dictionary:
	return {"password": password(target, layout_seed), "entry": [-1, -1, -1], "locked": [false, false, false],
		"out": [], "elsewhere": [], "guesses": [], "mistakes": 0, "last": ""}


## Tonight's password at `target`: LENGTH different symbol indexes (the note's too).
static func password(target: String, layout_seed: int) -> Array:
	var r := ToolPuzzles.rng("password", target, layout_seed)
	var pool: Array = range(SYMBOLS.size())
	for i in range(pool.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	return pool.slice(0, LENGTH)


## The password as words (the sticky note's text), translated with `tr_fn`.
static func words(target: String, layout_seed: int, tr_fn := Callable()) -> String:
	var out: PackedStringArray = []
	for i: int in password(target, layout_seed):
		var w: String = NAMES[SYMBOLS[i]]
		out.append(tr_fn.call(w) if tr_fn.is_valid() else w)
	return " · ".join(out)


## Can `sym` be picked now (not ruled out, not already in the entry)?
static func can_pick(s: Dictionary, sym: int) -> bool:
	return sym >= 0 and sym < SYMBOLS.size() and not sym in s.out and not sym in s.entry


## Put `sym` in the first free slot. The third one sends the guess: `last` is
## then "right" (solved) or "wrong" (a beep); else "add", or "" (refused).
static func add(s: Dictionary, sym: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if not can_pick(s, sym) or solved(s):
		return out
	var slot := (out.entry as Array).find(-1)
	if slot < 0:
		return out
	out.entry[slot] = sym
	out.last = "add"
	if (out.entry as Array).find(-1) < 0:
		return _guess(out)
	return out


## Take back the last symbol picked (not a locked one). `last`: "back" or "".
static func back(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	for i in range(LENGTH - 1, -1, -1):
		if out.entry[i] >= 0 and not out.locked[i]:
			out.entry[i] = -1
			out.last = "back"
			break
	return out


## Take back slot `slot` (a click on it), unless it's locked in.
static func clear_slot(s: Dictionary, slot: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if slot >= 0 and slot < LENGTH and out.entry[slot] >= 0 and not out.locked[slot]:
		out.entry[slot] = -1
		out.last = "back"
	return out


static func _guess(s: Dictionary) -> Dictionary:
	var pw: Array = s.password
	var marks: Array = []
	for i in LENGTH:
		var sym: int = s.entry[i]
		if sym == pw[i]:
			marks.append("right")
			s.locked[i] = true
			s.elsewhere.erase(sym)
		elif sym in pw:
			marks.append("elsewhere")
			if not sym in s.elsewhere:
				s.elsewhere.append(sym)
		else:
			marks.append("out")
			if not sym in s.out:
				s.out.append(sym)
	s.guesses.append({"entry": (s.entry as Array).duplicate(), "marks": marks})
	if not (s.locked as Array).has(false):
		s.last = "right"
		return s
	for i in LENGTH:
		if not s.locked[i]:
			s.entry[i] = -1
	s.mistakes = int(s.mistakes) + 1
	s.last = "wrong"
	return s


## The mark on symbol `sym` in the picker: "right", "elsewhere", "out" or "".
static func mark(s: Dictionary, sym: int) -> String:
	for i in LENGTH:
		if s.locked[i] and s.entry[i] == sym:
			return "right"
	if sym in s.out:
		return "out"
	if sym in s.elsewhere:
		return "elsewhere"
	return ""


## The feedback to `guess` for `pw` (the solver's view of a guess). Pure.
static func feedback(guess: Array, pw: Array) -> Array:
	var marks: Array = []
	for i in LENGTH:
		marks.append("right" if guess[i] == pw[i] else ("elsewhere" if guess[i] in pw else "out"))
	return marks


static func steps(s: Dictionary) -> int:
	return (s.locked as Array).count(true)


static func solved(s: Dictionary) -> bool:
	return steps(s) == LENGTH
