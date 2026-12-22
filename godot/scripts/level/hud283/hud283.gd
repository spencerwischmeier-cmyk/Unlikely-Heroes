extends Node
## hud283: what's on screen during a fight. hud93 already queues tips out of fights, collapses the objective and
## orders the end-of-fight beats; the logger (hud283_log.gd) found what still collides on screen:
##   1. Dodger's ping meter (drawn at a fixed spot under the vitals) sits on the objective card whenever the card is
##      open (a new objective): the meter now gives way while the card is open and comes back as it shrinks to a chip.
##   2. the hull ring's lower tips (drawn to ~114 px) dip into the objective chip (from ~108 px): the objective hangs 7 px
##      lower (chip still clears the ping meter at 140 px). hud93 re-lays the panels every 0.5 s, so this runs after it.
##   3. after a boss the fight-clear stamp slams down on top of the boss bar's SCRAPPED stamp (same spot, same
##      moment): the clear stamp now waits for SCRAPPED to finish (hidden and held at its start, at most 3 s); and a
##      stamp still up when a boss bar arrives (the next fight is the boss) is dropped instead of covering the bar.
##   4. a new objective arriving with the area report opened its full card over the report: the objective now
##      waits until the report closes, then opens as usual.
##   5. low hull: the REPAIR! badge under the hull ring lands on the objective chip: the objective fades out while it
##      shows and returns once the hull is out of the red.
## No new HUD elements; boss bar unchanged; no enemy health bars. `--no-hud283` turns it all off.
static var ON := not OS.get_cmdline_user_args().has("--no-hud283")
const OBJ_DROP := 7.0
static var D317_ON: bool = not OS.get_cmdline_user_args().has("--no-display317")
var _base_top := -1.0
var _fr: Node = null
var _dp: Node = null
var _hold := 0.0
var _obj_wait := false
var counts := {pip = 0, stamp = 0, obj = 0, low = 0, stale = 0}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100          # after hud93 (layout, objective collapse) and dodger_ping (meter fade)

func _process(dt: float) -> void:
	var h = Game.hud
	if h == null or h.get("h93") == null: return
	if Game.main and (_fr == null or _dp == null):
		for n in Game.main.get_children():
			if not n.get_script(): continue
			var p := String(n.get_script().resource_path)
			if p.ends_with("fight_reward.gd"): _fr = n
			elif p.ends_with("dodger_ping.gd"): _dp = n
	# 2. objective clear of the hull ring
	var S: float = h.h93.S
	var want: float = 8.0 + 128.0 * S - 14.0 * S + OBJ_DROP * preload("res://scripts/level/a11y497/a11y497.gd").v(1.0, 1.4)
	if absf(h.objective.offset_top - want) > 0.01:
		var hgt: float = h.objective.offset_bottom - h.objective.offset_top
		# display317: hud93's layout pass (every 0.5 s) moves only the top edge back, so measuring the height each time
		# grew the box by OBJ_DROP per pass, without end (it drew the same; its rect was thousands of px tall after an hour).
		# The height as first seen is kept. `--no-display317` = as before.
		if D317_ON:
			if not h.objective.has_meta("d317_h"): h.objective.set_meta("d317_h", hgt)
			hgt = float(h.objective.get_meta("d317_h"))
		h.objective.offset_top = want; h.objective.offset_bottom = want + hgt
	# 4. a new objective waits for the area report
	if h.res_t > 0.0 and h.obj_t < 0.35 and h.obj_text != "":
		if not _obj_wait: counts.obj += 1
		_obj_wait = true
	if _obj_wait:
		if h.res_t > 0.0: h.obj_t = 0.0; h.objective.queue_redraw()
		else: _obj_wait = false
	# 1. the ping meter gives way to the open objective card
	if _dp and is_instance_valid(_dp) and h.obj_text != "":
		# the meter waits until the card has fully folded into the chip (no crossfade on top of it)
		var card_up: bool = float(h.obj_k) < 0.99 and h.obj_t > 0.0
		var cap := 0.0 if card_up else 1.0
		if float(_dp.pip_a) > cap + 0.01:
			if float(_dp.pip_a) > 0.5 and cap < 0.5: counts.pip += 1
			_dp.pip_a = cap
			if _dp.get("ui"): preload("res://scripts/level/hudrest510/hudrest510.gd").ping(_dp)      # (redraws it: hudrest510)
	# 5. low hull: the REPAIR! badge under the hull ring lands on the objective chip, so the objective fades out
	#    while it shows (the player has one thing to do then) and comes back when the hull is out of the red
	var low: bool = int(h.hull) <= 2
	var oa: float = move_toward(h.objective.modulate.a, 0.0 if low else 1.0, dt * 4.0)
	if low and h.objective.modulate.a > 0.99: counts.low += 1
	if not is_equal_approx(oa, h.objective.modulate.a): h.objective.modulate.a = oa
	# 3. the clear stamp waits for the boss's SCRAPPED stamp
	if _fr and is_instance_valid(_fr) and _fr.stamp_t > 0.0 and not _fr.stamp.is_empty():
		if h.boss_name != "" and h.boss_a > 0.05:
			# a boss bar is coming up: the last fight's clear stamp is stale, drop it rather than slam it on the bar
			_fr.stamp_t = 0.0; counts.stale += 1
		elif h.boss_dead_t > 0.0 and _hold < 3.0:
			if _hold == 0.0: counts.stamp += 1
			_hold += dt
			_fr.stamp_t = _fr.stamp_len
			_fr.card.visible = false
		elif not _fr.card.visible:
			_fr.card.visible = true
	else:
		_hold = 0.0
		if _fr and is_instance_valid(_fr) and not _fr.card.visible: _fr.card.visible = true
