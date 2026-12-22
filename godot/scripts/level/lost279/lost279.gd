extends RefCounted
## lost279 (`--no-lost279` restores the old behaviour): getting a lost player back on track with the help that is already
## there (the HUD objective marker, Dodger's glance and point, the LOST? card that offers Dodger Ping). What the probe
## (lost279_probe.gd: wrong-way, backtrack and circling walkers, a finds explorer, every story area) found, and the fixes:
##  - TIMING   a player running the wrong way got nothing for 25 s (the HUD marker waits for 25 s without getting closer).
##             Now a clear wrong way (20 m further than his best, and 10 s without getting closer) brings the marker up then.
##  - ESCALATION a player on the move never saw Dodger help: his glance only comes when Vesk stands still. When the marker
##             comes up because he is lost (not because he stood still), Dodger does his existing "point" beat at the
##             goal, once (not with a find within 40 m: there the quiet marker alone). The LOST? card (Ping) came 45 s
##             in, on its own clock; now it also comes 15 s after that marker if he is still no closer (Ping charged, as
##             before).
##  - FINDS    the LOST? card went almost only to players poking about after washers and pages (9 of the 10 cards in the
##             before runs), and standing at a find brought Dodger's glance (3.5 s) and the HUD marker (7 s), and his idle
##             "go on" point. Now the LOST? card waits while a find is within 40 m; standing by a find not yet picked up
##             (15 m) or just after a pickup (8 s) holds the idle clock (at most 20 s a find); Dodger's idle point waits
##             while he is near one or running straight at one (40 m, within 20 deg), and his lost point gives way to the
##             quiet marker with a find within 40 m. The stall clock is not held, so a lost player near finds still gets
##             the marker on time.
## Checked and left alone: every help aims at wayfinding's target, worked out from where Vesk stands now (nearest switch,
## way-ins skipped once he is past them), so it points the right way from there; a player within 9 m of a beacon (a switch
## he circles past, the pylon lift he does not step on) counts as there, and the beacon stands beside him.

static var off: bool = OS.get_cmdline_user_args().has("--no-lost279")
const Teach := preload("res://scripts/systems/teach.gd")
const AWAY_D := 20.0
const AWAY_T := 10.0
const LOST_AFTER := 15.0
const FIND_R := 15.0
const FIND_AFTER := 8.0
const HEAD_R := 40.0
const HEAD_DEG := 20.0
const FIND_MAX := 20.0
static var _hooked := false
static var _found_at := -100.0
static var _near_t := 0.0
static var _far_t := 0.0
static var _scan_at := -100.0
static var _near := false
static var _latch_at := -100.0
static var _frame := -1
static var _last := 0.0

static func now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)

## Vesk is busy with a find: near one not picked up yet, or just picked one up (held at most FIND_MAX s at a stretch)
static func finding(p: Vector3) -> bool:
	if off: return false
	if not _hooked:
		_hooked = true
		Game.collectible_found.connect(func(_k, _id): _found_at = now(); _near_t = 0.0)     # each find: a fresh FIND_MAX
	var tn := now()
	var fr := Engine.get_process_frames()
	if fr != _frame:     # once a frame (wayfinding, the Ping and Dodger all ask), on the game clock
		_frame = fr
		var dt := clampf(tn - _last, 0.0, 0.1)
		_last = tn
		if tn - _scan_at > 0.25 or tn < _scan_at:
			_scan_at = tn; _near = false
			var col: Node = Game.main.get_node_or_null("Collectibles") if Game.main else null
			var v: Vector3 = Game.player.get("velocity") if Game.player and Game.player.get("velocity") is Vector3 else Vector3.ZERO
			var hv := Vector2(v.x, v.z)
			if col and col.get("items") is Array:
				for it in col.items:
					if not (it is Dictionary) or not is_instance_valid(it.get("node")) or Game.is_collected(it.kind, it.id): continue
					var fp: Vector3 = (it.node as Node3D).global_position
					var dd := fp.distance_to(p)
					# by one, or running straight at one he can see coming (within HEAD_R, inside HEAD_DEG of his heading)
					if dd < FIND_R or (dd < HEAD_R and hv.length() > 2.0 and rad_to_deg(absf(hv.angle_to(Vector2(fp.x - p.x, fp.z - p.z)))) < HEAD_DEG):
						_near = true; break
		if _near or tn - _found_at < FIND_AFTER: _near_t += dt; _far_t = 0.0
		else:
			_far_t += dt
			if _far_t > 5.0: _near_t = 0.0
	return (_near or tn - _found_at < FIND_AFTER) and _near_t < FIND_MAX

## wayfinding.gd _idle: the stall clock (held at finds), the HUD marker latch (with the wrong-way rule), Dodger's point.
## Returns false with the fix off (the old code runs).
static func idle(wf: Node, dt: float, p: Vector3, wp: Vector3, d: float) -> bool:
	if off: return false
	var fnd := finding(p)
	if fnd: wf.idle_t = 0.0
	if d < wf.best_d - 4.0 or d < wf.NEAR: wf.best_d = d; wf.stall_t = 0.0
	else: wf.stall_t += dt
	var away: bool = wf.stall_t > AWAY_T and d > wf.best_d + AWAY_D
	if not wf.hud_latch and (wf.idle_t > wf.IDLE_HUD or wf.stall_t > wf.STALL_HUD or away):
		wf.hud_latch = true; wf.latch_d = d; _latch_at = now()
		# lost on the move: Dodger points the way (standing still, he glances already). Not with a find in reach (40 m): someone
		# poking about after one gets the quiet marker only
		if wf.idle_t <= wf.IDLE_HUD and not _find_within(p, HEAD_R): _point(wp)
	elif wf.hud_latch and (d < wf.latch_d - 15.0 or d < wf.NEAR):
		wf.hud_latch = false; wf.stall_t = 0.0; wf.best_d = d; _latch_at = -100.0
	return true

static func _find_within(p: Vector3, r: float) -> bool:
	var col: Node = Game.main.get_node_or_null("Collectibles") if Game.main else null
	if col == null or not (col.get("items") is Array): return false
	for it in col.items:
		if it is Dictionary and is_instance_valid(it.get("node")) and not Game.is_collected(it.kind, it.id) and (it.node as Node3D).global_position.distance_to(p) < r: return true
	return false

static func _point(wp: Vector3) -> void:
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var life = dg.get("life") if dg else null
	if life == null or not life.has_method("react"): return
	life.poi = wp; life.poi_on = true
	life.set("_pt_cd", 14.0)
	life.react("point")

## dodger_ping.gd _track_stall: the same per-target stall clock, held at finds; the LOST? card also LOST_AFTER s after the
## HUD marker came up for being lost. Returns false with the fix off.
static func ping_stall(pg: Node, dt: float, p: Vector3, w) -> bool:
	if off: return false
	var idx: int = Game.story.index if Game.story and "index" in Game.story else -1
	if w == null:
		pg.stall_t = 0.0; pg.best_d = INF; pg.nudged = false; return true
	var dist := p.distance_to(w)
	if idx != pg.obj_idx or dist < 9.0:
		pg.obj_idx = idx; pg.best_d = dist; pg.stall_t = 0.0; pg.nudged = false; return true
	if dist < pg.best_d - 4.0:
		pg.best_d = dist; pg.stall_t = 0.0; pg.nudged = false
	else: pg.stall_t += dt
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	var after_marker: bool = wf != null and wf.get("hud_latch") == true and _latch_at > 0.0 and now() - _latch_at > LOST_AFTER and pg.stall_t > LOST_AFTER
	if (pg.stall_t > pg.STALL_T or after_marker) and pg.charge >= pg.MAX and not pg.nudged and not _find_within(p, HEAD_R):     # (not for someone poking about after a find)
		pg.nudged = true; load("res://scripts/level/way495/way495.gd").card()
		if Game.hud and Game.hud.has_method("toast"):
			Teach.request("lost", func(): Game.hud.toast("LOST?", preload("res://scripts/level/pad498/pad498.gd").words("%s: Dodger Ping shows the way." % pg.key_name(), [pg.key_name]), pg.PING_COL, 4.0, "dodger"), { prio = 2, ttl = 15.0, dur = 4.5, persist = false })
	return true
