extends Node
## atmos510 (2026-12-22, environment and atmosphere round 15): emergency searchlights on the far tower ring.
## While the city is in the panic (before the Crane Bot is beaten) atmos508 has the ring's windows going dark tower by
## tower. A few of the hardest-hit towers (4-6, one to a sector round the ring, seeded) now throw a slow searchlight
## from their roofs: one pale cone each, one MultiMesh (one draw), an unshaded additive shader, no Light3D.
##   - each beam switches on as its tower's windows go out (atmos508's v / goal, eased over ~1.5 s) and switches off as its
##     district's recovery wave passes the tower (the same v, on its way back to 0); a Continue shows none;
##   - each beam sweeps slowly (16-26 s a swing) inside a fan that points up and out, away from the islands: it only ever
##     moves farther from the ring's middle, so it never crosses the near islands' play space;
##   - fades along its length, softens at its edges (view angle) and fades with camera distance (the cloud haze);
##   - no flicker (a slow sweep and fades only, so Game.calm() changes nothing). With none on the node is hidden: no draw.
## Emission only: no lights, no grade / glow / exposure / tonemap changes. PC only (atmos508 builds nothing on phones),
## seeded (510001). `--no-atmos510` = off; `--atmos510-log` = census; (dev) set_shown() for atmos495_shots' pair.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const RING_C := Vector2(0, -10)
const LEN := 520.0                  # m
const TIP_R := 24.0                 # m, the beam's radius at its far end
const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.78, 0.9, 1.0);
uniform float strength = 0.5;
uniform float near_d = 260.0;
uniform float far_d = 1200.0;
varying float t;
varying float dist;
varying flat float sw;
void vertex() {
	t = VERTEX.y + 0.5;
	sw = INSTANCE_CUSTOM.r;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	float soft = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.7);
	float along = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.5, 1.0, t));
	float haze = 0.2 + 0.8 * (1.0 - smoothstep(near_d, far_d, dist));
	ALBEDO = tint * strength * sw * soft * along * haze;
	ALPHA = 1.0;
}
"""

var L
var log_on := OS.get_cmdline_user_args().has("--atmos510-log")
var stats := { towers = 0, beams = 0, on = 0 }
var _a508: Node
var _mmi: MultiMeshInstance3D
var _mm: MultiMesh
var _b: Array = []                  # beams: { t (atmos508's tower), top: Vector3, az, amp, w, ph, el, a 0..1 }
var shown := true
var probe := OS.get_cmdline_user_args().has("--atmos510-probe")   # (dev) where each lit beam falls on the current camera's picture

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos510") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 237            # after atmos508 (236)
	set_process(false)
	_build.call_deferred()

func _build() -> void:
	for i in 50:                     # after atmos508 has built its towers (it waits 40 frames)
		if not await F.frame(self, true): return
	_a508 = L.get_node_or_null("Atmos508") if L else null
	var tw: Array = _a508.get("_tw") if _a508 else []
	if tw.is_empty():
		if log_on: print("[atmos510] no atmos508 towers: nothing to do")
		return
	var sw := (L as Node).find_child("SkyWorld", false, false) as Node3D
	var meta: Array = sw.get_meta("towers", []) if sw else []
	if meta.size() != 2: return
	# each tower's roof: the highest top over its pieces (a shaft and its setbacks share x, z)
	var top := {}
	for list in meta:
		for e in list:
			var tr: Transform3D = e[0]
			var key := Vector2i(roundi(tr.origin.x * 10.0), roundi(tr.origin.z * 10.0))
			var y := tr.origin.y + tr.basis.y.length() * 0.5
			if y > float(top.get(key, -1e9)): top[key] = y
	# the candidates: hard-hit, near enough to read (190-520 m out), with the roof out of the cloud layers
	var rng := RandomNumberGenerator.new(); rng.seed = 510001
	var secs := []
	for s in 6: secs.append([])
	for ti in tw.size():
		var t: Dictionary = tw[ti]
		var p: Vector2 = t.p
		var key := Vector2i(roundi(p.x * 10.0), roundi(p.y * 10.0))
		if not top.has(key): continue
		var d := (p - RING_C).length()
		if float(t.goal) < 0.55 or d < 190.0 or d > 520.0 or float(top[key]) < 5.0: continue
		var a := fposmod((p - RING_C).angle(), TAU)
		(secs[int(a / TAU * 6.0) % 6] as Array).append(ti)
	var order := range(6)
	for i in range(5, 0, -1):
		var j := rng.randi() % (i + 1); var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	var want := rng.randi_range(4, 6)
	for si in order:
		if _b.size() >= want: break
		var c: Array = secs[si]
		if c.is_empty(): continue
		var best := -1; var bh := -1e9
		for k in mini(5, c.size()):                   # five at random, the tallest
			var ti: int = c[rng.randi() % c.size()]
			var p: Vector2 = tw[ti].p
			var h := float(top[Vector2i(roundi(p.x * 10.0), roundi(p.y * 10.0))])
			if h > bh: bh = h; best = ti
		var p2: Vector2 = tw[best].p
		_b.append({ t = best, top = Vector3(p2.x, bh + 1.0, p2.y), az = (p2 - RING_C).angle(), amp = deg_to_rad(rng.randf_range(35.0, 55.0)),
			w = TAU / rng.randf_range(16.0, 26.0), ph = rng.randf() * TAU, el = deg_to_rad(rng.randf_range(40.0, 60.0)), a = 0.0 })
	if _b.is_empty():
		if log_on: print("[atmos510] no candidate towers: nothing to do")
		return
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0; cone.bottom_radius = 0.03; cone.height = 1.0; cone.radial_segments = 14; cone.rings = 1; cone.cap_top = false; cone.cap_bottom = false
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true
	_mm.mesh = cone; _mm.instance_count = _b.size()
	var sh := Shader.new(); sh.code = CODE
	var m := ShaderMaterial.new(); m.shader = sh
	_mmi = MultiMeshInstance3D.new(); _mmi.name = "Atmos510Beams"; _mmi.multimesh = _mm; _mmi.material_override = m
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.extra_cull_margin = LEN
	_mmi.visible = false
	sw.add_child(_mmi)
	for i in _b.size(): _place(i, 0.0)
	stats.towers = tw.size(); stats.beams = _b.size()
	if log_on: print("[atmos510] built ", stats, " at ", _b.map(func(b): return Vector3(b.top).snapped(Vector3.ONE)))
	set_process(true)

## (dev) atmos495_shots.gd's pair: false shows the ring as on main (no beams)
func set_shown(v: bool) -> void:
	shown = v
	if _mmi and not v: _mmi.visible = false

func _place(i: int, t: float) -> void:
	var b: Dictionary = _b[i]
	var az: float = float(b.az) + float(b.amp) * sin(t * float(b.w) + float(b.ph))     # always within 55 degrees of straight out
	var el: float = float(b.el) + deg_to_rad(4.0) * sin(t * float(b.w) * 0.7 + float(b.ph) * 2.0)
	var d := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
	var u := d.cross(Vector3.UP).normalized()
	var v := d.cross(u)
	var top: Vector3 = b.top
	_mm.set_instance_transform(i, Transform3D(Basis(u * TIP_R, d * LEN, v * TIP_R), top + d * (LEN * 0.5)))
	_mm.set_instance_custom_data(i, Color(float(b.a), 0, 0, 0))

var _clock := 0.0
var _pt := 0.0
func _process(dt: float) -> void:
	if not is_instance_valid(_a508): return
	_clock += dt
	var tw: Array = _a508.get("_tw")
	var any := false
	var n_on := 0
	for i in _b.size():
		var b: Dictionary = _b[i]
		var t: Dictionary = tw[int(b.t)]
		var share := clampf(float(t.v) / maxf(0.01, float(t.goal)), 0.0, 1.0)      # how far this tower's windows have gone out
		var target := smoothstep(0.1, 0.7, share)
		# (f757: after a Continue the towers are dark at once, and their beams already on)
		b.a = target if float(b.a) == 0.0 and share >= 1.0 and preload("res://scripts/level/f757/f757.gd").resumed() else move_toward(float(b.a), target, dt / 1.5)
		if float(b.a) > 0.002:
			any = true; n_on += 1
			_place(i, _clock)
	stats.on = n_on
	if probe and any:
		_pt -= dt
		if _pt <= 0.0: _pt = 1.0; _probe()
	if shown and any != _mmi.visible:
		_mmi.visible = any
		if log_on: print("[atmos510] beams ", "on" if any else "off")
	elif not shown: _mmi.visible = false

func _probe() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		print("[atmos510] probe: no camera"); return
	for i in _b.size():
		var b: Dictionary = _b[i]
		if float(b.a) < 0.05: continue
		var xf: Transform3D = _mm.get_instance_transform(i)
		var base: Vector3 = _mmi.to_global(xf.origin - xf.basis.y * 0.5)
		var tip: Vector3 = _mmi.to_global(xf.origin + xf.basis.y * 0.5)
		var pa := cam.unproject_position(base); var pb := cam.unproject_position(tip)
		print("[atmos510] probe beam %d a %.2f base %s%s tip %s%s" % [i, float(b.a), pa.snapped(Vector2.ONE), "" if not cam.is_position_behind(base) else " (behind)",
			pb.snapped(Vector2.ONE), "" if not cam.is_position_behind(tip) else " (behind)"])
