extends Node
## Look-dev demo: "Skyharbor at the best it can realistically look in Godot 4.7 on a PC".
## OFF unless `--lookdev-max` is passed, so the shipped game is unchanged. Turns everything up that the
## engine already has (Forward+ only), and adds a material detail pass to the plain kit pieces:
##  1. lighting: soft sun shadows (PCSS), longer shadow range, SDFGI at more rays + light injected into the
##     volumetric fog (god rays), SSR everywhere, ultra SSAO/SSIL, a reflection probe per view
##  2. camera: gentle far depth of field, filmic grade
##  3. materials: every flat-coloured StandardMaterial3D on the level gets world-space grime / wear in its
##     colour, roughness breakup and a fine surface normal, so painted boxes stop reading as plastic
##  4. air: drifting dust motes round the player
## Sub-flags to isolate a part: --ld-no-light, --ld-no-mats, --ld-no-air; --ld-dof adds far depth of field. `--ld-clean` hides the HUD.

var on := false
var args := PackedStringArray()
var _done_mats := false
var _frames := 0
var _cache := {}   # source material -> upgraded copy
var _noise_alb: NoiseTexture2D
var _noise_rough: NoiseTexture2D
var _noise_nrm: NoiseTexture2D

func _ready() -> void:
	args = OS.get_cmdline_user_args()
	on = args.has("--lookdev-max") and (RenderingServer.get_current_rendering_method() == "forward_plus" or args.has("--ld-force"))
	process_priority = 1000   # after area_mood.gd blends the per-area look in
	set_process(on or args.has("--ld-clean"))
	if not on: return
	_quality()

func _quality() -> void:
	var vp := get_viewport()
	vp.mesh_lod_threshold = 0.0             # full-detail meshes at every distance
	vp.positional_shadow_atlas_size = 8192
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA, true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_ULTRA, true, 0.5, 4, 50, 300)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_128)
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_30_FRAMES)
	RenderingServer.environment_set_volumetric_fog_volume_size(192, 96)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	RenderingServer.environment_glow_set_use_bicubic_upscale(true)
	RenderingServer.screen_space_roughness_limiter_set_active(true, 0.25, 0.18)

func _process(_dt: float) -> void:
	# --ld-clean: no HUD, prompts or subtitles in the shots (works with the look-dev pass on or off)
	if args.has("--ld-clean"):
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	if not on: return
	var m: Node = Game.main
	if m == null or Game.player == null: return
	_frames += 1
	var env: Environment = m.get("env")
	var sun: DirectionalLight3D = m.get("sun")
	if sun and _sun_e < 0.0:
		_sun_e = sun.light_energy
		for c in m.get_children(): if c is DirectionalLight3D and c != sun: _fill = c
	if env and sun and not args.has("--ld-no-light"): _light(env, sun)
	if _frames == 2 and args.has("--ld-dof"): _camera()
	if _frames == 3 and not args.has("--ld-no-air"): _air()
	if _frames == 4 and not args.has("--ld-no-hero"): _hero()
	# the static batcher merges the level's meshes first; upgrade materials once it is done
	if not _done_mats:
		var bt: Node = m.get_node_or_null("ZzzBatcher")
		if bt == null or bt.get("done") or args.has("--no-batch"):
			_done_mats = true
			if not args.has("--ld-no-mats"): _materials(Game.level if Game.level else m)
			if not args.has("--ld-no-light"): _probes(m)

# ---------------------------------------------------------------- 1. lighting (re-applied every frame,
# on top of area_mood.gd, which keeps blending each area's own colour grade underneath)
func _light(env: Environment, sun: DirectionalLight3D) -> void:
	sun.light_angular_distance = 0.8          # sun-sized soft shadows: contact-sharp, softer with distance
	sun.shadow_blur = 1.0
	sun.directional_shadow_max_distance = 240.0
	sun.directional_shadow_split_1 = 0.06; sun.directional_shadow_split_2 = 0.18; sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 2.4      # visible sun shafts through the haze
	env.sdfgi_cascades = 6
	env.sdfgi_min_cell_size = 0.15
	env.sdfgi_read_sky_light = true
	env.sdfgi_energy = 1.35
	env.sdfgi_bounce_feedback = 0.75
	env.ssr_enabled = true
	env.ssr_max_steps = 96; env.ssr_fade_in = 0.12; env.ssr_fade_out = 2.5; env.ssr_depth_tolerance = 0.25
	env.ssao_detail = 0.8
	env.ssao_horizon = 0.06
	env.ssao_radius = 1.6
	env.ssil_radius = 7.0
	env.ssil_intensity = maxf(env.ssil_intensity, 1.4)
	env.volumetric_fog_gi_inject = 1.0           # bounce light colours the haze
	env.volumetric_fog_length = 200.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_temporal_reprojection_enabled = true
	# round 2, "hero grade": the game today is one soft orange haze from foreground to skyline. Clear the air
	# near the camera, keep the haze for depth far off, cooler sky-lit shadows against a crisper warm key.
	_rel(env, "volumetric_fog_density", 0.55, 0.0)
	_rel(env, "fog_sun_scatter", 0.5, 0.0)
	env.fog_depth_begin = 140.0
	_rel(env, "tonemap_exposure", 0.94, 0.0)
	_rel(env, "adjustment_contrast", 1.0, 0.08)
	_rel(env, "adjustment_saturation", 1.0, 0.06)
	env.adjustment_color_correction = _grade()
	sun.light_energy = _sun_e * 1.2
	if sun.light_color != _sun_set: _sun_src = sun.light_color
	_sun_set = _sun_src.lerp(Color(1.0, 0.9, 0.78), 0.4)   # less orange, more white-gold
	sun.light_color = _sun_set
	if _fill:
		_fill.light_energy = 0.5
		_fill.light_color = Color(0.5, 0.66, 1.0)
	env.glow_bloom = maxf(env.glow_bloom, 0.08)

## scale/offset a value relative to what area_mood.gd (or main.gd) set this frame, without compounding
## when nothing reset it since our last frame
var _last := {}
var _src := {}
func _rel(o: Object, prop: String, mul: float, add: float) -> void:
	var cur = o.get(prop)
	if not _last.has(prop) or not is_equal_approx(cur, _last[prop]): _src[prop] = cur
	var v: float = _src[prop] * mul + add
	o.set(prop, v); _last[prop] = v

var _sun_e := -1.0
var _sun_set := Color(0, 0, 0, 0)
var _sun_src := Color.WHITE
var _fill: DirectionalLight3D
var _grade_tex: GradientTexture1D
func _grade() -> GradientTexture1D:
	if _grade_tex: return _grade_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.04, 0.1), Color(0.27, 0.31, 0.4), Color(0.74, 0.72, 0.68), Color(1.0, 0.98, 0.93)])
	_grade_tex = GradientTexture1D.new(); _grade_tex.gradient = g; _grade_tex.width = 256
	return _grade_tex

func _probes(m: Node) -> void:
	# one big box probe at each of the look-dev views (and the player's start), refreshed once
	var spots := [Game.player.global_position]
	for v in VIEWS: spots.append(preload("res://scripts/level/layout/spread.gd").at(v))
	for p in spots:
		var rp := ReflectionProbe.new()
		rp.size = Vector3(90, 40, 90)
		rp.origin_offset = Vector3(0, -8, 0)
		rp.box_projection = true
		rp.enable_shadows = true
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.max_distance = 300.0
		rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		m.add_child(rp)
		rp.global_position = p + Vector3(0, 10, 0)

const VIEWS := [Vector3(2, 0.1, 84), Vector3(-3, 0.1, 40), Vector3(-23, 8.9, -36), Vector3(-12, 0.1, -88)]

# ---------------------------------------------------------------- 2. camera
func _camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 90.0
	ca.dof_blur_far_transition = 120.0
	ca.dof_blur_amount = 0.045
	cam.attributes = ca
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)

# ---------------------------------------------------------------- 3. material detail
func _mk_noise(freq: float, oct: int, normal := false, seed := 1) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq; n.fractal_octaves = oct; n.seed = seed
	var t := NoiseTexture2D.new()
	t.width = 1024; t.height = 1024; t.seamless = true; t.noise = n
	if normal:
		t.as_normal_map = true; t.bump_strength = 6.0
	return t

func _materials(root: Node) -> void:
	var t0 := Time.get_ticks_msec()
	# grime: mostly white with soft darker blotches (multiplies the paint colour)
	_noise_alb = _mk_noise(0.006, 5, false, 7)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.46, 0.42, 0.38), Color(0.78, 0.75, 0.7), Color(1, 1, 1), Color(1, 0.99, 0.97)])
	_noise_alb.color_ramp = g
	_noise_rough = _mk_noise(0.012, 4, false, 11)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 1.0])
	gr.colors = PackedColorArray([Color(0.55, 0.55, 0.55), Color(1, 1, 1)])
	_noise_rough.color_ramp = gr
	_noise_nrm = _mk_noise(0.035, 4, true, 3)
	var n := 0
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		if _skip(mi): continue
		if mi is MeshInstance3D:
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh == null: continue
			for s in mesh.get_surface_count():
				var src: Material = (mi as MeshInstance3D).get_surface_override_material(s)
				if src == null: src = mesh.surface_get_material(s)
				var up := _upgrade(src)
				if up: (mi as MeshInstance3D).set_surface_override_material(s, up); n += 1
		elif mi is MultiMeshInstance3D and (mi as GeometryInstance3D).material_override:
			var up2 := _upgrade((mi as GeometryInstance3D).material_override)
			if up2: (mi as GeometryInstance3D).material_override = up2; n += 1
	print("[lookdev] %d surfaces upgraded (%d materials) in %d ms" % [n, _cache.size(), Time.get_ticks_msec() - t0])

func _skip(n: Node) -> bool:
	# leave characters, enemies and anything that moves alone (world-space detail would swim on them)
	var p := n
	while p:
		if p is Skeleton3D or p is CharacterBody3D or p is RigidBody3D or p is AnimatableBody3D: return true
		p = p.get_parent()
	return false

func _upgrade(src: Material) -> Material:
	if not src is StandardMaterial3D: return null
	if _cache.has(src): return _cache[src]
	var s := src as StandardMaterial3D
	var out: StandardMaterial3D = null
	# only flat-coloured, opaque, lit surfaces: textured, glowing, unshaded and see-through ones stay as made
	if s.albedo_texture == null and not s.emission_enabled and s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL \
			and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.albedo_color.a > 0.99:
		out = s.duplicate()
		out.albedo_texture = _noise_alb
		out.uv1_triplanar = true
		out.uv1_world_triplanar = true
		out.uv1_scale = Vector3.ONE * 0.12
		out.uv1_triplanar_sharpness = 4.0
		out.roughness = clampf(s.roughness * 1.05 + 0.05, 0.2, 1.0)
		out.roughness_texture = _noise_rough
		out.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if s.normal_texture == null:
			out.normal_enabled = true
			out.normal_texture = _noise_nrm
			out.normal_scale = 0.35
		if s.metallic > 0.3:
			out.clearcoat_enabled = false
			out.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[src] = out
	return out

# ---------------------------------------------------------------- 5. Vesk's shading
## player.gd's fur pass puts a strong rim (0.55) on every Vesk surface, armour included; under the bright sky
## it turns him into a glassy cyan ghost at play distance. Keep a light sheen on the fur only.
func _hero() -> void:
	for mi in Game.player.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			var m := (mi as MeshInstance3D).get_surface_override_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).rim_enabled:
				var f := m as StandardMaterial3D
				f.rim = 0.12 if f.metallic < 0.3 else 0.0
				f.rim_tint = 0.8
				f.subsurf_scatter_strength = 0.2 if f.metallic < 0.3 else 0.0

# ---------------------------------------------------------------- 4. air
func _air() -> void:
	var p := GPUParticles3D.new()
	p.amount = 900
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-30, -6, -30), Vector3(60, 24, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 7, 24)
	pm.gravity = Vector3(0, -0.02, 0)
	pm.direction = Vector3(1, 0.2, 0.3); pm.spread = 180.0
	pm.initial_velocity_min = 0.05; pm.initial_velocity_max = 0.25
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6; pm.turbulence_noise_scale = 6.0
	pm.scale_min = 0.5; pm.scale_max = 1.4
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(1.0, 0.92, 0.78, 0.5)
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true; mat.proximity_fade_distance = 0.5
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 26.0; mat.distance_fade_max_distance = 2.0
	q.material = mat
	p.draw_pass_1 = q
	Game.player.add_child(p)
	p.position = Vector3(0, 3, 0)
	p.top_level = false
