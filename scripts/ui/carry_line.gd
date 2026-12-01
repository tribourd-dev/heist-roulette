class_name CarryLine
extends RefCounted
## The HUD's line for carried loot (#342): "{throw} throw" only when Q works
## (not for the Founder's Statue or a Blue Ember drum).

const HeistScript := preload("res://scripts/gameplay/heist.gd")


## Pure: the carry line for loot worth `value`, with the throw key if it can be thrown.
static func text(value: int, can_throw: bool) -> String:
	var line := I18n.t("Carrying $%s — bring it to the green zone by the van  ({drop} drop · {throw} throw)")
	if not can_throw:
		line = I18n.t("Carrying $%s — bring it to the green zone by the van  ({drop} drop)")
	return Glyphs.fill(line) % HeistScript.money(value)
