extends Node
## img496: crisp surfaces at arm's length on the PC (Forward+; phones and browsers unchanged). `--no-img496` = off,
## `--img496-log` prints what was changed, `--img496-force` runs it on the compatibility renderer for stills.
## A census of everything within 3 m of the recorded routes (img496_probe.gd) found two kinds of surface that turn to
## mush up close: modelled props whose texture has 8 to 125 pixels a metre (the screen shows 250 to 450 there), and
## painted pieces with no texture at all. The worst 20 are listed in SETS. They get img496_crisp.gdshaderinc: the same
## material values plus a fine layer that is only there within 12 m. It is set on the RenderingServer only (as img495
## does), so scripts that read a piece's material still see the original. The fine textures (2 x 512 px, 2.7 MB in
## all) are drawn in code on a worker thread and kept on disk by load244.
const Device := preload("res://scripts/device.gd")
const L244 := preload("res://scripts/level/load244/load244.gd")
const CODE := "res://scripts/level/img496/img496_crisp.gdshaderinc"
const ME := "res://scripts/level/img496/img496.gd"
const U567 := preload("res://scripts/level/uv567/uv567.gd")   # the big machines (--no-uv567)
const G638 := preload("res://scripts/level/g638/g638.gd")   # sets for the new pieces (--no-g638)
const PX := 512

## name -> how to find it (tex: albedo file starts with; under: a node on its path starts with; flat: has no texture;
## code: texture made in code; bumpy: has a normal map;
## steel: bare metal) and its fine layer (look, shade, bump, gloss, tile m, sharpen, drift)
const SETS := {
	"terrace_rock": {"under": "MarketTerrace", "code": true, "tri": true, "look": ["grit", 0.33, 0.42, 0.25, 0.8, 0.5, 0.0]},
	"fountain": {"tex": "fountain_tex", "look": ["grit", 0.17, 0.21, 0.25, 0.5, 0.8, 0.0]},
	"vine_arch": {"tex": "vine_arch", "look": ["grit", 0.19, 0.24, 0.25, 0.5, 0.8, 0.0]},
	"cable_spool": {"tex": "cable_spool", "look": ["grit", 0.19, 0.24, 0.25, 0.5, 0.8, 0.0]},
	"crates": {"tex": "crates_", "look": ["grit", 0.17, 0.21, 0.25, 0.5, 0.8, 0.0]},
	"rope_bridge": {"tex": "rope_bridge", "look": ["grit", 0.22, 0.28, 0.25, 0.5, 0.8, 0.0]},
	"forklift": {"tex": "forklift", "look": ["paint", 0.17, 0.21, 0.35, 0.6, 0.8, 0.0]},
	"skycar": {"tex": "skycar", "look": ["paint", 0.14, 0.17, 0.35, 0.6, 0.7, 0.0]},
	"relay_dish": {"tex": "relay_dish", "look": ["paint", 0.17, 0.21, 0.35, 0.6, 0.7, 0.0]},
	"barrels": {"tex": "barrels", "look": ["paint", 0.17, 0.24, 0.35, 0.6, 0.8, 0.0]},
	"platforms": {"under": "Plat173Body|StaticBatches", "code": true, "bumpy": true, "look": ["paint", 0.17, 0.28, 0.3, 0.6, 0.7, 0.0]},
	"tram_car": {"under": "Chaos_tram_car", "flat": true, "look": ["paint", 0.13, 0.24, 0.4, 0.7, 0.0, 0.21]},
	"luggage": {"under": "Chaos_suitcase|Chaos_duffel|Chaos_luggage", "flat": true, "look": ["paint", 0.12, 0.35, 0.35, 0.4, 0.0, 0.18]},
	"rubble": {"under": "Chaos_rubble", "flat": true, "look": ["grit", 0.33, 0.49, 0.25, 0.7, 0.0, 0.36]},
	"dressing_kit": {"under": "E361_c", "flat": true, "look": ["paint", 0.13, 0.28, 0.35, 0.6, 0.0, 0.21]},
	"notice_kiosk": {"under": "S30Outbound", "flat": true, "look": ["paint", 0.13, 0.28, 0.35, 0.6, 0.0, 0.21]},
	"terrace_dressing": {"under": "MarketTerrace|TerraceLook", "flat": true, "look": ["grit", 0.13, 0.24, 0.25, 0.6, 0.0, 0.21]},
	"street_valves": {"under": "Event78", "flat": true, "look": ["paint", 0.13, 0.28, 0.35, 0.6, 0.0, 0.21]},
	"yard_stacks": {"under": "Look64|Look68", "flat": true, "look": ["paint", 0.13, 0.28, 0.35, 0.6, 0.0, 0.21]},
	"bare_steel": {"under": "StaticBatches", "flat": true, "steel": true, "look": ["paint", 0.15, 0.28, 0.45, 0.6, 0.0, 0.21]},
}
static var _sets: Dictionary = G638.sets(SETS)
const SKIP := ["SkyWorld", "Panic"]     # far scenery and scripted traffic

static var _args := OS.get_cmdline_user_args()
static var log_on := _args.has("--img496-log")
var stats := {}          # set -> pieces drawn with it
var skipped := {}
var _t := 0.0
var _imgs := {}
var _task := -1
var _tex := {}
var _shaders := {}
var _mats := {}          # source material (and thin mesh) -> its copy
var _stack: Array[int] = []
var _taken := {}
var _undo := {}          # mesh and surface -> [mesh, surface, its own material]

static func wanted() -> bool:
	if _args.has("--no-img496"): return false
	if _args.has("--img496-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	for d: String in ["", "TWO", "TRI", "FADE", "FADE TWO", "VCOL", "VCOL THIN", "VCOL FADE", "VCOL FADE THIN"]: _shader(d)     # compiled while the level loads
	for k: String in ["grit", "paint"] + U567.kinds(): _imgs[k] = L244.image("img496_" + k, U567.src(k, ME))
	if _imgs.values().has(null): _task = WorkerThreadPool.add_task(_draw_all, false, "img496")

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	for e: Array in _undo.values(): RenderingServer.mesh_surface_set_material((e[0] as Mesh).get_rid(), e[1], (e[2] as Material).get_rid())
	_undo.clear()

## after pop222's fading copies and img495's lines are in; then a few hundred nodes a frame
func _process(dt: float) -> void:
	_t += dt
	if _tex.is_empty():
		var p := get_parent().get_node_or_null("Pop222"); var l := get_parent().get_node_or_null("Img495")
		if _t < 6.0 or (_t < 200.0 and ((p != null and p.is_processing()) or (l != null and l.is_processing()))): return
		if _task >= 0:
			if not WorkerThreadPool.is_task_completed(_task): return
			WorkerThreadPool.wait_for_task_completion(_task); _task = -1
			for k in _imgs: L244.store("img496_" + k, U567.src(k, ME), _imgs[k])
		for k in _imgs: _tex[k] = ImageTexture.create_from_image(_imgs[k])
		_imgs.clear()
		if l != null: _taken = l.taken
		_stack = [get_parent().get_instance_id()]
		return
	var t0 := Time.get_ticks_usec()
	while not _stack.is_empty() and Time.get_ticks_usec() - t0 < 1500:
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or n is CharacterBody3D: continue
		if SKIP.has(String(n.name)): U567.near(n, _stack); continue
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D or n is MultiMeshInstance3D: _piece(n as GeometryInstance3D)
	if _stack.is_empty():
		set_process(false)
		if log_on: print("[img496] done at %.0f s: %d of %d sets, pieces %s, %d materials; left alone %s" % [_t, stats.size(), _sets.size(), stats, _mats.size(), skipped])

func _piece(g: GeometryInstance3D) -> void:
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if (g as MultiMeshInstance3D).multimesh else null)
	if mesh == null: return
	var path := ""
	for s in mesh.get_surface_count():
		var src: Material = g.material_override
		if src == null: src = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else mesh.surface_get_material(s)
		var b := src as StandardMaterial3D
		if b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL: continue
		if path == "": path = "/" + str(get_parent().get_path_to(g))
		var k := pick(b, path)
		if k == "": continue
		var m := _copy(b, k, _taken.get(g.get_instance_id()))
		if m == null: continue
		preload("res://scripts/level/o631/o631_rs.gd").tell(g, m, -1 if g.material_override else s)
		if g.material_override: RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid())
		elif g is MeshInstance3D: RenderingServer.instance_set_surface_override_material(g.get_instance(), s, m.get_rid())
		elif mesh.get_surface_count() == 1: RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid())
		else:                                     # a MultiMesh has no override per surface: set it on the mesh, put back when the level goes
			RenderingServer.mesh_surface_set_material(mesh.get_rid(), s, m.get_rid())
			_undo["%d|%d" % [mesh.get_instance_id(), s]] = [mesh, s, b]
		stats[k] = int(stats.get(k, 0)) + 1
		if g.material_override: return

## which of SETS this material on this piece belongs to ("" = none)
static func pick(b: StandardMaterial3D, path: String) -> String:
	var t := b.albedo_texture
	var file := t.resource_path.get_file() if t else ""
	for k: String in _sets:
		var e: Dictionary = _sets[k]
		if e.has("tex"):
			if file == "" or not file.begins_with(e.tex): continue
		elif (e.has("flat") and t != null) or (e.has("code") and (t == null or file != "")): continue
		if e.has("tri") and not b.uv1_triplanar: continue
		if e.has("bumpy") and b.normal_texture == null: continue
		if e.has("steel") and (b.metallic < 0.55 or b.metallic_texture != null): continue
		if e.has("under"):
			var hit := false
			for u: String in (e.under as String).split("|"): if path.contains("/" + u): hit = true
			if not hit: continue
		return k
	return U567.pick(file)

func _copy(s: StandardMaterial3D, set_: String, line: ShaderMaterial) -> ShaderMaterial:
	var key := "%d|%s|%d" % [s.get_instance_id(), set_, line.get_instance_id() if line else 0]
	if _mats.has(key): return _mats[key]
	var why := odd(s)
	if why != "": skipped[set_ + ": " + why] = int(skipped.get(set_ + ": " + why, 0)) + 1; _mats[key] = null; return null
	var m := plain(s, line)
	var l: Array = (_sets[set_] if _sets.has(set_) else U567.SETS[set_]).look
	m.set_shader_parameter("detail", _tex[l[0]])
	var i := 1
	for u: String in ["d_shade", "d_bump", "d_gloss", "d_tile", "d_sharp", "d_drift"]: m.set_shader_parameter(u, l[i]); i += 1
	U567.tune(m, set_)
	_mats[key] = m
	return m

## the material's own look in the crisp shader, with no fine layer yet; a pixel wide if `line` is given (its size and mid)
func plain(s: StandardMaterial3D, line: ShaderMaterial) -> ShaderMaterial:
	var fade := s.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	var d := PackedStringArray()
	if s.vertex_color_use_as_albedo: d.append("VCOL")
	if s.uv1_triplanar: d.append("TRI" if s.uv1_world_triplanar else "TRI OBJ")
	if fade: d.append("FADE")
	if s.cull_mode == BaseMaterial3D.CULL_DISABLED: d.append("TWO")
	if s.detail_enabled: d.append("DET")
	if line: d.append("THIN")
	if s.clearcoat_enabled: d.append("COAT")
	var m := ShaderMaterial.new(); m.shader = _shader(" ".join(d)); m.render_priority = s.render_priority
	for u: String in ["d_shade", "d_bump", "d_gloss", "d_sharp"]: m.set_shader_parameter(u, 0.0)
	m.set_shader_parameter("albedo", s.albedo_color); m.set_shader_parameter("vcol_srgb", 1.0 if s.vertex_color_is_srgb else 0.0)
	m.set_shader_parameter("rough", s.roughness); m.set_shader_parameter("metal", s.metallic); m.set_shader_parameter("spec", s.metallic_specular)
	if s.albedo_texture: m.set_shader_parameter("tex_a", s.albedo_texture)
	if s.roughness_texture: m.set_shader_parameter("tex_r", s.roughness_texture); m.set_shader_parameter("ch_r", channel(s.roughness_texture_channel))
	if s.metallic_texture: m.set_shader_parameter("tex_m", s.metallic_texture); m.set_shader_parameter("ch_m", channel(s.metallic_texture_channel))
	if s.normal_enabled and s.normal_texture: m.set_shader_parameter("tex_n", s.normal_texture); m.set_shader_parameter("nrm", s.normal_scale)
	if s.detail_enabled:                    # (an opaque detail layer's normal map takes the place of the material's own)
		m.set_shader_parameter("tex_d", s.detail_albedo)
		if s.detail_normal: m.set_shader_parameter("tex_n", s.detail_normal)
	m.set_shader_parameter("uv_scale", s.uv1_scale); m.set_shader_parameter("uv_off", s.uv1_offset); m.set_shader_parameter("tri_sharp", s.uv1_triplanar_sharpness)
	if s.clearcoat_enabled: m.set_shader_parameter("coat", Vector2(s.clearcoat, s.clearcoat_roughness))
	if fade: m.set_shader_parameter("p222_fade", Vector2(s.distance_fade_max_distance, s.distance_fade_min_distance))
	if line: for u: String in ["size", "mid"]: m.set_shader_parameter(u, line.get_shader_parameter(u))
	return m

## something the crisp shader doesn't draw ("" = nothing)
static func odd(s: StandardMaterial3D) -> String:
	if s.emission_enabled: return "glows"
	if s.cull_mode == BaseMaterial3D.CULL_FRONT: return "inside out"
	if s.uv1_triplanar and not s.uv1_world_triplanar: return "object triplanar"
	if s.detail_enabled: return "detail layer"
	if s.rim_enabled or s.clearcoat_enabled or s.backlight_enabled or s.anisotropy_enabled or s.subsurf_scatter_enabled or s.refraction_enabled: return "special light"
	if s.ao_enabled or s.heightmap_enabled or s.grow or s.next_pass != null or s.stencil_mode != BaseMaterial3D.STENCIL_MODE_DISABLED: return "extra layer"
	if s.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or s.fixed_size: return "billboard"
	if s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED and s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER: return "own fade"
	return ""

static func channel(c: BaseMaterial3D.TextureChannel) -> Vector4:
	match c:
		BaseMaterial3D.TEXTURE_CHANNEL_RED: return Vector4(1, 0, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_GREEN: return Vector4(0, 1, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_BLUE: return Vector4(0, 0, 1, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_ALPHA: return Vector4(0, 0, 0, 1)
	return Vector4(1, 1, 1, 0) / 3.0

func _shader(defs: String) -> Shader:
	if _shaders.has(defs): return _shaders[defs]
	var code := "shader_type spatial;\nrender_mode %s;\n" % ("cull_disabled" if defs.contains("TWO") else "cull_back")
	for d in defs.split(" ", false): code += "#define %s\n" % d
	var sh := Shader.new(); sh.code = code + "#include \"%s\"\n" % CODE
	_shaders[defs] = sh
	return sh

# ------------------------------------------------------------------ the fine textures (r shade, g b slope, a gloss)
func _draw_all() -> void:
	for k: String in _imgs: if _imgs[k] == null: _imgs[k] = draw(k)

static func _noise(seed_: int, freq: float, oct: int, type := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedByteArray:
	var n := FastNoiseLite.new(); n.seed = seed_; n.frequency = freq; n.noise_type = type; n.fractal_octaves = oct
	var im := n.get_seamless_image(PX, PX, false, false, 0.15, true); im.convert(Image.FORMAT_L8)
	return im.get_data()

static func draw(kind: String) -> Image:
	var h := PackedFloat32Array(); h.resize(PX * PX)      # height
	var sh := PackedFloat32Array(); sh.resize(PX * PX)    # shade
	var grit := kind == "grit"
	var a := _noise(5 if grit else 41, 0.012, 5)
	var b := _noise(17 if grit else 53, 0.11, 2)
	var c := _noise(29 if grit else 67, 0.06 if grit else 0.03, 1, FastNoiseLite.TYPE_CELLULAR)
	if kind == "plate": U567.plate(h, sh, a, b)
	else: for i in PX * PX:
		var x := a[i] / 255.0 - 0.5; var y := b[i] / 255.0 - 0.5; var z := c[i] / 255.0
		if grit:
			h[i] = x * 1.4 + y * 0.55 - maxf(0.0, 0.3 - z) * 1.2      # grain with pits
			sh[i] = x * 0.75 + y * 0.45 - maxf(0.0, 0.3 - z) * 0.8
		else:
			h[i] = x * 0.35 + y * 0.35 - maxf(0.0, 0.12 - z) * 2.5    # orange peel, a few chips
			sh[i] = x * 0.55 + y * 0.22 - maxf(0.0, 0.12 - z) * 2.0
	if kind == "paint":                                                # hairline scratches, mostly along one way
		var rng := RandomNumberGenerator.new(); rng.seed = 496
		for k in 90:
			var p := Vector2(rng.randf(), rng.randf()) * PX; var an := rng.randf_range(-0.35, 0.35) + (PI * 0.5 if k % 4 == 0 else 0.0)
			var d := Vector2(cos(an), sin(an)); var len_ := rng.randf_range(15, 110); var amt := rng.randf_range(0.12, 0.4)
			for j in int(len_):
				var q := p + d * j
				var at := posmod(int(q.y), PX) * PX + posmod(int(q.x), PX)
				var f := amt * sin(PI * j / len_)
				h[at] -= f; sh[at] += f * 0.7
	var mean := 0.0
	for v in sh: mean += v
	mean /= PX * PX
	var out := PackedByteArray(); out.resize(PX * PX * 4)
	for y in PX:
		var up := posmod(y - 1, PX) * PX; var dn := posmod(y + 1, PX) * PX; var row := y * PX
		for x in PX:
			var i := row + x
			var s := sh[i] - mean
			out[i * 4] = clampi(roundi(127.5 + s * 255.0), 0, 255)
			out[i * 4 + 1] = clampi(roundi(127.5 + (h[row + posmod(x - 1, PX)] - h[row + posmod(x + 1, PX)]) * 255.0), 0, 255)
			out[i * 4 + 2] = clampi(roundi(127.5 + (h[up + x] - h[dn + x]) * 255.0), 0, 255)
			out[i * 4 + 3] = clampi(roundi(127.5 - s * 200.0), 0, 255)      # worn, lighter spots are smoother
	var im := Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, out)
	im.generate_mipmaps()
	return im
