extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## plat173: new top surfaces for the floating and moving platforms (Spencer, 9 Dec: "bland floors"). Each platform
## keeps its mesh box, collider, size, path and timing; the visible box is replaced by a slab
## whose top is exactly the collider top: a textured interior plus a flat edge frame (stripes or a solid trim) so
## the landing spot reads clearly. Materials are shared per kind (plat173_tex.gd builds the small seamless textures).
##   kinds: cargo (worn riveted orange steel, hazard frame) cargo lift, grate (open grating over a lit drop) mast lift,
##   chevron (painted deck with direction chevrons) causeway slider, planks_pallet yard pallet, hull (patched
##   hull plate) junkyard lift, scrap (welded rust patchwork) junk ledges, planks_drift gull nest, tread (diamond
##   plate) catch ledge, perf (perforated plate) mast ledges, stone (mossy cut stone) Pigeon Park pad, planks_dock
##   (tarred deck) junkyard float. `--no-plat173` leaves it all out; `--plat173-shots=<prefix>` still tool
##   (works with the flag off too, for before shots).
const M := preload("res://scripts/mats.gd")
const N558 := preload("res://scripts/level/norm558/norm558.gd")
const T := preload("res://scripts/level/plat173/plat173_tex.gd")
const SLAB := 0.04
const FRAME := 0.2
var L: Node3D
var enabled := true
var _done := {}
var _tick := 0.0
static var _mats := {}

## kind: { metal, rough, emit, trim: Color, stripe: bool }
const KINDS := {
	cargo = { metal = 0.15, rough = 0.7, dim = 0.8, trim = Color(1.0, 0.78, 0.1), stripe = true },
	grate = { metal = 0.1, rough = 0.7, dim = 0.65, trim = Color(0.3, 0.9, 1.0), stripe = true, emit = 0.35 },
	chevron = { metal = 0.0, rough = 0.7, dim = 0.8, trim = Color(0.9, 0.95, 1.0), stripe = false },
	planks_pallet = { metal = 0.0, rough = 0.85, dim = 0.85, trim = Color(0.4, 0.27, 0.17), stripe = false },
	hull = { metal = 0.1, rough = 0.8, dim = 0.8, trim = Color(0.95, 0.5, 0.15), stripe = true },
	scrap = { metal = 0.1, rough = 0.85, dim = 0.85, trim = Color(0.32, 0.19, 0.11), stripe = false },
	planks_drift = { metal = 0.0, rough = 0.9, trim = Color(0.46, 0.43, 0.38), stripe = false },
	tread = { metal = 0.1, rough = 0.7, dim = 0.6, trim = Color(0.92, 0.95, 1.0), stripe = true },
	perf = { metal = 0.1, rough = 0.7, dim = 0.6, trim = Color(0.2, 0.26, 0.33), stripe = false, emit = 0.4 },
	stone = { metal = 0.0, rough = 0.9, dim = 0.72, trim = Color(0.88, 0.85, 0.77), stripe = false },
	planks_dock = { metal = 0.0, rough = 0.9, dim = 0.8, trim = Color(0.11, 0.1, 0.1), stripe = false },
}

static func top_mat(kind: String) -> StandardMaterial3D:
	var key := "top_" + kind
	if _mats.has(key): return _mats[key]
	var d: Dictionary = KINDS[kind]
	var t := T.tex(kind)
	var dim: float = d.get("dim", 0.8)
	var m := M.std(Color(dim, dim, dim), d.metal, d.rough)
	m.albedo_texture = t.a
	m.normal_enabled = true; m.normal_texture = t.n; m.normal_scale = 1.0
	if t.has("e"):
		m.emission_enabled = true; m.emission_texture = t.e; m.emission = Color.WHITE
		m.emission_energy_multiplier = d.get("emit", 0.7)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

static func trim_mat(kind: String) -> StandardMaterial3D:
	var key := "trim_" + kind
	if _mats.has(key): return _mats[key]
	var d: Dictionary = KINDS[kind]
	var m: StandardMaterial3D
	if d.stripe:
		var t := T.tex("stripe")
		m = M.std(d.trim, 0.3, 0.6)
		m.albedo_texture = t.a
		m.normal_enabled = true; m.normal_texture = t.n
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		m = M.surface("paint", d.trim, 0.25, 0.7, 1.0, false)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv: Callable) -> void:
	for p in ([a, b, c, a, c, d] if not N558.ON or N558.face(a, b, c, n) else [a, c, b, a, d, c]):
		st.set_normal(n); st.set_uv(uv.call(p)); st.add_vertex(p)

## the slab for a box of `size` (its top at +size.y/2): interior, frame, sides
static func slab(kind: String, size: Vector3) -> ArrayMesh:
	var hx := size.x * 0.5; var hz := size.z * 0.5
	var yt := size.y * 0.5; var yb := -yt
	var w := FRAME
	var tile: float = T.TILE[kind]
	if kind == "chevron": tile = (size.x - 2.0 * w) * 0.5
	var up := Vector3.UP
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	# interior (uv in tiles from the inner corner)
	st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(top_mat(kind))
	var ix := hx - w; var iz := hz - w
	_quad(st, Vector3(-ix, yt, -iz), Vector3(ix, yt, -iz), Vector3(ix, yt, iz), Vector3(-ix, yt, iz), up,
		func(p: Vector3): return Vector2((p.x + ix) / tile, (p.z + iz) / tile))
	st.generate_tangents(); st.commit(mesh)
	# frame: four strips
	var ts: float = T.TILE["stripe"]
	var fuv := func(p: Vector3): return Vector2(p.x / ts, p.z / ts)
	st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(trim_mat(kind))
	_quad(st, Vector3(-hx, yt, -hz), Vector3(hx, yt, -hz), Vector3(hx, yt, -iz), Vector3(-hx, yt, -iz), up, fuv)
	_quad(st, Vector3(-hx, yt, iz), Vector3(hx, yt, iz), Vector3(hx, yt, hz), Vector3(-hx, yt, hz), up, fuv)
	_quad(st, Vector3(-hx, yt, -iz), Vector3(-ix, yt, -iz), Vector3(-ix, yt, iz), Vector3(-hx, yt, iz), up, fuv)
	_quad(st, Vector3(ix, yt, -iz), Vector3(hx, yt, -iz), Vector3(hx, yt, iz), Vector3(ix, yt, iz), up, fuv)
	st.generate_tangents(); st.commit(mesh)
	# sides
	st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(trim_mat(kind))
	var suv := func(p: Vector3): return Vector2((p.x + p.z) / ts, p.y / ts)
	_quad(st, Vector3(-hx, yt, -hz), Vector3(hx, yt, -hz), Vector3(hx, yb, -hz), Vector3(-hx, yb, -hz), Vector3(0, 0, -1), suv)
	_quad(st, Vector3(hx, yt, hz), Vector3(-hx, yt, hz), Vector3(-hx, yb, hz), Vector3(hx, yb, hz), Vector3(0, 0, 1), suv)
	_quad(st, Vector3(-hx, yt, hz), Vector3(-hx, yt, -hz), Vector3(-hx, yb, -hz), Vector3(-hx, yb, hz), Vector3(-1, 0, 0), suv)
	_quad(st, Vector3(hx, yt, -hz), Vector3(hx, yt, hz), Vector3(hx, yb, hz), Vector3(hx, yb, -hz), Vector3(1, 0, 0), suv)
	_quad(st, Vector3(-hx, yb, -hz), Vector3(-hx, yb, hz), Vector3(hx, yb, hz), Vector3(hx, yb, -hz), Vector3(0, -1, 0), suv)
	st.generate_tangents(); st.commit(mesh)
	return mesh

## swap the top of box mesh instance `mi` for the slab of `kind`
static func apply(mi: MeshInstance3D, kind: String) -> void:
	if mi.has_meta("plat173") or not (mi.mesh is BoxMesh): return
	mi.set_meta("plat173", kind)
	# the old box stays (colliders hang off it, other scripts read its mesh) but is hidden; the slab sibling is the
	# whole visible body: textured top, frame, sides and underside
	var sl := MeshInstance3D.new(); sl.name = "Plat173Body"; sl.mesh = slab(kind, (mi.mesh as BoxMesh).size)
	sl.transform = mi.transform
	sl.position.y += 0.012   # a lift can slide level with a deck and a pad can sit on the ground: no z-fight
	if preload("res://scripts/level/vfix499/vfix499.gd").ON:      # vfix499: wet patches lie 12 mm up too, and a lift can stand flush against a deck's side
		sl.position.y += 0.004
		var sz := (mi.mesh as BoxMesh).size
		sl.scale *= Vector3(1.0 - 0.008 / maxf(sz.x, 0.1), 1.0, 1.0 - 0.008 / maxf(sz.z, 0.1))
	mi.get_parent().add_child(sl)
	mi.visible = false
	_home.call_deferred(sl, mi)

## yard501: this runs before the Spread pass moves the areas, so the slab follows its box once the level is built
static func _home(sl, mi) -> void:
	if is_instance_valid(sl) and is_instance_valid(mi): preload("res://scripts/level/yard501/yard501.gd").home(sl, mi)

static var _tcache: Array = []
static var _tdone := false
## every target: { mi, kind, name, gpos, size }. The ledges and pads are found once (the phone batcher later merges
## their loose cylinders away); movers are looked up fresh (the story's cargo lift appears late).
static func find_targets(L: Node3D) -> Array:
	var out := []
	for m in L.movers:
		if F1167.ON and not is_instance_valid(m.body): continue
		var bi: MeshInstance3D = null
		for c in m.body.get_children():
			if c is MeshInstance3D and c.mesh is BoxMesh and (c.mesh as BoxMesh).size.y > 0.3: bi = c; break
		if bi == null: continue
		var id: String = m.id
		var k := "chevron"
		match id:
			"yard_pallet": k = "planks_pallet"
			"junk_lookout": k = "hull"
			"mast_lift": k = "grate"
			"cargo_lift": k = "cargo"
		out.append({ mi = bi, kind = k, name = "lift_" + (id if id != "" else "causeway"), size = (bi.mesh as BoxMesh).size })
	if preload("res://scripts/level/reload410/reload410.gd").new_level("plat173", L): _tdone = false; _tcache.clear()   # reload410: a new level (Quit to Title) finds its own ledges
	if not _tdone:
		_tdone = true
		for c in L.get_children():
			if not (c is MeshInstance3D and c.mesh is CylinderMesh and (c.mesh as CylinderMesh).radial_segments == 6): continue
			var ch: float = (c.mesh as CylinderMesh).height
			var pad := absf(ch - 2.2) < 0.01
			if not pad and absf(ch - 1.2) > 0.01: continue
			for b in L.get_children():
				if not (b is MeshInstance3D and b.mesh is BoxMesh): continue
				var sz: Vector3 = (b.mesh as BoxMesh).size
				if sz.y < 0.4 or sz.y > 0.7 or absf(b.position.x - c.position.x) > 0.01 or absf(b.position.z - c.position.z) > 0.01: continue
				if absf(b.position.y - c.position.y - (1.7 if pad else 1.1)) > 0.5: continue
				var p: Vector3 = b.position
				var k := "perf"
				if pad: k = "stone" if p.z < 90.0 else "planks_dock"
				elif p.z > 45.0: k = "scrap"
				elif p.x < -30.0: k = "planks_drift"
				elif sz.x > 4.0: k = "tread"
				_tcache.append({ mi = b, kind = k, name = ("pad_" if pad else "ledge_") + k + "_%d_%d" % [int(p.x), int(p.z)], size = sz, gpos = b.global_position })
				break
	return out + _tcache

func _ready() -> void:
	enabled = not OS.get_cmdline_user_args().has("--no-plat173")
	if enabled: _scan()

func _scan() -> void:
	for t in find_targets(L):
		if not is_instance_valid(t.mi) or _done.has((t.mi as Object).get_instance_id()): continue
		_done[(t.mi as Object).get_instance_id()] = true
		apply(t.mi, t.kind)

## movers that appear later (the story's cargo lift) are caught here
func _process(dt: float) -> void:
	if not enabled: return
	_tick += dt
	if _tick < 2.0: return
	_tick = 0.0
	_scan()
