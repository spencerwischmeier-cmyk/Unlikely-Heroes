extends Node
## i658 (`--no-i658` = off, PC only): water answers Vesk as water.
##   rings   in the Roof Gardens' channels, the koi pond and the plaza fountain a ring was a white hoop lying on the surface, running
##           out over the stone. The water's own shader draws them now (shaders/rings658.gdshaderinc), as g654 did for the puddles:
##           they bend the bottom, drift with a channel's flow and end at the stone. They start at his left and right foot in turn.
##   drops   a run, a landing, a dash or a shot in a puddle (the docks, plaza, Container Row) throws drops, small for a step;
##           a landing or a dash in garden water throws a real splash.
##   still   standing in water leaves a faint, silent ring now and then.
## Nothing here touches a collider: Vesk stands on the pond as before (Spencer). What counts as a step, a landing or a shot, and every
## sound, stays with inter91, splash218, react73 and water351; they only hand over the drawing.
const Device := preload("res://scripts/device.gd")
const W := preload("res://scripts/level/water351/water351.gd")
const I91 := preload("res://scripts/level/inter91/inter91.gd")
const G654 := preload("res://scripts/level/g654/g654.gd")
const N := 8                             # as many as rings658.gdshaderinc has room for
const LIFE := 1.1
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i658")
static var inst: Node = null
var stats := { rings = 0, idle = 0, small = 0, big = 0 }
var mats: Array[ShaderMaterial] = []
var _r: Array[Vector4] = []              # x, z, age, size (0 = free)
var _next := 0
var _live := false
var _side := 1.0
var _still := 0.0
var _small: Array[CPUParticles3D] = []
var _big: Array[CPUParticles3D] = []

static func on() -> bool: return ON and not Device.lite()

func _ready() -> void:
	inst = self
	_r.resize(N); _r.fill(Vector4.ZERO)
	for i in 5: _small.append(_drops(14))
	for i in 3: _big.append(_drops(44))

func _exit_tree() -> void:
	if inst == self: inst = null

## gardens_look: the garden water's shader with the rings in it
static func extend(code: String) -> String:
	if not on(): return code
	var out := code.replace("varying vec3 wpos;", "#include \"res://shaders/rings658.gdshaderinc\"\nvarying vec3 wpos;")
	out = out.replace("void vertex() {", "void vertex() { wy658 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;")
	out = out.replace("	vec3 wn = normalize(vec3(-g.x * 0.12, 1.0, -g.y * 0.12));",
		"	vec3 rg658 = rings658_at(p, fwidth(p.x) + fwidth(p.y), flow * 0.64);\n	vec3 wn = normalize(vec3(-g.x * 0.12 - rg658.x * 0.45, 1.0, -g.y * 0.12 - rg658.y * 0.45));\n	g += rg658.xy * 1.2;")
	return out.replace("	// the colour arrives through EMISSION", "	col = mix(col, foam_col, min(rg658.z, 1.0) * 0.6);\n	// the colour arrives through EMISSION")

## the materials that can draw rings (once water351 has the level's water)
func _find() -> void:
	for e in I91.water_reg:
		if is_instance_valid(e.node): _take((e.node as MeshInstance3D).material_override)
	var f := get_parent().get_node_or_null("Pond505") as MeshInstance3D
	if f: _take(f.material_override)
	if OS.get_cmdline_user_args().has("--i658-log"): print("[i658] waters that draw rings: ", mats.size())

func _take(m: Material) -> void:
	var s := m as ShaderMaterial
	if s and s.shader and s.shader.code.contains("rings658") and not mats.has(s): mats.append(s)

## inter91 asks before it shows its hoop: true = there is water here that draws the ring itself
static func water(pos: Vector3, size: float) -> bool:
	if inst == null or inst.mats.is_empty(): return false
	for s in W.spots:
		if s.src in ["gardens", "fountain"] and absf(pos.y - (s.c as Vector3).y) < 0.3 and W.inside(s, pos, 0.3):
			inst._ring(pos, size); return true
	return false

func _ring(pos: Vector3, size: float) -> void:
	var pl = Game.player
	if pl != null and is_instance_valid(pl):
		var d: Vector3 = pos - pl.global_position; d.y = 0.0
		if d.length() < 0.1:             # his own step: from one foot, then the other
			_side = -_side
			pos += Basis(Vector3.UP, pl.face_yaw).x * 0.15 * _side
			if size >= 1.0: throw(pos, size)
	_put(pos, size); stats.rings += 1

func _put(pos: Vector3, size: float) -> void:
	_r[_next] = Vector4(pos.x, pos.z, 0.0, size); _next = (_next + 1) % N
	_live = true
	for m in mats: m.set_shader_parameter("ring_y658", pos.y)
	_send()

func _send() -> void:
	for m in mats: m.set_shader_parameter("rings658", _r)

func _process(dt: float) -> void:
	if mats.is_empty():
		if W.inst != null and W.inst.ready_done: _find(); set_process(not mats.is_empty())
		return
	if _live:
		_live = false
		for i in N:
			if _r[i].w == 0.0: continue
			_r[i].z += dt
			if _r[i].z >= LIFE: _r[i] = Vector4.ZERO
			else: _live = true
		_send()
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.grounded or Vector2(pl.velocity.x, pl.velocity.z).length_squared() > 0.25: _still = 0.6; return
	_still -= dt
	if _still > 0.0: return
	_still = randf_range(1.3, 2.1)
	var p: Vector3 = pl.global_position
	for s in W.inst._near:
		if s.src == "birdbath" or not W.inst._in(s, p): continue
		var at := Vector3(p.x, (s.c as Vector3).y, p.z)
		_side = -_side
		at += Basis(Vector3.UP, pl.face_yaw).x * 0.15 * _side
		if s.kind == "pool": _put(at, 0.4)
		elif s.src != "look68" and G654.inst != null: G654.inst._add(at, 0.35)
		stats.idle += 1
		return

# ------------------------------------------------------------------ drops
## react73, with every ring it asks a puddle for
static func puddle(pos: Vector3, size: float) -> void:
	if inst != null: inst.throw(pos, size)

func throw(pos: Vector3, size: float) -> void:
	var big := size >= 1.1
	if not big and size < 0.55: return         # (people's quiet steps)
	for p in (_big if big else _small):
		if p.emitting: continue
		stats["big" if big else "small"] += 1
		p.global_position = pos + Vector3(0, 0.04, 0)
		p.initial_velocity_min = 0.7 + 0.8 * size; p.initial_velocity_max = 1.6 + 1.9 * size
		p.restart(); p.emitting = true
		return

## a round drop, about 6 cm (the fountain's teardrops are 34 cm tall: right for its spill, not for a footstep)
static var _quad: QuadMesh = null
static func _dot() -> QuadMesh:
	if _quad != null: return _quad
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.55, 1.0]); g.colors = PackedColorArray([Color.WHITE, Color(0.82, 0.92, 0.96, 0.95), Color(0.7, 0.85, 0.9, 0.0)])
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.albedo_texture = t; m.albedo_color = Color(0.82, 0.93, 0.97)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	_quad = QuadMesh.new(); _quad.size = Vector2(0.06, 0.08); _quad.material = m
	return _quad

func _drops(n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.one_shot = true; p.local_coords = false; p.emitting = false; p.explosiveness = 0.95
	p.mesh = _dot(); p.material_override = p.mesh.material
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = n; p.lifetime = 0.55 if n < 20 else 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.12 if n < 20 else 0.3
	p.direction = Vector3.UP; p.spread = 55.0; p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.0 if n < 20 else 1.5
	var ramp := Gradient.new(); ramp.set_color(0, Color(0.9, 0.98, 1.0, 0.9)); ramp.set_color(1, Color(0.75, 0.92, 1.0, 0.0)); p.color_ramp = ramp
	add_child(p)
	return p
