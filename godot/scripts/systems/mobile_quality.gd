extends Node
## Lighter graphics for the browser and phone builds (installed by main.gd like every system).
## Does nothing on the PC build. Tiers come from device.gd ("web" or "phone").
##
## - effects WebGL can't do (SDFGI, SSAO, SSIL, volumetric fog) are switched off cleanly; phones also drop glow
## - sun shadows cover less distance with 2 cascades; small props stop casting shadows on phones
## - small and medium pieces stop drawing sooner; lamps fade out with distance and lose their shadows
## - particle effects (smoke, sparks, dust) spawn fewer particles
## - the 3D view renders at a lower resolution that adapts to keep the frame rate up (the HUD stays sharp)
## Citizens and sky traffic are thinned where they spawn (level/panic/crowd.gd, traffic.gd use Device.scale).
## - phones: the small pieces of fight hazards and side jobs (hazards.gd, side_jobs.gd: barrels, vents, cams,
##   pads, gates; each one is several little meshes) stop drawing at 40-60 m instead of 90 m, and the hazards
##   (built under Main a moment after load) get swept at all: they used to keep every shadow and draw at any
##   distance (`--no-phone-feature-reach` puts both back, to compare)

const Device := preload("res://scripts/device.gd")

var tier := ""
var scale_3d := 1.0
var min_scale := 0.5
var max_scale := 1.0
var fps_t := 0.0
var fps_frames := 0
var slow_for := 0.0
var fast_for := 0.0
var _done := {}      # instance ids already tuned
## `--no-lite-extra`: the 2026-11-28 additions off (particle draw distance, shorter phone lamp reach,
## no shadows from props under 4 m on phones) for before/after comparisons
var no_lite_extra := OS.get_cmdline_user_args().has("--no-lite-extra")
## `--no-crisp103`: the 2026-12-07 sharpness pass off (phone MSAA, anisotropic filtering on lit surfaces)
var crisp := not OS.get_cmdline_user_args().has("--no-crisp103")
var _crisp_mats := {}   # StandardMaterial3D instance ids already given anisotropic filtering
var feature_reach := not OS.get_cmdline_user_args().has("--no-phone-feature-reach")

func _ready() -> void:
	if not Device.lite(): queue_free(); return
	tier = Device.tier()
	if tier == "pc": tier = "web"   # compatibility renderer forced on a PC: treat like a desktop browser
	_environment()
	_view()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_sweep(Game.level if Game.level else get_parent())
	# things built after the level (cutscene sets, bosses, effects) get the same treatment
	get_tree().node_added.connect(_on_node_added)
	# the fight hazards are built under Main a few physics frames in, which can land before the line above
	# (several physics steps run in the long first frame): sweep them once they exist
	if feature_reach: get_tree().create_timer(1.0, true).timeout.connect(func(): for r in _feature_roots(): _sweep(r))
	print("[quality] %s tier, 3D scale %.2f" % [tier, scale_3d])

func _environment() -> void:
	var m = Game.main
	if m == null: return
	var env: Environment = m.get("env")
	if env:
		env.sdfgi_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		# the volumetric fog gave the distance its warm haze; plain depth fog starts a little closer instead
		env.fog_depth_begin = 70.0 if tier == "phone" else 80.0
		if tier == "phone":
			env.glow_enabled = false
		else:
			env.glow_intensity = 0.6
	var sun: DirectionalLight3D = m.get("sun")
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 55.0 if tier == "phone" else 90.0
		sun.shadow_blur = 1.0

func _view() -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if tier == "phone":
		# phone screens are dense (2-3x); rendering 3D near CSS resolution is plenty
		var dpr := 1.0
		if OS.has_feature("web"):
			var v = JavaScriptBridge.eval("window.devicePixelRatio || 1", true)
			if v != null: dpr = float(v)
		for a in OS.get_cmdline_user_args():   # test: pretend the canvas is this dense (stills at 1280x720)
			if a.begins_with("--dpr="): dpr = float(a.substr(6))
		max_scale = clampf(1.6 / maxf(dpr, 1.0), 0.45, 1.0)
		min_scale = 0.4
		scale_3d = max_scale
		# crisp103: 2x MSAA on the (lower res) 3D view: thin rails and edges stopped shimmering/crawling; the
		# multisample buffer lives in GPU memory, not the wasm heap
		vp.msaa_3d = Viewport.MSAA_2X if crisp else Viewport.MSAA_DISABLED
	else:
		max_scale = 1.0; min_scale = 0.6; scale_3d = 1.0
		vp.msaa_3d = Viewport.MSAA_2X
	vp.scaling_3d_scale = scale_3d
	# crisp103: floors and walls seen at a slant stay sharp (only materials set to the anisotropic filter use it)
	if crisp: vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X if tier == "phone" else Viewport.ANISOTROPY_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED

func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D or n is Light3D:
		# wait until it is placed in the world (sizes and positions are known then)
		_tune_later.call_deferred(n)    # fix165: a method (a lambda capturing n errors "capture was freed" when n is freed before the deferred call)

func _tune_later(n) -> void:
	if is_instance_valid(n) and n.is_inside_tree(): _tune(n)

func _sweep(root: Node) -> void:
	if root == null: return
	for n in root.find_children("*", "Node3D", true, false):
		if n is GeometryInstance3D or n is Light3D: _tune(n)

func _tune(n: Node) -> void:
	# remembered here, not as node metadata: the static batcher (zzz_batcher.gd) leaves any node with
	# metadata alone, so a meta tag on every piece turned batching off on the web and phone builds
	var id := n.get_instance_id()
	if _done.has(id): return
	_done[id] = true
	# merged batches copy the settings of the pieces they replace (already tuned): don't scale them twice
	if n.get_parent() and n.get_parent().name == "StaticBatches": return
	var phone := tier == "phone"
	var reach := Device.reach()
	if n is OmniLight3D or n is SpotLight3D:
		var l := n as Light3D
		if phone: l.shadow_enabled = false
		# the Compatibility renderer has no dual-paraboloid omni shadows (it logged an error and drew none);
		# cube shadows cost six passes per light, so browsers keep omni lights shadowless
		elif l.shadow_enabled and l is OmniLight3D: l.shadow_enabled = false
		l.distance_fade_enabled = true
		var far := (34.0 if no_lite_extra else 26.0) if phone else 55.0
		if l.distance_fade_begin <= 0.0 or l.distance_fade_begin > far: l.distance_fade_begin = far
		l.distance_fade_length = 10.0
		l.distance_fade_shadow = minf(l.distance_fade_begin, 22.0)
		return
	if n is GPUParticles3D or n is CPUParticles3D:
		if n is GPUParticles3D: (n as GPUParticles3D).amount_ratio = 0.45 if phone else 0.7
		else:
			var cp := n as CPUParticles3D
			var want := maxi(1, int(cp.amount * (0.45 if phone else 0.7)))
			if want < cp.amount: cp.amount = want
		# smoke, sparks and dust far off are a few pixels each but still a draw (and a GPU particle
		# update pass): stop drawing them past a distance (big smoke columns sit in the sky and keep theirs)
		var pg := n as GeometryInstance3D
		if not no_lite_extra and not _in_sky(pg):
			var pab := pg.get_aabb()
			var psc := pg.global_transform.basis.get_scale()
			var psize := maxf(pab.size.x * psc.x, maxf(pab.size.y * psc.y, pab.size.z * psc.z))
			if psize < 12.0:   # tall smoke plumes are landmarks: those keep drawing
				var lite_end := (70.0 if phone else 120.0) * (1.0 if psize < 5.0 else 1.8)
				if pg.visibility_range_end <= 0.0 or pg.visibility_range_end > lite_end:
					pg.visibility_range_end = lite_end
					pg.visibility_range_end_margin = 6.0
		return
	if n is Label3D: return
	var gi := n as GeometryInstance3D
	if gi == null or _in_sky(gi): return
	var ab := gi.get_aabb()
	var sc := gi.global_transform.basis.get_scale()
	var big := maxf(ab.size.x * sc.x, maxf(ab.size.y * sc.y, ab.size.z * sc.z))
	if crisp: _sharpen_materials(gi)
	if gi is MultiMeshInstance3D:
		big = 6.0   # instanced crowds / clutter: judge by the batch, not one piece
	if phone and feature_reach and big < 4.0 and _in_feature(gi):
		# fight hazards / side-job props: dozens of little meshes each, only worth drawing up close
		gi.visibility_range_end = 40.0 if big < 1.2 else 60.0
		gi.visibility_range_end_margin = 4.0
	elif gi.visibility_range_end > 0.0:
		gi.visibility_range_end *= reach
	elif big < 15.0 and not (gi is MultiMeshInstance3D):
		gi.visibility_range_end = (230.0 if big >= 6.0 else 150.0) * reach
		gi.visibility_range_end_margin = 8.0
	# phones: props under 4 m cast no sun shadow; desktop browsers drop only the smallest clutter (under 1.2 m)
	var no_shadow_under := (2.5 if no_lite_extra else 4.0) if phone else (0.0 if no_lite_extra else 1.2)
	if big < no_shadow_under and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## crisp103: the default filter (linear + mipmaps) smears textures on surfaces seen at a slant (floors, long
## walls); the anisotropic variant is the same lookup with more taps along the slant. Shared materials are
## visited once. Only plain textured StandardMaterial3Ds: shader materials and signs keep their own filters.
func _sharpen_materials(gi: GeometryInstance3D) -> void:
	var mats: Array = []
	if gi.material_override: mats.append(gi.material_override)
	var mesh: Mesh = null
	if gi is MeshInstance3D: mesh = (gi as MeshInstance3D).mesh
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh: mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m: mats.append(m)
	if gi is MeshInstance3D:
		for i in (gi as MeshInstance3D).get_surface_override_material_count():
			var o := (gi as MeshInstance3D).get_surface_override_material(i)
			if o: mats.append(o)
	for m in mats:
		var sm := m as StandardMaterial3D
		if sm == null or sm.albedo_texture == null: continue
		var id := sm.get_instance_id()
		if _crisp_mats.has(id): continue
		_crisp_mats[id] = true
		if sm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## under the fight hazards (systems/hazards.gd) or the side jobs (systems/side_jobs.gd)
func _feature_roots() -> Array:
	var roots := []
	if Game.main:
		for sys in ["Hazards", "SideJobs"]:
			var s = Game.main.get_node_or_null(sys)
			if s and "root" in s and s.root is Node and is_instance_valid(s.root): roots.append(s.root)
	return roots

func _in_feature(n: Node) -> bool:
	var roots := _feature_roots()
	if roots.is_empty(): return false
	var p := n.get_parent()
	while p:
		if roots.has(p): return true
		p = p.get_parent()
	return false

func _in_sky(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p.name == "SkyWorld": return true
		p = p.get_parent()
	return false

## adaptive 3D resolution: drop when the frame rate sags, creep back up when there's headroom
func _process(dt: float) -> void:
	if get_tree().paused: return
	fps_t += dt; fps_frames += 1
	if fps_t < 1.0: return
	var fps := fps_frames / fps_t
	fps_t = 0.0; fps_frames = 0
	if fps < 27.0: slow_for += 1.0; fast_for = 0.0
	elif fps > 50.0: fast_for += 1.0; slow_for = 0.0
	else: slow_for = 0.0; fast_for = 0.0
	if slow_for >= 2.0 and scale_3d > min_scale:
		scale_3d = maxf(min_scale, scale_3d - 0.1); slow_for = 0.0
		get_viewport().scaling_3d_scale = scale_3d
	elif fast_for >= 6.0 and scale_3d < max_scale:
		scale_3d = minf(max_scale, scale_3d + 0.05); fast_for = 0.0
		get_viewport().scaling_3d_scale = scale_3d
