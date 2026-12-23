extends Node
## f1007: thin bars and glowing strips in the joined batches (deck edges, rails, struts) stay whole lines far off on the PC when
## nothing blends frames, as on the LOW preset (FXAA). aa280, img495 and g630 hold single pieces, prop batches and joined props at a
## pixel, but not what zzz_batcher joins, nor anything that glows: past 60 m the piers' edges broke into dashes that crawl.
## With TAA (MEDIUM, HIGH, ULTRA) or FSR 2 nothing is read, added or swapped: those draw as before.
## zzz_batcher asks takes() for a batch and rods() on its worker, so nothing is read back from the card; once the other line
## passes are done, this node swaps the looks on the RenderingServer (scripts still read the originals) and follows the
## glowing ones' own colour and strength, so an outage or a flicker shows as before. Anti-aliasing changed in play: on -> off
## takes effect with the next level load, off -> on at once.
## `--no-f1007` = off, `--f1007-log` prints what was done, `--f1007-force` runs it on any renderer. Report: manager/f1007/report.md.
const I495 := preload("res://scripts/level/img495/img495.gd")
const G630 := preload("res://scripts/level/g630/g630.gd")
const Thin := preload("res://scripts/level/g630/g630_thin.gd")
const Device := preload("res://scripts/device.gd")
const LOOK := preload("res://scripts/level/f1007/f1007_glow.gdshader")
const MARK := &"f1007"
const MOST := 30000              # corners: bigger batches are ground and rock
static var _args := OS.get_cmdline_user_args()
static var log_on := _args.has("--f1007-log")
var stats := {glowing = 0, painted = 0, left = 0, materials = 0, ms = 0.0, worst = 0.0}
var _t := 0.0
var _todo := []
var _glows: Array = []           # [the strip's own material, its copy, colour, strength, paint]
var _looks := {}                 # material id -> [it, its copy or null]
var _keep: Array[ShaderMaterial] = []
var _hold := -1.0

static func wanted() -> bool:
	if _args.has("--no-f1007"): return false
	if _args.has("--f1007-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

## frames are blended: thin things come out whole without help
static func blended(vp: Viewport) -> bool:
	return vp.use_taa or vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2

## for zzz_batcher, on the main thread: is this batch worth looking through?
static func takes(m: Material, vp: Viewport) -> bool:
	var s := m as StandardMaterial3D
	return s != null and wanted() and not blended(vp) and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL

## for zzz_batcher, on its worker: notes the way out from each thin piece's middle in CUSTOM0. True if there was one.
static func rods(arr: Array) -> bool:
	if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > MOST or arr[Mesh.ARRAY_CUSTOM0] != null: return false
	var f := Thin.find(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_INDEX])
	if f.is_empty(): return false
	arr[Mesh.ARRAY_CUSTOM0] = f[0]
	return true

func _process(dt: float) -> void:
	_t += dt
	var t0 := Time.get_ticks_usec()
	if _hold < 0.0:                      # after the other line passes
		var g := get_parent().get_node_or_null("G630")
		if _t < 6.0 or (_t < 200.0 and g != null and g.is_processing()): return
		var b := get_parent().get_node_or_null("StaticBatches")
		if b != null: for c in b.get_children(): if c.has_meta(MARK): _todo.append(c)
		if _todo.is_empty():
			if log_on: print("[f1007] nothing to hold (frames blended: %s)" % blended(get_viewport()))
			set_process(false); return
		_hold = 0.0
	elif not _todo.is_empty():
		while not _todo.is_empty() and Time.get_ticks_usec() - t0 < 1000:
			var g = _todo.pop_back()
			if is_instance_valid(g): _dress(g)
		if _todo.is_empty() and log_on: print("[f1007] done at %.0f s: %s" % [_t, stats])
	_follow()
	var us := Time.get_ticks_usec() - t0
	if not _todo.is_empty(): stats.ms += us / 1000.0; stats.worst = maxf(stats.worst, us / 1000.0)

## whether frames are blended now, and the glowing strips' own colours
func _follow() -> void:
	var p := 0.0 if blended(get_viewport()) else 1.0
	if p != _hold:
		_hold = p
		for m: ShaderMaterial in _keep: m.set_shader_parameter("g630_min", p)
	for h: Array in _glows:
		var s: StandardMaterial3D = h[0]
		var e: float = s.emission_energy_multiplier if s.emission_enabled else 0.0
		if e != h[3]: h[3] = e; h[1].set_shader_parameter("energy", e)
		if s.emission != h[2]: h[2] = s.emission; h[1].set_shader_parameter("glow", s.emission)
		if s.albedo_color != h[4]: h[4] = s.albedo_color; h[1].set_shader_parameter("albedo", s.albedo_color)

func _dress(g: MeshInstance3D) -> void:
	var src: Material = g.material_override
	if src == null and g.mesh != null and g.mesh.get_surface_count() == 1: src = g.get_active_material(0)
	var s := src as StandardMaterial3D
	if s == null: stats.left += 1; return
	var id := s.get_instance_id()
	if not _looks.has(id): _looks[id] = [s, _glow(s) if s.emission_enabled else _paint(s, g)]
	var m: ShaderMaterial = _looks[id][1]
	if m == null: stats.left += 1; return
	if g.material_override: RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid())
	else: RenderingServer.instance_set_surface_override_material(g.get_instance(), 0, m.get_rid())
	preload("res://scripts/level/o631/o631_rs.gd").tell(g, m)
	if s.emission_enabled: stats.glowing += 1
	else: stats.painted += 1

## a glowing strip's values for f1007_glow.gdshader (null: it has something that shader doesn't draw)
func _glow(s: StandardMaterial3D) -> ShaderMaterial:
	if s.emission_texture != null or s.emission_operator != BaseMaterial3D.EMISSION_OP_ADD: return null
	var bare := s.duplicate() as StandardMaterial3D; bare.emission_enabled = false
	var m := I495.thin_copy(bare)
	if m == null: return null
	m.shader = LOOK
	m.set_shader_parameter("glow", s.emission); m.set_shader_parameter("energy", s.emission_energy_multiplier)
	_glows.append([s, m, s.emission, s.emission_energy_multiplier, s.albedo_color])
	return _made(m)

## a painted bar: g630's look of its material, as a copy of our own
func _paint(s: StandardMaterial3D, g: Node) -> ShaderMaterial:
	var by := get_parent().get_node_or_null("G630")
	var held: ShaderMaterial = by._hold(s, g) if by != null else null
	return _made(held.duplicate()) if held != null else null

func _made(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("g630_min", _hold)
	_keep.append(m); stats.materials += 1
	return m
