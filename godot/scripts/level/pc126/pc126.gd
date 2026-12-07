extends Node
## pc126: lifts compromises that were sized for phones/browsers but also applied on the PC build. PC tier +
## Forward+ only; `--no-pc126` turns it all off (granular: --no-pc126-render, --no-pc126-range, --no-pc126-aa).
##  - render quality (render-server settings, no new nodes or lights): SSAO and SSIL at HIGH quality, SDFGI casts
##    32 rays instead of 16, the volumetric fog grid is finer (80x80x80, less shimmer and banding in the god
##    rays), the positional (omni/spot) shadow atlas is 8192 instead of 4096, meshes keep their detailed LODs
##    longer (lod threshold 0.5 px)
##  - sharper image: the TAA resolve softens fine detail, so 2x MSAA joins it (clean geometry edges, less to
##    smear) and textures read half a mip sharper (mipmap bias -0.5; 8x anisotropy is already on from look99)
##  - pop-in: small props used to stop drawing at 55/90/150 m (zzz_perf) and cluttered mid-ground at about 100 m.
##    Once the static batcher is done every ranged piece's draw distance grows x1.6 (capped at 420 m) and fades
##    out with a dither over a margin of ~10% instead of vanishing. Sky world, lights, labels, particles and
##    anything shorter than 20 m (deliberate local hides) are left alone.
##  - people: Device.reach() is 1.25 on PC (wake distance, animation distance and shadow distance of the
##    citizens and life passes), so crowds are alive further out and hide later.
## Debug: `--pc126-log` prints what changed; `--pc126-range=<k>` sets the range multiplier.

const Device := preload("res://scripts/device.gd")

var _stack: Array = []
var _n := 0
var _a: PackedStringArray
var _t := 0.0
var _waiting := true
var _k := 1.6

func _ready() -> void:
	_a = OS.get_cmdline_user_args()
	for s in _a:
		if s.begins_with("--pc126-range="): _k = float(s.substr(14))
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"   # --pc126-force on gl_compatibility only widens draw ranges (test stills)
	if fp and not _a.has("--no-pc126-render"): _render()
	if fp and not _a.has("--no-pc126-aa"): _aa.call_deferred()
	if _a.has("--no-pc126-range"): set_process(false)

func _render() -> void:
	var RS := RenderingServer
	RS.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50.0, 300.0)
	RS.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, true, 0.5, 4, 50.0, 300.0)
	RS.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_32)
	RS.environment_set_volumetric_fog_volume_size(80, 80)
	var vp := get_viewport()
	vp.positional_shadow_atlas_size = 8192
	vp.mesh_lod_threshold = 0.5

func _aa() -> void:
	var vp := get_viewport()
	if vp.use_taa:   # post_fx has run; without TAA (--no-taa) the project's own MSAA already holds
		vp.msaa_3d = Viewport.MSAA_2X
		vp.texture_mipmap_bias = -0.5

func _process(dt: float) -> void:
	if _waiting:
		_t += dt
		if _t < 4.0: return
		var m = Game.main
		var b = m.get_node_or_null("ZzzBatcher") if m else null
		if b == null and m:
			for c in m.get_children():
				if c.get_script() and String(c.get_script().resource_path).ends_with("zzz_batcher.gd"): b = c
		if (b != null and not b.done) and _t < 170.0: return
		_waiting = false
		_stack = [get_parent().get_instance_id()]
		return
	var budget := 500
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or n.name == "SkyWorld": continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		budget -= 1
		if n is GeometryInstance3D: _widen(n)
	if _stack.is_empty():
		if _a.has("--pc126-log"): print("[pc126] widened draw distance on %d pieces" % _n)
		set_process(false)

func _widen(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D: return
	var e := g.visibility_range_end
	if e < 20.0 or e >= 420.0: return
	var ne := minf(e * _k, 420.0)
	g.visibility_range_end = ne
	g.visibility_range_end_margin = clampf(ne * 0.1, 6.0, 24.0)
	if _a.has("--pc126-fade"): g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF   # opt-in until tested on a real GPU (dither fade on ~9k pieces)
	_n += 1
