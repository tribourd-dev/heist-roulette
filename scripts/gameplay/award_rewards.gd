class_name AwardRewards
extends RefCounted
## Earned cosmetics (#443): each crew award on the results screen
## (BlooperReel.AWARDS) unlocks one hat or accessory of the toon character kit.
## Pure rules, no nodes: which kit item an award gives, whether a profile has
## earned an item, what one result just unlocked, and a look with the locked
## items taken off. AwardLocker records the wins; the Character screen and the
## results screen show them.
##
## Which item belongs to which award is the kit's own data: an option with an
## "award" entry in ToonKitSpec (written by tools/blender/build_toon_kit.py).
## The profile counts the awards won under PROFILE_KEY: {award id: times won}.
## It is an extra key: an older save simply has none, and Profile.migrate()
## keeps keys it doesn't know, so there is no version bump.
##
## Only the wearer's own machine checks this. Another player's look arrives
## bounded by ToonKit.sanitize(), which can't know what they earned: a
## hand-edited save can wear any hat. It is a cosmetic, so that is accepted.

const PROFILE_KEY := "awards_won"
## The kit's option slots that hold reward items.
const SLOTS: Array[String] = ["headwear", "accessories"]


## Award id -> {"slot": "headwear" | "accessories", "item": option id}. Pure.
static func items() -> Dictionary:
	var out := {}
	var opts: Dictionary = ToonKitSpec.DATA.options
	for slot: String in SLOTS:
		for item: String in opts[slot]:
			var award: String = opts[slot][item].get("award", "")
			if award != "":
				out[award] = {"slot": slot, "item": item}
	return out


## The award that unlocks `item` of `slot`, or "" for an item that is free. Pure.
static func award_for_item(slot: String, item: String) -> String:
	var opts: Dictionary = ToonKitSpec.DATA.options
	if not slot in SLOTS or not opts[slot].has(item):
		return ""
	return opts[slot][item].get("award", "")


## The ids of `slot` anyone may wear without earning them (what a random NPC picks from). Pure.
static func free_ids(slot: String) -> Array:
	var out: Array = []
	for item: String in ToonKitSpec.DATA.options[slot]:
		if award_for_item(slot, item) == "":
			out.append(item)
	return out


## The award id behind a results-screen title ("The Muscle" -> "muscle"), or ""
## for a spare title (Team Player, Bystander...), which is not an award. Pure.
static func award_for_title(title: String) -> String:
	for a: Dictionary in BlooperReel.AWARDS:
		if a.title == title:
			return a.id
	return ""


## The award's title in English ("jailbird" -> "Jailbird"), or "". Pure.
static func title_of(award: String) -> String:
	for a: Dictionary in BlooperReel.AWARDS:
		if a.id == award:
			return a.title
	return ""


## `peer`'s award id in a reveal (Roles.reveal_received), or "" (a spare title, none). Pure.
static func award_in(reveal: Dictionary, peer: int) -> String:
	var reel = reveal.get("reel", {})
	var awards = reel.get("awards", {}) if reel is Dictionary else {}
	if not awards is Dictionary:
		return ""
	for id in awards:  # keys are peer ids; a JSON round trip would make them text
		if int(id) == peer and awards[id] is String:
			return award_for_title(awards[id])
	return ""


## How often profile data `d` has won each award: {award id: count}, known awards
## only, never negative, whatever the save holds. Pure.
static func wins(d: Dictionary) -> Dictionary:
	var out := {}
	var saved = d.get(PROFILE_KEY, {})
	for a: Dictionary in BlooperReel.AWARDS:
		var v = saved.get(a.id, 0) if saved is Dictionary else 0
		out[a.id] = maxi(int(v), 0) if (v is int or v is float) else 0
	return out


## May profile `d` wear `item` of `slot`? Free items always; a reward once its award was won. Pure.
static func is_earned(d: Dictionary, slot: String, item: String) -> bool:
	var award := award_for_item(slot, item)
	return award == "" or int(wins(d).get(award, 0)) > 0


## Counts one win of `award` on profile data `d` (the caller saves it). Returns
## {"award", "slot", "item", "count", "unlocked"}: `unlocked` is true on the first
## win, when the item becomes wearable. {} for anything that isn't an award.
static func record(d: Dictionary, award: String) -> Dictionary:
	var its := items()
	if not its.has(award):
		return {}
	var w := wins(d)
	w[award] = int(w[award]) + 1
	var kept: Dictionary = d[PROFILE_KEY].duplicate(true) if d.get(PROFILE_KEY) is Dictionary else {}
	for k: String in w:  # unknown keys (a newer build's awards) stay as they were
		if int(w[k]) > 0 or kept.has(k):
			kept[k] = int(w[k])
	d[PROFILE_KEY] = kept
	return {"award": award, "slot": its[award].slot, "item": its[award].item,
		"count": int(w[award]), "unlocked": int(w[award]) == 1}


## `app` (a kit appearance) without the reward items profile `d` hasn't earned:
## a locked hat becomes the default headwear, a locked accessory is dropped. Pure.
static func strip_locked(app: Dictionary, d: Dictionary) -> Dictionary:
	var out := app.duplicate(true)
	var o = out.get("options")
	if not o is Dictionary:
		return out
	if o.get("headwear") is String and not is_earned(d, "headwear", o.headwear):
		o.headwear = ToonKitSpec.DATA.default.options.headwear
	if o.get("accessories") is Array:
		o.accessories = (o.accessories as Array).filter(
			func(a) -> bool: return not a is String or is_earned(d, "accessories", a))
	return out


## The reward items `app` wears that profile `d` hasn't earned: [[slot, item]]. Pure.
static func locked_in(app: Dictionary, d: Dictionary) -> Array:
	var out: Array = []
	var o = app.get("options")
	if not o is Dictionary:
		return out
	if o.get("headwear") is String and not is_earned(d, "headwear", o.headwear):
		out.append(["headwear", o.headwear])
	if o.get("accessories") is Array:
		for a in o.accessories:
			if a is String and not is_earned(d, "accessories", a):
				out.append(["accessories", a])
	return out


## A reward item's name, translated ("butter_hat" -> "Butter hat").
static func item_name(item: String) -> String:
	match item:
		"top_hat":
			return I18n.t("Top hat")
		"convict_cap":
			return I18n.t("Convict cap")
		"traffic_cone":
			return I18n.t("Traffic cone")
		"butter_hat":
			return I18n.t("Butter hat")
		"sweatband":
			return I18n.t("Sweatband")
		"ghost_hood":
			return I18n.t("Ghost hood")
		"mule_ears":
			return I18n.t("Mule ears")
		"halo":
			return I18n.t("Halo")
	return item.replace("_", " ").capitalize()


## How to earn a locked item: "Win Butterfingers". "" for a free item.
static func how_to_earn(slot: String, item: String) -> String:
	var award := award_for_item(slot, item)
	return "" if award == "" else I18n.t("Win %s") % I18n.t(title_of(award))


## The results screen's line for record()'s result, or "" when nothing new was unlocked.
static func unlocked_line(res: Dictionary) -> String:
	if not res.get("unlocked", false):
		return ""
	return I18n.t("New for your character: %s (%s)") % [item_name(res.item), I18n.t(title_of(res.award))]
