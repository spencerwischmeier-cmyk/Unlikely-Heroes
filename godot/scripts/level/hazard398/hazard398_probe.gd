extends Node
## hazard398 dev tools.
## `--hazard398-probe` (with --no-title --no-bots --no-cutscenes --no-capture --save=<x>): every placed hazard that can hurt
## Vesk (volt barrels, hanging crates, the pylon junction and counterweight) set off with him standing at steps across its
## drawn danger ring (A: hurt yes/no per step and how long after the trigger), blasts checked for walls between the blast
## and the spots inside the hurt radius (B), and the fuse each trigger path gives (C: shot, a neighbour's blast, a bot
## bursting beside it, a junction shocked).
## `--hazard398-log`: every hit Vesk takes in real play with its source (hazard / set piece / fall / enemy), and for hazards
## the tell it had, whether its piece was on screen during the tell, a wall in between, and a cutscene running.
const H := preload("res://scripts/level/hazard398/hazard398.gd")
const Kinds := preload("res://scripts/level/hazards/kinds.gd")
const PK := preload("res://scripts/level/hazards/pylon_kinds.gd")
const STEPS := [0.0, 0.5, 0.7, 0.8, 0.85, 0.9, 0.95, 1.0, 1.05, 1.15]
var L: Node3D
var pl
var probe := false
var logging := false
var hurts := 0
var rows: Array = []
# logger
var _tells := {}            # hazard -> { t0, frames, seen }
var log_rows: Array = []
var _scene := false
var _src := {}
var _walled := {}           # hazard -> a standable spot inside its old hurt radius behind a wall

func _ready() -> void:
	L = get_parent()
	var a := OS.get_cmdline_user_args()
	probe = a.has("--hazard398-probe")
	logging = a.has("--hazard398-log")
	Game.player_hurt.connect(_on_hurt)
	Game.cutscene_started.connect(func(_i): _scene = true)
	Game.cutscene_finished.connect(func(_i): _scene = false)
	if logging: get_tree().root.tree_exiting.connect(_dump)
	if probe: _run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

static func kind_of(h: Node) -> String:
	if h is PK.CableJunction: return "junction"
	if h is PK.Counterweight: return "counterweight"
	if h is Kinds.VoltBarrel: return "barrel"
	if h is Kinds.HangingCargo: return "cargo"
	return ""

static func drawn(h: Node) -> float:
	match kind_of(h):
		"barrel": return Kinds.VoltBarrel.R
		"junction": return PK.CableJunction.R
		"cargo", "counterweight": return Kinds.HangingCargo.CRUSH
	return 0.0

func _zone_of(h: Node3D) -> String:
	var mg = h.get("mgr")
	return String(h.get("zone_id")) if mg != null else "?"

# ---------------------------------------------------------------- logger
func _physics_process(_dt: float) -> void:
	if not logging: return
	var cam := get_viewport().get_camera_3d()
	for h in get_tree().get_nodes_in_group("hazard"):
		if not h.has_meta("h398_t0"): continue
		var t0: int = h.get_meta("h398_t0")
		var e: Dictionary = _tells.get(h, {})
		if e.is_empty() or int(e.t0) != t0:
			e = { t0 = t0, frames = 0, seen = 0, len = float(h.get_meta("h398_t", 0.0)) }
			_tells[h] = e
		if Engine.get_physics_frames() - t0 > int(float(e.len) * 120.0) + 2: continue
		e.frames += 1
		if cam and (cam.is_position_in_frustum((h as Node3D).global_position + Vector3(0, 0.5, 0)) or cam.is_position_in_frustum((h as Node3D).global_position)): e.seen += 1

func _on_hurt(_hull: int) -> void:
	var st := get_stack()
	var src := "?"
	var after := false
	for f in st:
		var fn := String(f.function)
		var file := String(f.source).get_file()
		if after and fn != "hurt_player":
			src = "%s:%s" % [file.get_basename(), fn]; break
		if fn == "hurt_player": after = true
	if src == "?" and not st.is_empty(): src = "stack-less"
	_src[src] = int(_src.get(src, 0)) + 1
	hurts += 1
	if not logging: return
	var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	var row := { src = src, at = p.snapped(Vector3(0.1, 0.1, 0.1)), scene = _scene, zone = (Game.story.current_id() if Game.story and Game.story.has_method("current_id") else "") }
	if src.begins_with("kinds:") or src.begins_with("pylon_kinds:"):
		var best: Node3D = null; var bd := INF
		for h in get_tree().get_nodes_in_group("hazard"):
			if kind_of(h) == "": continue
			var d := (h as Node3D).global_position.distance_to(p)
			if d < bd: bd = d; best = h
		if best:
			row.kind = kind_of(best); row.zone = _zone_of(best)
			row.dist = snappedf(Vector2(p.x - best.global_position.x, p.z - best.global_position.z).length(), 0.01)
			row.drawn = drawn(best)
			var e: Dictionary = _tells.get(best, {})
			if not e.is_empty():
				row.tell = snappedf(float(Engine.get_physics_frames() - int(e.t0)) / 120.0, 0.01)
				row.seen_frac = snappedf(float(e.seen) / maxf(1.0, float(e.frames)), 0.01)
			var c := best.global_position + Vector3(0, 0.5, 0)
			row.wall = H._blocked(best, c, p + Vector3(0, 0.8, 0))
	log_rows.append(row)
	print("[h398] hurt ", row)

func _dump() -> void:
	print("[h398] hits by source %s" % [_src])
	print("[h398] H398 stats %s" % [H.stats])

# ---------------------------------------------------------------- probe
func _hazards() -> Array:
	var out: Array = []
	for h in get_tree().get_nodes_in_group("hazard"):
		if kind_of(h) != "": out.append(h)
	return out

func _floor_y(p: Vector3) -> float:
	var hit := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -3.0, 0), 1))
	return NAN if hit.is_empty() else float(hit.position.y)

## a direction from the piece with floor at its height out past the ring and no wall in the way
func _dir(h: Node3D, R: float) -> Vector3:
	var c := h.global_position
	var ss := get_viewport().world_3d.direct_space_state
	for k in 24:
		var a := k * TAU / 24.0
		var d := Vector3(cos(a), 0, sin(a))
		var ok := true
		for f in [0.5, 0.8, 1.0, 1.2]:
			var q: Vector3 = c + d * R * f
			var fy := _floor_y(q)
			if is_nan(fy) or absf(fy - c.y) > 0.3: ok = false; break
		if not ok: continue
		var ex: Array[RID] = []
		for bd in (h.get("bodies") as Array): if is_instance_valid(bd): ex.append((bd as CollisionObject3D).get_rid())
		var r2 := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.8, 0), c + d * R * 1.2 + Vector3(0, 0.8, 0), 1, ex)
		if not ss.intersect_ray(r2).is_empty(): continue
		return d
	return Vector3.ZERO

func _park(p: Vector3) -> void:
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.grounded = true

func _restore(h: Node) -> void:
	_park(h.global_position + Vector3(30, 0, 0) + Vector3(0, 0.05, 0))
	await _frames(2)
	match kind_of(h):
		"barrel":
			h.reset()
		"cargo", "counterweight":
			h.reset(); await _frames(int(1.45 * 120))
		"junction":
			h.state = "cool"; h.t = 0.0
	await _frames(6)

## set it off with Vesk at `at`; [hurt, seconds from the trigger]
func _fire(h: Node, at: Vector3) -> Array:
	_park(at)
	await _frames(4)
	Game.combat.invuln = 0.0
	Game.combat.hull = Game.combat.max_hull
	var h0 := hurts
	var f0 := Engine.get_physics_frames()
	h.damage(1.0, (h as Node3D).global_position + Vector3(0, 0.5, 0), Vector3.FORWARD)
	var t_hit := -1.0
	for i in int(2.0 * 120):
		_park(at)
		await get_tree().physics_frame
		if hurts > h0 and t_hit < 0.0: t_hit = float(Engine.get_physics_frames() - f0) / 120.0
	return [hurts > h0, t_hit]

func _partA() -> void:
	print("[h398] A: hurt across the drawn ring (radius steps as a fraction of the drawn ring)")
	var seen := {}
	for h in _hazards():
		var k := kind_of(h)
		var key := "%s/%s" % [_zone_of(h), k]
		if seen.has(key): continue
		var R := drawn(h)
		var d := _dir(h, R)
		if d == Vector3.ZERO: print("[h398] A %-24s no clear side" % key); continue
		seen[key] = true
		var line := ""
		var first_out := -1.0
		for f in STEPS:
			var at: Vector3 = h.global_position + d * R * f + Vector3(0, 0.05, 0)
			var r: Array = await _fire(h, at)
			line += " %.2f:%s" % [f, ("HURT@%.2fs" % r[1]) if r[0] else "-"]
			await _restore(h)
		print("[h398] A %-24s ring %.2f m |%s" % [key, R, line])

func _partB() -> void:
	print("[h398] B: walls between a blast and spots inside its hurt radius")
	for h in _hazards():
		var k := kind_of(h)
		if k != "barrel" and k != "junction": continue
		var R := drawn(h)
		var c: Vector3 = (h as Node3D).global_position + (Vector3(0, 0.5, 0) if k == "barrel" else Vector3(0, 0.8, 0))
		var n := 0; var walled := 0; var walled_old := 0
		var old_r := R - (0.6 if k == "barrel" else 0.35)
		for a in 32:
			var dir := Vector3(cos(a * TAU / 32.0), 0, sin(a * TAU / 32.0))
			for rr in [0.9, 1.6, 2.2, 2.7, R - 0.4]:
				var q: Vector3 = (h as Node3D).global_position + dir * rr
				var fy := _floor_y(q)
				if is_nan(fy) or absf(fy - (h as Node3D).global_position.y) > 0.6: continue
				var pq := PhysicsPointQueryParameters3D.new(); pq.position = Vector3(q.x, fy + 0.9, q.z); pq.collision_mask = 1
				if not get_viewport().world_3d.direct_space_state.intersect_point(pq, 1).is_empty(): continue   # inside a solid: nobody stands there
				n += 1
				if H._blocked(h, c, Vector3(q.x, fy + 0.8, q.z)):
					walled += 1
					if rr < old_r:
						walled_old += 1
						if not _walled.has(h): _walled[h] = Vector3(q.x, fy + 0.05, q.z)
		print("[h398] B %-24s standable spots %d, a wall between blast and Vesk at %d (inside the old hurt radius %d)" % ["%s/%s" % [_zone_of(h), k], n, walled, walled_old])

func _partC() -> void:
	print("[h398] C: fuse per trigger path, Vesk 1.5 m from the piece")
	var done := {}
	for h in _hazards():
		var k := kind_of(h)
		if k != "barrel" and k != "junction": continue
		if done.has(k + _zone_of(h)): continue
		done[k + _zone_of(h)] = true
		var d := _dir(h, drawn(h))
		if d == Vector3.ZERO: continue
		var at: Vector3 = (h as Node3D).global_position + d * 1.5 + Vector3(0, 0.05, 0)
		var paths := ["shot", "chain", "burst"] if k == "barrel" else ["shot", "shock"]
		for path in paths:
			_park(at); await _frames(4)
			Game.combat.invuln = 9.0
			match path:
				"shot": h.damage(1.0, h.global_position, Vector3.FORWARD)
				"chain": h.ignite(0.22)            # what hazards.blast_wave gives a neighbour
				"burst": h.ignite(0.5)             # hazards._bot_burst_near
				"shock": h.shock()
			var fuse := float(h.get("fuse")) if k == "barrel" else float(h.get("t"))
			print("[h398] C %-24s %-6s fuse %.2f s" % ["%s/%s" % [_zone_of(h), k], path, fuse])
			await _frames(int(1.2 * 120))
			Game.combat.invuln = 0.0
			await _restore(h)

# ---------------------------------------------------------------- stills (xvfb, --fixed-fps 30): a chained barrel's ring and a walled spot
func _stills(prefix: String) -> void:
	var cam := Camera3D.new(); cam.fov = 60.0; add_child(cam)
	var shots := 0
	for h in _hazards():
		if kind_of(h) != "barrel": continue
		# its neighbour (the chain)
		var nb: Node3D = null
		for o in _hazards():
			if o != h and kind_of(o) == "barrel" and (o as Node3D).global_position.distance_to(h.global_position) < 2.0: nb = o
		if nb == null: continue
		var d := _dir(h, drawn(h))
		if d == Vector3.ZERO: continue
		var at: Vector3 = h.global_position + d * 2.0 + Vector3(0, 0.05, 0)
		_park(at)
		pl.face_yaw = atan2(-d.x, -d.z)
		var side := Vector3(-d.z, 0, d.x)
		cam.global_position = h.global_position + d * 7.5 + side * 2.5 + Vector3(0, 3.2, 0)
		cam.look_at(h.global_position + d * 1.0, Vector3.UP)
		cam.current = true
		Game.combat.invuln = 9.0
		await _frames(30)
		h.damage(1.0, h.global_position, Vector3.FORWARD)
		var f0 := Engine.get_physics_frames()
		var k := 0
		for ms in [0.5, 0.95, 1.1, 1.3]:      # shot fuse 0.9 s: then the neighbour's chain fuse is burning
			while Engine.get_physics_frames() - f0 < int(ms * 120.0):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := "%s%s_%d.png" % [prefix, _zone_of(h), k]; k += 1
			get_viewport().get_texture().get_image().save_png(path)
			print("[h398] still %s (%.2f s after the shot; neighbour fuse %.2f)" % [path, ms, float(nb.get("fuse"))])
		Game.combat.invuln = 0.0
		await _restore(h); await _restore(nb)
		shots += 1
		if shots >= 2: break
	cam.current = false

func _run() -> void:
	while Game.player == null or Game.combat == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl = Game.player
	await _frames(600)
	pl.set_physics_process(false)
	Game.input_locked = true
	print("[h398] hazard398 %s; %d hazards that can hurt Vesk" % ["on" if H.ON else "OFF", _hazards().size()])
	var a := OS.get_cmdline_user_args()
	for x in a:
		if x.begins_with("--h398-stills="):
			await _stills(x.substr(14)); print("[h398] done"); get_tree().quit(); return
	if not a.has("--h398-no-a"): await _partA()
	await _partB()
	print("[h398] D: set off with Vesk behind a wall inside the old hurt radius")
	for h in _walled:
		var r: Array = await _fire(h, _walled[h])
		print("[h398] D %-24s at %s: %s" % ["%s/%s" % [_zone_of(h), kind_of(h)], (_walled[h] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), "HURT" if r[0] else "not hurt"])
		await _restore(h)
	if not a.has("--h398-no-c"): await _partC()
	print("[h398] stats %s" % [H.stats])
	print("[h398] done")
	get_tree().quit()
