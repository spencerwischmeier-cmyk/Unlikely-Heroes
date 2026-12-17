extends Node
## env477 air (PC only; `--no-env477-air` = off): what moves.
##  - static emitters under the Env477_* hosts: E477_near_* run only while Vesk is within WAKE of them; E477_calm_* (the
##    signs of people back at work) only once the level is done (roam245.level_done(): the Crane Bot is down, live or from
##    the save) and Vesk is near.
##  - pennants (env451's kit, E451_flag pivots under the Env477_* hosts) flap and swing on the shared wind (wind225), only
##    while Vesk is within MOVE_R.
##  - calm free roam: once the level is done, a light veil of sunlit dust motes follows Vesk while he walks the hubs
##    (CALM_HUBS), the quiet after the fight.
## No lights, no shadows, cached materials, nothing additive.
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const K7 := preload("res://scripts/level/env477/env477_kit.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const WAKE := 60.0
const MOVE_R := 80.0
const CALM_HUBS := ["plaza", "plaza_park", "pier_a", "pier_d", "depot", "berth", "terrace", "bazaar", "tea_terrace", "junkyard", "gardens"]

var L
var _near: Array = []
var _calm: Array = []
var _flags: Array = []
var _rects: Array = []
var _veil: CPUParticles3D
var _calm_host: Node3D
var _scan := 0
var _t := 0.0
var _done := false
var _done_t := 0.0
var _log := OS.get_cmdline_user_args().has("--env477-log")

func _ready() -> void:
	process_priority = 215
	_veil = K7.motes("Calm_veil", Vector3.ZERO, Vector3(9, 2.0, 9), 9, 46)
	_veil.local_coords = false
	add_child(_veil)
	if L != null:
		for n in CALM_HUBS:
			if L.islands.has(n): _rects.append([L.islands[n], float(L.heights.get(n, 0.0))])
	_collect.call_deferred()

func _collect() -> void:
	_near.clear(); _calm.clear(); _flags.clear()
	var me := get_parent()
	if me == null or me.get_parent() == null: return
	for h in me.get_parent().get_children():
		if not String(h.name).begins_with("Env477_"): continue
		if String(h.name) == "Env477_calm": _calm_host = h
		for n in h.get_children():
			var nm := String(n.name)
			if n is CPUParticles3D and nm.begins_with("E477_near_"): _near.append(n)
			elif n is CPUParticles3D and nm.begins_with("E477_calm_"): _calm.append(n)
			elif nm.begins_with("E451_flag"): _flags.append(n)
	if _log: print("[env477] air: %d near, %d calm, %d flags" % [_near.size(), _calm.size(), _flags.size()])

func _on_hub(pos: Vector3) -> bool:
	for r in _rects:
		if (r[0] as Rect2).grow(1.0).has_point(Vector2(pos.x, pos.z)) and absf(pos.y - float(r[1])) < 3.0: return true
	return false

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	_done_t -= dt
	if _done_t <= 0.0:
		_done_t = 1.0
		var was := _done
		_done = R245.level_done()
		if _done and not was and _log: print("[env477] calm: the level is done, calm pieces wake")
		if _calm_host != null and is_instance_valid(_calm_host): _calm_host.visible = _done
	# the calm veil follows Vesk on the hubs once the level is done
	if _done and _on_hub(pos):
		_veil.global_position = pos + Vector3(0, 1.6, 0)
		if not _veil.emitting:
			preload("res://scripts/level/fx482/fx482.gd").warm_restart(_veil)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
			if _log: print("[env477] air on: calm veil at ", _veil.global_position.snapped(Vector3.ONE * 0.1))
	elif _veil.emitting:
		_veil.emitting = false
	# static emitters, one of each list checked per frame
	if not _near.is_empty():
		_scan = (_scan + 1) % maxi(_near.size(), 1)
		_wake(_near[_scan % _near.size()] as CPUParticles3D, pos, true)
	if not _calm.is_empty():
		_wake(_calm[_scan % _calm.size()] as CPUParticles3D, pos, _done)
	# pennants
	_t += dt
	if _flags.is_empty(): return
	var w: Vector2 = W225.dir()
	var yaw := atan2(-w.y, w.x)
	var peak: float = W225.STRENGTH * (0.7 + W225.GUSTY)
	var r2 := MOVE_R * MOVE_R
	for i in _flags.size():
		var f := _flags[i] as Node3D
		if not is_instance_valid(f) or f.global_position.distance_squared_to(pos) > r2: continue
		var k := clampf(W225.strength_at(f.global_position, _t) / peak, 0.0, 1.0)
		var flap := sin(_t * (6.0 + 4.0 * k) + i * 2.1) * (0.12 + 0.18 * k)
		f.rotation = Vector3(flap, yaw + sin(_t * 1.3 + i) * 0.15 * (1.2 - k), -lerpf(0.55, 0.05, k))

func _wake(s: CPUParticles3D, pos: Vector3, allowed: bool) -> void:
	if not is_instance_valid(s): return
	var near: bool = allowed and s.global_position.distance_to(pos) < WAKE
	if near and not s.emitting:
		preload("res://scripts/level/fx482/fx482.gd").warm_restart(s)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
		if _log: print("[env477] air on: ", s.name, " at ", s.global_position.snapped(Vector3.ONE * 0.1))
	elif not near and s.emitting:
		s.emitting = false
