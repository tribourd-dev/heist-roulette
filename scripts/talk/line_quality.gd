class_name LineQuality
extends RefCounted
## What makes an NPC's model line acceptable (#383, owner's playtests: the
## teller said "I'm not a robber, I'm just the teller here" three times in a
## row). Pure helpers the TalkDirector uses on every turn:
## - near_repeat(): the line is (nearly) one the NPC said in its last few turns;
## - bad_claim(): the NPC calls itself a robber, denies being one, or claims a
##   role that isn't its own ("I'm just the teller" from the janitor);
## - knowledge_asked(): the speaker asked about something the role knows
##   (vault, key, safe, manager, guards), so that knowledge goes first;
## - own_lines(): the NPC's last few lines, from its "You said to …" memories.

## How many of its own recent lines an NPC must not repeat.
const RECENT := 3
## Word overlap (Jaccard) from which two lines count as the same.
const SAME_AT := 0.75
## Words that mean the speaker is asking about what a role knows.
const KNOWLEDGE_WORDS: Array[String] = ["vault", "key", "keys", "safe", "manager", "boss", "charge", "guard", "guards",
	"security", "open", "code", "combination", "door", "back"]
## Roles an NPC might wrongly claim to be.
const ROLE_WORDS: Array[String] = ["teller", "janitor", "concierge", "manager", "guard", "customer", "robber", "thief"]


## Lowercase words without punctuation or apostrophes. Pure.
static func words(text: String) -> PackedStringArray:
	return SpokenOrders.normalise(text).split(" ", false)


## How alike two lines are: shared words over all words (0..1). Pure.
static func overlap(a: String, b: String) -> float:
	var wa := words(a)
	var wb := words(b)
	if wa.is_empty() or wb.is_empty():
		return 0.0
	var shared := 0
	var all := {}
	for w in wa:
		all[w] = true
	for w in wb:
		if all.has(w):
			shared += 1
		all[w] = true
	return float(shared) / float(all.size())


## Is `line` the same as (or nearly) one of `recent`? Pure.
static func near_repeat(line: String, recent: PackedStringArray) -> bool:
	var n := SpokenOrders.normalise(line)
	if n == "":
		return false
	for r in recent:
		var rn := SpokenOrders.normalise(r)
		if rn == "":
			continue
		if n == rn or (n.length() > 12 and (rn.contains(n) or n.contains(rn))) or overlap(line, r) >= SAME_AT:
			return true
	return false


## Does `line` have the NPC (of `role`) call itself a robber, deny being one,
## or claim to be another role? Pure.
static func bad_claim(line: String, role: String) -> bool:
	var n := " " + SpokenOrders.normalise(line) + " "
	for r: String in ROLE_WORDS:
		if r == role:
			continue
		# Only about itself: "You're not the janitor" is a fair accusation.
		for form in [" im a %s ", " i am a %s ", " im not a %s ", " i am not a %s ", " im the %s ", " i am the %s ",
				" im just the %s ", " im just a %s "]:
			if n.contains(form % r):
				return true
	return false


## Does `line` drift out of the Latin script (a 4B model sometimes ends a line in
## Chinese)? Pure.
static func foreign(line: String) -> bool:
	for c in line:
		var code := c.unicode_at(0)
		if code >= 0x0370 and not (code >= 0x2000 and code <= 0x206F):  # past Latin, except punctuation (’ “ …)
			return true
	return false


## Words starting with a vowel letter that still take "a" (a "yoo" or "wuh" sound).
const A_ANYWAY: Array[String] = ["one", "once", "uni", "use", "usu", "uti", "ure", "euro", "eu"]


## `line` with "a" before a vowel sound made "an" (the janitor's "a inspector",
## #383), keeping the article's capital. Only "a"/"A" as a whole word changes. Pure.
static func fix_articles(line: String) -> String:
	var parts := line.split(" ")
	for i in parts.size() - 1:
		if parts[i] != "a" and parts[i] != "A":
			continue
		var next := parts[i + 1].to_lower()
		if next == "" or not next[0] in "aeiou":
			continue
		var anyway := false
		for p: String in A_ANYWAY:
			if next.begins_with(p):
				anyway = true
				break
		if not anyway:
			parts[i] += "n"
	return " ".join(parts)


## Did the speaker ask about something the role knows? Pure.
static func knowledge_asked(text: String) -> bool:
	for w in words(text):
		if w in KNOWLEDGE_WORDS:
			return true
	return false


## The NPC's own last `count` lines, newest last, from its memories. Pure.
static func own_lines(entries: Array, count := RECENT) -> PackedStringArray:
	var out := PackedStringArray()
	for e: Dictionary in entries:
		var t := str(e.get("text", ""))
		if e.get("kind", "") == NpcMind.SEEN and t.begins_with("You said to "):
			var q := t.find(": \"")
			if q >= 0:
				out.append(t.substr(q + 3).trim_suffix("\""))
	return out.slice(maxi(0, out.size() - count))


## Is this memory entry one of the NPC's own lines (shown separately, not as a template)? Pure.
static func is_own_line(e: Dictionary) -> bool:
	return e.get("kind", "") == NpcMind.SEEN and str(e.get("text", "")).begins_with("You said to ")


## The first of `candidates` that is non-empty, not a repeat and not a bad claim, else "". Pure.
static func pick_fresh(candidates: Array, recent: PackedStringArray, role: String) -> String:
	for c in candidates:
		var s := str(c).strip_edges()
		if s != "" and not near_repeat(s, recent) and not bad_claim(s, role) and not foreign(s):
			return s
	return ""
