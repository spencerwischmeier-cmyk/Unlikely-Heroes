extends Node
## eground328 dev logger (`--eground328-log`, with --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-bot):
## every physics frame of a level 1 fight, each live ground bot (Roller, Plated Roller, Work-Crew Roller, Crew Chief) that
## is on the floor (not hopping, not on its drop cable) is measured against the drawn floor straight under it:
##   gap     lowest point of its model (mesh vertices, so a spinning ball is exact) minus the world floor under its centre
##   float   gap > 4 cm      sink   gap < -4 cm
##   ledge   on the floor by its collider, but the floor under its centre is > 12 cm lower (resting on a curb lip / prop edge)
##   void    on the floor, nothing at all under its centre within 1.5 m
##   slope   the floor under it is tilted > 8 deg (sl_float / sl_sink: float / sink frames among them)
##   jitter  height changed > 1.2 cm this frame while the floor under it did not (< 0.6 cm) and it stayed grounded
## Hornets: height over the floor under them; "drop" = nothing within 40 m below or more than 9 m down (the real shadow
## lands ~1.7 x height away at the 30 deg sun and nothing marks the spot under them).
## Prints one [eg328] row per bot kind at exit and the worst frames. Dev only.
const FLOAT := 0.04
const SINK := -0.04
var rows := {}
var prev := {}
var worst: Array = []
var verts := {}
var zone := ""
var t := 0.0
var dbg := 0
var vdbg := 0
var _q := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	process_physics_priority = 2100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--story-from="): zone = a.substr(13)
		if a.begins_with("--eground328-still="): shot_pre = a.substr(19)
		if a.begins_with("--eground328-kind="): shot_kind = a.substr(18)
	_q.collision_mask = 1
	get_tree().root.tree_exiting.connect(_report)

static func kind_of(b: Node) -> String:
	var s: Script = b.get_script()
	if s == null: return ""
	var f := s.resource_path.get_file()
	match f:
		"enemy_roller.gd": return "plated" if b.get("plated") == true else "roller"
		"enemy_crew_roller.gd": return "crew"
		"enemy_chief.gd": return "chief"
		"enemy_hornet.gd": return "hornet"
	return ""

func _row(k: String) -> Dictionary:
	if not rows.has(k): rows[k] = { n = 0, fl = 0, sink = 0, ledge = 0, vd = 0, slope = 0, sl_float = 0, sl_sink = 0, jitter = 0, air = 0, maxf = 0.0, maxs = 0.0, sum = 0.0, drop = 0, hsum = 0.0, hist = {}, seat = {}, parts = {} }
	return rows[k]

func _mesh_verts(m: Mesh) -> PackedVector3Array:
	if verts.has(m): return verts[m]
	var all := PackedVector3Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		if a.size() > Mesh.ARRAY_VERTEX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array: all.append_array(a[Mesh.ARRAY_VERTEX])
	var out := PackedVector3Array()
	var step := 1
	for i in range(0, all.size(), step): out.append(all[i])
	verts[m] = out
	return out

## lowest drawn point of the bot's own model (visible mesh parts under it, effects that are top_level left out)
static var low_part := ""
static func bottom_of(b: Node3D, cache: Callable) -> float:
	var lo := INF
	var m: Node = b.get("model")
	if m == null: return lo
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.top_level or not g.is_visible_in_tree() or g.mesh == null: continue
		var x := g.global_transform
		for v in cache.call(g.mesh):
			var y: float = (x * v).y
			if y < lo: lo = y; low_part = g.name + "<" + g.get_parent().name
	return lo

func _physics_process(dt: float) -> void:
	t += dt
	_shots(dt)
	var w := (Game.main as Node3D).get_world_3d() if Game.main else null
	if w == null: return
	var space := w.direct_space_state
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or not is_instance_valid(b) or b.get("dead"): continue
		var k := kind_of(b)
		if k == "": continue
		var r := _row(k)
		var cb := b as CharacterBody3D
		var o := cb.global_position
		if k == "hornet":
			_q.from = o; _q.to = o - Vector3(0, 40, 0); _q.exclude = []
			var hh := space.intersect_ray(_q)
			r.n += 1
			var h: float = o.y - (hh.position as Vector3).y if not hh.is_empty() else 99.0
			if h > 9.0: r.drop += 1
			if h < 99.0: r.hsum += h
			continue
		var id := cb.get_instance_id()
		if not cb.is_on_floor() or b.get("cable") != null:
			r.air += 1; prev.erase(id); continue
		r.n += 1
		_q.from = o + Vector3(0, 0.6, 0); _q.to = o - Vector3(0, 1.5, 0); _q.exclude = []
		var hit := space.intersect_ray(_q)
		if hit.is_empty():
			r.vd += 1; prev.erase(id); _worst(k, o, -9.0, "void")
			if vdbg < 6:
				vdbg += 1
				var names := []
				for i in cb.get_slide_collision_count():
					var c := cb.get_slide_collision(i)
					var co := c.get_collider() as Node
					names.append("%s L%d n%s at%s" % [co.name if co else "?", co.get("collision_layer") if co else -1, str(c.get_normal().snapped(Vector3.ONE * 0.01)), str(c.get_position().snapped(Vector3.ONE * 0.01))])
				print("[eg328-void] %s %s floor_n %s slides %s" % [k, str(o.snapped(Vector3.ONE * 0.01)), str(cb.get_floor_normal().snapped(Vector3.ONE * 0.01)), str(names)])
			continue
		var fy: float = (hit.position as Vector3).y
		var nrm: Vector3 = hit.normal
		var lo := bottom_of(cb, _mesh_verts)
		var gap := lo - fy
		r.sum += gap
		var bin := snappedf(clampf(gap, -0.3, 0.5), 0.02)
		r.hist[bin] = int(r.hist.get(bin, 0)) + 1
		var sb := snappedf(clampf(o.y - fy, -0.3, 0.5), 0.02)
		r.seat[sb] = int(r.seat.get(sb, 0)) + 1
		var slope := nrm.angle_to(Vector3.UP) > deg_to_rad(8.0)
		if slope: r.slope += 1
		if gap < -0.025 and dbg < 12:
			dbg += 1; print("[eg328-dbg] %s gap %.3f my %.3f scale %s st %s part %s vel %s" % [k, gap, (b.get("model") as Node3D).position.y, str((b.get("model") as Node3D).scale), str(b.get("state")), low_part, str(cb.velocity.snapped(Vector3.ONE * 0.1))])
		if o.y - fy > 0.12: r.ledge += 1; _worst(k, o, gap, "ledge")
		if gap > FLOAT:
			r.fl += 1; r.maxf = maxf(r.maxf, gap)
			if slope: r.sl_float += 1
			_worst(k, o, gap, "float")
		elif gap < SINK:
			r.sink += 1; r.maxs = minf(r.maxs, gap)
			if slope: r.sl_sink += 1
			_worst(k, o, gap, "sink " + low_part)
			r.parts[low_part] = int(r.parts.get(low_part, 0)) + 1
		if prev.has(id):
			var p: Vector2 = prev[id]
			if absf(fy - p.y) < 0.006 and absf(o.y - p.x) > 0.012: r.jitter += 1; _worst(k, o, o.y - p.x, "jitter")
		prev[id] = Vector2(o.y, fy)

## `--eground328-still=<prefix>`: side-on, ground-level shots of the first moving ground bot of the kind named by
## `--eground328-kind=` (plated by default) after 6 s: <prefix>_<kind>_<n>.png, 4 shots 0.25 s apart. Needs a renderer (xvfb).
var shot_pre := ""
var shot_kind := "plated"
var shot_n := 0
var shot_t := 0.0
var shot_bot: CharacterBody3D
var shot_cam: Camera3D
func _shots(dt: float) -> void:
	if shot_pre == "" or shot_n >= 4: return
	if shot_bot == null or not is_instance_valid(shot_bot) or shot_bot.get("dead"):
		shot_bot = null
		if t < 6.0: return
		for b in get_tree().get_nodes_in_group("bots"):
			if b is CharacterBody3D and kind_of(b) == shot_kind and not b.get("dead") and (b as CharacterBody3D).is_on_floor() and Vector2(b.velocity.x, b.velocity.z).length() > 1.0:
				shot_bot = b; break
		if shot_bot == null: return
		shot_cam = Camera3D.new(); shot_cam.fov = 50.0; add_child(shot_cam); shot_t = 0.0
	shot_t -= dt
	var o := shot_bot.global_position
	var sc := float(shot_bot.get("model_scale") if shot_bot.get("model_scale") else 1.0)
	# the first of 12 directions with nothing (scenery, props, Vesk) between the lens and the bot's foot
	var space := (Game.main as Node3D).get_world_3d().direct_space_state
	var aim := o + Vector3(0, 0.25 * sc, 0)
	var pos := o + Vector3(2.6 * sc, 0.2, 0)
	for i in 12:
		var d := Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0))
		var cp := o + d * 2.6 * sc + Vector3(0, 0.2, 0)
		var q := PhysicsRayQueryParameters3D.create(cp, aim); q.collision_mask = 0xFFFFFFFF; q.exclude = [shot_bot.get_rid()]
		var q2 := PhysicsRayQueryParameters3D.create(cp, o + Vector3(0, 0.9 * sc, 0)); q2.collision_mask = 0xFFFFFFFF; q2.exclude = [shot_bot.get_rid()]
		if space.intersect_ray(q).is_empty() and space.intersect_ray(q2).is_empty(): pos = cp; break
	shot_cam.global_position = pos
	shot_cam.look_at(o + Vector3(0, 0.45 * sc, 0), Vector3.UP)
	shot_cam.current = true
	if shot_t <= 0.0:
		shot_t = 0.25
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [shot_pre, shot_kind, shot_n])
		shot_n += 1
		if shot_n >= 4: shot_cam.current = false; shot_cam.queue_free()

func _worst(k: String, o: Vector3, v: float, what: String) -> void:
	worst.append([absf(v), "%s %s %s %.3f t=%.1f" % [what, k, str(o.snapped(Vector3.ONE * 0.01)), v, t]])
	if worst.size() > 400:
		worst.sort_custom(func(a, b): return a[0] > b[0])
		worst.resize(200)

func _report() -> void:
	for k in rows:
		var r: Dictionary = rows[k]
		if k == "hornet":
			print("[eg328] %s hornet frames %d drop %d mean_h %.2f" % [zone, r.n, r.drop, r.hsum / maxf(1.0, r.n - r.drop)])
			continue
		print("[eg328] %s %s frames %d air %d float %d sink %d ledge %d void %d slope %d sl_float %d sl_sink %d jitter %d maxf %.3f maxs %.3f mean %.3f" % [
			zone, k, r.n, r.air, r.fl, r.sink, r.ledge, r.vd, r.slope, r.sl_float, r.sl_sink, r.jitter, r.maxf, r.maxs, r.sum / maxf(1.0, r.n)])
		var ks: Array = r.hist.keys(); ks.sort()
		print("[eg328-hist] %s %s %s" % [zone, k, " ".join(ks.map(func(b): return "%.2f:%d" % [b, r.hist[b]]))])
		print("[eg328-parts] %s %s %s" % [zone, k, str(r.parts)])
		var ss: Array = r.seat.keys(); ss.sort()
		print("[eg328-seat] %s %s %s" % [zone, k, " ".join(ss.map(func(b): return "%.2f:%d" % [b, r.seat[b]]))])
	worst.sort_custom(func(a, b): return a[0] > b[0])
	var seen := {}
	var shown := 0
	for w in worst:
		var parts := String(w[1]).split(" ")
		var key := parts[0] + parts[1] + String(w[1]).get_slice("(", 1).get_slice(")", 0).split(",")[0].pad_decimals(0) + String(w[1]).get_slice("(", 1).get_slice(")", 0).split(",")[2].pad_decimals(0)
		if seen.has(key): continue
		seen[key] = true
		print("[eg328-worst] %s %s" % [zone, w[1]])
		shown += 1
		if shown >= 15: break
