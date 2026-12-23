extends Node
## front503 (`--no-front503` = off; PC only, nothing built on phones or the web): front502's rooms for the windows that are part of a
## model: Vesk's shack, the station office and the kiosks at the mast, the site office, the canteen, the docks warehouses and the
## market houses. Those panes were flat boxes of one glowing (or dead black) colour that blow out to plain yellow or white.
## The pane's own triangles are copied 8 mm out with front502.gdshader on them, so an arched or a round pane keeps its shape and the
## model's own frame stays the frame. The old pane stays behind it: its light and what lights226 does to it are as before.
##   kit()    routes_look.gd / market_look.gd kit(): one more surface on the kit's mesh, so every placed copy has it
##   build()  late area file: the shack (one painted Meshy mesh; its panes are found by place) and the node that follows the lamps
const Device := preload("res://scripts/device.gd")
const G936 := preload("res://scripts/level/g936/g936.gd")
const LIFT := 0.008
const BOOST := 4.0
# kit -> pane material -> [kind (0 shop, 0.5 home), light, bars (1 = add a cross of glazing bars; the model has none)]
const KITS := {
	"ms_office": { "k_glow_ffd49a": [0.5, 1.8, 1.0] },
	"ms_kiosk": { "k_glow_ffe2b0": [0.0, 1.6, 0.0] },
	"dk_wh_front_a": { "k_glow_ffcf80": [0.5, 1.8, 0.0] },
	"dk_wh_front_b": { "k_glow_ffcf80": [0.5, 1.8, 0.0] },
	"yd_canteen": { "k_paint_2a1e18": [0.0, 1.6, 0.0] },       # (a dark board covers its glowing pane)
	"yd_site_office": { "k_glow_ffd9a0": [0.5, 1.8, 0.0] },
	"mk_house_a": { "k_glow_ffb060": [0.5, 2.2, 0.0] },
	"mk_house_b": { "k_glow_ffb060": [0.5, 2.2, 0.0] },
	"mk_house_c": { "k_glow_ffb060": [0.5, 2.2, 0.0] },
	"mk_house_d": { "k_glow_ffb060": [0.5, 2.2, 0.0] },
}
# the shack's panes in the model's own units: box, which way they face, kind, light, bars (the round window's four panes are one room)
const SHACK := [
	[AABB(Vector3(-0.38, -0.16, 0.43), Vector3(0.28, 0.265, 0.02)), Vector3(0, 0, 1), 0.5, 1.8, 0.5],
	[AABB(Vector3(0.085, -0.622, 0.432), Vector3(0.234, 0.357, 0.022)), Vector3(0, 0, 1), 0.5, 1.8, 0.0],
	[AABB(Vector3(-0.358, -0.566, 0.445), Vector3(0.226, 0.133, 0.01)), Vector3(0, 0, 1), 0.5, 1.8, 0.0],
	[AABB(Vector3(-0.328, -0.424, 0.445), Vector3(0.17, 0.158, 0.01)), Vector3(0, 0, 1), 0.5, 1.8, 0.0],
	[AABB(Vector3(-0.774, -0.452, 0.047), Vector3(0.02, 0.218, 0.175)), Vector3(-1, 0, 0), 0.5, 1.8, 0.0],
	[AABB(Vector3(0.847, -0.442, 0.057), Vector3(0.019, 0.208, 0.157)), Vector3(1, 0, 0), 0.5, 1.8, 0.0],
]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-front503")
static var _follow: Array = []      # [the pane's old material, its energy when built, the new material]
static var _mats := {}              # material name -> ShaderMaterial

var _t := 0.0

static func _on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

static func _mat_for(name_: String, src: Material) -> ShaderMaterial:
	if _mats.has(name_): return _mats[name_]
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/front502/front502.gdshader")
	m.set_shader_parameter("boost", BOOST)
	if G936.ON and name_ == G936.DARK: m.set_shader_parameter("warm", G936.COOL); m.set_shader_parameter("glare", G936.GLARE)
	_mats[name_] = m
	var b := src as BaseMaterial3D
	if b and b.emission_enabled and b.emission_energy_multiplier > 0.01: _follow.append([b, b.emission_energy_multiplier, m])
	return m

## names[i] = the model's own name for surface i of `am` (the kits swap the materials for the game's)
static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	var k := path.get_file().get_basename()
	if not KITS.has(k) or not _on(): return
	var todo: Dictionary = G936.kit(KITS[k], k)
	for s in mini(names.size(), am.get_surface_count()):
		var nm := String(names[s])
		if not todo.has(nm): continue
		var o: Array = todo[nm]
		var out := _new()
		var tris := _tris(am.surface_get_arrays(s))
		for pane: PackedVector3Array in _pieces(tris):
			var bb := _box(pane)
			var n := Vector3(0, 0, 1) if bb.size.z < bb.size.x else Vector3(1, 0, 0)
			_face(out, pane, bb, n, o[0], o[1], 0.5 if o[2] > 0.5 else 0.0)
			_face(out, pane, bb, -n, o[0], o[1], 0.5 if o[2] > 0.5 else 0.0)       # (the side in the wall is never seen)
		_commit(am, out, _mat_for(nm, am.surface_get_material(s)))

static func build(L: Node) -> void:
	if not _on(): return
	var n := new(); n.name = "Front503"
	L.add_child(n)
	for h in L.find_children("J_shack*", "Node3D", true, false): shack(h)
	print("[front503] %d pane materials, %d greenhouses" % [_mats.size(), G936.greenhouse(L)])

## h = what junk_kit.place() made: a holder with the scaled model in it
static func shack(h: Node3D) -> void:
	if not _on(): return
	for c in h.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0: continue
		var tris := _tris(mi.mesh.surface_get_arrays(0))
		var k := mi.global_transform.basis.get_scale().x
		var out := _new()
		for q: Array in SHACK:
			var pane := PackedVector3Array()
			for t in range(0, tris.size(), 3):
				var a := tris[t]; var b := tris[t + 1]; var d := tris[t + 2]
				var bb: AABB = q[0]
				if not (bb.has_point(a) and bb.has_point(b) and bb.has_point(d)): continue
				var up: float = (d - a).cross(b - a).normalized().dot(q[1])
				if up > 0.85: pane.append_array([a, b, d])
				elif G648 and up < -0.85: pane.append_array([a, d, b])      # (painted on its back: the model draws both sides)
			if G648 and q[4] < 0.25: pane = _level(pane, q[1])
			if not pane.is_empty(): _face(out, pane, _box(pane), q[1], q[2], q[3], q[4], k)
		var am := ArrayMesh.new()
		_commit(am, out, _mat_for("shack", null))
		if am.get_surface_count() == 0: return
		var f := MeshInstance3D.new(); f.name = "Panes503"; f.mesh = am
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.add_child(f)
		return

## g648 (`--no-g648` = off): a pane of the shack that is dented, or has a triangle facing in, let wedges of its old yellow paint
## through the room. The whole pane lies in one plane now, at its outermost point.
static var G648 := not OS.get_cmdline_user_args().has("--no-g648")
static func _level(p: PackedVector3Array, n: Vector3) -> PackedVector3Array:
	var top := -INF
	for v in p: top = maxf(top, v.dot(n))
	var out := PackedVector3Array()
	for v in p: out.append(v + n * (top - v.dot(n)))
	return out

static func _tris(arr: Array) -> PackedVector3Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_INDEX] == null or (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty(): return v
	var out := PackedVector3Array()
	for i: int in arr[Mesh.ARRAY_INDEX]: out.append(v[i])
	return out

static func _box(p: PackedVector3Array) -> AABB:
	var bb := AABB(p[0], Vector3.ZERO)
	for v in p: bb = bb.expand(v)
	return bb

## the surface's separate boxes: triangles whose bounds touch belong together
static func _pieces(tris: PackedVector3Array) -> Array:
	var list: Array = []       # [AABB, triangles]
	for t in range(0, tris.size(), 3):
		var p := tris.slice(t, t + 3)
		var bb := _box(p).grow(0.01)
		var i := 0
		while i < list.size():
			if (list[i][0] as AABB).intersects(bb):
				bb = bb.merge(list[i][0]); p.append_array(list[i][1]); list.remove_at(i); i = 0
			else: i += 1
		list.append([bb, p])
	return list.map(func(e): return e[1])

static func _new() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray()]

## the pane's triangles that face n, 8 mm out; UV over the pane's own bounds, UV2 its size in metres; bars: COLOR.a (see the shader)
static func _face(out: Array, pane: PackedVector3Array, bb: AABB, n: Vector3, kind: float, light: float, bars: float, scale_ := 1.0) -> void:
	var r := Vector3.UP.cross(n)
	var w := absf(bb.size.dot(r)); var h := bb.size.y
	if w < 0.01 or h < 0.01: return
	var c := bb.get_center()
	var seed_ := fposmod(c.x * 0.37 + c.y * 0.61 + c.z * 0.83, 1.0)
	for t in range(0, pane.size(), 3):
		var cr := (pane[t + 2] - pane[t]).cross(pane[t + 1] - pane[t])
		if cr.length() < 1e-7 or cr.normalized().dot(n) < 0.85: continue
		for i in 3:
			var p := pane[t + i]
			out[0].append(p + n * (LIFT / scale_)); out[1].append(n); out[2].append_array([r.x, r.y, r.z, 1.0])
			out[3].append(Vector2((p - c).dot(r) / w + 0.5, (p.y - bb.position.y) / h)); out[4].append(Vector2(w, h) * scale_)
			out[5].append(Color(kind, seed_, light / BOOST, bars))      # (a vertex colour stops at 1)

static func _commit(am: ArrayMesh, out: Array, m: Material) -> void:
	if (out[0] as PackedVector3Array).is_empty(): return
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = out[0]; a[Mesh.ARRAY_NORMAL] = out[1]; a[Mesh.ARRAY_TANGENT] = out[2]
	a[Mesh.ARRAY_TEX_UV] = out[3]; a[Mesh.ARRAY_TEX_UV2] = out[4]; a[Mesh.ARRAY_COLOR] = out[5]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(am.get_surface_count() - 1, m)
	preload("res://scripts/level/draw506/draw506.gd").keep_more(am, a, m)   # draw506

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	for e: Array in _follow:
		(e[2] as ShaderMaterial).set_shader_parameter("gain", (e[0] as BaseMaterial3D).emission_energy_multiplier / float(e[1]))
