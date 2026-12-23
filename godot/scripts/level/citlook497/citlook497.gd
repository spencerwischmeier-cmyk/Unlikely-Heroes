extends Node
## citlook497: in free roam after the boss, two people who look exactly alike don't stay side by side. citlook495 gives each
## person the look nobody near them has, but only once, when they are made. After the Crane Bot everyone walks where they
## like (and the evacuees come back somewhere else), so doubles drift together. Four times a second this notes who is on
## screen, and one person who has been out of view for AWAY s (or is off the map between two walks) and has a double within
## NEAR_M gets the outfit and hat least worn around them. Nobody changes while Vesk can see them or just looked away.
## Only crowd people change; the ones at fixed spots are counted, so nobody becomes the double of a stall keeper. Uses the
## outfits and meshes citlook495 made while loading: nothing is built or loaded here. Doesn't touch the shared RNG.
## PC only, like citlook495. `--no-citlook497`; `--citlook497-log` prints each change.
const CL495 := preload("res://scripts/level/citlook495/citlook495.gd")
const ROAM := preload("res://scripts/level/roam245/roam245.gd")
static func on() -> bool: return CL495.ON and not OS.get_cmdline_user_args().has("--no-citlook497")
const AWAY := 12.0
const NEAR_M := 14.0
const SEEN_M := 70.0       # further off than this an outfit can't be made out
const EVERY := 0.25

var crowd: Node
var t := 0.0
var now := 0.0
var changed := 0
var _seen := {}            # holder instance id -> when it was last on screen
var _i := 0
var _said := -1
var _log := OS.get_cmdline_user_args().has("--citlook497-log")

const O1020 := preload("res://scripts/level/o1020/o1020.gd")
var _step := 0                 # o1020: 0 waiting, 1 noting who is where and in view, 2 looking for doubles
var _ids: Array = []
var _all: Array = []
var _at := 0
## o1020: one round, a share of the people a frame (a round takes EVERY s, as the wait between two looks did)
func _slice(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or get_tree().paused: return
	var share := clampf(dt / EVERY, 0.02, 1.0)
	if _step == 1:
		var cp := cam.global_position
		for k in ceili(_ids.size() * share):
			if _at >= _ids.size(): break
			var id: int = _ids[_at]; _at += 1
			var h := instance_from_id(id) as Node3D if is_instance_id_valid(id) else null
			if h == null or h.is_queued_for_deletion() or not h.is_inside_tree(): CL495.all.erase(id); continue
			var m: Array = h.get_meta("citlook495"); var p := h.global_position; var seen := h.is_visible_in_tree()
			_all.append([id, p, m[0], int(m[1]) * 4 + int(m[2]), seen])
			if seen and p.distance_to(cp) < SEEN_M and cam.is_position_in_frustum(p + Vector3(0, 1.0, 0)): _seen[id] = now
		if _at >= _ids.size(): _step = 2; _at = 0
		return
	var n: int = crowd.people.size()
	for k in ceili(n * share):
		if _at >= n: break
		_at += 1; _i = (_i + 1) % n
		var p: Dictionary = crowd.people[_i]; var h: Node3D = p.node
		if not is_instance_valid(h) or not h.has_meta("citlook495"): continue
		if h.visible and now - float(_seen.get(h.get_instance_id(), now - AWAY)) < AWAY: continue
		if h.visible and h.global_position.distance_to(cam.global_position) < SEEN_M and cam.is_position_in_frustum(h.global_position + Vector3(0, 1.0, 0)): continue      # (stepped into view since it was noted)
		if _twin(h, _all) and _change(p, h, _all): _at = n; break
	if _at >= n: _step = 0; _all = []

func _process(dt: float) -> void:
	now += dt; t -= dt
	if _step > 0:
		if crowd == null or not is_instance_valid(crowd): _step = 0; return
		_slice(dt); return
	if t > 0.0 and not (O1020.ON and _ids.size() > 0 and t < EVERY): return
	t = EVERY
	if not ROAM.level_done(): t = 2.0; return
	if crowd == null or not is_instance_valid(crowd):
		crowd = get_parent().get_node_or_null("Panic/Crowd")
		return
	if crowd.get("ready_") != true: return
	var cam := get_viewport().get_camera_3d()
	if cam == null or get_tree().paused: return
	if O1020.ON and not _log: _ids = CL495.all.duplicate(); _all = []; _at = 0; _step = 1; return
	var all := _everyone()
	var cp := cam.global_position
	for w in all:
		if w[4] and (w[1] as Vector3).distance_to(cp) < SEEN_M and cam.is_position_in_frustum(w[1] + Vector3(0, 1.0, 0)): _seen[w[0]] = now
	if _log and int(now) % 10 == 0 and int(now) != _said:
		_said = int(now)
		print("[citlook497] t %d: %d dressed, %d seen lately, %d with a double within %d m" % [_said, all.size(), _seen.values().filter(func(v): return now - float(v) < AWAY).size(), all.filter(func(w): return _twin(instance_from_id(w[0]), all)).size(), int(NEAR_M)])
	# one person at a time, taking turns
	var n: int = crowd.people.size()
	for k in n:
		_i = (_i + 1) % n
		var p: Dictionary = crowd.people[_i]
		var h: Node3D = p.node
		if not h.has_meta("citlook495"): continue
		if h.visible and now - float(_seen.get(h.get_instance_id(), now - AWAY)) < AWAY: continue
		if _twin(h, all) and _change(p, h, all): return

## [holder id, where, kind, look, shown] of everyone dressed by citlook495
func _everyone() -> Array:
	var out: Array = []; var keep: Array = []
	for id in CL495.all:
		var h := instance_from_id(id) as Node3D if is_instance_id_valid(id) else null
		if h == null or h.is_queued_for_deletion() or not h.is_inside_tree(): continue
		keep.append(id)
		var m: Array = h.get_meta("citlook495")
		out.append([id, h.global_position, m[0], int(m[1]) * 4 + int(m[2]), h.is_visible_in_tree()])
	CL495.all = keep
	return out

func _twin(h: Node3D, all: Array) -> bool:
	var m: Array = h.get_meta("citlook495"); var look := int(m[1]) * 4 + int(m[2]); var id := h.get_instance_id()
	for w in all:
		if w[3] == look and w[2] == m[0] and w[0] != id and (w[1] as Vector3).distance_to(h.global_position) < NEAR_M: return true
	return false

## the look least worn around them (the same outfit with another hat counts for a third)
func _change(p: Dictionary, h: Node3D, all: Array) -> bool:
	var m: Array = h.get_meta("citlook495"); var id := h.get_instance_id()
	var best := -1; var low := INF
	var near: Array = all.filter(func(w): return w[2] == m[0] and w[0] != id)
	var turn := posmod(hash("%d:%d" % [_i, changed]), 18)
	for k in 18:
		var c := (k + turn) % 18
		var o := c / 3; var a := c % 3
		var s := 0.0
		for w in near:
			if int(w[3]) / 4 != o: continue
			s += (1.0 if int(w[3]) % 4 == a else 0.33) / (1.0 + (w[1] as Vector3).distance_to(h.global_position) / 15.0)
		if s < low - 0.0001: low = s; best = c
	if best / 3 == int(m[1]) and best % 3 == int(m[2]): return false
	CL495.relook(h, m[0], best / 3, best % 3)
	changed += 1
	if _log: print("[citlook497] %d: %s at %s, outfit %d wear %d -> %d, %d" % [changed, m[0], h.global_position.snapped(Vector3.ONE), m[1], m[2], best / 3, best % 3])
	return true
