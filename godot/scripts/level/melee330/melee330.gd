extends RefCounted
## melee330: wrench hit honesty (2026-12-12). Off with `--no-melee330`. Damage, swing speed, reach numbers and wrench
## parts are unchanged; this only decides WHICH targets a swing that lands really hits, and who the lunge turns to.
## Measured with melee330_log.gd / melee330_bot.gd (see /mnt/project-files/manager/melee330/report.md).
## Hooks: combat.gd melee() (begin / ok / landed), combat24.gd melee_pick() (pick).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-melee330")
const W455 := preload("res://scripts/level/wrench455/wrench455.gd")   # wrench455 (`--no-wrench455`)
static var logger: Object = null

## Body radius (m) of a target, by kind: how far its surface sits from the centre combat.melee measures to.
const RAD := { roller = 0.75, plated = 0.8, hornet = 0.55, welder = 0.7, patch = 0.6, hoarder = 0.95, riveter = 0.75, crew = 0.75, chief = 1.1, crate = 0.6, switch = 0.5, crew_barricade = 0.8 }
## A swing hits what the wrench actually passes: every physics frame of the swing's sweep the wrench tip (right hand + 0.55 m
## along the forearm) moves from its last place to its new one, and a target whose centre that segment passes within
## (body radius + SLACK) is hit, once per swing, the frame it is touched. Never farther than the old reach (2.6 m, 3.2 m
## for the finisher, plus wrench parts) from Vesk, so nothing newly hits from afar; a target right against him (surface
## within 0.6 m) is always hit in the sweep. A wall between them (layer 1, see clear()) stops it.
const SLACK := 0.45
## Sweep window (s after the press): the first slash is a wind-up to the side until ~0.09, the second a quick backhand,
## the finisher a full spin. (Measured in the tip logger: the old single hit at 0.09 / 0.12 s landed 60-75 ms before the
## wrench was out in front.) `delay` is when the first hit may land, for the swing-cancel rule.
const WIN := { 1: [0.10, 0.22], 2: [0.06, 0.20], 3: [0.10, 0.32] }
static var active := false
static var t_sw := 0.0
static var combo := 0
static var hit_list: Array = []
static var prev_tip := Vector3.INF
static var _hand := -1
static var _fore := -1
static var _skel: Skeleton3D = null
static var wk_reach := 0.0
static var ringed := false
static var swept := 0          # targets hit by the sweep (counters for the logger)

static func delay(c: int, fin: bool) -> float:
	if not ON: return 0.12 if fin else 0.09
	return float(WIN[3 if fin else c][0])

static func rad(t: Node) -> float:
	if t.is_in_group("switches"): return RAD.switch
	if t.is_in_group("crate"): return 0.9 if t.get("big") == true else RAD.crate
	if t.is_in_group("boss"): return 1.6
	var k := ""
	if t.has_method("kind"): k = String(t.kind())
	if t.get("plated") == true: k = "plated"
	if k == "crew_roller": k = "riveter"
	return float(RAD.get(k, 0.8))

## the wrench tip: right hand plus 0.55 m along the forearm
static func tip(p: Node3D) -> Vector3:
	var sk: Skeleton3D = p.get("skel")
	if sk == null: return p.global_position + Vector3(0, 1.2, 0)
	if sk != _skel:
		_skel = sk; _hand = -1; _fore = -1
		for n in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]:
			_hand = sk.find_bone(n)
			if _hand >= 0: break
		for n in ["mixamorig_RightForeArm", "mixamorig:RightForeArm", "RightForeArm"]:
			_fore = sk.find_bone(n)
			if _fore >= 0: break
	if _hand < 0: return p.global_position + Vector3(0, 1.2, 0)
	var xf := sk.global_transform
	var h: Vector3 = xf * sk.get_bone_global_pose(_hand).origin
	if _fore < 0: return h
	var f: Vector3 = xf * sk.get_bone_global_pose(_fore).origin
	return h + (h - f).normalized() * 0.55

## true when nothing solid stands between Vesk and `c` (two rays: chest to the target's top, hip to its centre; either clear
## is enough, so a low rail does not block a swing and a wall does). World geometry only (layer 1); a blocker within 0.7 m of
## the target (the thing it stands on, its own collider) does not count.
static func clear(p: Node3D, t: Node3D, c: Vector3) -> bool:
	var sp: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var o := p.global_position
	for pair in [[Vector3(0, 1.3, 0), Vector3(0, 0.3, 0)], [Vector3(0, 0.6, 0), Vector3.ZERO]]:
		var q := PhysicsRayQueryParameters3D.create(o + pair[0], c + pair[1])
		q.collision_mask = 1; q.exclude = [p.get_rid()]
		var h := sp.intersect_ray(q)
		if h.is_empty(): return true
		var col = h.collider
		if col == t or (col is Node and (t.is_ancestor_of(col) or col.is_ancestor_of(t))) or (h.position as Vector3).distance_to(c) < 0.7: return true
	return false

## player.gd, when a regular swing starts
static func begin(c: int, fin: bool, reach: float) -> void:
	if not ON: return
	wk_reach = reach; ringed = false
	active = true; t_sw = 0.0; combo = 3 if fin else c
	hit_list.clear(); prev_tip = Vector3.INF
	if W455.ON: W455.begin()

static func _seg_dist(c: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.000001: return c.distance_to(a)
	return c.distance_to(a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0))

## player.gd, every physics frame (after the swing started): sweeps the wrench through the targets
static func step(p: Node3D, cb: Node, dt: float) -> void:
	if not active: return
	if p.melee_t <= 0.04 or p.slam != 0:
		if W455.ON: W455.flush(p, cb, hit_list, combo)   # wrench455: point-blank hits still owed land now
		active = false; return
	t_sw += dt
	var tp := tip(p)
	var w: Array = WIN[combo]
	if t_sw >= float(w[0]) and t_sw <= float(w[1]) + dt:
		var fin := combo >= 3
		var a: Vector3 = prev_tip if prev_tip.is_finite() else tp
		var origin: Vector3 = p.global_position
		var reach := (3.2 if fin else 2.6) + wk_reach
		var found: Array = []
		for t in cb.get_tree().get_nodes_in_group("targets"):
			if t.dead or hit_list.has(t): continue
			var c: Vector3 = t.center()
			var d := c - origin
			if absf(d.y - 0.8) >= 1.8: continue
			d.y = 0
			var dist := d.length()
			if dist >= reach + 0.2: continue
			var r := rad(t)
			var sd := _seg_dist(c, a, tp)
			if sd > r + SLACK and dist - r > 0.6: continue
			if not clear(p, t, c): continue
			# wrench455: a point-blank bot the wrench has not reached waits for the tip's closest pass (by the window's end)
			if W455.ON and sd > r + SLACK and not W455.pending(t, sd - r, t_sw + dt > float(w[1])): continue
			found.append(t)
		if fin and not ringed:
			ringed = true; FX.ring(origin + Vector3(0, 0.1, 0), Color(1, 0.85, 0.45), 0.8)
		if W455.ON and hit_list.is_empty() and found.is_empty() and t_sw >= (float(w[0]) + float(w[1])) * 0.5: W455.knock(p, combo)   # wrench455
		if not found.is_empty():
			hit_list.append_array(found)
			swept += found.size()
			cb.melee(origin, Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)), combo, found)
	prev_tip = tp
	if t_sw > float(w[1]) + dt:
		if W455.ON: W455.flush(p, cb, hit_list, combo)   # wrench455: (a point-blank bot that slipped out of the loop this frame)
		active = false
