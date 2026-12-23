extends Node
## o741 census (test only): what every GPUParticles3D of the level costs and how long it is really in the picture.
## `--o741-probe=<file.json>`: twice a second of game time, for each emitter: is it running, is its box in the camera's view and
## inside its draw distance (only then does the graphics card step and draw it), how far off, how big one puff is on a 1080p
## screen, and how many of 5 lines from the lens to its puffs are free of solid scenery. Written every 20 s.
## Read by manager/o741/tools/rank.py. Works headless with `--story-auto`.
var out := ""
var secs := INF                # `--o741-secs=`: save and quit after so much game time
var t := 0.0
var _next := 1.0
var _list: Array = []
var rows := {}                 # emitter instance id -> row
var cams: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o741-probe="): out = a.get_slice("=", 1)
		elif a.begins_with("--o741-secs="): secs = float(a.get_slice("=", 1))
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _physics_process(dt: float) -> void:
	t += dt
	if t < _next: return
	_next += 0.5
	if _list.is_empty() or fmod(_next, 10.0) < 0.5: _list = get_tree().root.find_children("*", "GPUParticles3D", true, false)
	var c := get_viewport().get_camera_3d()
	if c == null: return
	cams.append([snappedf(t, 0.1), snappedf(c.global_position.x, 0.1), snappedf(c.global_position.y, 0.1), snappedf(c.global_position.z, 0.1)])
	for n in _list: if is_instance_valid(n) and n.is_inside_tree(): _look(n, c)
	if t >= secs: _save(); get_tree().quit(); set_physics_process(false)
	elif fmod(_next, 20.0) < 0.5: _save()

func _look(p: GPUParticles3D, c: Camera3D) -> void:
	var r: Dictionary = rows.get_or_add(p.get_instance_id(), {})
	if r.is_empty(): _meta(p, r)
	r.there += 1
	r.amount = maxi(r.amount, p.amount)
	if not p.emitting or not p.is_visible_in_tree(): return
	r.on += 1
	var box := p.global_transform * p.visibility_aabb
	var d := c.global_position.distance_to(box.get_center())
	if p.visibility_range_end > 0.0 and d > p.visibility_range_end + (p.visibility_range_end_margin if p.visibility_range_fade_mode != 0 else 0.0): return
	for pl: Plane in c.get_frustum():
		if pl.distance_to(box.get_support(-pl.normal)) > 0.0: return
	if p.layers == 0: r.rest += p.amount * p.amount_ratio; return      # drawn without o741, rests with it
	r.view += 1
	r.amt_view += p.amount * p.amount_ratio
	var cam_d := c.global_position.distance_to(p.global_position)
	r.dist.append(roundi(cam_d))
	r.px.append(snappedf(r.puff * 540.0 / tan(deg_to_rad(c.fov) * 0.5) / maxf(cam_d, 0.5), 0.1))
	var free := 0
	var sp := c.get_world_3d().direct_space_state
	var drift := Vector3(r.drift[0], r.drift[1], r.drift[2])
	for k in [0.05, 0.25, 0.45, 0.7, 0.95]:
		var to: Vector3 = p.global_position + drift * k + Vector3.UP * 0.1
		var q := PhysicsRayQueryParameters3D.create(c.global_position, to, 1)
		q.hit_from_inside = false
		if c.is_position_in_frustum(to) and sp.intersect_ray(q).is_empty(): free += 1
	r.free += free / 5.0
	if free > 0: r.seen += 1

func _meta(p: GPUParticles3D, r: Dictionary) -> void:
	var pm := p.process_material as ParticleProcessMaterial
	var me := p.draw_pass_1
	var m: Material = p.material_override if p.material_override else (me.surface_get_material(0) if me and me.get_surface_count() > 0 else null)
	r.path = String(p.get_path()).replace("/root/Main/", ""); r.pos = [snappedf(p.global_position.x, 0.1), snappedf(p.global_position.y, 0.1), snappedf(p.global_position.z, 0.1)]
	r.amount = p.amount; r.life = p.lifetime; r.fps = p.fixed_fps; r.once = p.one_shot; r.pre = p.preprocess; r.order = p.draw_order
	r.end = p.visibility_range_end; r.margin = p.visibility_range_end_margin; r.shadow = p.cast_shadow; r.collide = pm != null and pm.collision_mode != 0; r.turb = pm != null and pm.turbulence_enabled
	r.mat = "none" if m == null else (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else ("add" if (m as BaseMaterial3D).blend_mode == 1 else "mix")
	r.lit = m is BaseMaterial3D and (m as BaseMaterial3D).shading_mode != 0
	var s := p.global_basis.get_scale().x
	r.puff = (me.get_aabb().size.length() * 0.7 if me else 0.2) * ((pm.scale_min + pm.scale_max) * 0.5 if pm else 1.0) * s
	var v := Vector3.ZERO
	if pm: v = p.global_basis * (pm.direction.normalized() * (pm.initial_velocity_min + pm.initial_velocity_max) * 0.5 * p.lifetime + pm.gravity * 0.5 * p.lifetime * p.lifetime)
	r.drift = [v.x, v.y, v.z]
	r.there = 0; r.on = 0; r.view = 0; r.seen = 0; r.free = 0.0; r.rest = 0.0; r.amt_view = 0.0; r.dist = []; r.px = []

func _save() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({ cams = cams, rows = rows.values() })); f.close()
	print("[o741] t=%.0f %d emitters" % [t, rows.size()])
