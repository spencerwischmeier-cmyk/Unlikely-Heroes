extends Node
## vfx255 probe (`--vfx255-probe[=<secs>]`, default 120; `--vfx255-quit` quits at the end). Runs with story-auto or an
## `--enemy-test=zone --story-from=<zone> --et-bot` fight. Every 0.25 s it looks at every visible particle emitter
## (CPU and GPU) and every effect mesh under FX, groups them per effect (owner script + node name, or FX's material
## look for pooled bursts) and keeps per effect:
##   seen      emitters seen alive at once (max) and samples seen
##   cover     screen coverage: the effect's reach (particle size + travel) projected at its distance, % of the
##             screen; max for one emitter and max summed over the effect in one sample (overdraw proxy)
##   close     samples where the camera was inside an effect's reach (stretch / screen-filling risk)
##   floor     emitters with a solid surface within one particle size (clip risk without a soft fade)
##   flags     blend (add / mix / opaque), proximity fade, distance fade, billboard, GPU draw order, GPU visibility box
##             vs its reach (short box = whole effect culled when the box leaves the screen), visibility range
## At the end: the table, plus the fight overdraw peak (all effects summed). Headless is fine: it reads settings
## and positions only (reach is computed from the emitter's settings, not the renderer's boxes).

var secs := 120.0
var t := 0.0
var acc := 0.0
var done := false
var _a := OS.get_cmdline_user_args()
var fx_root: Node
var eff := {}     # key -> Dictionary
var _floor_seen := {}
var peak_total := 0.0
var peak_alive := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a:
		if a.begins_with("--vfx255-probe="): secs = float(a.substr(15))
	fx_root = get_tree().root.get_node_or_null("FX")

func _process(dt: float) -> void:
	if done or not is_inside_tree(): return
	if get_tree().paused: return
	t += dt; acc += dt
	if acc >= 0.25:
		acc = 0.0
		_sample()
	if t >= secs: _finish()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if not done and t > 1.0: _finish()

func _sample() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var vp := get_viewport().get_visible_rect().size
	var total := 0.0
	var alive := 0
	var per := {}
	var cnt := {}
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is GPUParticles3D or n is CPUParticles3D): continue
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree(): continue
		var on: bool = g.emitting
		if not on: continue
		alive += 1
		var info := _info(g)
		var key: String = info.key
		var e: Dictionary = eff.get(key, {})
		if e.is_empty():
			e = { key = key, n = 0, max_at_once = 0, samples = 0, cover1 = 0.0, cover_sum = 0.0, close = 0, floor = 0, blend = info.blend, prox = info.prox, dfade = info.dfade, bill = info.bill, order = info.order, box = info.box, reach = info.reach, size = info.size, vis_end = g.visibility_range_end, amount = info.amount, example = String(g.get_path()).replace("/root/Main/", "") }
			eff[key] = e
		var reach: float = info.size + (info.reach - info.size) * 0.5     # the cloud's radius, roughly
		var p := g.global_position
		var d := cam.global_position.distance_to(p)
		var cov := 0.0
		if d < maxf(info.size, 0.3) * 1.2: e.close += 1                # the lens inside a particle
		if d < reach: cov = 1.0
		elif not cam.is_position_behind(p):
			var px := reach / d * (vp.y * 0.5) / tan(deg_to_rad(cam.fov) * 0.5)
			cov = minf(1.0, PI * px * px / (vp.x * vp.y))
		e.cover1 = maxf(e.cover1, cov)
		per[key] = float(per.get(key, 0.0)) + cov
		cnt[key] = int(cnt.get(key, 0)) + 1
		total += cov
		var id := g.get_instance_id()
		if not _floor_seen.has(id):
			_floor_seen[id] = true
			e.n += 1
			if _touches(g, maxf(info.size, 0.15)): e.floor += 1
	for k in per:
		var e: Dictionary = eff[k]
		e.samples += 1
		e.cover_sum = maxf(e.cover_sum, per[k])
		e.max_at_once = maxi(e.max_at_once, cnt[k])
	peak_total = maxf(peak_total, total)
	peak_alive = maxi(peak_alive, alive)

## a solid surface within r of the emitter (six short rays)
func _touches(g: Node3D, r: float) -> bool:
	var space := g.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1
	for dvec in [Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		q.from = g.global_position; q.to = g.global_position + dvec * r
		if not space.intersect_ray(q).is_empty(): return true
	return false

func _mat_of(g: GeometryInstance3D) -> Material:
	if g.material_override: return g.material_override
	var mesh: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
	if mesh and mesh.get_surface_count() > 0: return mesh.surface_get_material(0)
	return null

func _info(g: GeometryInstance3D) -> Dictionary:
	var m := _mat_of(g)
	var blend := "?"; var prox := "-"; var dfade := "-"; var bill := "-"
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		blend = "opaque" if b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else ("add" if b.blend_mode == BaseMaterial3D.BLEND_MODE_ADD else "mix")
		prox = ("%.2f" % b.proximity_fade_distance) if b.proximity_fade_enabled else "no"
		dfade = "no" if b.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED else ("%.1f-%.1f" % [b.distance_fade_min_distance, b.distance_fade_max_distance])
		bill = ["off", "on", "y", "part"][b.billboard_mode]
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		blend = "shader-add" if code.contains("blend_add") else "shader"
		prox = "depth" if code.contains("DEPTH_TEXTURE") or code.contains("hint_depth_texture") else "no"
	var mesh: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
	var msz := 0.2
	if mesh: msz = maxf(0.01, mesh.get_aabb().size.length() * 0.7)
	var life := 1.0; var vmax := 0.0; var grav := 0.0; var smax := 1.0; var amount := 0; var order := "-"; var box := "-"
	if g is CPUParticles3D:
		var c := g as CPUParticles3D
		life = c.lifetime; vmax = c.initial_velocity_max; grav = c.gravity.length(); smax = c.scale_amount_max; amount = c.amount
		order = ["index", "life", "depth"][c.draw_order] if c.draw_order < 3 else "?"
	else:
		var gp := g as GPUParticles3D
		life = gp.lifetime; amount = gp.amount
		order = ["index", "life", "rev-life", "depth"][gp.draw_order] if gp.draw_order < 4 else "?"
		var pm := gp.process_material as ParticleProcessMaterial
		if pm:
			vmax = pm.initial_velocity_max; grav = pm.gravity.length(); smax = pm.scale_max
		box = "%.0fx%.0fx%.0f" % [gp.visibility_aabb.size.x, gp.visibility_aabb.size.y, gp.visibility_aabb.size.z]
	var size := msz * smax * g.global_transform.basis.get_scale().x
	var travel := minf(vmax * life + 0.5 * grav * life * life * 0.5, 40.0)
	var reach := size + travel
	if g is GPUParticles3D:
		var bs := (g as GPUParticles3D).visibility_aabb.size
		if maxf(bs.x, maxf(bs.y, bs.z)) * 0.5 < reach * 0.8: box += " SHORT"
	return { key = _key(g, m, blend, size), blend = blend, prox = prox, dfade = dfade, bill = bill, order = order, box = box, reach = reach, size = size, amount = amount }

func _key(g: Node, m: Material, blend: String, size: float) -> String:
	var owner_s := ""
	var p := g.get_parent()
	var under_fx := false
	while p:
		if p == fx_root: under_fx = true; break
		if p.get_script() and owner_s == "":
			owner_s = String((p.get_script() as Script).resource_path).get_file().get_basename()
		p = p.get_parent()
	var nm := String(g.name)
	if nm.begins_with("@"): nm = ""
	nm = nm.rstrip("0123456789_")
	if under_fx:
		var col := (m as BaseMaterial3D).albedo_color.to_html(false) if m is BaseMaterial3D else "?"
		return "FX %s %s %.2fm" % [blend, col, snappedf(size, 0.05)]
	return "%s/%s" % [owner_s if owner_s != "" else "-", nm if nm != "" else g.get_class()]

func _finish() -> void:
	if done: return
	done = true
	var ks := eff.keys()
	ks.sort_custom(func(a, b): return eff[a].cover_sum > eff[b].cover_sum)
	print("[vfx255] %d effects, %.0f s; peak alive emitters %d, peak summed screen cover %.0f%%; smoke puffs skipped by the cap %d" % [ks.size(), t, peak_alive, peak_total * 100.0, preload("res://scripts/level/vfx255/vfx255.gd").skipped])
	print("[vfx255] effect | emitters | at once | cover1 %% | cover sum %% | close | near surface | blend | prox fade | dist fade | bill | order | gpu box | reach m | size m | amount | vis end | e.g.")
	for k in ks:
		var e: Dictionary = eff[k]
		print("[vfx255] %s | %d | %d | %.1f | %.1f | %d | %d | %s | %s | %s | %s | %s | %s | %.1f | %.2f | %d | %.0f | %s" % [k, e.n, e.max_at_once, e.cover1 * 100.0, e.cover_sum * 100.0, e.close, e.floor, e.blend, e.prox, e.dfade, e.bill, e.order, e.box, e.reach, e.size, e.amount, e.vis_end, String(e.example).left(70)])
	if _a.has("--vfx255-quit") and is_inside_tree(): get_tree().quit()
