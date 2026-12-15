extends RefCounted
## wrench455 (H255): wrench swings connect and read. `--no-wrench455` = off (melee330 as it was).
## Damage, reach, cool-downs, lock-on reach, combo, parts and which targets a swing hits are unchanged; only WHEN a hit lands
## inside the swing's existing window, WHERE its sparks start and what a swing into scenery does.
##   POINT-BLANK  melee330 hits a bot whose surface is within 0.6 m of Vesk on the first frame of the sweep window, while the
##                wrench is still wound back (0.6-1.9 m from the bot in wrench455_probe). Now that hit waits for the wrench:
##                it lands on the frame the tip passes closest to the bot (or touches it), and always by the window's end or
##                the moment the swing is cut short (dash cancel, slam), so every swing that hit before still hits.
##   SPARKS       the hit sparks start on the bot's surface where the wrench meets it, not at its centre.
##   KNOCK        impactfx336's wrench-on-scenery knock (wood/stone/metal answer) only ran from the old single contact
##                frame, which melee330 replaced, so a swing into a wall or a wall in front of a bot said nothing. It now
##                plays once in the middle of a swing that has hit nothing yet.
static var ON := not OS.get_cmdline_user_args().has("--no-wrench455")
static var _best := {}     # target -> closest gap so far (m)
static var knocked := false

static func begin() -> void:
	_best.clear(); knocked = false

## melee330.step: a point-blank target the tip has not reached yet. True = hit it on this frame.
static func pending(t: Node, gap: float, at_end: bool) -> bool:
	if at_end: return true
	var b: float = _best.get(t, INF)
	if gap > b + 0.02: return true          # the tip passed its closest point last frame
	_best[t] = minf(b, gap)
	return false

## melee330.step, when the sweep stops before its window ends: the hits still owed land now
static func flush(p: Node3D, cb: Node, hit_list: Array, combo: int) -> void:
	var owed: Array = []
	for t in _best.keys():
		if is_instance_valid(t) and not t.dead and not hit_list.has(t): owed.append(t)
	_best.clear()
	if owed.is_empty(): return
	hit_list.append_array(owed)
	cb.melee(p.global_position, Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)), combo, owed)

## melee330.step, mid-window with nothing hit: the wrench knocks on whatever scenery is in front of it
static func knock(p: Node3D, combo: int) -> void:
	if knocked: return
	knocked = true
	preload("res://scripts/level/impactfx336/impactfx336.gd").wrench(p.global_position, Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)), combo >= 3)

## combat.melee: where a hit's sparks start (the bot's surface toward the wrench tip)
static func spark_at(t: Node, c: Vector3) -> Vector3:
	var p = Game.player
	if p == null: return c
	var tp: Vector3 = preload("res://scripts/level/melee330/melee330.gd").tip(p)
	var d := tp - c
	var l := d.length()
	if l < 0.05: return c
	var r: float = preload("res://scripts/level/melee330/melee330.gd").rad(t)
	return c + d / l * minf(r * 0.85, l)
