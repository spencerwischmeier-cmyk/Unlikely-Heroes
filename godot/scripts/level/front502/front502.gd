extends Node
## front502 (`--no-front502` = off; PC only, nothing built on phones or the web): the plaza's shop fronts up close. Their windows were
## one flat glowing colour and their doors a black slab. Each gets a face drawn just in front of it (front502.gdshader): a frame with
## bars, glass that takes the sky's reflection, and a lit room behind it; doors get rails, a pane, a panel and a kick plate.
## The old pieces stay as they were (their light, their colliders, what lights226 does to them). One mesh, one draw call.
##   add()    plaza.gd bx(): notes a window or door box as it is made, before the plaza merges its boxes
##   build()  late area file: one mesh with all their faces
const Device := preload("res://scripts/device.gd")
## 26 mm: zfight240 grows pieces that lie flush by up to 24 mm, and one grown by 8 met its face exactly (flush590; `--no-flush590` = 8 mm)
static var LIFT: float = 0.008 if OS.get_cmdline_user_args().has("--no-flush590") else 0.026
const BASE := 1.5             # the "window" material's own energy (plaza.gd)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-front502")
static var _list: Array = []  # [transform, size, kind, light]

var _src: StandardMaterial3D
var _mat: ShaderMaterial
var _t := 0.0

static func add(mi: MeshInstance3D, size: Vector3, key: String) -> void:
	if not ON or not (key in ["window", "window_dim", "glass"]) or not mi.is_inside_tree(): return
	var w := maxf(size.x, size.z)
	var kind := 0.0
	if key == "glass":
		if size.y < 1.8 or w > 1.6 or w < 0.9: return        # (a sign's back board)
		kind = 1.0
	elif size.y < 1.25: kind = 0.5
	_list.append([mi.global_transform, size, kind, 0.55 if key == "window_dim" else (0.6 if key == "glass" else 1.0)])

static func build(L: Node) -> void:
	var list := _list
	_list = []
	if not ON or list.is_empty() or Device.tier() != "pc" or Device.lite(): return
	var n := new(); n.name = "Front502"
	L.add_child(n)
	n._make(list)

func _make(list: Array) -> void:
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var tg := PackedFloat32Array()
	var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var co := PackedColorArray(); var ix := PackedInt32Array()
	for k in list.size():
		var xf: Transform3D = list[k][0]; var s: Vector3 = list[k][1]
		var thin_x := s.x < s.z
		var w := s.z if thin_x else s.x
		for side: float in [1.0, -1.0]:              # both faces: the one in the wall is never seen
			var n := Vector3(side, 0, 0) if thin_x else Vector3(0, 0, side)
			var r := Vector3.UP.cross(n)
			var c := n * ((s.x if thin_x else s.z) * 0.5 + LIFT)
			var b := v.size()
			var wn := (xf.basis * n).normalized(); var wr := (xf.basis * r).normalized()
			for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				v.append(xf * (c + r * (q.x - 0.5) * w + Vector3.UP * (q.y - 0.5) * s.y))
				nr.append(wn); tg.append_array([wr.x, wr.y, wr.z, 1.0])
				uv.append(q); uv2.append(Vector2(w, s.y)); co.append(Color(list[k][2], fposmod(k * 0.381966, 1.0), list[k][3]))
			ix.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_TANGENT] = tg; a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = co; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mat = ShaderMaterial.new(); _mat.shader = preload("res://scripts/level/front502/front502.gdshader")
	var mi := MeshInstance3D.new(); mi.name = "Fronts"; mi.mesh = m; mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.set_meta("front502", true)             # (a note: the batcher leaves it alone)
	add_child(mi)
	_src = load("res://scripts/level/areas/plaza.gd").mat("window")
	print("[front502] %d windows and doors" % list.size())

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or _src == null: return
	_t = 0.25
	_mat.set_shader_parameter("gain", _src.emission_energy_multiplier / BASE)
