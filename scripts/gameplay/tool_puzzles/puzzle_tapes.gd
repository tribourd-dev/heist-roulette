class_name PuzzleTapes
extends RefCounted
## The security tapes (#634, spec #627): the recorder's display shows tonight's
## channel and time ("CH 3 · 22:00", seeded); a shelf of TAPES labelled tapes
## holds the right one, near misses (the right channel at the wrong time, the
## right time on the wrong channel) and jokes ("CH 3 · Dave's birthday").
## Eject the right one and the recording stops. A wrong one plays a silly clip
## on the monitor (no noise; the panel locks WRONG_LOCK s) and is crossed off.
## Each channel has a symbol as well as a number (PuzzleWires' shapes and
## colours). Easier timing: only EASY_TAPES of them on the shelf (the right one
## among them). Pure: a state Dictionary in, a new one out; no nodes.

const TAPES := 8
const EASY_TAPES := 5
const CHANNELS := 4
const WRONG_LOCK := 1.0
const TIMES: Array[String] = ["20:00", "21:00", "22:00", "23:00", "00:00", "01:00"]
## The jokes on the labels (translated where drawn).
const DAVE_TEXT := "Dave's birthday"
const DO_NOT_WATCH_TEXT := "Do not watch"
const CAT_TEXT := "Cat in the vault"
const KARAOKE_TEXT := "Karaoke night"
const TRAINING_TEXT := "Fire drill (again)"
const LUNCH_TEXT := "Who ate my lunch?"
const JOKES: Array[String] = [DAVE_TEXT, DO_NOT_WATCH_TEXT, CAT_TEXT, KARAOKE_TEXT, TRAINING_TEXT, LUNCH_TEXT]
## What a wrong hour's tape shows on the monitor (by shelf position).
const MOTH_TEXT := "A moth on the lens"
const CORRIDOR_TEXT := "An empty corridor. Riveting."
const MOP_TEXT := "The janitor, dancing with a mop"
const CLIPS: Array[String] = [MOTH_TEXT, CORRIDOR_TEXT, MOP_TEXT]


## A fresh shelf at `target` on the night `layout_seed`.
static func make(target: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("tapes", target, layout_seed)
	var ch := r.randi_range(1, CHANNELS)
	var time_i := r.randi_range(0, TIMES.size() - 1)
	var others := _others(r, CHANNELS, ch - 1)  # other channels, 0-based, shuffled
	var hours := _others(r, TIMES.size(), time_i)
	var jokes := _others(r, JOKES.size(), -1)
	# The right one, then the near misses (kept among Easier's five), then the rest.
	var tapes := [
		{"ch": ch, "time": TIMES[time_i], "joke": ""},
		{"ch": ch, "time": TIMES[hours[0]], "joke": ""},
		{"ch": others[0] + 1, "time": TIMES[time_i], "joke": ""},
		{"ch": ch, "time": "", "joke": JOKES[jokes[0]]},
		{"ch": others[1] + 1, "time": "", "joke": JOKES[jokes[1]]},
		{"ch": ch, "time": TIMES[hours[1]], "joke": ""},
		{"ch": others[2] + 1, "time": TIMES[time_i], "joke": ""},
		{"ch": others[0] + 1, "time": "", "joke": JOKES[jokes[2]]},
	]
	var order: Array = range(TAPES)  # where each sits on the shelf
	for i in range(TAPES - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var shelf := []
	shelf.resize(TAPES)
	for k in TAPES:
		shelf[order[k]] = tapes[k]
	var easy := []
	for k in EASY_TAPES:
		easy.append(order[k])
	easy.sort()
	var crossed := []
	crossed.resize(TAPES)
	crossed.fill(false)
	return {"ch": ch, "time": TIMES[time_i], "tapes": shelf, "right": order[0], "easy": easy, "crossed": crossed,
		"out": false, "mistakes": 0, "last": ""}


## 0..n-1 without `skip`, shuffled by `r`.
static func _others(r: RandomNumberGenerator, n: int, skip: int) -> Array:
	var out := []
	for i in n:
		if i != skip:
			out.append(i)
	for i in range(out.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## The shelf positions on show (all, or Easier's five), left to right.
static func shown(s: Dictionary, easy: bool) -> Array:
	return (s.easy as Array).duplicate() if easy else range(TAPES)


## Eject the tape at shelf position `i`. `last`: "eject" (the right one: the
## recording stops), "wrong" (a silly clip; crossed off) or "" (nothing).
static func eject(s: Dictionary, i: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if solved(s) or i < 0 or i >= TAPES or s.crossed[i]:
		return out
	if i == int(s.right):
		out.out = true
		out.last = "eject"
	else:
		out.crossed[i] = true
		out.mistakes = int(out.mistakes) + 1
		out.last = "wrong"
	return out


static func steps(s: Dictionary) -> int:
	return 1 if solved(s) else 0


static func solved(s: Dictionary) -> bool:
	return bool(s.out)
