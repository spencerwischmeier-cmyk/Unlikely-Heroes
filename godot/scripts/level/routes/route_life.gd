extends Node3D
## Motion along the routes between the areas, so they don't sit still (built by areas/w_routes_look.gd after
## routes_look.gd; everything visual only, no colliders):
##   - a second cable car running the Skyline Cableway on a return rope, the other way from the stalled one
##   - flocks of birds circling the pylons and the barge (one MultiMesh, the flight is in the vertex shader)
##   - pennants and banners swaying (vertex shader on their materials)
##   - the balloon barge's gas envelope gently bobbing
##   - a few small airships drifting far out between the areas
##   - the route lanterns flickering a little
## Counts go through Device.scale() for the web and phone tiers.
##   --no-route-life   leave the routes still

const Look := preload("res://scripts/level/routes/routes_look.gd")
const Device := preload("res://scripts/device.gd")
const YK := preload("res://scripts/level/yard/yard_kit.gd")

# the return rope, 3.4 m south of the stalled haul rope (the mid-span pylon stands between them)
const RET_A := Vector3(-24.5, 11.5, -45.4)
const RET_B := Vector3(4.5, 11.0, -58.4)

var car: Node3D
var envelope: Node3D
var env_base := Vector3.ZERO
var ships: Array = []      # [node, centre, radius, height, speed, phase]
var lamps: Array = []      # [light, base energy, phase]
var t := 17.0   # the cable car starts out mid-span
var _cam_check := 0.0
var _near := true
var _near_lamps: Array = []
var _flick_frame := 0
const LAMP_NEAR := 45.0   # flicker reaches no further than this (lamps fade out by 50-62 m; on phones by 36)
var _lite := Device.lite()
var _all_lamps := OS.get_cmdline_user_args().has("--no-lite-extra")   # the old way: every lamp, every frame

static func on() -> bool:
	return Look.life_on()

static func build(L: Node3D) -> void:
	if not on() or Look.root == null: return
	var n: Node3D = load("res://scripts/level/routes/route_life.gd").new()
	n.name = "RouteLife"
	Look.root.add_child(n)
	n._setup(L)

func _setup(L: Node3D) -> void:
	_cable_car(L)
	_birds()
	_sway()
	envelope = Look.root.get_node_or_null("Route_barge_rt_barge_envelope")
	if envelope: env_base = envelope.position
	_airships()
	for l in Look.lamps:
		if is_instance_valid(l): lamps.append([l, (l as OmniLight3D).light_energy, randf() * 10.0])
	# phones: the docks dressing's lamps stand close together (7 round Pier A); keep every other one lit,
	# the lantern meshes still glow (like routes_look's _thin for the route lamps)
	if Device.phone() and not _all_lamps:
		var k := 0
		for e in lamps:
			var l: Node = e[0]
			if l.get_parent() and l.get_parent().name == "DocksLook":
				k += 1
				if k % 2 == 0: (l as Light3D).visible = false
	print("[route-life] cable car %s, envelope %s, %d airships, %d flickering lamps" % [car != null, envelope != null, ships.size(), lamps.size()])

# ------------------------------------------------------------------ the cable car
func _cable_car(L: Node3D) -> void:
	if not L.islands.has("mast_cable_station"): return
	YK.beam(L, RET_A, RET_B, 0.06, "dark")
	car = Node3D.new(); car.name = "CableCar"; add_child(car)
	var ps: PackedScene = load("res://models/chaos/gondola.glb")
	if ps:
		var g: Node3D = ps.instantiate()
		g.position = Vector3(0, -4.7, 0)
		car.add_child(g)
		preload("res://scripts/level/cab514/cab514.gd").node(g)   # cab514: a cabin behind its windows (PC)
		car.rotation.y = atan2(RET_B.x - RET_A.x, RET_B.z - RET_A.z)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.8, 0.55); lamp.light_energy = 0.8
	lamp.omni_range = 5.0; lamp.position = Vector3(0, -3.6, 0); lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true; lamp.distance_fade_begin = 50.0; lamp.distance_fade_length = 10.0
	car.add_child(lamp)

# ------------------------------------------------------------------ birds
const BIRD_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform vec4 tint : source_color = vec4(0.16, 0.17, 0.2, 1.0);
// instance: origin = flock centre; INSTANCE_CUSTOM = (phase, radius, height, speed)
void vertex() {
	float ph = INSTANCE_CUSTOM.r;
	float r = INSTANCE_CUSTOM.g;
	float a = TIME * INSTANCE_CUSTOM.a + ph;
	vec3 v = VERTEX;
	v.y += abs(v.x) * sin(TIME * 11.0 + ph * 3.0) * 0.55;
	// face along the circle: the bird's +Z is its nose
	float ca = cos(a), sa = sin(a);
	vec3 fwd = vec3(-sa, 0.0, ca);
	vec3 side = vec3(ca, 0.0, sa);
	vec3 p = side * v.x + vec3(0.0, v.y, 0.0) + fwd * v.z;
	p += vec3(ca * r, INSTANCE_CUSTOM.b + sin(TIME * 0.7 + ph) * 0.8, sa * r);
	VERTEX = p;
}
void fragment() { ALBEDO = tint.rgb; ROUGHNESS = 0.9; }
"""

func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a V of two wings and a little body, 0.9 m span
	for s in [-1.0, 1.0]:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0, 0, 0.12)); st.add_vertex(Vector3(s * 0.45, 0.05, -0.05)); st.add_vertex(Vector3(0, 0, -0.12))
	st.add_vertex(Vector3(0, 0, 0.2)); st.add_vertex(Vector3(0.05, 0, -0.25)); st.add_vertex(Vector3(-0.05, 0, -0.25))
	return st.commit()

const L764 := preload("res://scripts/level/l764/l764.gd")
func _birds() -> void:
	var flocks := [Vector3(0, 13, 75), Vector3(-2, 15, -54), Vector3(11, 22, -72), Vector3(58, 25, -34), Vector3(-40, 9, 33)]
	var per := Device.scale(7, 3)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = _bird_mesh(); mm.instance_count = flocks.size() * per
	var rng := RandomNumberGenerator.new(); rng.seed = 333
	var i := 0
	for fi in flocks.size():
		var c: Vector3 = flocks[fi] + L764.up("r%d" % fi)
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		var base_r := rng.randf_range(7.0, 11.0)
		for k in per:
			mm.set_instance_transform(i, Transform3D(Basis(), c))
			mm.set_instance_custom_data(i, Color(k * 0.5 + rng.randf() * 0.3, base_r + rng.randf_range(-1.5, 1.5), rng.randf_range(-1.0, 1.5), dir * rng.randf_range(0.35, 0.5)))
			i += 1
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "RouteBirds"
	var sm := ShaderMaterial.new(); var sh := Shader.new(); sh.code = BIRD_SHADER; sm.shader = sh
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the shader moves the birds away from their centres: a generous box keeps the MultiMesh from being culled
	mi.custom_aabb = AABB(Vector3(-200, -50, -200), Vector3(400, 100, 400))
	add_child(mi)

# ------------------------------------------------------------------ swaying cloth
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
// the cloth's own look (mats.gd surface(): colour x triplanar weave texture in object space, roughness map,
// rim, emission), with the flutter added
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_rough_tex = 0.0;
uniform float uv_scale = 0.5;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float rim_amt = 0.0;
uniform float rim_tint_amt = 0.5;
uniform vec4 emit : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emit_energy = 0.0;
uniform float mode = 0.0;   // 0: hangs down from the origin (pennants), 1: flies out along +X (banners)
varying vec3 tri_pos;
varying vec3 tri_w;
void vertex() {
	tri_pos = VERTEX * uv_scale;
	tri_w = pow(abs(NORMAL), vec3(4.0));
	tri_w /= max(dot(tri_w, vec3(1.0)), 0.0001);
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.37 + o.z * 0.53;
	float w = mode < 0.5 ? clamp(-VERTEX.y * 2.0, 0.0, 1.0) : clamp((VERTEX.x - 0.12) * 1.3, 0.0, 1.0);
	float s = sin(TIME * (mode < 0.5 ? 3.1 : 1.7) + ph + VERTEX.y * 1.3 + VERTEX.x * 2.0);
	VERTEX.z += s * w * (mode < 0.5 ? 0.14 : 0.06);
	VERTEX.x += mode < 0.5 ? s * w * 0.04 : 0.0;
}
vec4 tri_a() {
	return texture(albedo_tex, tri_pos.zy) * tri_w.x + texture(albedo_tex, tri_pos.xz) * tri_w.y + texture(albedo_tex, tri_pos.xy) * tri_w.z;
}
float tri_r() {
	return texture(rough_tex, tri_pos.zy).r * tri_w.x + texture(rough_tex, tri_pos.xz).r * tri_w.y + texture(rough_tex, tri_pos.xy).r * tri_w.z;
}
void fragment() {
	vec3 c = albedo.rgb;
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

## each cloth surface gets the sway shader with its own material's colour, texture, roughness, rim and emission
func _sway_material(m: Material, mode: float, sh: Shader) -> Material:
	if not (m is BaseMaterial3D): return m   # (not a kit material: leave it still rather than lose its look)
	var b := m as BaseMaterial3D
	var sm := ShaderMaterial.new(); sm.shader = sh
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
	sm.set_shader_parameter("mode", mode)
	return sm

func _sway() -> void:
	var sh := Shader.new(); sh.code = SWAY_SHADER; preload("res://scripts/level/o618/once618.gd").ready(sh)      # o618: the shared wind from the start
	for path in Look._kits:
		var p := String(path)
		var mode := -1.0
		if p.contains("pennant"): mode = 0.0
		elif p.contains("banner"): mode = 1.0
		if mode < 0.0: continue
		var mesh: ArrayMesh = Look._kits[path].mesh
		if mesh == null: continue
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, _sway_material(mesh.surface_get_material(s), mode, sh))

# ------------------------------------------------------------------ airships far out
func _airships() -> void:
	var n := Device.scale(4, 2)
	var body := CapsuleMesh.new(); body.radius = 2.2; body.height = 11.0; body.radial_segments = 16; body.rings = 6
	var cab := BoxMesh.new(); cab.size = Vector3(1.4, 1.0, 3.2)
	var fin := BoxMesh.new(); fin.size = Vector3(0.15, 2.2, 1.8)
	var cols := [Color(0.95, 0.9, 0.8), Color(0.85, 0.35, 0.28), Color(0.3, 0.62, 0.62), Color(0.95, 0.72, 0.3)]
	var rng := RandomNumberGenerator.new(); rng.seed = 808
	for i in n:
		var s := Node3D.new(); s.name = "Airship%d" % i; add_child(s)
		var b := MeshInstance3D.new(); b.mesh = body; b.rotation.x = PI / 2
		var bm := StandardMaterial3D.new(); bm.albedo_color = cols[i % cols.size()]; bm.roughness = 0.7
		b.material_override = bm; s.add_child(b)
		var c := MeshInstance3D.new(); c.mesh = cab; c.position = Vector3(0, -2.6, 0.5)
		var cm := StandardMaterial3D.new(); cm.albedo_color = Color(0.3, 0.24, 0.2); cm.emission_enabled = true
		cm.emission = Color(1.0, 0.7, 0.4); cm.emission_energy_multiplier = 0.4
		c.material_override = cm; s.add_child(c)
		var fins: Array = []
		for k in 2:
			var f := MeshInstance3D.new(); fins.append(f); f.mesh = fin; f.position = Vector3(0, 0, -5.2); f.rotation.z = k * PI / 2
			f.material_override = cm; s.add_child(f)
		preload("res://scripts/level/ship545/ship545.gd").airship(b, c, fins)     # ship545
		for m in s.get_children():
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var centre := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-80, 60))
		ships.append([s, centre, rng.randf_range(170.0, 260.0), rng.randf_range(28.0, 60.0),
			rng.randf_range(0.008, 0.016) * (1.0 if i % 2 == 0 else -1.0), rng.randf() * TAU])

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	t += dt
	var cam := get_viewport().get_camera_3d()
	# the cable car: out and back on the return rope (about 70 s a round trip), pausing at the stations
	if car:
		var u := fmod(t / 35.0, 2.0)
		var k := u if u < 1.0 else 2.0 - u
		k = smoothstep(0.06, 0.94, k)
		car.position = RET_A.lerp(RET_B, k)
		car.rotation.z = sin(t * 1.3) * 0.03
		car.rotation.x = sin(t * 0.9 + 1.0) * 0.02
	if envelope:
		envelope.position = env_base + Vector3(0, sin(t * 0.55) * 0.3, 0)
		envelope.rotation.z = sin(t * 0.4) * 0.006
	for sp in ships:
		var a: float = sp[5] + t * float(sp[4])
		var c: Vector3 = sp[1]; var r: float = sp[2]
		var node: Node3D = sp[0]
		node.position = c + Vector3(cos(a) * r, float(sp[3]) + sin(t * 0.2 + float(sp[5])) * 2.0, sin(a) * r)
		var dir := Vector3(-sin(a), 0, cos(a)) * signf(float(sp[4]))
		node.rotation.y = atan2(dir.x, dir.z)
	# lantern flicker, only for the lamps near the camera (the list is rebuilt a few times a second; hidden
	# lamps, e.g. the ones thinned out on phones, are skipped), and every other frame on web/phone
	_cam_check -= dt
	if _cam_check <= 0.0 and cam:
		_cam_check = 0.4
		_near = false
		_near_lamps.clear()
		for e in lamps:
			if not is_instance_valid(e[0]): continue
			var l: OmniLight3D = e[0]
			if l.global_position.distance_to(cam.global_position) < (60.0 if _all_lamps else LAMP_NEAR) and (_all_lamps or l.is_visible_in_tree()):
				_near = true; _near_lamps.append(e)
	_flick_frame += 1
	if _near and (_all_lamps or not _lite or _flick_frame % 2 == 0):
		for e in (lamps if _all_lamps else _near_lamps):
			var l: OmniLight3D = e[0]
			if not is_instance_valid(l): continue
			var ph: float = e[2]
			l.light_energy = float(e[1]) * (0.9 + 0.07 * sin(t * 9.0 + ph) * sin(t * 5.3 + ph * 1.7) + 0.03 * sin(t * 23.0 + ph))
