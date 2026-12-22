extends Node
## g661: fast thin movers leave no trail under TAA on the PC. `--no-g661` = off, `--g661-log` prints what was done.
## Numbers and stills: manager/g661/report.md. How it works: g661.gdshaderinc. The anti-aliasing setting itself is untouched.
const I496 := preload("res://scripts/level/img496/img496.gd")
const G630 := preload("res://scripts/level/g630/g630.gd")
const Device := preload("res://scripts/device.gd")
const FAST := 3.0                # rad/s: slower things keep TAA's smoothing
const PARAM := "g661_was"
const TAIL := "\n\tVERTEX = g661_fresh(VERTEX, PROJECTION_MATRIX, MODELVIEW_MATRIX);\n"
const STEP := [1.2, 1.25]         # 3000 and 3125 m: past the end of everything (below84's sea fades out at 2900 m). Neither is a value a camera has by itself, so a camera just switched to is never mistaken
static var _args := OS.get_cmdline_user_args()
static var _shaders := {}

static var _added := false
static var log_on := _args.has("--g661-log")

static func wanted() -> bool:
	if _args.has("--no-g661"): return false
	if _args.has("--g661-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

static func ready_param() -> void:
	if not _added:
		_added = true
		RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)

## the shader with the extra line at the end of its vertex(), or null
static func fresh(sh: Shader) -> Shader:
	var code := _whole(sh.code); var h := code.hash()
	if _shaders.has(h): return _shaders[h]
	_shaders[h] = null
	if code.contains("g661_fresh"): return null
	var at := code.find("void vertex()")
	if at < 0:
		at = code.find("void fragment()")
		if at < 0: return null
		code = code.substr(0, at) + "void vertex() {\n}\n\n" + code.substr(at)
	var i := code.find("{", at); var from := i
	while i >= 0:                    # the brace that closes vertex()
		i = code.find("}", i + 1)
		if i >= 0 and code.count("{", from, i) == code.count("}", from, i + 1):
			var out := Shader.new(); out.code = code.substr(0, at) + "\n#include \"res://scripts/level/g661/g661.gdshaderinc\"\n" + code.substr(at, i - at) + TAIL + code.substr(i)
			_shaders[h] = out; return out
	return null

## some shaders keep their vertex() in an include (img496)
static func _whole(code: String) -> String:
	if code.contains("void vertex()"): return code
	for l in code.split("\n"):
		if l.begins_with("#include"):
			var inc := load(l.get_slice("\"", 1)) as ShaderInclude
			if inc and inc.code.contains("void vertex()"): return code.replace(l, inc.code)
	return code

# ------------------------------------------------------------------ the camera's beat
var _cam: Camera3D = null
var _far := 0.0
var _odd := false

## once a frame, after everything that moves or switches cameras
func beat(cam: Camera3D, taa: bool) -> void:
	taa = taa and cam != null and not cam.is_physics_interpolated()      # (the engine would blend its planes between ticks)
	if cam != _cam or not taa:
		if is_instance_valid(_cam): _cam.far = _far
		_cam = cam if taa else null
		if _cam: _far = _cam.far
		RenderingServer.global_shader_parameter_set(PARAM, 0.0)
		if _cam: _cam.far = _far * STEP[int(_odd)]
		return
	if _cam == null: return
	RenderingServer.global_shader_parameter_set(PARAM, _cam.near / (_cam.far - _cam.near))
	_odd = not _odd
	_cam.far = _far * STEP[int(_odd)]

# ------------------------------------------------------------------ what moves fast in the level
var stats := {}                  # kind -> pieces
var left := {}                   # why a piece was left alone -> how many
var _t := 0.0
var _begun := false
var _found := false
var _stack: Array[int] = []
var _queue := []                 # [instance id, kind]
var _copies := {}                # material id -> img496's copies of it
var _worst := 0.0
var _crisp: Node = null          # img496's shaders
var _own := false
var _lines := {}                 # img495's: thin pieces kept a pixel wide
var _held := {}                  # material (and thin mesh) -> its copy or null
var _keep := []
var _wheels := []                # [turbine, its pieces, dressed]
var _rope: MeshInstance3D = null
var _roped := {}                 # instance ids

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 4000
	ready_param()
	if _args.has("--g661-test"): add_child(load("res://scripts/level/g661/g661_test.gd").new())

func _exit_tree() -> void:
	beat(null, false)
	if _own and is_instance_valid(_crisp): _crisp.free()

func _process(dt: float) -> void:
	var vp := get_viewport()
	beat(vp.get_camera_3d(), vp.use_taa)
	_t += dt
	if not _found:
		var i496 := get_parent().get_node_or_null("Img496")
		if _t < 6.0 or (_t < 200.0 and i496 != null and i496.is_processing()): return
		if not _begun:
			_begun = true; _crisp = i496; var l := get_parent().get_node_or_null("Img495"); if l: _lines = l.taken
			_stack = [get_parent().get_instance_id()]
			if i496:
				for k: String in i496._mats:
					if i496._mats[k]: _copies.get_or_add(k.get_slice("|", 0).to_int(), {})[k.get_slice("|", 2).to_int()] = i496._mats[k]
		var t0 := Time.get_ticks_usec()
		while not _queue.is_empty() and Time.get_ticks_usec() - t0 < 1000:
			var q: Array = _queue.pop_back(); var g := instance_from_id(q[0]) as GeometryInstance3D
			if g: _dress(g, q[1])
		while not _stack.is_empty() and Time.get_ticks_usec() - t0 < 1000:
			var n := instance_from_id(_stack.pop_back()) as Node
			if n == null: continue
			for c in n.get_children(): _stack.append(c.get_instance_id())
			_look_at(n)
		_worst = maxf(_worst, (Time.get_ticks_usec() - t0) / 1000.0)
		if not _stack.is_empty() or not _queue.is_empty(): return
		_found = true
		for tb: Dictionary in get_parent().get("turbines"): _wheels.append([tb, _pieces(tb.rotor), false])
		if Game.player: _rope = Game.player.get("rope")
		if log_on: print("[g661] at %.0f s: %s; %d turbines; left alone %s; worst frame %.1f ms" % [_t, stats, _wheels.size(), left, _worst])
	for w: Array in _wheels:         # a turbine idles until the docks have power
		var fast: bool = absf(w[0].spin) >= FAST
		if fast != w[2]:
			w[2] = fast
			for g: GeometryInstance3D in w[1]: if is_instance_valid(g): _dress(g, "turbine", fast)
	if is_instance_valid(_rope) and _rope.visible:
		for g: MeshInstance3D in [_rope] + _rope.find_children("*", "MeshInstance3D", false, false):      # (fix399 adds a bent second half)
			if not _roped.has(g.get_instance_id()): _roped[g.get_instance_id()] = true; _dress(g, "rope")

func _look_at(n: Node) -> void:
	if n.get_script():
		var sp = n.get("spinners"); var fl = n.get("flocks")
		if sp is Array:
			for e in sp:
				var node: Node3D = e[0] if e is Array else e.get("node", e.get("n")); var v: float = absf(e[1] if e is Array else e.get("speed", e.get("sp", 0.0)))
				if v < FAST or not is_instance_valid(node): continue
				for g in _pieces(node.get_parent() if v >= 20.0 else node): _queue.append([g.get_instance_id(), "drone" if v >= 20.0 else "fan"])      # (a cargo drone flies as well: all of it)
		if fl is Array:
			for f in fl:
				if f is Dictionary and f.get("node") is Node3D: for g in _pieces(f.node): _queue.append([g.get_instance_id(), "birds"])
	if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader:      # (gulls and the loose birds: air150, air499)
		var code: String = n.material_override.shader.code
		if code.contains("TIME") and (code.contains("* side") or code.contains("float beat")): _dress(n, "birds")
	if String(n.name).begins_with("fan"):  for g in _pieces(n): _queue.append([g.get_instance_id(), "fan"])      # (kit.gd turns these)

static func _pieces(n: Node) -> Array:
	var o := n.find_children("*", "GeometryInstance3D", true, false).filter(func(g: Node) -> bool: return g is MeshInstance3D or g is MultiMeshInstance3D)
	if n is MeshInstance3D: o.append(n)
	return o

var _done := {}
## on the RenderingServer only, as img496 does, so scripts still read the originals
func _dress(g: GeometryInstance3D, kind: String, on := true) -> void:
	if on and _done.has(g.get_instance_id()) and kind != "turbine": return
	_done[g.get_instance_id()] = true
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh
	if mesh == null: return
	for k in mesh.get_surface_count():
		var src: Material = g.material_override
		if src == null: src = (g as MeshInstance3D).get_active_material(k) if g is MeshInstance3D else mesh.surface_get_material(k)
		var was := _now(src, g); var m: Material = _hold(was) if on else was
		if m == null: continue
		if on: stats[kind] = int(stats.get(kind, 0)) + 1
		if g.material_override or (g is MultiMeshInstance3D and mesh.get_surface_count() == 1): RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid()); return
		if g is MeshInstance3D: RenderingServer.instance_set_surface_override_material(g.get_instance(), k, m.get_rid())

## the material it is drawn with now: img496's or img495's copy if they made one
func _now(src: Material, g: Node) -> Material:
	var line = _lines.get(g.get_instance_id())
	var own: Dictionary = _copies.get(src.get_instance_id() if src else 0, {})
	return own.get(line.get_instance_id() if line else 0, line if line else src)

func _hold(src: Material) -> ShaderMaterial:
	if src == null: return null
	var id := src.get_instance_id()
	if not _held.has(id):
		_held[id] = _made(src); _keep.append(src)      # (kept, so its id is never handed to another)
	return _held[id]

func _made(src: Material) -> ShaderMaterial:
	var from := src as ShaderMaterial; var s := src as StandardMaterial3D
	var rim := Vector2.ZERO
	if s and s.rim_enabled and s.rim_texture == null:      # (the turbines' cloth sails; img496's shader has no rim)
		rim = Vector2(s.rim, s.rim_tint); s = s.duplicate(); s.rim_enabled = false
	if s:
		var why := "see-through" if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else I496.odd(s)
		if why != "" and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and G630._drawable(s): why = ""
		if why == "glows" and s.albedo_color == Color.BLACK and s.emission_texture == null: from = glow(s)      # (the rope)
		elif why != "":
			if log_on: print("[g661] left alone: %s, %s, tex %s" % [why, s.resource_name, s.albedo_texture.resource_path if s.albedo_texture else ""], " detail %s ao %s rim %s back %s cull %d fade %d normal %s" % [s.detail_enabled, s.ao_enabled, s.rim_enabled, s.backlight_enabled, s.cull_mode, s.distance_fade_mode, s.normal_enabled])
			left[why] = int(left.get(why, 0)) + 1; return null
		else:
			if _crisp == null: _crisp = I496.new(); _own = true
			from = _crisp.plain(s, null)
	if from == null or from.shader == null: return null
	var sh := fresh(from.shader if rim == Vector2.ZERO else _with_rim(from.shader))
	if sh == null: left["shader"] = int(left.get("shader", 0)) + 1; return null
	var c := from.duplicate() as ShaderMaterial; c.shader = sh
	for u in from.shader.get_shader_uniform_list(): c.set_shader_parameter(u.name, from.get_shader_parameter(u.name))
	if rim != Vector2.ZERO: c.set_shader_parameter("g661_rim", rim)
	return c

static func _with_rim(sh: Shader) -> Shader:
	var out := Shader.new(); var code := _whole(sh.code)
	out.code = code.replace("void fragment() {", "uniform vec2 g661_rim;\nvoid fragment() {\n\tRIM = g661_rim.x;\n\tRIM_TINT = g661_rim.y;")
	return out

static func glow(s: StandardMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\nuniform vec3 glow : source_color;\nuniform float energy;\nvoid fragment() {\n\tALBEDO = vec3(0.0);\n\tEMISSION = glow * energy;\n}\n"
	m.set_shader_parameter("glow", s.emission); m.set_shader_parameter("energy", s.emission_energy_multiplier)
	return m
