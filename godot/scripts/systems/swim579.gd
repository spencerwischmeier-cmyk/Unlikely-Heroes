extends Node
## swim579 (PC only, off with `--no-swim579`): rust, grime and metal grain that stay ON a moving part. The shared
## materials place their pattern by world position, so that neighbouring pieces do not repeat. On something that moves
## (lift decks, crane arms, the wind turbine) the thing slid through its own pattern. Each moving piece gets a copy of
## its material that places the same pattern by the piece's own shape.
##   Moving = under an AnimatableBody3D, or seen in another place in two looks at the level. A piece in view and near is
##   left until it is out of view, so nothing changes in front of the player.
##   Parts that may stand still through every look and move later: their root is in the group LATE (g1102, `--no-g1102`).
##   `--swim579-log` prints what was changed; `--swim579-test` also fails a piece that still swims (swim579_test.gd).
const Device := preload("res://scripts/device.gd")
const G750 := preload("res://scripts/level/g750/g750.gd")
const BUDGET := 400           # us a frame for walking the level
const LOOKS := 7              # how often the whole level is walked
const LOOK_GAP := 1.5         # s to the second look; every further gap is this much longer (some things pause for seconds)
const MOVED := 0.02           # m, or the same as a change of direction: less is a nudge (zfight240 and the like)
const NEAR := 30.0
const LATE := &"swim579_late"
const AT := "(MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;"
const OWN := "VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); // swim579"

static var copies := {}       # "<material id>|<scale>" -> the copy
static var shaders := {}      # source code -> Shader
static var worn: bool = not OS.get_cmdline_user_args().has("--no-t1111")
static var asked := {}        # material id -> by_world(), kept for one look
var on := true
var late := true              # g1102
var stack: Array[int] = []    # instance ids of nodes still to walk (nodes can be freed in between)
var last := {}                # instance id -> Transform3D at the last look
var due: Array[int] = []      # instance ids waiting to be out of view
var looks := 0
var wait := 3.0
var done := 0
var say := false
var most := 0             # us, the dearest frame of a walk

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	say = "--swim579-log" in args or "--swim579-test" in args
	on = not "--no-swim579" in args and Device.tier() == "pc"
	late = not "--no-g1102" in args
	set_process(on)
	if "--swim579-test" in args: add_child(load("res://scripts/level/swim579/swim579_test.gd").new())
	copies.clear()     # (a reload builds new materials)

func _process(dt: float) -> void:
	if stack.is_empty():
		wait -= dt
		if wait <= 0.0 and looks < LOOKS:
			asked.clear()
			var lv := get_tree().get_first_node_in_group("level")
			if lv == null and get_tree().current_scene: lv = get_tree().current_scene.get_node_or_null("Level")
			if lv: stack.append(lv.get_instance_id())
			wait = LOOK_GAP * (looks + 1)
	else:
		var t0 := Time.get_ticks_usec()
		while not stack.is_empty() and Time.get_ticks_usec() - t0 < BUDGET:
			var n := instance_from_id(stack.pop_back()) as Node
			if n == null or n is Skeleton3D or not n.is_inside_tree(): continue
			if n is MeshInstance3D: _look(n)
			for c in n.get_children(): stack.append(c.get_instance_id())
		most = maxi(most, Time.get_ticks_usec() - t0)
		if stack.is_empty():
			looks += 1
			if looks == LOOKS:
				last.clear()
				if say: print("[swim579] looked %d times: %d pieces changed, %d wait to be out of view, dearest frame %.2f ms" % [looks, done, due.size(), most / 1000.0])
	if not due.is_empty(): _one()
	elif looks >= LOOKS: set_process(false)

func _look(m: MeshInstance3D) -> void:
	if not needs(m): return
	var id := m.get_instance_id()
	if id in due: return
	if _carried(m) or last.has(id) and moved(last[id], m.global_transform):
		last.erase(id); due.append(id)
	else: last[id] = m.global_transform

## moved or turned. A change of size alone is not: aa280 and img497 thicken still rails with the distance to the camera.
static func moved(a: Transform3D, b: Transform3D, by := MOVED) -> bool:
	return a.origin.distance_to(b.origin) > by or a.basis.x.normalized().distance_to(b.basis.x.normalized()) > MOVED \
		or a.basis.y.normalized().distance_to(b.basis.y.normalized()) > MOVED

func _carried(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is AnimatableBody3D or late and p.is_in_group(LATE): return true
		p = p.get_parent()
	return false

## one waiting piece a frame
func _one() -> void:
	var id: int = due.pop_front()
	var m := instance_from_id(id) as MeshInstance3D
	if m == null or not m.is_inside_tree(): return
	var cam := get_viewport().get_camera_3d()
	if cam and m.is_visible_in_tree():
		var c := m.global_transform * m.get_aabb().get_center()
		if cam.global_position.distance_to(c) < NEAR + m.get_aabb().size.length() and cam.is_position_in_frustum(c):
			due.append(id); return
	apply(m); done += 1

static func surfaces(m: MeshInstance3D) -> int:
	return m.mesh.get_surface_count() if m.mesh else 0

static func needs(m: MeshInstance3D) -> bool:
	if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	if m.material_override: return by_world(m.material_override)
	for i in surfaces(m): if by_world(m.get_active_material(i)): return true
	return false

static func by_world(mat: Material) -> bool:
	if mat == null: return false
	var id := mat.get_instance_id()
	if not asked.has(id): asked[id] = _by_world(mat)
	return asked[id]

static func _by_world(mat: Material) -> bool:
	if mat is BaseMaterial3D: return mat.uv1_triplanar and mat.uv1_world_triplanar
	if mat is ShaderMaterial and mat.shader:
		var c: String = mat.shader.code
		return c.contains(AT) and _known(c) and not c.contains("// swim579")
	return false

## the paint shaders whose world position only feeds the pattern (kitbash, painted_steel, look47_mats and their patched copies)
static func _known(c: String) -> bool:
	return (c.contains("uniform vec3 base_col") or c.contains("uniform float paint_metal")) and c.contains("wpos = " + AT) or c.contains("uniform float grate") and c.contains("wp = " + AT)

## g1102: for a thing built after the looks are over and always on the move (the boss arena's counterweight): all of it, at once
static func at_birth(top: Node) -> void:
	var args := OS.get_cmdline_user_args()
	if "--no-g1102" in args or "--no-swim579" in args or Device.tier() != "pc": return
	asked.clear()
	for m: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false): if needs(m): apply(m)

static func apply(m: MeshInstance3D) -> void:
	var s := m.global_transform.basis.get_scale().abs().snappedf(0.001)
	if m.material_override:
		if by_world(m.material_override): m.material_override = own(m.material_override, s)
		return
	for i in surfaces(m):
		var a := m.get_active_material(i)
		if by_world(a): m.set_surface_override_material(i, own(a, s))

static func own(mat: Material, s: Vector3) -> Material:
	var k := "%d|%s" % [mat.get_instance_id(), s if mat is BaseMaterial3D else ""]
	if copies.has(k): return copies[k]
	var r: Material = mat.duplicate()
	if r is BaseMaterial3D:
		r.uv1_world_triplanar = false
		r.uv1_scale *= s
	else:
		(r as ShaderMaterial).shader = shader(mat.shader.code)
	for x in mat.get_meta_list(): r.set_meta(x, mat.get_meta(x))
	if worn: G750.copied(mat, r)      # t1111: a copy made before g750's worn steel is put on gets it too
	copies[k] = r
	return r

static func shader(code: String) -> Shader:
	if not shaders.has(code):
		var sh := Shader.new(); sh.code = own_code(code); shaders[code] = sh
	return shaders[code]

static func own_code(code: String) -> String:
	var c := code.replace("wpos = " + AT, "wpos = " + OWN).replace("wp = " + AT, "wp = " + OWN)
	c = c.replace("distance(CAMERA_POSITION_WORLD, wpos)", "length(VERTEX)")     # (how far the camera is: view space)
	if c.contains("abs(wnrm)"):                                                 # the pit relief picks its plane by the piece's own sides
		c = c.replace("abs(wnrm)", "abs(swim579_n)").replace("varying vec3 wnrm;", "varying vec3 wnrm;\nvarying vec3 swim579_n;")
		c = c.replace("wpos = " + OWN, "swim579_n = NORMAL;\n\twpos = " + OWN)
	return c
