extends Node
## blast393 (H193, level 1): explosions push the air around them. `--no-blast393` = off (phones: off, nothing patched).
## Report: /mnt/project-files/manager/blast393/report.md.
##
## Before: a blast (FX.explosion: bot deaths, roller fuses, crates, hazards, lobber bombs, fx59 big moments, the Crane
## Bot's blasts), a Crane Bot slam or a wrench slam shook the camera, drew fx59's ring/scorch/smoke, sent danger364's
## crowd running and boom368's sound; the wrench slam (only) also hopped react44/73 props via their landing shock.
## The flags, bunting, awnings, lamps, trees, grass, chimney smoke and blowing litter around it did not notice.
##
## Now one shared "blast" impulse, up to 3 at once, as global shader parameters (no nodes, no instance uniforms):
##   b393_p<i> = (centre xyz, age s), b393_s<i> = (strength, radius m), b393_a<i>/b393_b<i> = how far the push gets
##   along 8 compass sectors before a wall stops it (16 rays once per blast, two heights, so a bench does not block).
##   `b393_at(world pos)` gives the push there: outward (and a little up), its front rolling out at 40 m/s, rising in
##   ~0.05 s, swinging back once and gone in ~1 s, scaled by size and distance, zero past a wall.
## It is fed into wind225's shared helper (w225_g: things flutter harder; w225_push: cloth, plants, nets, bunting and
## grass lean outward; w225_dir: mast flags turn away), life147's hanging lamps (swing out), life144's awnings, canopies
## and pennants (lift), life102's blowing litter (skitters out and hops). wind225's patch() hands each shader text to
## extend() (one line there), so the text is rewritten once, in place, with wind225's own patch.
## smoke383's plumes near a blast: the same push is added to their particle gravity while it lasts (puffs in the air are
## shoved out), then the gust value smoke383 set is put back. react44/71/73 props in reach (cans, lamps, bells, bunting
## chimes, awnings, puddles) get their own existing reaction, wall-blocked the same way.
## Reduced flashing (Game.calm()) and a low screen-shake setting soften it. Hooks: FX.explosion and Snd.at (one line each)
## and Game.slam_landed. `--blast393-log` prints each blast and what it moved; `--blast393-shots=<prefix>` stills;
## `--blast393-cost` paired timing (blast393_shots.gd).
const Device := preload("res://scripts/device.gd")

const N := 3
const LIFE := 1.6                 # s a blast's slot stays live (the envelope is ~0 by 1.2 s)
const FRONT := 40.0               # m/s the push rolls outward
const SMOKE_GAIN := 14.0          # m/s² of particle pull per unit of push
## heard big hits that have no FX.explosion of their own (or before it): sound key -> size
const HEARD := { "crane_slam": 1.0, "quake_crash": 0.9, "hz_volt_blast": 0.8, "hz_cargo_crash": 0.7, "lobber_explode": 0.6 }

const HELPER := """
global uniform vec4 b393_p0; global uniform vec4 b393_s0; global uniform vec4 b393_a0; global uniform vec4 b393_b0;
global uniform vec4 b393_p1; global uniform vec4 b393_s1; global uniform vec4 b393_a1; global uniform vec4 b393_b1;
global uniform vec4 b393_p2; global uniform vec4 b393_s2; global uniform vec4 b393_a2; global uniform vec4 b393_b2;
vec3 b393_one(vec3 wp, vec4 p, vec4 s, vec4 ra, vec4 rb) {   // blast393: one blast's push at a world point
	if (p.w > 1.6 || s.x <= 0.0) return vec3(0.0);
	vec3 d = wp - p.xyz;
	float h = length(d.xz);
	if (h > s.y || abs(d.y) > 10.0) return vec3(0.0);
	float t = p.w - h / 40.0;
	if (t <= 0.0) return vec3(0.0);
	float f = mod(atan(d.z, d.x + 0.0001) / 0.7853982 + 8.0, 8.0);
	int i0 = int(floor(f)) % 8;
	float rr[8] = float[8](ra.x, ra.y, ra.z, ra.w, rb.x, rb.y, rb.z, rb.w);
	float reach = mix(rr[i0], rr[(i0 + 1) % 8], fract(f));
	float k = 1.0 - h / s.y;
	k *= 1.0 - smoothstep(4.0, 10.0, abs(d.y));
	k *= 1.0 - smoothstep(reach - 0.4, reach + 0.6, h);
	float env = (1.0 - exp(-t * 28.0)) * exp(-t * 3.2) * cos(t * 3.0);
	return (vec3(d.x, 0.0, d.z) / max(h, 0.6) + vec3(0.0, 0.25, 0.0)) * (s.x * k * env);
}
vec3 b393_at(vec3 wp) {
	return b393_one(wp, b393_p0, b393_s0, b393_a0, b393_b0) + b393_one(wp, b393_p1, b393_s1, b393_a1, b393_b1)
		+ b393_one(wp, b393_p2, b393_s2, b393_a2, b393_b2);
}
"""

## [old, new]: applied wherever the old text is found (wind225's helper is in every shader wind225 patched)
const EDITS := [
	# wind225 helper: gusts get harder, pushes lean out, flags turn away
	["return wind225.z * (0.7 + wind225.w * (b * 0.75 + n * 0.25));",
	 "return wind225.z * (0.7 + wind225.w * (b * 0.75 + n * 0.25)) + 1.5 * length(b393_at(wp));"],
	# (w225_push gets the vertex too: baked meshes sit at the world origin, so the push is taken where the vertex is)
	["vec3 w225_push(mat4 mm, float down, float across) {", "vec3 w225_push(mat4 mm, vec3 b393v, float down, float across) {"],
	["w225_push(MODEL_MATRIX, ", "w225_push(MODEL_MATRIX, VERTEX, "],
	["return inverse(mat3(mm)) * ((W * down + X * across) * s);",
	 "return inverse(mat3(mm)) * ((W * down + X * across) * s + b393_at((mm * vec4(b393v, 1.0)).xyz) * abs(down) * 8.0 * s);"],
	["float gust = w225_g(o) * (1.0 + 0.9 * wind_gust);", "float gust = w225_g((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * (1.0 + 0.9 * wind_gust);"],
	["vec3 d = inverse(mat3(mm)) * vec3(wind225.x, 0.0, wind225.y);",
	 "vec3 d = inverse(mat3(mm)) * (vec3(wind225.x, 0.0, wind225.y) + b393_at(mm[3].xyz) * 2.5);"],
	# life147 hanging lamps swing out from the blast
	["vec3 off = (W * s1 + P * s2) * amp * gust * h;",
	 "vec3 off = (W * s1 + P * s2) * amp * gust * h + b393_at(o) * h * 0.45;"],
	# life144 awnings, round canopies and pennants lift
	["VERTEX.z += sin(TIME * 1.1 + ph) * 0.02 * w * gust * amp;",
	 "VERTEX.z += sin(TIME * 1.1 + ph) * 0.02 * w * gust * amp;\n\t\tVERTEX += inverse(mat3(MODEL_MATRIX)) * b393_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.3 * w * amp;"],
	["VERTEX.y += sin(TIME * 1.7 + ph + atan(d.y, d.x) * 3.0) * 0.035 * w * gust * amp;",
	 "VERTEX.y += sin(TIME * 1.7 + ph + atan(d.y, d.x) * 3.0) * 0.035 * w * gust * amp;\n\t\tVERTEX += inverse(mat3(MODEL_MATRIX)) * b393_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.25 * w * amp;"],
	["VERTEX.y += sin(TIME * 2.3 + ph - VERTEX.x * 5.0) * 0.02 * w * gust * amp;",
	 "VERTEX.y += sin(TIME * 2.3 + ph - VERTEX.x * 5.0) * 0.02 * w * gust * amp;\n\t\tVERTEX += inverse(mat3(MODEL_MATRIX)) * b393_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.3 * w * amp;"],
]
## life102's blowing litter (not a wind225 family): signature, [old, new]
const LITTER_SIG := "uniform vec3 wind = vec3(0.0, 0.0, -1.0);"
const LITTER := ["VERTEX = r * k + off;",
	"vec3 b393 = b393_at((MODEL_MATRIX * vec4(off, 1.0)).xyz);\n\tVERTEX = r * k + off + inverse(mat3(MODEL_MATRIX)) * (b393 * 1.4 + vec3(0.0, length(b393) * 0.5, 0.0));"]

static var OFF: bool = OS.get_cmdline_user_args().has("--no-blast393")
static var inst = null
static func on() -> bool: return not OFF and not Device.phone()

var L: Node
var slots: Array = []            # {c, age, amp, R, reach: PackedFloat32Array, kind, size}
var log_on := OS.get_cmdline_user_args().has("--blast393-log")
var stats := { blasts = 0, merged = 0, shaders = 0, litter = 0, smoke = 0, props = 0, cost_us = 0, frames_live = 0 }
var history: Array = []          # per blast: {kind, c, size, R, counts} (log / shots)
var _frames := 0
var _live := false
var _smoke: Array = []           # [owner (pm or cpu dict), position, base gravity callable args]
var _reg: Array = []             # log only: [position, family]
var _ray := PhysicsRayQueryParameters3D.new()

# ------------------------------------------------------------------ shader text
static var _reg_done := false
static func ensure() -> void:
	if _reg_done: return
	_reg_done = true
	for i in N:
		for k in ["p", "s", "a", "b"]:
			RenderingServer.global_shader_parameter_add("b393_%s%d" % [k, i], RenderingServer.GLOBAL_VAR_TYPE_VEC4,
				Vector4(0, 0, 0, 99.0) if k == "p" else Vector4.ZERO)

## wind225.patch() hands every shader it rewrites through here: the blast push goes into its helper
static func extend(code: String) -> String:
	if code == "" or not on() or code.contains("b393_at"): return code
	var out := code
	var hit := false
	for e in EDITS:
		if out.contains(e[0]): out = out.replace(e[0], e[1]); hit = true
	if not hit: return code
	var at := out.find("global uniform vec4 wind225;")
	if at < 0: return code
	ensure()
	return out.substr(0, at) + HELPER + out.substr(at)

static func _litter(sh: Shader) -> bool:
	var code := sh.code
	if not code.contains(LITTER_SIG) or not code.contains(LITTER[0]) or code.contains("b393_at"): return false
	var lines := code.split("\n")
	var at := -1
	for i in lines.size():
		var s := lines[i].strip_edges()
		if s.begins_with("shader_type") or s.begins_with("render_mode"): at = i
	if at < 0: return false
	ensure()
	lines.insert(at + 1, HELPER)
	sh.code = "\n".join(lines).replace(LITTER[0], LITTER[1])
	return true

# ------------------------------------------------------------------ blasts in
## FX.explosion calls this for every blast (scale as given there)
static func boom(pos: Vector3, scale: float, kind := "explosion") -> void:
	if inst != null and is_instance_valid(inst): inst._add(pos, scale, kind)

## Snd.at calls this for every 3D sound: the big hits without an explosion of their own
static func heard(key: String, pos: Vector3) -> void:
	if inst == null or not HEARD.has(key): return
	if is_instance_valid(inst): inst._add(pos, float(HEARD[key]), key)

func _ready() -> void:
	inst = self
	process_priority = 230          # after smoke383 (210) has set its gust pull this frame
	ensure()
	for i in N: slots.append({ c = Vector3.ZERO, age = 99.0, amp = 0.0, R = 0.0, reach = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0]), kind = "", size = 0.0 })
	Game.slam_landed.connect(_on_slam)

func _exit_tree() -> void:
	if inst == self: inst = null
	for s in slots: s.age = 99.0
	_push_params()

func _on_slam(_hit: bool) -> void:
	if Game.player and is_instance_valid(Game.player): _add((Game.player as Node3D).global_position + Vector3(0, 0.2, 0), 0.55, "wrench_slam")

func _add(pos: Vector3, size: float, kind: String) -> void:
	if not is_inside_tree() or size <= 0.05: return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(pos) > 90.0: return      # out of sight: nothing to see move
	size = minf(size, 2.6)
	# the same hit heard and seen (an explosion and its sound): one blast, the bigger size
	for s in slots:
		if float(s.age) < 0.25 and (s.c as Vector3).distance_to(pos) < 3.0:
			if size > float(s.size) + 0.05: _fill(s, pos, size, kind, float(s.age))
			stats.merged += 1
			return
	var best = slots[0]
	for s in slots: if float(s.age) > float(best.age): best = s
	_fill(best, pos, size, kind, 0.0)

func _fill(s: Dictionary, pos: Vector3, size: float, kind: String, age: float) -> void:
	var t0 := Time.get_ticks_usec()
	var amp := clampf(size, 0.3, 1.6)
	if Game.calm(): amp *= 0.6
	amp *= lerpf(0.5, 1.0, clampf(Game.shake_scale, 0.0, 1.0))
	s.c = pos; s.age = age; s.size = size; s.kind = kind; s.amp = amp
	s.R = clampf(4.0 + 7.0 * size, 4.5, 16.0)
	s.reach = _reach(pos, float(s.R))
	_live = true
	stats.blasts += 1
	_push_params()
	var counts := _react(s)
	stats.cost_us += Time.get_ticks_usec() - t0
	if log_on:
		if _reg.is_empty(): _build_reg()
		counts.merge(_census(s))
	history.append({ kind = kind, c = pos, size = size, R = s.R, counts = counts })
	if history.size() > 64: history.pop_front()
	if log_on:
		var r: PackedFloat32Array = s.reach
		print("[blast393] %s size %.2f at %s: radius %.1f m, reach by sector %s; moves %s" % [kind, size, pos.snapped(Vector3.ONE * 0.1),
			s.R, Array(r).map(func(v): return snappedf(v, 0.1)), counts])

## how far the push gets along each 45° sector (from +x toward +z) before a wall stops it: the farther of two heights
func _reach(c: Vector3, R: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var space := get_viewport().world_3d.direct_space_state
	_ray.collision_mask = 1
	for i in 8:
		var a := i * PI / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		var best := 0.0
		for y: float in [0.7, 2.2]:
			var from := c + Vector3(0, y, 0)
			_ray.from = from; _ray.to = from + d * R
			var ex: Array[RID] = []
			_ray.exclude = ex
			var r := R
			for k in 3:
				var hit := space.intersect_ray(_ray)
				if hit.is_empty(): break
				if hit.collider is CharacterBody3D or hit.collider is RigidBody3D:
					ex.append(hit.rid); _ray.exclude = ex; continue
				r = from.distance_to(hit.position); break
			best = maxf(best, r)
		out.append(best + 0.3)
	return out

## the shader's b393_one, for scripts (particles, props, the census): [push now, the envelope-free weight]
static func push_one(s: Dictionary, wp: Vector3, age_over := -1.0) -> Vector3:
	var age: float = float(s.age) if age_over < 0.0 else age_over
	if age > LIFE or float(s.amp) <= 0.0: return Vector3.ZERO
	var d := wp - (s.c as Vector3)
	var h := Vector2(d.x, d.z).length()
	var R: float = s.R
	if h > R or absf(d.y) > 10.0: return Vector3.ZERO
	var t := age - h / FRONT
	if t <= 0.0: return Vector3.ZERO
	var k := weight(s, wp)
	var env := (1.0 - exp(-t * 28.0)) * exp(-t * 3.2) * cos(t * 3.0)
	return (Vector3(d.x, 0, d.z) / maxf(h, 0.6) + Vector3(0, 0.25, 0)) * (float(s.amp) * k * env)

## distance and wall weight (0..1) of a point for one blast
static func weight(s: Dictionary, wp: Vector3) -> float:
	var d := wp - (s.c as Vector3)
	var h := Vector2(d.x, d.z).length()
	var R: float = s.R
	if h > R or absf(d.y) > 10.0: return 0.0
	var f := fposmod(atan2(d.z, d.x + 0.0001) / (PI / 4.0) + 8.0, 8.0)
	var i0 := int(floor(f)) % 8
	var r: PackedFloat32Array = s.reach
	var reach := lerpf(r[i0], r[(i0 + 1) % 8], f - floor(f))
	var k := 1.0 - h / R
	k *= 1.0 - smoothstep(4.0, 10.0, absf(d.y))
	k *= 1.0 - smoothstep(reach - 0.4, reach + 0.6, h)
	return k

func push_at(wp: Vector3) -> Vector3:
	var v := Vector3.ZERO
	for s in slots: v += push_one(s, wp)
	return v

# ------------------------------------------------------------------ props (their own reactions) and smoke
func _react(s: Dictionary) -> Dictionary:
	var n_props := 0
	var c: Vector3 = s.c
	for nm in ["React44", "React71", "React73"]:
		var R: Node = L.get_node_or_null(nm) if L else null
		if R == null or not (R.get("near") is Array): continue
		for it in (R.near as Array).duplicate():
			if not (it is Dictionary): continue
			if it.has("node") and it.node != null and not is_instance_valid(it.node): continue
			var kind := String(it.get("kind", ""))
			var p: Vector3 = (it.node as Node3D).global_position if kind in ["knock", "pot"] and it.get("node") else it.get("home", Vector3.INF)
			if p == Vector3.INF: continue
			var w := weight(s, p + Vector3(0, 0.3, 0))
			var power := w * float(s.amp)
			if power < 0.12 or float(it.get("cd", 0.0)) > 0.0: continue
			var out := Vector3(p.x - c.x, 0, p.z - c.z)
			out = out.normalized() if out.length() > 0.05 else Vector3.FORWARD
			power = minf(power, 1.2)
			match kind:
				"knock":
					if int(it.get("state", 0)) in [1, 3] or not (it.node as Node3D).visible: continue
					if absf(p.y - c.y) > 1.6: continue
					R.kick(it, out, power, true)
				"swing": R.hit(it, out, power, c, true)
				"puddle":
					if R.has_method("splash"): R.splash(it, power)
					else: continue
				"chime", "bunting": R._ring(it, out, power, true)
				"awning": R._awning_kick(it, power, 1.0 if out.dot((it.h as Node3D).global_transform.basis.x) > 0.0 else -1.0, true)
				"pot":
					if int(it.get("state", 0)) != 0 or power < 0.7: continue
					R._pop(it, out)
				_: continue
			n_props += 1
	stats.props += n_props
	# smoke383's plumes in reach: remember them; their gravity is pushed while the blast lasts
	var n_smoke := 0
	var S = preload("res://scripts/level/smoke383/smoke383.gd").inst
	if S != null and is_instance_valid(S):
		for pm in S._pms:
			var e: Dictionary = S._pms[pm]
			var best: Node3D = null; var bw := 0.0
			for u in e.users:
				if not is_instance_valid(u) or not (u as GPUParticles3D).visible: continue
				var w := weight(s, (u as Node3D).global_position)
				if w > bw: bw = w; best = u
			if best != null and bw > 0.02 and not _has_smoke(pm):
				_smoke.append({ o = pm, e = e, at = best.global_position }); n_smoke += 1
		for e in S._cpu:
			if not is_instance_valid(e.p) or not e.p.visible: continue
			if weight(s, e.p.global_position) > 0.02 and not _has_smoke(e):
				_smoke.append({ o = e, e = e, at = e.p.global_position }); n_smoke += 1
	stats.smoke += n_smoke
	return { props = n_props, smoke = n_smoke }

func _has_smoke(o) -> bool:
	for x in _smoke: if is_same(x.o, o): return true
	return false

## smoke383's own pull at that spot right now (what it would set), so the push goes on top and comes off cleanly
func _base_gravity(e: Dictionary, at: Vector3) -> Vector3:
	var S = preload("res://scripts/level/smoke383/smoke383.gd").inst
	var wd: Vector3 = preload("res://scripts/level/smoke383/smoke383.gd").wdir3()
	var k: float = S.gust_k(at) if S != null and is_instance_valid(S) and S._gusts else 1.0
	return Vector3(wd.x * float(e.m) * k, float(e.gy), wd.z * float(e.m) * k)

func _smoke_step(done: bool) -> void:
	for x in _smoke:
		var e: Dictionary = x.e
		var g := _base_gravity(e, x.at)
		if not done: g += push_at(x.at) * SMOKE_GAIN
		var inv: Basis = e.get("inv", Basis.IDENTITY)
		if x.o is ParticleProcessMaterial: (x.o as ParticleProcessMaterial).gravity = inv * g
		elif is_instance_valid(e.p): (e.p as CPUParticles3D).gravity = inv * g
	if done: _smoke.clear()

# ------------------------------------------------------------------ per frame (only while a blast is live)
func _process(dt: float) -> void:
	_frames += 1
	if _frames == 100 or _frames == 420: _patch_litter()
	if log_on and _frames == 400: _build_reg()
	if not _live: return
	var t0 := Time.get_ticks_usec()
	var any := false
	for s in slots:
		if float(s.age) <= LIFE:
			s.age = float(s.age) + dt
			if float(s.age) <= LIFE: any = true
	_push_params()
	_smoke_step(not any)
	stats.frames_live += 1
	if not any: _live = false
	stats.cost_us += Time.get_ticks_usec() - t0

func _push_params() -> void:
	for i in slots.size():
		var s: Dictionary = slots[i]
		var r: PackedFloat32Array = s.reach
		var c: Vector3 = s.c
		RenderingServer.global_shader_parameter_set("b393_p%d" % i, Vector4(c.x, c.y, c.z, minf(float(s.age), 99.0)))
		RenderingServer.global_shader_parameter_set("b393_s%d" % i, Vector4(s.amp, s.R, 0, 0))
		RenderingServer.global_shader_parameter_set("b393_a%d" % i, Vector4(r[0], r[1], r[2], r[3]))
		RenderingServer.global_shader_parameter_set("b393_b%d" % i, Vector4(r[4], r[5], r[6], r[7]))

func _patch_litter() -> void:
	if L == null: return
	for mi in L.find_children("*", "MultiMeshInstance3D", true, false):
		var m := (mi as GeometryInstance3D).material_override as ShaderMaterial
		if m and m.shader and _litter(m.shader): stats.litter += 1

# ------------------------------------------------------------------ log: what sits in reach of a blast
func _build_reg() -> void:
	_reg.clear()
	var W = preload("res://scripts/level/wind225/wind225.gd")
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		var mats: Array = [g.material_override]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for k in (g as MeshInstance3D).mesh.get_surface_count(): mats.append((g as MeshInstance3D).get_active_material(k))
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mesh := (g as MultiMeshInstance3D).multimesh.mesh
			for k in mesh.get_surface_count(): mats.append(mesh.surface_get_material(k))
		var fam := ""
		for m in mats:
			if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.code.contains("b393_at"):
				var sh: Shader = (m as ShaderMaterial).shader
				fam = W.patched.get(sh, "litter" if sh.code.contains(LITTER_SIG) else "copy"); break
		if fam == "": continue
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and DisplayServer.get_name() != "headless":   # (headless can't read instances back)
			var mm := (g as MultiMeshInstance3D).multimesh
			for i in mini(mm.instance_count, 3000): _reg.append([AABB(g.global_transform * mm.get_instance_transform(i).origin, Vector3.ZERO), fam])
		else:
			_reg.append([g.global_transform * g.get_aabb(), fam])
	print("[blast393] census ready: %d pushable pieces; litter shaders %d" % [_reg.size(), stats.litter])

func _census(s: Dictionary) -> Dictionary:
	var out := {}
	var c: Vector3 = s.c
	for e in _reg:
		var bx: AABB = e[0]
		var p := Vector3(clampf(c.x, bx.position.x, bx.end.x), clampf(c.y, bx.position.y, bx.end.y), clampf(c.z, bx.position.z, bx.end.z))
		if weight(s, p) > 0.03: out[e[1]] = int(out.get(e[1], 0)) + 1
	return out
