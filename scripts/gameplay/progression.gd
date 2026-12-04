class_name Progression
extends RefCounted
## Payouts, XP and crew rank (#77). Pure functions and the tuning constants, in
## one place. Rules and the economy sheet:
## docs/superpowers/specs/2026-11-29-progression-economy-design.md
##
## The host computes each player's payout at the reveal (roles.gd) and sends it
## only to that player; their Profile applies it.

const STATE_ESCAPED := 3  # heist.gd State.ESCAPED

const SABOTEUR_WIN := 6000
const SABOTEUR_LOSS := 1500
const JOB_DONE := 500
const LEFT_BEHIND_SHARE := 0.5
## The job (#227): a bonus for every crew member who escaped with it done, and
## the share of the take paid when it wasn't done.
const JOB_BONUS := 1500
const JOB_MISSED_SHARE := 0.5
## Security tapes (#203): a taped face loses this share of their cut.
const TAPE_SHARE := 0.5
## Loud balance (docs/DECISIONS.md 2026-11-30, measured in the economy spec):
## - QUIET_BONUS: crew who win a heist where the alarm never rang get this share
##   of their cut on top ("Quiet job").
## - SHORT_SHARE: a getaway short of the score line (saboteur win plan) pays
##   this share of the cut, on top of the job-missed half: a quarter in all.
## - FULL_PAY_TIME: everything but your cut of the take (the saboteur's pay,
##   the job bonus, the objective, "Heist finished"/"Consolation", and the
##   finishing and win XP) is paid in full only for heists at least this long,
##   pro rata below it, so a 25 s smash-and-grab, a deliberate bust after a
##   quick objective, or a colluding crew handing the saboteur a 20 s win can't
##   be farmed. Your cut needs real loot, so it's never scaled.
const QUIET_BONUS := 0.25
const SHORT_SHARE := 0.5
const FULL_PAY_TIME := 120.0
## Planning (#206): hired help is paid out of every cut (ctx "hired_share").
const MAX_PAYOUT := 25000
## The most any level may raise its cap to (Level.pacing() "max_payout": the
## Head Office's 15-minute job, stage 6): what a profile accepts from a host.
const MAX_ANY_PAYOUT := 50000
const ROUND_TO := 10

const XP_PER_CASH := 0.1
const XP_FINISHED := 100
const XP_WIN := 150
const RANK_BASE := 500.0
const RANK_EXP := 1.6
const MAX_RANK := 50


## One player's payout. ctx (host-side facts about the finished heist):
##   state: int (heist State), cash: int (secured), saboteur: int (-1 none),
##   winner: String, escaped_ids: Array, crew_ids: Array (non-saboteur players
##   still in the game), objective_id: String, objective_done: bool,
##   job_exists: bool, job_done: bool, job_name: String (the job, #227)
##   haul_ok: bool (default true): the job or the score line made. A getaway
##   short of it pays SHORT_SHARE of your cut and isn't a win (saboteur win plan).
##   alarm_rang: bool (default true): false = a quiet job (QUIET_BONUS).
##   heist_seconds: float (default FULL_PAY_TIME): how long the heist ran.
##   route_bonus: int ($, default 0): the Grand Bank route followed by the book ("Stuck to the plan").
##   job_bonus, full_pay_time, max_payout: a level's own (Level.pacing(): the Grand Bank), else JOB_BONUS,
##   FULL_PAY_TIME and MAX_PAYOUT (never over MAX_ANY_PAYOUT).
## Returns {lines: [[label, amount], ...], total: int, xp: int, won: bool}.
static func payout(peer: int, ctx: Dictionary) -> Dictionary:
	var lines: Array = []
	var won := false
	var saboteur: int = ctx.get("saboteur", -1)
	var scale := time_scale(float(ctx.get("heist_seconds", FULL_PAY_TIME)), float(ctx.get("full_pay_time", FULL_PAY_TIME)))
	if peer == saboteur:
		won = ctx.get("winner", "") == "saboteur"
		lines.append(["Saboteur " + ("win" if won else "loss"), _pro_rata(SABOTEUR_WIN if won else SABOTEUR_LOSS, scale)])
	else:
		var escaped: bool = peer in ctx.get("escaped_ids", [])
		var crew: Array = ctx.get("crew_ids", [])
		if ctx.get("state", -1) == STATE_ESCAPED and not crew.is_empty():
			var share := float(ctx.get("cash", 0)) / crew.size()
			if not escaped:
				share *= LEFT_BEHIND_SHARE
			var job_missed: bool = ctx.get("job_exists", false) and not ctx.get("job_done", false)
			if job_missed:
				share *= JOB_MISSED_SHARE  # the job wasn't done (#227)
			var short: bool = not ctx.get("haul_ok", true)
			if short:
				share *= SHORT_SHARE  # out, but short of the score line: a loss
			share *= float(ctx.get("payout_mult", 1.0))
			var take := int(share) / ROUND_TO * ROUND_TO
			if take > 0:
				var label := I18n.pack("Your cut of the take") if escaped else I18n.pack("Your cut (left behind: half)")
				if job_missed:
					label = I18n.pack("Your cut (the job wasn't done: half)")
				if short:  # the quarter only when that's what it is (escaped, no job)
					label = I18n.pack("Your cut (short of the score: a quarter)") if escaped and job_missed \
						else I18n.pack("Your cut (short of the score)")
				lines.append([label, take])
				# Quiet: a win with no alarm ever, and your face not on the tapes.
				if escaped and not short and not ctx.get("alarm_rang", true) and not ctx.get("taped", false):
					lines.append([I18n.pack("Quiet job: nobody heard a thing"), int(take * QUIET_BONUS) / ROUND_TO * ROUND_TO])
				var hired := float(ctx.get("hired_share", 0.0))
				if hired > 0.0:
					lines.append([I18n.pack("Hired help"), -(int(take * hired) / ROUND_TO * ROUND_TO)])
				if ctx.get("taped", false):
					lines.append([I18n.pack("Your face is on the security tapes"), -(int(take * TAPE_SHARE) / ROUND_TO * ROUND_TO)])
		won = ctx.get("state", -1) == STATE_ESCAPED and escaped and ctx.get("haul_ok", true)
		if won and ctx.get("job_exists", false) and ctx.get("job_done", false):
			lines.append([I18n.pack("The job: %s", [str(ctx.get("job_name", ""))]), _pro_rata(float(ctx.get("job_bonus", JOB_BONUS)) * float(ctx.get("payout_mult", 1.0)), scale)])
		if won and int(ctx.get("route_bonus", 0)) > 0:  # the Grand Bank's chosen route, every step by the book (#467)
			lines.append([I18n.pack("Stuck to the plan"), _pro_rata(float(ctx.route_bonus), scale)])
		var obj: String = ctx.get("objective_id", "")
		if obj != "" and ctx.get("objective_done", false):
			lines.append(["Objective: " + Objectives.get_def(obj).get("text", obj), _pro_rata(Objectives.get_def(obj).get("payout", 0), scale)])
	# Everyone is paid for turning up; after a bust it's a consolation, not a "job done".
	# "Heist finished", not "Job done": the job (#227) is something else now.
	var turn_up := I18n.pack("Heist finished") if ctx.get("state", -1) == STATE_ESCAPED else I18n.pack("Consolation")
	if scale < 1.0:  # says why the flat lines are smaller
		turn_up = I18n.pack("Heist finished (over in %s s)", [int(ctx.get("heist_seconds", 0.0))]) \
			if ctx.get("state", -1) == STATE_ESCAPED else I18n.pack("Consolation (over in %s s)", [int(ctx.get("heist_seconds", 0.0))])
	lines.append([turn_up, _pro_rata(JOB_DONE * float(ctx.get("payout_mult", 1.0)), scale)])
	var sab_win: int = int(lines[0][1]) if peer == saboteur and won and not lines.is_empty() else 0
	var lu := Lineup.payout_lines(peer, ctx, sab_win)  # the vote before the reveal (#376)
	lines.append_array(lu.lines)
	var total := 0
	for l in lines:
		total += int(l[1])
	var cap := mini(int(ctx.get("max_payout", MAX_PAYOUT)), MAX_ANY_PAYOUT)
	if total > cap:
		lines.append([I18n.pack("Payout cap"), cap - total])
		total = cap
	return {"lines": lines, "total": total, "xp": xp_for(total, won, scale) + int(lu.xp), "won": won,
		"role": "saboteur" if peer == saboteur else "crew",
		"objective_done": peer != saboteur and ctx.get("objective_id", "") != "" and ctx.get("objective_done", false)}


## `scale`: the share of the finishing and win XP earned (time_scale()).
static func xp_for(payout_total: int, won: bool, scale := 1.0) -> int:
	return int(payout_total * XP_PER_CASH) + int((XP_FINISHED + (XP_WIN if won else 0)) * scale)


## `amount` x `scale`, rounded down to ROUND_TO (a scale of 1 leaves it as is).
static func _pro_rata(amount: float, scale: float) -> int:
	if scale >= 1.0:
		return int(amount)
	return int(amount * scale) / ROUND_TO * ROUND_TO


## The share of the flat rewards a heist of `seconds` earns: all of it from
## FULL_PAY_TIME up, pro rata below.
## `full`: the length paid in full (a level may set its own: Level.pacing()).
static func time_scale(seconds: float, full := FULL_PAY_TIME) -> float:
	return clampf(seconds / maxf(full, 1.0), 0.0, 1.0)


## Lifetime XP needed for rank `r` (rank 1 = 0).
static func xp_for_rank(r: int) -> int:
	if r <= 1:
		return 0
	return int(round(RANK_BASE * pow(r, RANK_EXP) / 50.0)) * 50


static func rank_for(xp: int) -> int:
	var r := 1
	while r < MAX_RANK and xp >= xp_for_rank(r + 1):
		r += 1
	return r


## Progress (0..1) from the current rank to the next, for the rank bar.
static func rank_progress(xp: int) -> float:
	var r := rank_for(xp)
	if r >= MAX_RANK:
		return 1.0
	var lo := xp_for_rank(r)
	var hi := xp_for_rank(r + 1)
	return clampf(float(xp - lo) / float(hi - lo), 0.0, 1.0)
