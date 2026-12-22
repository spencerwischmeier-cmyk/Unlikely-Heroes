extends Node
## tower514 (level 1, PC): the 150 far towers (docks/sky.gd _towers) stand through three flat cloud layers (sky.gd's thin
## ones at y -62 and -95, below84's cloud floor at -135). Each showed a ruler-straight cut where it met one: solid above
## the line, faint or gone below it, so from every railing they read as cans hovering over the cloud.
## Here cloud climbs each tower 18-30 m above the line: one open sleeve per tower and layer, drawn with the layer's own
## shader and settings, so right at the line sleeve and layer have the same colour and cover and the line is gone. A
## second, wider and thinner sleeve is the cloud heaped against the tower.
## Three multimeshes (one per layer), no light. The shaders are made from the layers' live text (sky429 changes it after
## the level starts); a layer whose text no longer fits is left alone and the log says so.
## `--no-tower514` leaves it out, `--tower514-log` prints what it did.

const Flake := preload("res://scripts/level/flake265/flake265.gd")
const RISE := 18.0            # how far cloud climbs a tower, metres
const SIDES := 20

const VERT_OLD := "void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }"
const VERT_NEW := "varying vec2 t514;\nvarying float t514_seed;\nvoid vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; t514 = UV; t514_seed = dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.71)); }"
# UV.x = which sleeve (0 tight, 1 wide), UV.y = height on it (0 at the plane, 1 at the top)
const TAIL := """
	float t514_n = fbm(vec2(atan(NORMAL_W.x, NORMAL_W.z) * 1.6 + t514_seed, wpos.y * 0.09 - TIME * 0.02) + t514_seed);
	float t514_h = t514.y + (t514_n - 0.5) * 0.9 * smoothstep(0.0, 0.25, t514.y);
	float t514_w = 1.0 - smoothstep(0.05, 0.8, t514_h);
	t514_w *= 1.0 - smoothstep(0.8, 1.0, t514.y);
	float t514_face = abs(dot(normalize(NORMAL), VIEW));
	t514_w *= mix(1.0, smoothstep(0.0, 0.3, t514.y) * smoothstep(0.1, 0.75, t514_face) * 0.7, t514.x);
	ALPHA *= t514_w;
}
"""
var log_on := OS.get_cmdline_user_args().has("--tower514-log")

var _sea: ShaderMaterial          # below84's cloud floor (its haze and sun side change during play)
var _own: ShaderMaterial
var _t := 0.0

func _ready() -> void:
	set_process(false)
	_go()

## below84 keeps the cloud floor's haze and sun side up to date; its sleeves follow
func _process(dt: float) -> void:
	_t += dt
	if _t < 0.25: return
	_t = 0.0
	for k: StringName in [&"haze", &"sun_dir"]:
		var v = _sea.get_shader_parameter(k)
		if v != null and v != _own.get_shader_parameter(k): _own.set_shader_parameter(k, v)

func _go() -> void:
	await Flake.wait(self, 1.5)              # sky429 rewrites the thin layers' shader (it retries every 0.5 s)
	if not is_inside_tree(): return
	var sw := get_parent().find_child("SkyWorld", false, false) as Node3D
	if sw == null or not sw.has_meta("towers"): print("[tower514] no towers found, nothing built"); return
	var layers := []
	for c in sw.get_children():
		if c is MeshInstance3D and c.mesh is PlaneMesh and c.material_override is ShaderMaterial: layers.append(c)
	var b84 := get_parent().find_child("Below84", false, false)
	var sea := b84.get_node_or_null("Sea") as MeshInstance3D if b84 else null
	if sea and sea.material_override is ShaderMaterial: layers.append(sea)
	var mesh := _sleeves()
	for p: MeshInstance3D in layers:
		var own := _material(p.material_override)
		if own == null: print("[tower514] ", p.get_path(), ": its shader has changed, left alone"); continue
		var y: float = (sw.global_transform.affine_inverse() * p.global_position).y
		var xs := _at(sw.get_meta("towers"), y, RISE * (1.7 if p == sea else 1.0))
		if xs.is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xs.size()
		for i in xs.size(): mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = own; mi.name = "TowerCloud%d" % int(-y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if p == sea:
			own.render_priority = p.material_override.render_priority + 1      # right after the floor, before everything else see-through
			_sea = p.material_override; _own = own
		else: mi.sorting_offset = 40.0                                         # after its layer
		sw.add_child(mi)
		if log_on: print("[tower514] layer y ", y, ": ", xs.size(), " towers")
	set_process(_sea != null)

## every tower that crosses height y: its place and radius there
func _at(lists: Array, y: float, rise: float) -> Array:
	var out := []
	for k in lists.size():
		for it in lists[k]:
			var t: Transform3D = it[0]
			var h := t.basis.y.length(); var b := t.origin.y - h * 0.5
			if y < b or y >= b + h: continue
			var r := t.basis.x.length() * (1.0 if k == 0 else lerpf(1.0, 0.8, (y - b) / h))      # the setbacks taper
			out.append(Transform3D(Basis.from_scale(Vector3(r, rise, r)), Vector3(t.origin.x, y, t.origin.z)))
	return out

func _material(src: ShaderMaterial) -> ShaderMaterial:
	var code := src.shader.code
	var end := code.rfind("}")
	if not code.contains(VERT_OLD) or not code.contains("float fbm(vec2 p)") or not code.contains("ALPHA =") or end < 0: return null
	code = code.substr(0, end) + TAIL.replace("NORMAL_W", "t514_nw")
	code = code.replace(VERT_OLD, VERT_NEW.replace("varying float t514_seed;", "varying float t514_seed;\nvarying vec3 t514_nw;").replace("t514 = UV;", "t514 = UV; t514_nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;"))
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(code)   # o618: one object a text
	var m := ShaderMaterial.new(); m.shader = sh
	for u in src.shader.get_shader_uniform_list():
		var v = src.get_shader_parameter(u.name)
		if v != null: m.set_shader_parameter(u.name, v)
	return m

func _sleeves() -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for s in 2:
		for i in SIDES:
			for e in 2:
				var a := TAU * float(i + e) / SIDES; var d := Vector3(cos(a), 0, sin(a))
				for k in 2:
					# the towers have 16 sides, so the tight sleeve stands 3 % off to clear their corners
					var r: float = 1.03 if s == 0 else lerpf(1.45, 1.15, float(k))
					v.append(d * r + Vector3(0, k * (1.0 if s == 0 else 0.7), 0)); n.append(d); uv.append(Vector2(s, k))
			var o := (s * SIDES + i) * 4
			ix.append_array([o, o + 1, o + 2, o + 2, o + 1, o + 3])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
