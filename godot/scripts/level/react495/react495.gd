extends Node
## react495 (H312, level 1, PC tier): soft and hanging things give way to Vesk. `--no-react495` = off (phones: off, nothing
## is patched there). Report: /mnt/project-files/manager/react495/report.md.
##
## Before: react44/71/73's own props, trees, water, lamps and loose litter answered him, and blasts moved the cloth and
## plants (blast393). But the level's own planting, cloth and lamps (the wind225 shader families) only knew the wind: Vesk ran
## through beds, bushes, grass and nets without a leaf moving, shots passed through canopies, bunting and lamps, and
## landing on a stall's awning left it stiff. Market goods, crane loads, pennants, windsocks and wind cups ignored him too.
##
## 1 TOUCH    (shader, no nodes) global parameters added to every shader wind225 patches (extend(), one line in its patch()):
##              r495_b / r495_w   his body, and a copy trailing ~0.2 s behind: leaves, grass and cloth within 1.15 m part round
##                                him, lean the way he runs, and close again after he has gone
##              r495_p0..3 / q0..3   four short pulses (a shot passing or landing, a landing, a dash, a wrench swing): a push
##                                that springs back once and is gone in a second; a landing presses down, so awnings dip
##            The push is capped at 0.45 m and scaled by how loose each vertex is (roots, hems and hang points stay put).
## 2 GOODS    the chillies, garlic, herbs and baskets hung under the market canopies swing on their cords, and the washing on
##            the wall lines flaps (their batch instances are turned, only while they swing)
## 3 MOVERS   dock crane loads, pennants, windsocks, kites, wind cups and the Terrace's wind chimes swing (and ring) or spin harder when hit,
##            on top of the motion their own script gives them
## 4 VOICE    a soft rustle / flap / creak at the thing, and a few leaves shaken loose (inter91's pool). Existing sounds only.
## No colliders, lights, nodes per prop or instance uniforms. Cosmetic: no route, cover or damage changes.
## `--no-react495-touch|goods|movers|voice` = off one by one; `--react495-log` prints counts; `--react495-test` checks it;
## `--react495-shots=<prefix>` takes stills; `--react495-cost` times it.
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const Device := preload("res://scripts/device.gd")
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const BLAST := preload("res://scripts/level/blast393/blast393.gd")

const S435 := preload("res://scripts/level/spike435/spike435.gd")

const I656 := preload("res://scripts/level/i656/i656_rec.gd")

const NP := 4
const PULSE_LIFE := 1.1
const CELL := 2.0
const NEAR_R := 28.0             # m: goods and movers further than this are not looked at
const SLICE_US := 350            # the soft-spot index is built a slice a frame

static var OFF: bool = OS.get_cmdline_user_args().has("--no-react495")
static var inst = null
static func on() -> bool: return not OFF and not Device.phone()
static func part(n: String) -> bool: return on() and not OS.get_cmdline_user_args().has("--no-react495-" + n)

# ------------------------------------------------------------------ 1 TOUCH: shader text
const HELPER := """
global uniform vec4 r495_b; global uniform vec4 r495_v; global uniform vec4 r495_w;
global uniform vec4 r495_p0; global uniform vec4 r495_q0; global uniform vec4 r495_p1; global uniform vec4 r495_q1;
global uniform vec4 r495_p2; global uniform vec4 r495_q2; global uniform vec4 r495_p3; global uniform vec4 r495_q3;
vec3 r495_body(vec3 wp, vec4 b) {           // react495: Vesk's body (xyz = feet, w = push in metres)
	vec3 d = wp - b.xyz;
	float h = length(d.xz);
	if (b.w <= 0.001 || h > 1.15 || d.y < -0.4 || d.y > 2.2) return vec3(0.0);
	float k = (1.0 - h / 1.15) * smoothstep(-0.4, 0.0, d.y) * (1.0 - smoothstep(1.7, 2.2, d.y));
	return vec3(d.x, 0.0, d.z) / max(h, 0.15) * (k * b.w * 1.4) + vec3(r495_v.x, -0.2 * b.w, r495_v.z) * k;
}
vec3 r495_pulse(vec3 wp, vec4 p, vec4 q) {  // one pulse: q.xyz pushes everything in reach, q.w outward
	vec3 d = wp - p.xyz;
	float l = length(d);
	if (l >= p.w) return vec3(0.0);
	float k = 1.0 - l / p.w;
	return (q.xyz + d / max(l, 0.1) * q.w) * (k * (2.0 - k));
}
vec3 r495_at(vec3 wp) {
	vec3 o = r495_body(wp, r495_b) + r495_body(wp, r495_w) + r495_pulse(wp, r495_p0, r495_q0) + r495_pulse(wp, r495_p1, r495_q1)
		+ r495_pulse(wp, r495_p2, r495_q2) + r495_pulse(wp, r495_p3, r495_q3);
	return o / max(1.0, length(o) / 0.45);
}
"""
## family -> how loose the vertex is (r495v = the vertex before any sway), run at the end of vertex()
const LOOSE := {
	"leaf_clump": "float r495l = info.x * 0.9;",
	"grass_tuft": "float r495l = UV.y * UV.y * 0.9;",
	"garden_foliage": "float r495l = clamp(r495v.y + 0.6, 0.0, 1.2) * 0.6;",
	"terrace_cloth": "float r495l = k * 0.6;",
	"route_pennant": "float r495l = w * 0.6;",
	"mast_flag": "float r495l = k * 0.8;",
	"life144": """float r495l = 0.0;
	if (mode < 0.5) { r495l = clamp((r495v.z - bmin.z) / max(bsize.z, 0.01), 0.0, 1.0); r495l *= r495l * 0.7; }
	else if (mode < 1.5) { r495l = smoothstep(0.45, 1.0, length(r495v.xz - bmin.xz - bsize.xz * 0.5) / max(bsize.x * 0.5, 0.01)) * 0.5; }
	else if (mode < 2.5) { r495l = clamp((bmin.y + bsize.y - r495v.y) / max(bsize.y, 0.01), 0.0, 1.0); r495l *= r495l * 0.6; }
	else if (mode < 3.5) {      // a flower head or a leafy plant moves as one piece (its own spot's push), so it leans and doesn't stretch
		r495l = (0.4 + 0.6 * clamp((r495v.y - bmin.y) / max(bsize.y, 0.001), 0.0, 1.0)) * 0.8;
		vec3 r495o = MODEL_MATRIX[3].xyz;
		if (distance(r495o, (MODEL_MATRIX * vec4(r495v, 1.0)).xyz) < 1.6) { VERTEX += inverse(mat3(MODEL_MATRIX)) * (r495_at(r495o) * r495l); r495l = 0.0; }
	}
	else if (mode < 4.5) { r495l = clamp((r495v.x - bmin.x) / max(bsize.x, 0.01), 0.0, 1.0) * 0.7; }
	else { r495l = vcol.a * 0.7; }""",
	# lamps swing whole from their hang point (one push for the piece, more the lower the vertex); cables stay; tarps ripple
	"life147": """float r495l = mode < 0.5 ? 0.0 : (mode < 1.5 ? 0.0 : vcol.a * 0.6);
	if (mode < 0.5) {
		vec3 r495o = MODEL_MATRIX[3].xyz;
		float r495h = clamp(r495o.y + hang * length(MODEL_MATRIX[1].xyz) - (MODEL_MATRIX * vec4(r495v, 1.0)).y, 0.0, 1.2);
		vec3 r495p = r495_at(r495o);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (vec3(r495p.x, 0.0, r495p.z) * r495h * 0.9);
	}""",
}
const TAIL := "\n\tif (r495l > 0.001) VERTEX += inverse(mat3(MODEL_MATRIX)) * (r495_at((MODEL_MATRIX * vec4(r495v, 1.0)).xyz) * r495l);\n"

static var patched := {}          # family -> shaders patched
static var _reg_done := false
static func ensure() -> void:
	if _reg_done: return
	_reg_done = true
	for k in ["b", "v", "w", "p0", "q0", "p1", "q1", "p2", "q2", "p3", "q3"]:
		RenderingServer.global_shader_parameter_add("r495_" + k, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

## wind225.patch() hands each shader it has rewritten through here, with its family
static func extend(code: String, fam: String) -> String:
	if code == "" or not part("touch") or not LOOSE.has(fam) or code.contains("r495_at"): return code
	var at := code.find("global uniform vec4 wind225;")
	var vt := code.find("void vertex() {")
	if at < 0 or vt < at: return code
	var open := vt + "void vertex() {".length()
	var depth := 1; var i := open
	while i < code.length() and depth > 0:
		var ch := code[i]
		if ch == "{": depth += 1
		elif ch == "}": depth -= 1
		i += 1
	if depth != 0: return code
	var body := code.substr(open, i - 1 - open)
	if body.contains("return"): return code
	ensure()
	patched[fam] = int(patched.get(fam, 0)) + 1
	return code.substr(0, at) + HELPER + code.substr(at, open - at) + "\n\tvec3 r495v = VERTEX;" + body + "\n\t" + LOOSE[fam] + TAIL + "}" + code.substr(i)

# ------------------------------------------------------------------ 2 GOODS: hung by env422's market
static var _goods_rec := {}             # hang point (text) -> [hang point, length, [[batch key, index], ...], kind]; a reload writes the same keys
## env422 market calls this in place of its kit's goods(): the same pieces, and a note of which batch instances they are
static func goods(kit, B, top: Vector3, kind: int, rng: RandomNumberGenerator, ln: float) -> void:
	if not part("goods"): kit.goods(B, top, kind, rng); return
	var was := {}
	for k in B.xfs: was[k] = (B.xfs[k] as Array).size()
	kit.goods(B, top, kind, rng)
	var ps: Array = []
	for k in B.xfs:
		for i in range(int(was.get(k, 0)), (B.xfs[k] as Array).size()): ps.append([k, i])
	_goods_rec[str(top.snapped(Vector3.ONE * 0.01))] = [top, ln, ps, kind]

# ------------------------------------------------------------------ the node
var L: Node
var log_on := OS.get_cmdline_user_args().has("--react495-log")
var stats := { ready = false, soft = 0, goods = 0, movers = 0, pulses = 0, brushes = 0, kicks = 0, leaves = 0, sounds = 0 }
var kicked_kinds := {}
var body_amp := 0.0
var pulses: Array = []            # { p, r, q, rad, age }
var things: Array = []            # goods and movers: { kind, at, r, len, w0, damp, gain, cap, a: Vector2, v: Vector2, cd, live, ... }
var near: Array = []
var live: Array = []
var _soft := {}                   # cell -> PackedInt32Array of spots
var _sp := PackedVector3Array()
var _sr := PackedFloat32Array()
var _sk := PackedByteArray()      # 0 plant, 1 cloth, 2 lamp
var _todo: Array = []
var _mm = null                    # the MultiMesh being indexed: [xforms, box, kind, next]
var _frames := 0
var _wake := Vector3.ZERO
var _lean := Vector3.ZERO
var _was_ground := true
var _vy := 0.0
var _was_dash := false
var _swing_prev := 0.0
var _bolts := {}                  # bolt instance id -> [last position, velocity]
var _near_t := 0.0
var _brush_cd := 0.0
var _voice := true
var _touch := true
var _blast_seen := PackedInt32Array([0, 0, 0])
var _inter: Node = null
var _set := {}

func _ready() -> void:
	inst = self
	process_priority = 240                  # after the movers' own scripts (env451 214, env477 215, anim 0)
	process_physics_priority = 240
	_voice = part("voice"); _touch = part("touch")
	if _touch: ensure()
	for i in NP: pulses.append({ p = Vector3.ZERO, r = 0.0, q = Vector3.ZERO, rad = 0.0, age = 99.0 })

func _exit_tree() -> void:
	if inst == self: inst = null
	if log_on: print("[react495] totals ", stats, " kicked ", kicked_kinds)
	if _touch:
		for k in ["b", "w", "p0", "p1", "p2", "p3"]: RenderingServer.global_shader_parameter_set("r495_" + k, Vector4.ZERO)

# ------------------------------------------------------------------ what is there
## one look at each node of the level, a slice of a frame at a time (spike435's Walk, so no whole-level search in one frame)
var _walk: RefCounted = null
var _washing: Array = []
var _market: Node = null
var _do_movers := false
func _visit(d: Node) -> void:
	if d is GeometryInstance3D:
		if _touch: _todo.append(d.get_instance_id())
		if d is MultiMeshInstance3D and String(d.name).begins_with("E361_laundry_"): _washing.append(d)
		return
	if d.name == &"Env422_market": _market = d
	if not _do_movers or not d is Node3D: return
	if d.get_script() != null:
		if "cranes" in d and d.cranes is Array and "belts" in d:
			for c in d.cranes:
				if c.hang is Node3D: _thing({ kind = "load", node = c.hang, at = (c.hang as Node3D).global_position, down = 2.8, r = 2.4, w0 = 1.7, damp = 0.7, gain = 0.11, cap = 0.07 })
		elif "swingers" in d and d.swingers is Array and "kettle_t" in d:       # terrace_life (junk_life's are inter91's)
			for s in d.swingers:
				if not s.node is Node3D: continue
				var n := s.node as Node3D
				if n.get_child_count() == 8: _thing({ kind = "chime", node = n, at = n.global_position, down = 0.5, r = 0.55, w0 = 5.0, damp = 0.9, gain = 1.6, cap = 0.25 })     # tkit's wind chimes
				else: _thing({ kind = "kite", node = n, at = n.global_position, down = 0.0, r = 1.5, w0 = 3.5, damp = 1.0, gain = 2.0, cap = 0.5 })      # the windsock mast, the tethered kites
		return
	var nm := String(d.name)
	if not nm.begins_with("E4"): return
	var at: Vector3 = (d as Node3D).global_position
	if nm.begins_with("E451_flag"): _thing({ kind = "flag", node = d, at = at, down = 0.0, r = 1.2, w0 = 7.0, damp = 1.8, gain = 6.0, cap = 0.8 })
	elif nm.begins_with("E422_sock"): _thing({ kind = "sock", node = d, at = at, down = 0.0, r = 1.4, w0 = 5.0, damp = 1.5, gain = 4.0, cap = 0.7 })
	elif nm.begins_with("E451_anemo"): _thing({ kind = "cups", node = d, at = at, down = 0.0, r = 0.7, w0 = 0.0, damp = 0.5, gain = 26.0, cap = 40.0 })

func _collect() -> void:
	stats.movers = things.size()
	if part("goods"): _collect_goods(); _collect_washing()
	stats.goods = things.size() - int(stats.movers)

func _thing(e: Dictionary) -> void:
	e.a = Vector2.ZERO; e.v = Vector2.ZERO; e.cd = 0.0; e.live = false
	things.append(e)

func _collect_goods() -> void:
	var host: Node = _market
	if host == null: return
	var by := {}
	for mi in host.get_children():
		if mi is MultiMeshInstance3D: by[String(mi.name)] = mi
	for g in _goods_rec.values():
		var ps: Array = []
		var top: Vector3 = g[0]
		for q in g[2]:
			var mi: MultiMeshInstance3D = by.get(("E361_" + String(q[0]).replace("|", "_")).validate_node_name())
			if mi == null or mi.multimesh == null: continue
			var xs: Array = mi.get_meta("xforms", [])
			if int(q[1]) >= xs.size() or int(q[1]) >= mi.multimesh.instance_count: continue
			ps.append([mi.multimesh, int(q[1]), xs[q[1]]])
		if ps.is_empty(): continue
		var ln: float = g[1]
		_thing({ kind = "goods", sub = int(g[3]), at = top, down = ln * 0.55, r = 0.42, w0 = sqrt(9.8 / maxf(ln * 0.7, 0.2)), damp = 1.1, gain = 3.4, cap = 0.75, ps = ps, node = host })

## env361's washing on the wall lines: each sheet swings from its top edge (0.3 m off the wall, so its cap is small)
func _collect_washing() -> void:
	for mi in _washing:
		if not is_instance_valid(mi): continue
		var mm := (mi as MultiMeshInstance3D).multimesh
		if mm == null: continue
		var xs: Array = mi.get_meta("xforms", [])
		for i in mini(xs.size(), mm.instance_count):
			var x: Transform3D = xs[i]
			var h := x.basis.y.length()
			_thing({ kind = "washing", at = x.origin + Vector3(0, h * 0.5, 0), down = h * 0.5, r = maxf(h, x.basis.x.length()) * 0.55, w0 = 5.0, damp = 1.6, gain = 2.2, cap = 0.3, ps = [[mm, i, x]], node = mi })

## where the swaying pieces are (for the shots that pass through them and for the rustle as he brushes by)
var _kinds := {}                  # material instance id -> kind, while the index is built
func _kind_of(m: Material) -> int:
	if m is StandardMaterial3D and preload("res://scripts/level/i659/i659.gd").take(m): return 0      # i659: leaf balls
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: return -1
	var id := m.get_instance_id()
	if not _kinds.has(id): _kinds[id] = _kind_from(m)
	return _kinds[id]

static func _kind_from(m: Material) -> int:
	var c := (m as ShaderMaterial).shader.code
	if not c.contains("r495_at"): return -1
	if c.contains("// i659"): return preload("res://scripts/level/i659/i659.gd").kind(m)
	if c.contains("float outer = info.x;") or c.contains("float up = clamp(VERTEX.y + 0.6"): return 0
	if c.contains("uniform float wind = 0.09;"): return -1       # grass: too many, and it makes no sound of its own
	if c.contains("uniform float hang"): return 2 if float((m as ShaderMaterial).get_shader_parameter("mode") if (m as ShaderMaterial).get_shader_parameter("mode") != null else 0.0) < 0.5 else -1
	if c.contains("float w = vcol.a;"):
		var md = (m as ShaderMaterial).get_shader_parameter("mode")
		return 0 if md != null and float(md) > 2.5 and float(md) < 3.5 else 1
	return 1

func _index_step() -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < SLICE_US:
		if _mm != null:
			var xs = _mm[0]; var i: int = _mm[3]
			var n: int = xs.size() if xs is Array else (xs as MultiMesh).instance_count
			if i >= n: _mm = null; continue
			_spot((_mm[4] as Transform3D) * ((xs[i] as Transform3D) if xs is Array else (xs as MultiMesh).get_instance_transform(i)), _mm[1], _mm[2])
			_mm[3] = i + 1
			continue
		if _todo.is_empty():
			stats.soft = _sp.size(); stats.ready = true; _kinds.clear()
			if log_on: print("[react495] ready at frame ", _frames, ": ", stats, " shaders ", patched)
			return
		var g := instance_from_id(_todo.pop_back()) as GeometryInstance3D
		if g == null or not g.is_inside_tree() or not g.visible: continue
		var kind := -1; var box := AABB()
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			if mi.mesh == null: continue
			kind = _kind_of(mi.material_override)
			if mi.material_override == null:
				for s in mi.mesh.get_surface_count(): kind = maxi(kind, _kind_of(mi.get_active_material(s)))
			if kind >= 0: _spot(mi.global_transform, mi.mesh.get_aabb(), kind)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			kind = _kind_of(g.material_override)
			box = mm.mesh.get_aabb()
			if g.material_override == null:
				for s in mm.mesh.get_surface_count():
					var k := _kind_of(mm.mesh.surface_get_material(s))
					if k >= 0:
						kind = k
						if mm.mesh.get_surface_count() > 1 and mm.mesh is ArrayMesh: box = preload("res://scripts/level/life144/life144.gd")._surface_box(mm.mesh, s)
			if kind < 0: continue
			var xs = g.get_meta("xforms", [])
			var use = xs if xs is Array and not (xs as Array).is_empty() and xs[0] is Transform3D else mm
			if use is MultiMesh and DisplayServer.get_name() == "headless": continue      # headless can't read instances back
			_mm = [use, box, kind, 0, g.global_transform]

func _spot(x: Transform3D, box: AABB, kind: int) -> void:
	var b := x * box
	if b.size.length() > 9.0: return                # a batch of many pieces: no one spot
	var c := b.get_center(); var r := clampf(b.size.length() * 0.36, 0.25, 1.8)
	var id := _sp.size()
	_sp.append(c); _sr.append(r); _sk.append(kind)
	var lo := Vector3i(((c - Vector3.ONE * r) / CELL).floor()); var hi := Vector3i(((c + Vector3.ONE * r) / CELL).floor())
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			for cz in range(lo.z, hi.z + 1):
				var k := Vector3i(cx, cy, cz)
				var a: PackedInt32Array = _soft.get(k, PackedInt32Array())
				a.append(id); _soft[k] = a

## the swaying piece at a point (its spot index), or -1
func soft_at(p: Vector3, grow := 0.0) -> int:
	for i in _soft.get(Vector3i((p / CELL).floor()), PackedInt32Array()):
		var r: float = _sr[i] + grow
		if _sp[i].distance_squared_to(p) < r * r: return i
	return -1

# ------------------------------------------------------------------ per frame
var us := 0                        # script time of the last frame (--react495-cost)
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	us = Time.get_ticks_usec() - t0

func _tick(dt: float) -> void:
	_frames += 1
	if _frames == 420:                       # the areas, the env rounds, the batcher and sway300 have placed everything by now
		_do_movers = part("movers"); _walk = S435.Walk.new(L)
	if _walk != null:
		if _walk.step(Time.get_ticks_usec() + SLICE_US, _visit): _walk = null; _collect()
	elif _frames > 420 and not stats.ready:
		if _touch: _index_step()
		else: stats.ready = true
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or _frames < 60: return
	dt = clampf(dt, 0.0001, 0.05)
	var pp: Vector3 = pl.global_position
	if _touch: _step_body(pl, pp, dt)
	if _frames < 420: return
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.25
		near.clear()
		for e in things:
			if (e.at as Vector3).distance_squared_to(pp) < NEAR_R * NEAR_R: near.append(e)
	_step_moves(pl, pp, dt)
	_step_bolts(dt)
	_step_blasts()
	if _touch: _step_pulses(dt)
	if log_on and _frames % 3600 == 0: print("[react495] so far ", stats, " kicked ", kicked_kinds)
	_step_things(dt)

func _param(k: StringName, v: Vector4) -> void:       # written only on a change
	if _set.get(k) == v: return
	_set[k] = v
	RenderingServer.global_shader_parameter_set(k, v)

func _step_body(pl, pp: Vector3, dt: float) -> void:
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var want := 0.0 if not pl.visible else lerpf(0.2, 0.34, clampf(hs / 9.0, 0.0, 1.0)) + (0.1 if pl.dash_t > 0.0 else 0.0)
	body_amp = lerpf(body_amp, want, 1.0 - exp(-dt * 10.0))
	_lean = _lean.lerp(Vector3(vel.x, 0, vel.z).limit_length(16.0) * 0.014, 1.0 - exp(-dt * 9.0))
	if _wake.distance_to(pp) > 6.0: _wake = pp            # a respawn, a ride's jump cut
	_wake = _wake.lerp(pp, 1.0 - exp(-dt * 5.0))
	var trail := clampf(_wake.distance_to(pp) / 0.8, 0.0, 1.0)   # standing still, the two are one body
	var v := pp.snapped(Vector3.ONE * 0.005)
	_param(&"r495_b", Vector4(v.x, v.y, v.z, snappedf(body_amp, 0.002)))
	_param(&"r495_v", Vector4(snappedf(_lean.x, 0.002), 0, snappedf(_lean.z, 0.002), 0))
	var w := _wake.snapped(Vector3.ONE * 0.005)
	_param(&"r495_w", Vector4(w.x, w.y, w.z, snappedf(body_amp * 0.7 * trail, 0.002)))
	# the sound of brushing through a bed, a bush or a net
	_brush_cd -= dt
	if _brush_cd <= 0.0 and hs > 3.5 and stats.ready:
		_brush_cd = 0.1
		var i := soft_at(pp + Vector3(0, 0.7, 0), 0.25)
		if i < 0: i = soft_at(pp + Vector3(0, 0.25, 0), 0.1)
		if i >= 0 and _sk[i] < 2:
			var hard: bool = pl.dash_t > 0.0 or hs > 11.0
			_brush_cd = 0.34 if hard else 0.46
			stats.brushes += 1
			_soft_voice(i, _sp[i], 0.8 if hard else 0.35, hard)

## a pulse: everything loose within r of p is pushed by q (metres), and outward by rad
func pulse(p: Vector3, r: float, q: Vector3, rad := 0.0) -> void:
	if not _touch: return
	var best: Dictionary = pulses[0]
	for s in pulses:
		if float(s.age) < 0.12 and (s.p as Vector3).distance_to(p) < 0.6: best = s; break      # the same hit again
		if float(s.age) > float(best.age): best = s
	var k := 0.6 if Game.calm() else 1.0
	best.p = p; best.r = r; best.q = q * k; best.rad = rad * k; best.age = 0.0
	stats.pulses += 1

const _PN: Array = [&"r495_p0", &"r495_p1", &"r495_p2", &"r495_p3"]
const _QN: Array = [&"r495_q0", &"r495_q1", &"r495_q2", &"r495_q3"]
## out fast, back once, a small second lean the other way, still by PULSE_LIFE
static func env(t: float) -> float:
	return 0.0 if t >= PULSE_LIFE else (1.0 - exp(-t * 34.0)) * exp(-t * 4.2) * cos(t * 8.5) * (1.0 - smoothstep(PULSE_LIFE - 0.25, PULSE_LIFE, t))

func _step_pulses(dt: float) -> void:
	for i in NP:
		var s: Dictionary = pulses[i]
		if float(s.age) > PULSE_LIFE: continue
		s.age = float(s.age) + dt
		var e := env(s.age)
		var over: bool = float(s.age) >= PULSE_LIFE
		var p: Vector3 = s.p; var q: Vector3 = (s.q as Vector3) * e
		_param(_PN[i], Vector4(p.x, p.y, p.z, 0.0 if over else float(s.r)))
		_param(_QN[i], Vector4(q.x, q.y, q.z, float(s.rad) * e))

# ------------------------------------------------------------------ what he does
func _step_moves(pl, pp: Vector3, dt: float) -> void:
	var vel: Vector3 = pl.velocity
	var fwd := Vector3(vel.x, 0, vel.z)
	var hs := fwd.length()
	fwd = fwd / hs if hs > 0.5 else Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
	# landings
	if not pl.grounded: _vy = minf(_vy, vel.y)
	elif not _was_ground:
		var hit := -_vy; _vy = 0.0
		if hit > 5.0:
			var k := clampf(hit / 18.0, 0.3, 1.0)
			pulse(pp + Vector3(0, 0.1, 0), 1.6 + k, Vector3(0, -0.5 * k, 0), 0.3 * k)
			_shock(pp, 2.5 + 3.5 * k, k)
			var i := soft_at(pp + Vector3(0, -0.1, 0), 0.15)
			if i >= 0 and _sk[i] == 1: _sound("mk_awning_boing_1", pp, -11.0 + 5.0 * k, 1.0, 0.3)
			elif i >= 0: _soft_voice(i, pp, k, k > 0.5)
	_was_ground = pl.grounded
	# dashes
	var dashing: bool = pl.dash_t > 0.0
	if dashing and not _was_dash:
		pulse(pp + Vector3(0, 0.8, 0), 2.0, fwd * 0.3, 0.12)
	if dashing or hs > 6.0:
		var reach := 1.9 if dashing else 0.9
		for e in near:
			if e.cd > 0.0: continue
			var d := _low(e) - pp
			if d.y < -0.5 or d.y > (3.0 if dashing else 2.2): continue
			if Vector2(d.x, d.z).length() < reach + e.r * 0.5: _kick(e, fwd, 0.9 if dashing else 0.35)
	_was_dash = dashing
	# the wrench (the moment the swing lands, as props211)
	var mh: float = pl.melee_hit
	if _swing_prev > 0.0 and mh <= 0.0:
		var face := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
		var at := pp + face * 1.3 + Vector3(0, 0.9, 0)
		pulse(at, 1.7, face * 0.35 + face.cross(Vector3.UP) * 0.15, 0.1)
		var i := soft_at(at, 0.4)
		if i >= 0: _soft_voice(i, _sp[i], 0.8, true)
		for e in near:
			if _low(e).distance_to(at) < 1.7 + float(e.r) * 0.5: _kick(e, face, 1.0)
	_swing_prev = mh

func _shock(p: Vector3, r: float, k: float) -> void:
	for e in near:
		var d := _low(e) - p
		var l := d.length()
		if l > r + float(e.r) or absf(d.y) > 4.5: continue
		d.y = 0.0
		_kick(e, d.normalized() if d.length() > 0.05 else Vector3.FORWARD, k * (1.0 - 0.7 * l / (r + float(e.r))))

func _low(e: Dictionary) -> Vector3:
	return ((e.node as Node3D).global_position if not e.has("ps") and is_instance_valid(e.node) else e.at as Vector3) - Vector3(0, e.down, 0)

## his shots, followed the way react44 does: each step of a bolt's flight, and one more once it is gone (it hit something)
func _step_bolts(dt: float) -> void:
	var cb = Game.combat
	if cb == null or not is_instance_valid(cb): return
	if cb.bolts.is_empty() and _bolts.is_empty(): return
	var seen := {}
	for b in cb.bolts:
		if not is_instance_valid(b.node): continue
		var p: Vector3 = b.node.global_position
		var id: int = b.node.get_instance_id()
		seen[id] = true
		var was: Array = _bolts.get(id, [p - (b.vel as Vector3) * dt, b.vel])
		_flight(was[0], p, b.vel, false)
		_bolts[id] = [p, b.vel]
	for id in _bolts.keys():
		if seen.has(id): continue
		var w: Array = _bolts[id]
		_flight(w[0], (w[0] as Vector3) + (w[1] as Vector3) * 0.03, w[1], true)
		_bolts.erase(id)

func _flight(a: Vector3, b: Vector3, vel: Vector3, ended: bool) -> void:
	var ab := b - a; var l := ab.length()
	if l < 0.01 or l > 20.0: return
	var dir := vel.normalized()
	I656.flight(a, b, dir, ended)   # i656: lamps, sacks and wires
	for e in near:
		if e.cd > 0.0: continue
		var c := _low(e)
		var q := a + ab * clampf((c - a).dot(ab) / (l * l), 0.0, 1.0)
		if q.distance_squared_to(c) < float(e.r) * float(e.r): _kick(e, dir, 1.0); pulse(q, 1.0, dir * 0.25)
	if not stats.ready or not _touch: return
	var n := ceili(l / 0.7)
	for k in n:
		var p := a + ab * ((k + 0.5) / n)
		var i := soft_at(p)
		if i < 0: continue
		pulse(p, 1.0 if _sk[i] != 2 else 1.3, dir * 0.42, 0.12)
		_soft_voice(i, p, 0.6, true)
		return
	if ended: pulse(a, 1.1, dir * 0.15, 0.25)          # it burst here: what hangs or grows round the spot jumps

## blast393's blasts reach the goods and the movers too (its own wall check)
func _step_blasts() -> void:
	var B = BLAST.inst
	if B == null or not is_instance_valid(B): return
	for i in mini(B.slots.size(), 3):
		var s: Dictionary = B.slots[i]
		if float(s.age) > 0.5 or not bool(s.get("ready", false)) or _blast_seen[i] == int(s.get("gen", 0)): continue
		_blast_seen[i] = int(s.gen)
		for e in near:
			var c := _low(e)
			var k: float = BLAST.weight(s, c) * float(s.amp)
			if k < 0.08: continue
			var d: Vector3 = c - (s.c as Vector3); d.y = 0.0
			_kick(e, d.normalized() if d.length() > 0.05 else Vector3.FORWARD, minf(k * 1.4, 1.4))

# ------------------------------------------------------------------ goods and movers: a damped swing each
func _kick(e: Dictionary, dir: Vector3, power: float) -> void:
	if e.cd > 0.0 or power < 0.05: return
	if e.has("ps") and not is_instance_valid(e.node): return
	e.cd = 0.25
	var d := Vector2(dir.x, dir.z)
	if d.length() < 0.2: d = Vector2(dir.x + 0.2, dir.z + 0.1)
	e.v = (e.v as Vector2) + d.normalized() * power * float(e.gain)
	if not e.live:
		e.live = true; live.append(e)
		if e.has("ps"):
			for p in e.ps: Fix499.drawn_mm(p[0])      # swung every drawn frame
	stats.kicks += 1
	kicked_kinds[e.kind] = int(kicked_kinds.get(e.kind, 0)) + 1
	if not _voice: return
	var at := _low(e)
	match String(e.kind):
		"goods": _sound("s50_lantern_creak" if int(e.sub) == 3 else "s50_foliage_rustle", at, -15.0 + 5.0 * power, 1.25, 0.2)
		"load": _sound("docks_rope_creak", at, -10.0 + 4.0 * power, 0.9, 1.2)
		"chime": _sound("os_chime", at, -13.0 + 5.0 * power, 1.0, 0.5)
		"flag", "sock", "kite", "washing": _sound("s83_kite_flap", at, -14.0 + 4.0 * power, 1.1, 0.4)
		"cups": _sound("armor_tink", at, -15.0 + 3.0 * power, 1.5, 0.3)

func _step_things(dt: float) -> void:
	for e in near: if e.cd > 0.0: e.cd -= dt
	var i := live.size() - 1
	while i >= 0:
		var e: Dictionary = live[i]
		if not is_instance_valid(e.node): e.live = false; live.remove_at(i); i -= 1; continue
		var a: Vector2 = e.a; var v: Vector2 = e.v
		if e.kind == "cups":
			v *= exp(-dt * float(e.damp)); v = v.limit_length(e.cap)
			(e.node as Node3D).rotate_y(v.length() * dt)
		else:
			v += (-a * float(e.w0) * float(e.w0) - v * 2.0 * float(e.damp)) * dt
			a += v * dt
			if a.length() > float(e.cap): a = a.limit_length(e.cap); v *= 0.6
		e.a = a; e.v = v
		if e.has("ps"): _pose_goods(e)
		elif e.kind in ["chime", "kite"]: _tilt(e)      # terrace_life poses them in _process
		if a.length() < 0.004 and v.length() < (0.02 if e.kind != "cups" else 0.3):
			e.a = Vector2.ZERO; e.v = Vector2.ZERO; e.live = false
			if e.has("ps"): _pose_goods(e)
			elif e.kind != "cups": _tilt(e); e.erase("put")
			live.remove_at(i)
		i -= 1

## the crane loads, flags and socks are posed by their own scripts each physics tick; the swing goes on top there
func _physics_process(_dt: float) -> void:
	if live.is_empty(): return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	for e in live:
		if e.kind in ["load", "flag", "sock"] and is_instance_valid(e.node):
			if (e.node as Node3D).global_position.distance_squared_to(pl.global_position) < 4900.0: _tilt(e)   # (their scripts rest past 80 m)

func _tilt(e: Dictionary) -> void:
	var n := e.node as Node3D
	var a: Vector2 = e.a
	# its own script writes the pose first; on a frame it skips (far away, half rate) the pose is still ours, so start from the last one of its own
	var base: Vector3 = n.rotation
	if e.has("put") and base.is_equal_approx(e.put): base = e.base
	e.base = base
	var r := base
	if e.kind in ["flag", "sock"]:
		# they fly along their +x: a push across it swings them about the pole, a push along it lifts them
		var fly := n.global_transform.basis.x
		r.y -= a.y * fly.x - a.x * fly.z
		r.z += (a.x * fly.x + a.y * fly.z) * 0.5
	else:
		var par := n.get_parent_node_3d()
		var d := Vector3(a.x, 0, a.y)
		if par: d = par.global_transform.basis.orthonormalized().inverse() * d
		r.x -= d.z                                      # the low end goes the way it was pushed
		r.z += d.x
	n.rotation = r
	e.put = n.rotation

func _pose_goods(e: Dictionary) -> void:
	var a: Vector2 = e.a
	var top: Vector3 = e.at
	var l := a.length()
	var rot := Basis() if l < 0.0005 else Basis(Vector3(-a.y, 0, a.x) / l, l)
	for p in e.ps:
		var x: Transform3D = p[2]
		D506.put(p[0], p[1], x if l < 0.0005 else Transform3D(rot * x.basis, top + rot * (x.origin - top)))

# ------------------------------------------------------------------ 4 VOICE
func _soft_voice(i: int, at: Vector3, power: float, leaves: bool) -> void:
	if not _voice: return
	if _sk[i] == 0:
		_sound("s50_foliage_rustle", at, -18.0 + 9.0 * power, 1.1, 0.25)
		if leaves: _shed(at)
	elif _sk[i] == 1: _sound("s83_kite_flap", at, -17.0 + 5.0 * power, 1.25, 0.35)
	else: _sound("mk_lantern_clink", at, -14.0 + 5.0 * power, 1.05, 0.3)

func _sound(key: String, at: Vector3, db: float, pitch: float, gap: float) -> void:
	if _snd_f == _frames: return                # one new voice a frame: starting one is this pass's dearest step
	var q := S496.react(key, db, pitch)
	if AE.play3(q[0], at, q[1], q[2], 0.09, gap): stats.sounds += 1; _snd_f = _frames

var _shed_t := 0
var _snd_f := -1
func _shed(at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _shed_t < 420: return
	if _inter == null or not is_instance_valid(_inter): _inter = L.get_node_or_null("Inter91")
	if _inter == null or not _inter.has_method("_burst"): return
	_shed_t = now
	_inter._burst("leaf", at + Vector3(0, 0.25, 0), 0.5)
	stats.leaves += 1
