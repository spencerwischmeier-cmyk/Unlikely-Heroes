extends Node
## life144 (2026-12-08, priority 2 "the world comes to life"): calm motion for things that already stood in the level but sat
## frozen. Nothing is added: only existing cloth, planting and hangings move, and only in the vertex shader or by a small
## turn of a few existing nodes. Cloth and planting sway with one shared wind shader (no per-frame script work at all):
##   market awnings, stall canopies and parasols   the front lip lifts and settles in the breeze, a parasol's rim ripples
##   dock net racks and fish-stall canopies          the net hangs and swings a little, the canopy lifts
##   route planters (flowers)                        the stems nod
##   cable pylon pennants (rt_pylon_head)            flutter out along the arm
##   Roof Gardens flower heads, leafy beds           heads nod in the breeze
##   Cargo Docks bunting (depot strings)             the little flags flutter along the line
##   Dock Plaza banners (8)                          hang and swing a few degrees (never into the wall behind them)
## The shader swaps happen once on the shared kit meshes / multimeshes. The banners are the only per-frame work: eight nodes
## are turned, and only while Vesk is within ~60 m (checked 4x a second). No new nodes, meshes, lights or instance uniforms,
## no colliders move. `--no-life144` leaves it all out, `--life144-log` prints counts, `--life144-shots=<prefix>` takes stills.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const ML := preload("res://scripts/level/terrace/market_look.gd")
const RL := preload("res://scripts/level/routes/routes_look.gd")
const Depot := preload("res://scripts/level/docks/depot.gd")

const WAKE := 60.0
var L
var banners: Array = []   # { n: Node3D, base: Basis, ph: float }
var awake: Array = []
var t := 0.0
var _scan := 0.0
var _count := {}
static var _shader: Shader
static var _mat_names := {}   # Material -> kit name (inverse of Mats._cache)

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-life144")

# mode: 0 canopy (front lip rises with the z), 1 parasol rim, 2 hanging net, 3 plant nod, 4 flag out along +x, 5 vertex-colour bunting
const SHADER := """
shader_type spatial;
render_mode cull_disabled;
global uniform float wind_gust;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_rough_tex = 0.0;
uniform float use_vcol = 0.0;
uniform float uv_scale = 0.5;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float rim_amt = 0.0;
uniform float rim_tint_amt = 0.5;
uniform vec4 emit : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emit_energy = 0.0;
uniform float mode = 0.0;
uniform float amp = 1.0;
uniform vec3 bmin = vec3(0.0);
uniform vec3 bsize = vec3(1.0);
varying vec3 tri_pos;
varying vec3 tri_w;
varying vec4 vcol;
void vertex() {
	tri_pos = VERTEX * uv_scale;
	tri_w = pow(abs(NORMAL), vec3(4.0));
	tri_w /= max(dot(tri_w, vec3(1.0)), 0.0001);
	vcol = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.37 + o.z * 0.53;
	float gust = (0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21)) * (1.0 + 0.9 * wind_gust);   // snd148: one shared wind value, the gust you hear
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
	if (mode < 0.5) {
		float w = clamp((VERTEX.z - bmin.z) / max(bsize.z, 0.01), 0.0, 1.0);
		w *= w;
		VERTEX.y += (sin(TIME * 1.5 + ph + VERTEX.x * 0.8) + 0.4 * sin(TIME * 2.9 + ph * 1.7 + VERTEX.x * 1.9)) * 0.045 * w * gust * amp;
		VERTEX.z += sin(TIME * 1.1 + ph) * 0.02 * w * gust * amp;
	} else if (mode < 1.5) {
		vec2 c = bmin.xz + bsize.xz * 0.5;
		vec2 d = VERTEX.xz - c;
		float r = length(d) / max(bsize.x * 0.5, 0.01);
		float w = smoothstep(0.45, 1.0, r);
		VERTEX.y += sin(TIME * 1.7 + ph + atan(d.y, d.x) * 3.0) * 0.035 * w * gust * amp;
	} else if (mode < 2.5) {
		float w = clamp((bmin.y + bsize.y - VERTEX.y) / max(bsize.y, 0.01), 0.0, 1.0);
		w *= w;
		VERTEX.z += (sin(TIME * 1.2 + ph + VERTEX.x * 0.7) + 0.3 * sin(TIME * 2.3 + VERTEX.x * 2.0)) * 0.07 * w * gust * amp;
		VERTEX.x += sin(TIME * 0.9 + ph * 1.3) * 0.02 * w * gust * amp;
	} else if (mode < 3.5) {
		float w = 0.3 + 0.7 * clamp((VERTEX.y - bmin.y) / max(bsize.y, 0.001), 0.0, 1.0);
		float a = 0.045 * amp * gust / sc;
		VERTEX.x += sin(TIME * 1.35 + ph + VERTEX.y * 2.0) * a * w;
		VERTEX.z += cos(TIME * 1.1 + ph * 1.3 + VERTEX.y * 2.0) * a * w * 0.8;
	} else if (mode < 4.5) {
		float w = clamp((VERTEX.x - bmin.x) / max(bsize.x, 0.01), 0.0, 1.0);
		VERTEX.z += sin(TIME * 3.0 + ph - VERTEX.x * 7.0) * 0.07 * w * gust * amp;
		VERTEX.y += sin(TIME * 2.3 + ph - VERTEX.x * 5.0) * 0.02 * w * gust * amp;
	} else {
		float w = vcol.a;
		VERTEX += NORMAL * sin(TIME * 2.6 + ph + dot(VERTEX, vec3(1.3, 0.6, 1.1)) * 3.0) * 0.07 * w * gust * amp;
	}
}
vec4 tri_a() {
	return texture(albedo_tex, tri_pos.zy) * tri_w.x + texture(albedo_tex, tri_pos.xz) * tri_w.y + texture(albedo_tex, tri_pos.xy) * tri_w.z;
}
float tri_r() {
	return texture(rough_tex, tri_pos.zy).r * tri_w.x + texture(rough_tex, tri_pos.xz).r * tri_w.y + texture(rough_tex, tri_pos.xy).r * tri_w.z;
}
void fragment() {
	vec3 c = albedo.rgb;
	if (use_vcol > 0.5) c *= vcol.rgb;
	if (use_tex > 0.5) c *= tri_a().rgb;
	ALBEDO = c;
	float r = rough;
	if (use_rough_tex > 0.5) r = clamp(rough * tri_r(), 0.0, 1.0);
	ROUGHNESS = r;
	METALLIC = metal;
	RIM = rim_amt;
	RIM_TINT = rim_tint_amt;
	EMISSION = emit.rgb * emit_energy;
}
"""

func _ready() -> void:
	# the kits and multimeshes are all built by now; wait a couple of frames so late passes have finished
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_swap_all()
	_find_banners()
	if OS.get_cmdline_user_args().has("--life144-log"): print("[life144] ", _count, " banners=", banners.size())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life144-shots="):
			var Sh = load("res://scripts/level/life144/life144_shots.gd")
			var sh: Node = Sh.new(); sh.name = "Life144Shots"; sh.prefix = a.substr(16); sh.D = self
			get_parent().add_child(sh)

# ------------------------------------------------------------------ the shared wind material
static func _sh() -> Shader:
	if _shader == null:
		preload("res://scripts/level/snd148/snd148.gd").ensure()
		_shader = Shader.new(); _shader.code = SHADER
		preload("res://scripts/level/o618/once618.gd").ready(_shader)      # o618: the shared wind from the start
	return _shader

## the cloth/plant material (a kit StandardMaterial3D) as a wind material with the same colour, texture, roughness, rim, emission
static func _wind_from(m: Material, mode: float, bmin: Vector3, bsize: Vector3, amp := 1.0) -> Material:
	if not (m is BaseMaterial3D): return m
	var b := m as BaseMaterial3D
	var sm := ShaderMaterial.new(); sm.shader = _sh()
	sm.set_shader_parameter("albedo", b.albedo_color)
	if b.albedo_texture:
		sm.set_shader_parameter("albedo_tex", b.albedo_texture); sm.set_shader_parameter("use_tex", 1.0)
		sm.set_shader_parameter("uv_scale", b.uv1_scale.x)
	if b.roughness_texture:
		sm.set_shader_parameter("rough_tex", b.roughness_texture); sm.set_shader_parameter("use_rough_tex", 1.0)
	sm.set_shader_parameter("rough", b.roughness)
	sm.set_shader_parameter("metal", b.metallic)
	if b.rim_enabled:
		sm.set_shader_parameter("rim_amt", b.rim); sm.set_shader_parameter("rim_tint_amt", b.rim_tint)
	if b.emission_enabled:
		sm.set_shader_parameter("emit", b.emission); sm.set_shader_parameter("emit_energy", b.emission_energy_multiplier)
	if b.vertex_color_use_as_albedo: sm.set_shader_parameter("use_vcol", 1.0)
	sm.set_shader_parameter("mode", mode)
	sm.set_shader_parameter("amp", amp)
	sm.set_shader_parameter("bmin", bmin)
	sm.set_shader_parameter("bsize", bsize)
	return sm

func _names() -> void:
	if not _mat_names.is_empty(): return
	for k in M._cache:
		if String(k).begins_with("k:k_") and M._cache[k] is Material: _mat_names[M._cache[k]] = String(k).substr(2)

static func _surface_box(mesh: ArrayMesh, s: int) -> AABB:
	var vs: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
	if vs.is_empty(): return AABB()
	var a := AABB(vs[0], Vector3.ZERO)
	for v in vs: a = a.expand(v)
	return a

## swap the named kind of surfaces of one shared kit mesh
func _kit_mesh(mesh: ArrayMesh, kinds: Array, mode: float, min_width := 0.0, amp := 1.0) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var m: Material = mesh.surface_get_material(s)
		if m == null or not (m is BaseMaterial3D): continue   # (already a shader material: route_life's pennants)
		var nm: String = _mat_names.get(m, "")
		var ok := false
		for k in kinds:
			if nm.begins_with("k_" + String(k) + "_"): ok = true
		if not ok: continue
		var box := _surface_box(mesh, s)
		if box.size.x < min_width: continue
		mesh.surface_set_material(s, _wind_from(m, mode, box.position, box.size, amp))
		n += 1
	return n

func _swap_all() -> void:
	_names()
	if _mat_names.is_empty(): return
	var c := 0
	for key in ML._kits:
		var k := String(key)
		var mesh: ArrayMesh = ML._kits[key].mesh
		if mesh == null: continue
		if k.begins_with("mk_awning"): c += _kit_mesh(mesh, ["cloth"], 0.0, 2.0)
		elif k.begins_with("mk_stall_") and not k.contains("collapsed"): c += _kit_mesh(mesh, ["cloth"], 0.0, 2.5)
		elif k.begins_with("mk_parasol"): c += _kit_mesh(mesh, ["cloth"], 1.0, 2.0)
	_count["market"] = c
	c = 0
	for key in RL._kits:
		var k := String(key)
		var mesh: ArrayMesh = RL._kits[key].mesh
		if mesh == null: continue
		if k.contains("dk_net_rack"): c += _kit_mesh(mesh, ["cloth"], 2.0, 1.0)
		elif k.contains("dk_fish_stall"): c += _kit_mesh(mesh, ["cloth"], 0.0, 1.5)
		elif k.contains("rt_flowers_"): c += _kit_mesh(mesh, ["leaf", "paint"], 3.0, 0.3)
		elif k.contains("rt_pylon_head"): c += _kit_mesh(mesh, ["cloth"], 4.0, 0.0)
	_count["routes_docks"] = c
	_count["gardens"] = _gardens()
	_count["bunting"] = _bunting()

## Roof Gardens: the flower heads, their dots and the leafy beds (one multimesh each, one shared material each)
func _gardens() -> int:
	var n := 0
	var g: Node = L.find_child("RoofGardens", true, false)
	if g == null: return 0
	for mmi in g.find_children("MM_*", "MultiMeshInstance3D", true, false):
		var nm := String(mmi.name)
		if not (nm.begins_with("MM_petal") or nm == "MM_dot" or nm == "MM_leafy"): continue
		var mat := (mmi as MultiMeshInstance3D).material_override
		if not (mat is StandardMaterial3D) or (mmi as MultiMeshInstance3D).multimesh == null or (mmi as MultiMeshInstance3D).multimesh.mesh == null: continue
		var ab: AABB = (mmi as MultiMeshInstance3D).multimesh.mesh.get_aabb()
		(mmi as MultiMeshInstance3D).material_override = _wind_from(mat, 3.0, ab.position, ab.size, 1.0 if nm != "MM_leafy" else 1.3)
		n += 1
	return n

## the depot's bunting strings: one mesh each on one shared vertex-colour material; the pennants get a per-vertex weight in the
## vertex alpha (the free tip most, the corners on the line a little, the line itself none)
func _bunting() -> int:
	var src = Depot._mats.get("bunting")
	if src == null or not (src is BaseMaterial3D): return 0
	var n := 0
	var sm := _wind_from(src, 5.0, Vector3.ZERO, Vector3.ONE, 1.0)
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override != src: continue
		var mesh := (mi as MeshInstance3D).mesh as ArrayMesh
		if mesh == null or mesh.get_surface_count() != 1: continue
		var arr := mesh.surface_get_arrays(0)
		var cols = arr[Mesh.ARRAY_COLOR]
		if cols == null or (cols as PackedColorArray).is_empty(): continue
		var cc: PackedColorArray = cols
		for i in cc.size():
			var c := cc[i]
			var is_line := c.r < 0.2 and c.g < 0.2 and c.b < 0.2
			c.a = 0.0 if is_line else (1.0 if i % 3 == 2 else 0.25)
			cc[i] = c
		arr[Mesh.ARRAY_COLOR] = cc
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, sm)
		(mi as MeshInstance3D).material_override = sm
		n += 1
	return n

# ------------------------------------------------------------------ plaza banners
func _find_banners() -> void:
	for f in L.find_children("*", "Node3D", true, false):
		if f.has_meta("life144_banner"):
			banners.append({ n = f, base = (f as Node3D).basis, ph = randf() * TAU })
	set_process(not banners.is_empty())

func _process(dt: float) -> void:
	t += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		awake.clear()
		var pl: Node3D = Game.player
		if pl != null and is_instance_valid(pl):
			var p := pl.global_position
			for it in banners:
				if is_instance_valid(it.n) and (it.n as Node3D).global_position.distance_squared_to(p) < WAKE * WAKE: awake.append(it)
	for it in awake:
		var w: float = t * 0.9 + float(it.ph)
		# the bottom edge swings out from the wall (never in): 0.1..1.0 of 0.07 rad, plus a slight twist
		var out: float = -0.07 * (1.0 + 0.9 * preload("res://scripts/level/snd148/snd148.gd").g) * (0.55 + 0.45 * sin(w) + 0.12 * sin(w * 2.3 + 1.0)) - 0.01
		var twist: float = 0.03 * sin(w * 0.7 + 2.0)
		(it.n as Node3D).basis = (it.base as Basis) * Basis(Vector3.RIGHT, out) * Basis(Vector3.UP, twist)
