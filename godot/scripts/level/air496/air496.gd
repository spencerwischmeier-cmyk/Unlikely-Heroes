extends Node3D
## air496 (H353, 2026-12-21): weather and air you can see in each area. PC only (phones build nothing). `--no-air496` = off.
## Most plumes, mists and motes were there already and smoke383 bends the plumes with wind225's gusts, so this adds only
## what was missing, near and mid-distance (the far view is atmos495's):
##   litter    leaves and scraps of paper on the open plazas and piers (HUBS): they lie still between gusts and, when
##             wind225's gust band reaches them, skitter, hop and tumble along the ground with it, pile up at walls, or go
##             over the edge. Vesk running through kicks them up. Up to 16 around Vesk, 2 draws.
##   gulls     six gulls hang on the wind off the docks' rims: nose to the wind, sliding about, then peeling off to
##             another spot (GULLS stations, checked clear by rays). One draw. They climb away when a fight is on.
##   shimmer   the air wobbles over the Depot 7 vents (a small quad per vent that bends the picture behind it).
##   shafts    dust in the sunbeams (look46 / look64 / look68) that vfx76 left without any.
##   align     falling leaves and petals, motes and the additive wall-vent wisps drifted to their own hand-typed side
##             (smoke383 leaves them alone): now downwind, and harder in a gust.
## `--no-air496-<part>` = one part off; `--air496-log`. Tests: air496_test.gd.
## air497 (`--no-air497` = off): the same picture for about half the script time. What the lens can't see is stepped a few
## times a second, what is over 9 m (gulls 45 m) from it every other frame, always by the time that has passed. Lying bits
## are looked at less often unless Vesk is within 5 m, and nothing is done for litter where there is none.
## air498 (`--no-air498` = off): a bit that comes down while the gust still blows goes straight up again.
## No colliders, no lights, nothing additive, no signs; grade, tonemap, glow and fog untouched.
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")
const B394 := preload("res://scripts/level/break394/break394.gd")
const K7 := preload("res://scripts/level/env477/env477_kit.gd")
const F339 := preload("res://scripts/level/fly339/fly339.gd")     # what is really there to see, ships without colliders too
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const REC := preload("res://scripts/level/react496/react496_rec.gd")
const SOLID := 1
static var AGAIN := not OS.get_cmdline_user_args().has("--no-air498")
const NEVER := 1 << 30
static var LEAN := not OS.get_cmdline_user_args().has("--no-air497")

## open floor -> share of its litter that is paper (the rest is leaves)
const HUBS := {"plaza": 0.45, "plaza_park": 0.2, "pier_a": 0.8, "pier_b": 0.8, "pier_c": 0.8, "pier_d": 0.85, "berth": 0.7,
	"terrace": 0.3, "bazaar": 0.45, "junkyard": 0.8, "yard_gate": 0.9}
const N_LITTER := 16
const N_GULLS := 6
const DOCKS := ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"]
const DEPOT := Rect2(100, 4, 54, 50)
const PAPER := [Color(0.8, 0.77, 0.68), Color(0.74, 0.72, 0.68), Color(0.8, 0.66, 0.42), Color(0.5, 0.64, 0.66)]
const LEAF := [Color(0.5, 0.6, 0.24), Color(0.72, 0.56, 0.2), Color(0.66, 0.38, 0.18), Color(0.42, 0.54, 0.26)]
enum { OFF, LIE, GO, FALL }
static var T555 := not OS.get_cmdline_user_args().has("--no-true555")

const HEAT := """
shader_type spatial;
// air496: warm air over a vent. A camera-facing quad that bends what is behind it, most in the middle and low down.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float strength = 0.01;
varying float away;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	away = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}
void fragment() {
	vec2 q = UV - 0.5;
	float mask = (1.0 - smoothstep(0.15, 0.5, abs(q.x))) * smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.85, UV.y);
	mask *= 1.0 - smoothstep(24.0, 38.0, away);
	vec2 n = vec2(noise(UV * vec2(5.0, 5.0) + vec2(0.0, TIME * 2.6)), noise(UV * vec2(4.0, 4.0) + vec2(7.0, TIME * 2.1))) - 0.5;
	vec2 suv = SCREEN_UV + n * strength * mask * clamp(8.0 / away, 0.4, 2.0);
	// never pull in something that stands in front of the vent (Vesk's outline)
	vec2 d = vec2(textureLod(depth_tex, suv, 0.0).r, FRAGCOORD.z);
	if (d.x > d.y) suv = SCREEN_UV;
	ALBEDO = textureLod(screen_tex, suv, 0.0).rgb;
	ALPHA = mask;
}
"""
const GULL := """
shader_type spatial;
// air496 gull: INSTANCE_CUSTOM x = wing angle, y = wing tip angle on top of it
render_mode cull_disabled;
void vertex() {
	float s = abs(VERTEX.x);
	VERTEX.y += INSTANCE_CUSTOM.x * s + INSTANCE_CUSTOM.y * max(s - 0.32, 0.0);
	VERTEX.x *= 1.0 - 0.18 * abs(INSTANCE_CUSTOM.x);
}
uniform bool srgb = true;      // true555: the colours are written as they should look; Forward+ read them as linear light (too pale)
void fragment() {
	ALBEDO = COLOR.rgb;
	if (srgb && !OUTPUT_IS_SRGB) { ALBEDO = mix(pow((ALBEDO + 0.055) / 1.055, vec3(2.4)), ALBEDO / 12.92, lessThan(ALBEDO, vec3(0.04045))); }
	ROUGHNESS = 0.9;
}
"""

class Bit:
	var st := OFF
	var paper := false
	var pos := Vector3.ZERO       # y = the floor under it
	var h := 0.0
	var vh := 0.0
	var vel := Vector2.ZERO
	var yaw := 0.0
	var roll := 0.0
	var spin := 0.0
	var k := 0.0                  # drawn size 0..1
	var t := 0.0
	var gs := 0.0                 # the gust on it, as last looked at
	var need := 0.5               # the gust that lifts it
	var gone := false             # shrinking away
	var wall := Vector2.ZERO      # the way out of the wall it is against
	var was := Vector3.ZERO       # where it was last looked at
	var at := 0.0                 # when it was last stepped
	var nook := false             # caught in a corner
	var every := 1                # stepped every so many frames (air497)

class Gull:
	var at := 0.0
	var every := 1
	var gs := 0.0
	var gt := 0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var to := 0
	var t := 0.0
	var ph := 0.0
	var yaw := 0.0
	var roll := 0.0
	var beat := 0.0
	var flap := 0.0

var L
var bits: Array = []
var gulls: Array = []
var stations: Array = []          # Vector3
var heats: Array = []
var shafts: Array = []            # CPUParticles3D
var aligned: Array = []           # [ParticleProcessMaterial or CPUParticles3D, side pull, up pull, inverse basis, where]
var stats := { launched = 0, kicked = 0, walls = 0, over = 0, spawned = 0, hops = 0 }
var log_on := OS.get_cmdline_user_args().has("--air496-log")
var _mm: Array = [null, null]     # leaves, paper
var _gm: MultiMesh
var _gn: MultiMeshInstance3D
var _hubs: Array = []             # [Rect2, floor y, paper share]
var _dock_c := Vector2.ZERO
var _dock_r := 0.0
var _rng := RandomNumberGenerator.new()
var _q := PhysicsRayQueryParameters3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _wd := Vector2.ZERO
var _f := 0
var _t := 0.0
var _scan := 0
var _isle := 0
var _docks := Rect2()
var _near_docks := Rect2()
## boxes the gulls stay out of: where the evacuation shuttle comes in, holds and leaves off Pier A (panic/evac.gd DOCK,
## no collider), then every big single mesh round the docks
var _hulls: Array = [AABB(Vector3(52, -20, 43.5), Vector3(44, 90, 110))]
var _gulls_in := not part("gulls")
var _walk = null
var _seen := {}                   # instance ids
var _fight := false
var _hub := -1
var _next := 0
var _turn := 0
var _live := 0                    # bits in use
var _due := PackedInt32Array()    # (air497) the frame each bit is stepped next; NEVER = not in use
var _gdue := PackedInt32Array()   # the same for the gulls
var _lens := Vector3.ZERO
var _look := Vector3.FORWARD
var _fov := 0.0
var _cone := 0.0                   # cos² of the picture's half angle
var timed := false                 # (dev) air496_test sums the script time into us
var us := 0
var us_tick := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-air496") and not Device.phone()

static func part(p: String) -> bool:
	return not OS.get_cmdline_user_args().has("--no-air496-" + p)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved per frame
	process_priority = 220
	_rng.seed = 496353
	_q.collision_mask = SOLID; _sq.collision_mask = SOLID; _sq.shape = _ball
	_wd = W225.dir()
	for n in HUBS:
		if L.islands.has(n): _hubs.append([(L.islands[n] as Rect2).grow(-0.6), float(L.heights.get(n, 0.0)), float(HUBS[n])])
	if part("litter") and not _hubs.is_empty():
		_mm[0] = _multi("Leaves", _sheet(0.2, 0.11, true), N_LITTER)
		_mm[1] = _multi("Paper", _sheet(0.3, 0.21, false), N_LITTER)
		for i in N_LITTER: bits.append(Bit.new()); _due.append(NEVER)

## the parts that read what other layers built, once those are done
func _late() -> void:
	if part("shimmer"): _build_heat()
	if part("shafts"): _build_shafts()
	for n in DOCKS: if L.islands.has(n): _near_docks = (L.islands[n] as Rect2).grow(14.0) if _near_docks.size == Vector2.ZERO else _near_docks.merge((L.islands[n] as Rect2).grow(14.0))
	_walk = S435.Walk.new(L)
	if log_on: print("[air496] hubs %d, vents %d, shafts %d" % [_hubs.size(), heats.size(), shafts.size()])

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	_q.from = a; _q.to = b
	return get_world_3d().direct_space_state.intersect_ray(_q)

func clear_at(p: Vector3, r: float) -> bool:
	_ball.radius = r
	_sq.transform.origin = p; _sq.motion = Vector3.ZERO
	return get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty()

## a gull's whole way from a to b, with room to spare
func clear_way(a: Vector3, b: Vector3) -> bool:
	_ball.radius = 1.4
	_sq.transform.origin = a; _sq.motion = b - a
	if get_world_3d().direct_space_state.cast_motion(_sq)[0] < 1.0: return false
	var n := ceili(a.distance_to(b))
	for i in n + 1: if _seen_at(a.lerp(b, float(i) / n), 0.9): return false
	return true

## something drawn there, collider or not (fly339's map of the level, and the parked ships, which it leaves out)
func _seen_at(p: Vector3, r: float) -> bool:
	for b: AABB in _hulls: if b.grow(r).has_point(p): return true
	return F339.me != null and is_instance_valid(F339.me) and F339.me.blocked_at(p, r)

func _roomy(p: Vector3) -> bool:
	if not clear_at(p, 3.6): return false
	if F339.me != null and is_instance_valid(F339.me):       # nothing overhead: under something, or inside a hull
		for x in 3: for z in 3:
			var k: Vector3i = F339.me._key(p + Vector3(x - 1, 0, z - 1) * 2.4)
			if (int(F339.me.cols.get(Vector2i(k.x, k.z), 0)) >> clampi(k.y + F339.YOFF, 0, 62)) != 0: return false
	for x in 3: for y in 3: for z in 3: if _seen_at(p + Vector3(x - 1, y - 1, z - 1) * 2.4, 0.8): return false
	return true

func _multi(nm: String, mesh: Mesh, n: int, custom := false) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = custom
	m.mesh = mesh; m.instance_count = n
	for i in n: m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)); m.set_instance_color(i, Color.WHITE)
	m.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))
	var mi := MultiMeshInstance3D.new(); mi.name = "Air496_" + nm; mi.multimesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if custom: _gn = mi
	return m

# ------------------------------------------------------------------ meshes
## a curled sheet (leaf: pointed ends, a fold along the rib), lying in xz, centred
static func _sheet(w: float, d: float, leaf: bool) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 5
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / (cols - 1) * 2.0 - 1.0; var v := j - 1.0
		var half := d * 0.5 * (sqrt(maxf(0.0, 1.0 - u * u * 0.98)) if leaf else 1.0)
		var y := (0.16 * u * u + 0.12 * absf(v)) * w if leaf else (0.22 * u * u + 0.1 * u * v) * w
		return Vector3(u * w * 0.5, y, v * half)
	for i in cols - 1:
		for j in 2:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: st.add_vertex(pt.call(i + c[0], j + c[1]))
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.metallic_specular = 0.2
	mat.vertex_color_is_srgb = T555     # true555: as written on Forward+ too; no change on gl_compatibility
	m.surface_set_material(0, mat)
	return m

## 1.3 m across: a tapered body and head, two long bent wings with dark tips, nose along -z
static func _gull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.86, 0.86, 0.83); var grey := Color(0.5, 0.55, 0.6); var dark := Color(0.12, 0.12, 0.14); var beak := Color(0.85, 0.55, 0.18)
	var rings := [[-0.34, 0.0, 0.0], [-0.27, 0.03, 0.02], [-0.21, 0.055, 0.02], [-0.12, 0.07, 0.0], [0.05, 0.075, -0.01], [0.2, 0.035, 0.0], [0.34, 0.05, 0.01]]
	for r in rings.size() - 1:
		var a: Array = rings[r]; var b: Array = rings[r + 1]
		var last: bool = r == rings.size() - 2       # the tail is a flat fan
		for s in 6:
			var p := []
			for e in [[a, s], [b, s], [b, s + 1], [a, s], [b, s + 1], [a, s + 1]]:
				var an: float = TAU * float(e[1]) / 6.0
				var flat := 0.25 if last and e[0] == b else 1.0
				p.append(Vector3(cos(an) * float(e[0][1]) * (1.8 if last and e[0] == b else 1.0), sin(an) * float(e[0][1]) * flat + float(e[0][2]), float(e[0][0])))
			for v in p: st.set_color(beak if r == 0 else white); st.add_vertex(v)
	for sd in [-1.0, 1.0]:
		# leading / trailing edge points from the shoulder to the tip
		var le := [Vector3(0.05, 0.03, -0.13), Vector3(0.32, 0.05, -0.2), Vector3(0.52, 0.05, -0.12), Vector3(0.68, 0.04, 0.03)]
		var te := [Vector3(0.05, 0.03, 0.06), Vector3(0.32, 0.05, -0.03), Vector3(0.52, 0.05, 0.0), Vector3(0.68, 0.04, 0.05)]
		for i in 3:
			for v in [le[i], te[i], te[i + 1], le[i], te[i + 1], le[i + 1]]:
				st.set_color(dark if i == 2 else grey); st.add_vertex(Vector3(v.x * sd, v.y, v.z))
	st.generate_normals()
	var m := st.commit()
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(GULL)      # (air499's birds too; o631 has drawn it behind the title)
	var mat := ShaderMaterial.new(); mat.shader = sh
	mat.set_shader_parameter("srgb", T555)
	m.surface_set_material(0, mat)
	return m

# ------------------------------------------------------------------ building the late parts
## spots just off the docks' rims, in open air all round: one island a tick, once fly339's map is there. True when done
## gull512 (`--no-gull512` = off): an island's 28 spots are drawn together but tried 3 a tick, not all in one (12-26 ms). It is
## done before the next island's turn, ten ticks on, so the same stations come out at the same time.
static var SPREAD: bool = not OS.get_cmdline_user_args().has("--no-gull512")
const PERCHES := 3
var _perch: Array[Vector3] = []
func _perches(n: int) -> void:
	for p in _perch.slice(0, n):
		if _roomy(p) and _roomy(p + Vector3(0, 4.0, 0)) and _roomy(p + Vector3(0, 7.0, 0)): stations.append(p)
	_perch = _perch.slice(n)

func _build_gulls() -> bool:
	if _walk != null: return false
	if F339.me != null and is_instance_valid(F339.me) and not F339.me.built: return false
	if _isle < DOCKS.size():
		var n: String = DOCKS[_isle]; _isle += 1
		if not L.islands.has(n): return false
		var r: Rect2 = L.islands[n]; var y := float(L.heights.get(n, 0.0))
		_docks = r if _docks.size == Vector2.ZERO else _docks.merge(r)
		for i in 28:
			var u := _rng.randf(); var out := _rng.randf_range(3.5, 9.0)
			var p2: Vector2 = [Vector2(r.position.x - out, r.position.y + u * r.size.y), Vector2(r.end.x + out, r.position.y + u * r.size.y),
				Vector2(r.position.x + u * r.size.x, r.position.y - out), Vector2(r.position.x + u * r.size.x, r.end.y + out)][i % 4]
			if L.islands.values().any(func(q): return (q as Rect2).grow(2.0).has_point(p2)): continue
			var p := Vector3(p2.x, y + _rng.randf_range(3.5, 7.5), p2.y)
			_perch.append(p)
		_perches(PERCHES if SPREAD else _perch.size())
		return false
	if stations.size() >= 8:
		_dock_c = _docks.get_center(); _dock_r = _docks.size.length() * 0.5 + 50.0
		_gm = _multi("Gulls", _gull_mesh(), N_GULLS, true)
		for i in N_GULLS:
			var g := Gull.new(); g.to = (i * stations.size()) / N_GULLS; g.pos = stations[g.to]; g.t = _rng.randf_range(3.0, 12.0); g.ph = i * 2.1
			gulls.append(g); _gdue.append(0)
	if log_on: print("[air496] gulls %d on %d stations, %d" % [gulls.size(), stations.size(), hash(stations)])
	return true

func _build_heat() -> void:
	var at: Array = []        # [spot, outward]
	for e in REC.rec.values():
		if e[0] != "ventbox": continue
		var x: Transform3D = e[2]
		at.append([x.origin, x.basis.z.normalized()])
	if at.is_empty():         # react496 is off, so nothing noted the vents: the wisps sit on them
		for c in _wisps(): at.append([(c as Node3D).global_position - Vector3(0, 0.5, 0), Vector3.ZERO])
	var q := QuadMesh.new(); q.size = Vector2(1.3, 1.7)
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(HEAT)      # (o727 has drawn it behind the title)
	var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = -1        # under the steam, so the wisps still show
	q.material = m
	for e in at:
		var p: Vector3 = e[0]
		if not DEPOT.has_point(Vector2(p.x, p.z)): continue
		p += (e[1] as Vector3) * 0.5 + Vector3(_wd.x * 0.1, 0.6, _wd.y * 0.1)
		if K7.near_sign(L, p, 2.0): continue
		var close := false
		for h in heats: if (h as Node3D).position.distance_to(p) < 1.0: close = true; break
		if close: continue
		var n := MeshInstance3D.new(); n.name = "Air496_heat_%d" % heats.size(); n.mesh = q
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 40.0       # the shader has faded it out by 38 m
		add_child(n); n.position = p
		heats.append(n)
		if log_on: print("[air496] shimmer at ", p.snapped(Vector3.ONE * 0.1))

func _build_shafts() -> void:
	var have: Array = []
	var v = L.get_node_or_null("Vfx76")
	if v: for e in v.em: if e.kind == "mote": have.append(e.pos)
	for lk in ["res://scripts/level/look46/look46.gd", "res://scripts/level/look64/look64.gd", "res://scripts/level/look68/look68.gd"]:
		for s: Vector3 in load(lk)._placed.get("shaft", []):
			var p := s + Vector3(0, 3.0, 0)
			if have.any(func(h): return (h as Vector3).distance_to(p) < 5.0): continue
			have.append(p)
			var m := K7.motes("Air496_shaft_%d" % shafts.size(), p, Vector3(2.2, 2.6, 2.2), 26 + shafts.size(), 26)
			add_child(m); shafts.append(m)

## the small additive wisps over the wall vents (env361_walls.steam_at)
func _wisps() -> Array:
	var out: Array = []
	for h in L.get_children():
		if not String(h.name).begins_with("Env"): continue
		for c in h.get_children():
			if c is CPUParticles3D and c.material_override is StandardMaterial3D and c.amount == 8 \
				and (c.material_override as StandardMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD: out.append(c)
	return out

## every emitter in the level that is not one of smoke383's plumes and pulls sideways off the wind (walked a slice a tick)
func _visit(p: Node) -> void:
	if p is MeshInstance3D:
		var m := p as MeshInstance3D
		if m.mesh != null and not m.top_level and m.is_visible_in_tree():
			var b := m.global_transform * m.mesh.get_aabb()
			if minf(b.size.x, minf(b.size.y, b.size.z)) > 2.5 and maxf(b.size.x, b.size.z) > 6.0 and maxf(b.size.x, b.size.z) < 70.0 \
				and _near_docks.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)) and b.position.y < 30.0 and b.end.y > 0.0: _hulls.append(b)
		return
	if not (p is GPUParticles3D or p is CPUParticles3D): return
	if not part("align"): return
	var gp := p as GPUParticles3D
	var o: Object = (gp.process_material as ParticleProcessMaterial) if gp else (p as CPUParticles3D)
	if o == null or p.has_meta(&"s383") or o.particle_flag_align_y or bool(p.get("one_shot")) and p.get_parent().name != &"Air150": return
	if p.get("local_coords") or _seen.has(o.get_instance_id()): return
	_seen[o.get_instance_id()] = true
	var g: Vector3 = o.gravity
	var side := Vector2(g.x, g.z)
	if side.length() < 0.02 or side.normalized().dot(_wd) > 0.97: return
	_align(o, g, o.direction, (p as Node3D).global_position, g.y < 0.0 and g.y > -0.6)

func _align(p: Object, g: Vector3, d: Vector3, at: Vector3, falls: bool) -> void:
	var side := Vector2(g.x, g.z).length()
	p.gravity = Vector3(_wd.x * side, g.y, _wd.y * side)
	if falls:             # leaves and petals set off downwind too
		var ds := Vector2(d.x, d.z).length()
		p.direction = Vector3(_wd.x * ds, d.y, _wd.y * ds)
	aligned.append([p, side, g.y, at])

# ------------------------------------------------------------------ running
## smoke383 / wind225 agree on this: 0 between the bands, 1 on a crest
static func gust(p: Vector3) -> float: return W365.gust01(p)

func _physics_process(_dt: float) -> void:
	if not timed: _tick(); return
	var t0 := Time.get_ticks_usec(); _tick(); var d := Time.get_ticks_usec() - t0; us += d; us_tick += d

func _process(dt: float) -> void:
	if not timed: _step(dt); return
	var t0 := Time.get_ticks_usec(); _step(dt); us += Time.get_ticks_usec() - t0

func _tick() -> void:
	_f += 1
	if _f < 130: return
	if _f == 130: _late(); return
	if not _perch.is_empty(): _perches(PERCHES)
	if not _gulls_in and _f % 10 == 0: _gulls_in = _build_gulls()
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp: Vector3 = pl.global_position
	if _walk != null and _f > 440:       # (smoke383 has made its last round by then)
		if _walk.step(Time.get_ticks_usec() + 600, _visit):
			_walk = null; _seen.clear()
			if log_on: print("[air496] aligned %d drifters, %d big hulls round the docks" % [aligned.size(), _hulls.size()])
	if _f % 12 == 0: _fight = B394.in_fight()
	if not shafts.is_empty() and (not LEAN or _f % 4 == 0):
		_scan = (_scan + 1) % shafts.size()
		var s := shafts[_scan] as CPUParticles3D
		var near := s.global_position.distance_to(pp) < 42.0
		if near and not s.emitting: preload("res://scripts/level/fx482/fx482.gd").warm_restart(s)
		elif not near and s.emitting: s.emitting = false
	if not aligned.is_empty() and _f % (4 if LEAN else 2) == 0:       # one at a time: each comes round every half second or so (air497: every second)
		_next = (_next + 1) % aligned.size()
		var a: Array = aligned[_next]
		if is_instance_valid(a[0]) and (a[3] as Vector3).distance_squared_to(pp) < 4900.0:
			var m: float = a[1] * (0.5 + 1.5 * gust(a[3]))
			a[0].gravity = Vector3(_wd.x * m, a[2], _wd.y * m)
	if not bits.is_empty() and (not LEAN or _f % 2 == 0): _litter_rays(pp)

func _step(dt: float) -> void:
	if _f <= 130: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	dt = F887.cap(dt); _t += dt; _turn += 1
	if LEAN and _turn % 2 == 0 and (_live > 0 or _gn != null and _gn.visible):
		var c := get_viewport().get_camera_3d()
		if c != null:
			var x := c.global_transform
			_lens = x.origin; _look = -x.basis.z
			if absf(c.fov - _fov) > 1.0:       # the cone round the whole picture (corners), and a few degrees more
				_fov = c.fov
				var v := get_viewport().get_visible_rect().size
				var h := tan(deg_to_rad(_fov * 0.5)) * Vector2(1.0, v.x / maxf(v.y, 1.0)).length()
				_cone = pow(cos(minf(atan(h) + 0.12, 1.5)), 2.0)
	if not bits.is_empty(): _litter(pl.global_position, pl.velocity)
	if not gulls.is_empty(): _gulls(pl.global_position)

# ------------------------------------------------------------------ litter
## one bit a tick: is its floor still there, or put a spare one down somewhere near
func _litter_rays(pp: Vector3) -> void:
	if LEAN and _live == 0 and _hub < 0 and _f % 30 != 0: return
	var k := _f / 2 if LEAN else _f       # (120 ticks a second; air497 comes here every other one)
	for i in range(k % 5, bits.size(), 5):       # the ones on the move are looked at 24 times a second (air497: 12)
		var m: Bit = bits[i]
		if m.st == GO and m.every < 8: _feel(m)      # (out of sight: with each step, in _litter)
	if _f % 30 == 0:
		_hub = -1
		for i in _hubs.size():
			if (_hubs[i][0] as Rect2).grow(4.0).has_point(Vector2(pp.x, pp.z)) and absf(pp.y - float(_hubs[i][1])) < 4.0: _hub = i; break
	var j := k % bits.size()
	var b: Bit = bits[j]
	if b.st == OFF:
		if _hub >= 0 and not _fight: _spawn(b, pp)
		return
	if b.st == LIE and (not LEAN or (k / bits.size()) % 3 == 0):       # (air497: each one every 0.8 s)
		_feel(b)
		if b.st == LIE: _draw(j, b)

## its floor, the edge, and what stands in its way (from where it was last looked at, so it can't slip through)
func _feel(b: Bit) -> void:
	var up := Vector3(0, b.h + 0.12, 0)
	if b.st == GO:
		b.gs = gust(b.pos)
		if b.wall != Vector2.ZERO:      # still along the wall it met?
			var o := Vector3(b.wall.x, 0, b.wall.y)
			if _ray(b.pos + up + o * 0.05, b.pos + up - o * 0.5).is_empty(): b.wall = Vector2.ZERO
		var way := Vector3(b.pos.x - b.was.x, 0, b.pos.z - b.was.z)
		var lead := way.normalized() * 0.2 + Vector3(b.vel.x, 0, b.vel.y) * (0.1 if b.every < 8 else 0.2)       # as far as it gets before the next look
		var from := Vector3(b.was.x, b.pos.y, b.was.z) + up
		var w := _ray(from, from + way + lead) if way + lead != Vector3.ZERO else {}
		if w.is_empty(): b.nook = false
		else:
			var n := Vector2(w.normal.x, w.normal.z)
			if n.length() < 0.5: n = Vector2(-lead.x, -lead.z)
			n = n.normalized()
			if b.wall == Vector2.ZERO: stats.walls += 1
			elif b.wall.dot(n) < 0.7: b.vel = Vector2.ZERO; b.nook = true      # a corner
			else: b.nook = false
			b.wall = n
			var d := Vector2(b.pos.x - w.position.x, b.pos.z - w.position.z).dot(n)
			if d < 0.16 or (AGAIN and b.every == 8):       # (air498: out of sight it goes right up to the wall it was about to meet)
				b.pos.x += n.x * (0.16 - d); b.pos.z += n.y * (0.16 - d)
	var hit := _ray(b.pos + Vector3(0, b.h + 0.4, 0), b.pos + Vector3(0, -0.6, 0))
	if hit.is_empty():
		b.st = FALL; b.t = 0.0; b.vh = 0.3; stats.over += 1
		return
	var y: float = hit.position.y
	if y - b.pos.y <= 0.3 or b.pos.y + b.h >= y - 0.1: b.h = maxf(0.0, b.h + b.pos.y - y); b.pos.y = y
	else: b.pos.x = b.was.x; b.pos.z = b.was.z; b.vel = Vector2.ZERO      # came down into a low wall: back to this side of it
	b.was = b.pos
	if (b.wall != Vector2.ZERO or (b.st == LIE and (not LEAN or b.t < 2.0))) and not clear_at(b.pos + Vector3(0, b.h + 0.09, 0), 0.05): b.gone = true      # caught in something after all

func _spawn(b: Bit, pp: Vector3) -> void:
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(7.0, 21.0)
	var c := Vector2(pp.x, pp.z) - _wd * 4.0 + Vector2(cos(a), sin(a)) * r
	var hb: Array = _hubs[_hub]
	if not (hb[0] as Rect2).has_point(c): return
	var top := Vector3(c.x, pp.y + 2.2, c.y)
	var hit := _ray(top, top + Vector3(0, -4.5, 0))
	if hit.is_empty() or hit.normal.y < 0.97 or absf(hit.position.y - float(hb[1])) > 1.2: return
	if not _ray(hit.position + Vector3(0, 0.05, 0), hit.position + Vector3(0, 7.0, 0)).is_empty(): return      # open sky only
	if not clear_at(hit.position + Vector3(0, 0.45, 0), 0.35): return
	b.at = _t; b.every = 1; _live += 1
	b.st = LIE; b.gone = false; b.k = 0.0; b.t = 0.0; b.pos = hit.position; b.was = b.pos; b.h = 0.0; b.vh = 0.0; b.vel = Vector2.ZERO
	b.wall = Vector2.ZERO; b.nook = false; b.paper = _rng.randf() < float(hb[2]); b.yaw = _rng.randf() * TAU; b.roll = 0.0; b.need = _rng.randf_range(0.3, 0.8)
	var i := bits.find(b)
	_due[i] = 0
	var set_: Array = PAPER if b.paper else LEAF
	(_mm[int(b.paper)] as MultiMesh).set_instance_color(i, (set_[_rng.randi() % set_.size()] as Color) * _rng.randf_range(0.85, 1.05))
	stats.spawned += 1

## how often something at p needs stepping: every frame up close, every other frame past `far`, every 8th out of sight
func _pace(p: Vector3, far: float) -> int:
	var o := p - _lens
	var d := o.length_squared()
	if d < 9.0: return 1
	var a := o.dot(_look)
	if a <= 0.0 or a * a < d * _cone: return 8
	return 2 if d > far * far else 1

func _litter(pp: Vector3, pv: Vector3) -> void:
	var fast := Vector2(pv.x, pv.z).length()
	if _live == 0: return
	for i in _due.size():
		if LEAN and _due[i] > _turn: continue
		var b: Bit = bits[i]
		if b.st == OFF or (not LEAN and (i + _turn) % b.every != 0): continue
		var dt := _t - b.at
		b.at = _t
		b.t += dt
		var dx := b.pos.x - pp.x; var dz := b.pos.z - pp.z
		var d2 := dx * dx + dz * dz
		if d2 > 900.0 or (b.st == LIE and b.t > 25.0): b.gone = true
		var was := b.k
		b.k = move_toward(b.k, 0.0 if b.gone else 1.0, dt * 2.5)
		if b.gone and b.k <= 0.0:
			b.st = OFF; _draw(i, b)
			_due[i] = NEVER; _live -= 1
			continue
		if d2 < 1.7 and fast > 4.0 and absf(pp.y - b.pos.y) < 1.2 and b.st != FALL and b.h < 0.3:       # Vesk runs through it
			b.st = GO; b.t = 0.0; b.vh = _rng.randf_range(1.6, 2.8); b.h = maxf(b.h, 0.02); b.spin = _rng.randf_range(6.0, 11.0)
			b.vel = Vector2(pv.x, pv.z) * 0.35 + Vector2(dx, dz).normalized() * 1.2; stats.kicked += 1
		match b.st:
			LIE:
				if not _fight and b.k >= 1.0:
					var g := gust(b.pos)
					if g > b.need:
						b.gs = g; _lift(b)
				if b.k != was: _draw(i, b)
				if b.st == LIE:       # lying still: every fourth frame, or less with Vesk well away
					b.every = 1 if b.k < 1.0 or b.gone else (4 if d2 < 25.0 or not LEAN else 12)
					_due[i] = _turn + b.every
					continue
			GO:
				var g := b.gs
				var want := _wd * (0.5 + 4.2 * g) * (1.25 if b.paper else 1.0)
				if _fight: want = Vector2.ZERO
				var side := sin(_t * 1.7 + i * 2.3) * 0.9 * g
				want += Vector2(-_wd.y, _wd.x) * side
				b.vel = b.vel.lerp(want, 1.0 - exp(-(2.2 if b.h > 0.02 else 1.1) * dt))
				if b.wall != Vector2.ZERO: b.vel -= b.wall * minf(b.vel.dot(b.wall), 0.0)       # along the wall, or it stays there
				if AGAIN and b.nook and b.every == 8: b.vel = b.vel.limit_length(0.2)      # (air498: a long step would throw it out of its corner)
				var drop := (3.2 if b.paper else 4.2) * dt
				b.vh -= drop
				b.h += (b.vh + (drop * 0.5 if LEAN else 0.0)) * dt       # (the same hop however long the step)
				var down := false
				if b.h <= 0.0:
					var late := clampf(b.h / b.vh, 0.0, dt) if b.vh < 0.0 else 0.0      # it touched down this long ago
					b.h = 0.0
					var sp := b.vel.length()
					if sp > 0.9: b.vh = _rng.randf_range(0.5, 1.0) + sp * _rng.randf_range(0.1, 0.35); stats.hops += 1
					else: b.vh = 0.0
					b.spin = _rng.randf_range(3.0, 7.0) * minf(sp, 2.0) * 0.6
					if sp < 0.35:
						b.st = LIE; b.t = 0.0; b.need = _rng.randf_range(0.35, 0.8); down = true
						if LEAN and AGAIN and not _fight and not b.gone and g > b.need:      # air498: the gust takes it straight up again, as it does
							_lift(b); b.h = maxf(0.02, b.vh * late)                          # a frame later when every frame is stepped (flutter at a wall)
				b.roll = (b.roll + b.spin * dt) if b.h > 0.0 else lerp_angle(b.roll, 0.0, 1.0 - exp(-8.0 * dt))
				if b.st == LIE: b.roll = 0.0
				b.yaw += side * dt * 1.5
				b.pos.x += b.vel.x * dt; b.pos.z += b.vel.y * dt
				if LEAN and (b.every == 8 or down): _feel(b)      # and where it comes to rest, so none is left in a wall
			FALL:
				b.vh = maxf(b.vh - 2.0 * dt, -1.6); b.h += b.vh * dt
				b.vel = b.vel.lerp(_wd * 2.2, dt); b.roll += 4.0 * dt; b.yaw += sin(_t * 2.0 + i) * dt * 2.0
				b.pos.x += b.vel.x * dt; b.pos.z += b.vel.y * dt
				if b.t > 4.0: b.gone = true
		b.every = _pace(b.pos, 9.0) if LEAN and d2 > 9.0 else 1
		_due[i] = _turn + b.every
		_draw(i, b)

## a gust sets it off
func _lift(b: Bit) -> void:
	b.st = GO; b.t = 0.0; b.vh = _rng.randf_range(0.6, 1.6); b.h = 0.02
	b.spin = _rng.randf_range(4.0, 9.0) * (0.6 if b.paper else 1.0); stats.launched += 1

func _draw(i: int, b: Bit) -> void:
	var m: MultiMesh = _mm[int(b.paper)]
	if b.st == OFF: m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)); return
	# it tumbles about the axis across the wind, turned to its own heading
	var bs := Basis(Vector3(-_wd.y, 0, _wd.x), -b.roll) * Basis(Vector3.UP, b.yaw)
	m.set_instance_transform(i, Transform3D(bs * b.k, b.pos + Vector3(0, b.h + 0.015 + 0.07 * absf(sin(b.roll)), 0)))

# ------------------------------------------------------------------ gulls
func _gulls(pp: Vector3) -> void:
	var near := Vector2(pp.x, pp.z).distance_to(_dock_c) < _dock_r
	if _gn.visible != near: _gn.visible = near
	if not near: return
	var wind := Vector3(_wd.x, 0, _wd.y)
	for i in _gdue.size():
		if LEAN and _gdue[i] > _turn: continue
		var g: Gull = gulls[i]
		var dt := minf(_t - g.at, 0.4)       # (8 frames at 20 a second; 0.2 had them in slow motion below 40)
		g.at = _t
		if LEAN: g.every = _pace(g.pos, 45.0); _gdue[i] = _turn + g.every
		var at: Vector3 = stations[g.to]
		g.t -= dt
		if g.t <= 0.0 or (g.pos.distance_squared_to(pp) < 36.0 and g.t < 100.0 and _t > g.beat): _peel(g, i)
		g.gt += 1
		if not LEAN or g.gt % 4 == 1 or g.every == 8: g.gs = gust(g.pos)      # the band rolls by over seconds
		var k := g.gs
		# it hangs on the wind: lifted and pushed back a little in a gust, sliding across it in between
		var goal := at + Vector3(-_wd.y, 0, _wd.x) * sin(_t * 0.31 + g.ph) * 1.9 + wind * (sin(_t * 0.23 + g.ph * 1.7) * 0.8 + k * 0.9)
		goal.y += sin(_t * 0.47 + g.ph) * 0.7 + k * 0.9 + (7.0 if _fight else 0.0)
		var to := goal - g.pos
		var want := to.limit_length(8.0) * 0.8
		g.vel = g.vel.lerp(want, 1.0 - exp(-1.3 * dt))
		g.pos += g.vel * dt
		var air := g.vel - wind * (5.5 + 2.5 * k)         # what it feels: still over the ground means nose to the wind
		var yaw := atan2(-air.x, -air.z)
		var turn := angle_difference(g.yaw, yaw)
		g.yaw += turn * (1.0 - exp(-2.5 * dt))
		g.roll = lerpf(g.roll, clampf(turn * 1.1 + sin(_t * 0.9 + g.ph) * 0.1, -0.7, 0.7), 1.0 - exp(-3.0 * dt))
		var beating := g.vel.y > 0.6 or Vector2(air.x, air.z).length() > 9.5
		var w := 0.1 + 0.05 * sin(_t * 2.1 + g.ph); var tip := -0.35 - 0.1 * sin(_t * 1.3 + g.ph)
		g.flap = move_toward(g.flap, 1.0 if beating else 0.0, dt * 3.0)
		if g.flap > 0.0:
			var s := _t * 4.2 * TAU * 0.8 + g.ph
			w = lerpf(w, 0.15 + 0.55 * sin(s), g.flap); tip = lerpf(tip, -0.2 - 0.5 * cos(s), g.flap)
		_gm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, g.yaw) * Basis(Vector3.RIGHT, clampf(g.vel.y * 0.08, -0.35, 0.3)) * Basis(Vector3.BACK, g.roll), g.pos))
		_gm.set_instance_custom_data(i, Color(w, tip, 0, 0))

## off to another spot it can reach in a clear straight line
func _peel(g: Gull, _i: int) -> void:
	g.t = _rng.randf_range(8.0, 18.0); g.beat = _t + 2.0
	for k in 12:
		var j := _rng.randi() % stations.size()
		if j == g.to: continue
		var p: Vector3 = stations[j]
		var d := g.pos.distance_to(p)
		if d < 8.0 or d > 70.0: continue
		var taken := false
		for o in gulls: if (o as Gull).to == j: taken = true; break
		if taken: continue
		if clear_way(g.pos, p): g.to = j; return
