extends Node
## dodger199 (2026-12-10, helper H7): Dodger in the calm areas. A guard pass that runs AFTER dodger_life.gd's follow each frame and
## after the camera has moved, for what the probe (dodger199_probe.gd, all 34 checkpoints with the real camera rig) found:
##   LENS   when the camera pulls in tight (a wall behind Vesk) the lens can sweep onto Dodger faster than his follow spring
##          gets out of the way (he came within 0.33 m of it). He is pushed out to 1.25 m from the lens (never through a wall),
##          and if there is no room he blinks out of sight until the lens is 1.3 m away again (like a camera fade).
##   STUCK  a couple of colliders (the junkyard south end, a Roof Gardens canopy) held him inside for 10+ s: his slide only
##          handles surfaces, not being fully inside. After 0.15 s inside anything he flies to the nearest free spot by
##          Vesk's head (right, left, above, behind; one with a clear line from the head).
##   FACE   with him stuck or busy looking at something, a jump could bring Vesk's head to 0.14 m of him. He keeps 0.6 m.
##   PROPS  props that are drawn but have no collider (sign boards, awnings, plant boxes) did not stop him: he flew through
##          them. Their boxes are indexed once on an 8 m grid; inside one he is eased out the short way.
##   PACE   a checkpoint got no reaction at all: now a little hop toward Vesk (25 s apart, not on a respawn or in a fight).
##          Finds close together (1.5 s apart) each gave a full spin: the second is now a hop (dodger_life.gd, 4 s).
##   VOICE  citizens' tips and thanks and the PA play on their own players, outside voice176, so Dodger's lines started on top of
##          them (3 overlaps in a 14 min walk). Outside fights such a line now holds the cast channel for its length
##          (voice176 `_until`), so hint and chatter lines wait; story and mission lines are not affected. The citizen's tip
##          itself waits for a cast line to finish (systems/liberation.gd).
## Never his eye colour. Cost: one sphere overlap a physics frame, a grid lookup a frame, a few casts only when something is wrong.
## Flags: --no-dodger199 (all off), --no-dodger199-lens|stuck|face|props|cp|voice one by one, --dodger199-probe (measure),
## --dodger199-log (prints each fix).
const V176 := preload("res://scripts/level/voice176/voice176.gd")

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-dodger199")
static func part(n: String) -> bool: return on() and not a("--no-dodger199-" + n)

const R := 0.3
const LENS_OUT := 1.25
const LENS_HIDE := 0.95
const LENS_SHOW := 1.3
const FACE := 0.6
const HEAD_Y := 1.55
const CELL := 8.0

var log_on := a("--dodger199-log")
var p_lens := part("lens")
var p_stuck := part("stuck")
var p_face := part("face")
var p_props := part("props")
var p_cp := part("cp")
var p_voice := part("voice")

var d: Node = null
var hidden := false
var inside_t := 0.0
var rescue := Vector3.INF
var cp_t := -99.0
var respawn_t := -99.0
var t := 0.0
var grid := {}                  # Vector2i -> Array of [AABB, MeshInstance3D, Vector3 origin]
var grid_built := false
var build_t := 6.0
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var _len_cache := {}
var stats := {lens_push = 0, lens_hide = 0, stuck = 0, face = 0, props = 0, cp = 0, voice_hold = 0, grid = 0}

func _ready() -> void:
	process_priority = 600                 # after systems/dodger.gd (its follow runs in its own _process)
	process_physics_priority = 600
	_ball.radius = R
	_sq.shape = _ball; _sq.collision_mask = 1
	_rq.collision_mask = 1
	if p_cp:
		Game.checkpoint_reached.connect(_on_cp)
		Game.player_respawned.connect(func(_p): respawn_t = t)
	if p_voice: Snd.line_started.connect(_on_line)
	Game.cutscene_started.connect(func(_id): hidden = false)     # the cutscene hides him itself and shows him after

func _dodger() -> bool:
	if d == null or not is_instance_valid(d):
		d = Game.main.get_node_or_null("Dodger") if Game.main else null
	return d != null and d.get("drone") != null and is_instance_valid(d.drone) and (d.drone as Node3D).is_inside_tree()

func _following() -> bool:
	return d.state == "follow" and not Game.input_locked and Game.player != null and is_instance_valid(Game.player)

func _log(s: String) -> void:
	if log_on: print("[dodger199] ", s)

# ------------------------------------------------------------------ physics: overlap checks (the space is only read here)
func _physics_process(dt: float) -> void:
	if not p_stuck or not _dodger() or not _following(): inside_t = 0.0; return
	var dp: Vector3 = d.drone.global_position
	var sp := (d.drone as Node3D).get_world_3d().direct_space_state
	_sq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	_sq.transform = Transform3D(Basis(), dp)
	_sq.motion = Vector3.ZERO
	if sp.intersect_shape(_sq, 1).is_empty():
		inside_t = 0.0
		return
	inside_t += dt
	if inside_t < 0.15 or rescue != Vector3.INF: return
	# the nearest free spot by his head that the head can see
	var pl: Node3D = Game.player
	var head := pl.global_position + Vector3(0, HEAD_Y, 0)
	var right := _right()
	var fwd := Vector3(right.z, 0, -right.x)
	var cands := [head + right * 0.9 + Vector3(0, 0.3, 0), head - right * 0.9 + Vector3(0, 0.3, 0), head + Vector3(0, 0.8, 0),
		head - fwd * 0.7 + Vector3(0, 0.4, 0), head + right * 0.6, head - right * 0.6, head + Vector3(0, 0.5, 0)]
	cands.sort_custom(func(x, y): return (x as Vector3).distance_to(dp) < (y as Vector3).distance_to(dp))
	for c in cands:
		_sq.transform = Transform3D(Basis(), c)
		if not sp.intersect_shape(_sq, 1).is_empty(): continue
		_rq.from = head; _rq.to = c; _rq.exclude = _sq.exclude
		if not sp.intersect_ray(_rq).is_empty(): continue
		rescue = c
		stats.stuck += 1
		_log("stuck in a collider at %s for %.2f s: out to %s" % [dp.snapped(Vector3(.01, .01, .01)), inside_t, c.snapped(Vector3(.01, .01, .01))])
		return

func _right() -> Vector3:
	var cam: Node3D = Game.cam
	if cam and cam.get("yaw") != null: return Vector3(-cos(float(cam.yaw)), 0, sin(float(cam.yaw)))
	return Vector3.RIGHT

# ------------------------------------------------------------------ frame: after his follow
func _process(dt: float) -> void:
	t += dt
	if p_props and not grid_built:
		build_t -= dt
		if build_t <= 0.0 and Game.level != null: _build_grid()
	if not _dodger(): return
	var drone: Node3D = d.drone
	if not _following():
		rescue = Vector3.INF
		if hidden and not Game.input_locked: _show()
		return
	var pl: Node3D = Game.player
	var head := pl.global_position + Vector3(0, HEAD_Y, 0)
	var p := drone.global_position
	var np := p
	# STUCK: fly out to the free spot found in the physics step
	if rescue != Vector3.INF:
		var to: Vector3 = rescue
		np = np.move_toward(to, 9.0 * dt)
		d.vel = Vector3.ZERO
		if np.distance_to(to) < 0.05 or inside_t == 0.0 or np.distance_to(head) > 4.0: rescue = Vector3.INF
	# FACE
	if p_face:
		var off := np - head
		if off.length() < FACE:
			var dir := off.normalized() if off.length() > 0.05 else (_right() + Vector3(0, 0.4, 0)).normalized()
			np = head + dir * FACE
			if d.vel.dot(-dir) > 0.0: d.vel -= dir * d.vel.dot(dir)
			stats.face += 1
	# PROPS drawn without a collider
	if p_props and grid_built: np = _out_of_props(np, dt)
	# LENS
	if p_lens:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var cp := cam.global_position
			var lc := np.distance_to(cp)
			if lc < LENS_OUT:
				# out to the side of the picture, not deeper into it (straight away from the lens would put him in front of Vesk):
				# keep his depth along the view, widen his offset from the view axis until he is LENS_OUT from the lens
				var cf := -cam.global_transform.basis.z
				var rel := np - cp
				var along := rel.dot(cf)
				var lat := rel - cf * along
				if lat.length() < 0.05: lat = cam.global_transform.basis.x * (1.0 if (np - head).dot(cam.global_transform.basis.x) >= 0.0 else -1.0)
				along = maxf(along, 0.0)
				var need := sqrt(maxf(LENS_OUT * LENS_OUT - along * along, 0.0))
				var want := cp + cf * along + lat.normalized() * maxf(need, lat.length())
				var mv := want - np
				# only as far as there is room (a sphere cast), quick but not a snap
				var step := mv.limit_length(8.0 * dt + maxf(0.0, LENS_HIDE - lc))
				np += step * _room(np, step)
				stats.lens_push += 1
				lc = np.distance_to(cp)
			if not hidden and lc < LENS_HIDE:
				_hide(); stats.lens_hide += 1
				_log("lens %.2f m away: hidden" % lc)
			elif hidden and lc > LENS_SHOW:
				_show()
	if np != p: drone.global_position = np

func _room(from: Vector3, mv: Vector3) -> float:
	if mv.length_squared() < 0.000001: return 1.0
	var sp := (d.drone as Node3D).get_world_3d().direct_space_state
	if sp == null: return 0.0
	_sq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	_sq.transform = Transform3D(Basis(), from)
	_sq.motion = mv
	var r := sp.cast_motion(_sq)
	_sq.motion = Vector3.ZERO
	if r.size() < 2: return 1.0
	if r[0] == 0.0 and r[1] == 0.0: return 0.0
	return r[0]

func _hide() -> void:
	hidden = true
	(d.drone as Node3D).visible = false

func _show() -> void:
	hidden = false
	if d != null and is_instance_valid(d.drone): (d.drone as Node3D).visible = true

# ------------------------------------------------------------------ PROPS
const S435 := preload("res://scripts/level/spike435/spike435.gd")
func _build_grid() -> void:
	grid_built = true
	var t0 := Time.get_ticks_msec()
	var root: Node = Game.level
	var skip: Array = []
	for n in ["Panic", "Life43", "Life48", "Life70", "Life77", "Life102", "Life134", "Notice195"]:
		var s := root.get_node_or_null(n)
		if s: skip.append(s)
	var n_ok := 0
	var list: Array = []
	if S435.ON:      # spike435: the level's MeshInstance3Ds from a walk a slice a frame (same pre-order) instead of one search
		var w := S435.Walk.new(root)
		var ids: Array = []
		var snap: Array = root.find_children("*", "MeshInstance3D", true, false).map(func(x): return x.get_instance_id()) if S435.CHECK else []
		while not w.step(Time.get_ticks_usec() + S435.SLICE_US, func(n: Node): if n is MeshInstance3D: ids.append(n.get_instance_id())):
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if not is_instance_valid(root): return
		list = S435.nodes(ids)
		if S435.CHECK: S435.compare("dodger199 meshes", ids, snap)
	else: list = root.find_children("*", "MeshInstance3D", true, false)
	for mi in list:
		if (preload("res://scripts/level/hitch241/hitch241.gd").busy()) and not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # hitch241: spread over frames
		if not is_instance_valid(mi): continue
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.skin != null: continue
		var bad := false
		for s in skip: if (s as Node).is_ancestor_of(m): bad = true; break
		if bad: continue
		var ab := m.global_transform * m.get_aabb()
		var sz := ab.size
		# props: big enough to see, small enough not to be a floor, a wall or a building (those all have bodies)
		if sz.y < 0.25 or maxf(sz.x, sz.z) < 0.4 or sz.x > 6.0 or sz.z > 6.0 or sz.y > 6.0: continue
		if _has_body(m): continue
		var e := [ab, m, m.global_position]
		var c0 := Vector2i(floori(ab.position.x / CELL), floori(ab.position.z / CELL))
		var c1 := Vector2i(floori(ab.end.x / CELL), floori(ab.end.z / CELL))
		for x in range(c0.x, c1.x + 1):
			for z in range(c0.y, c1.y + 1):
				var k := Vector2i(x, z)
				if not grid.has(k): grid[k] = []
				grid[k].append(e)
		n_ok += 1
	stats.grid = n_ok
	_log("%d prop boxes without a collider indexed in %d ms" % [n_ok, Time.get_ticks_msec() - t0])

func _has_body(m: Node) -> bool:
	var n: Node = m
	for i in 4:
		if n == null: return false
		if n is CollisionObject3D: return true
		for c in n.get_children(): if c is CollisionObject3D: return true
		n = n.get_parent()
	return false

func _out_of_props(np: Vector3, dt: float) -> Vector3:
	var k := Vector2i(floori(np.x / CELL), floori(np.z / CELL))
	var list: Array = grid.get(k, [])
	for e in list:
		var ab: AABB = (e[0] as AABB).grow(R * 0.6)
		if not ab.has_point(np): continue
		if not is_instance_valid(e[1]): continue     # (dodger235: a freed prop; a typed assign of it was a script error)
		var m: MeshInstance3D = e[1]
		if not is_instance_valid(m) or not m.is_visible_in_tree() or m.global_position.distance_squared_to(e[2]) > 0.01: continue   # moved or gone
		# the short way out (x, z or up; never down into the floor)
		var outs := [Vector3(ab.end.x - np.x, 0, 0), Vector3(ab.position.x - np.x, 0, 0), Vector3(0, 0, ab.end.z - np.z), Vector3(0, 0, ab.position.z - np.z),
			Vector3(0, ab.end.y - np.y, 0)]
		var best: Vector3 = outs[0]
		for o in outs: if (o as Vector3).length() < best.length(): best = o
		var step := best.normalized() * minf(best.length() + 0.02, 6.0 * dt + 0.02)
		stats.props += 1
		return np + step * _room(np, step)
	return np

# ------------------------------------------------------------------ PACE
func _on_cp(_pos: Vector3) -> void:
	if not _dodger() or not _following() or d.life == null: return
	if t - cp_t < 25.0 or t - respawn_t < 1.5: return
	if d._nearest_bot(22.0) != null: return
	var life = d.life
	if float(life.act_t) < 1.5 and String(life.act) != "": return          # still busy with another beat
	cp_t = t
	life.react("hop")
	if randf() < 0.5: Snd.at("chars_dodger_happy", (d.drone as Node3D).global_position, -15, 0.15, 2.0)
	stats.cp += 1
	_log("checkpoint: hop")

# ------------------------------------------------------------------ VOICE
func _on_line(id: String, _speaker: String, _text: String) -> void:
	# lines that do not go through Snd.voice (and so never reserve voice176's channel): citizens and the PA
	if not (id.begins_with("lib_") or id.begins_with("panic_")): return
	if V176.fight_on(): return
	if not _len_cache.has(id):
		var path: String = Snd.vpath(id)
		_len_cache[id] = (load(path) as AudioStream).get_length() if ResourceLoader.exists(path) else 0.0
	var secs: float = _len_cache[id]
	if secs <= 0.0: return
	V176._until = maxf(V176._until, V176.now() + secs)
	stats.voice_hold += 1
	_log("held the cast channel %.1f s for %s" % [secs, id])
