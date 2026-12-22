extends Node
## life147 (2026-12-08, priority 2 "the world comes to life", PC tier): things that hang now sway in the same calm wind as life144's
## cloth. Nothing is added: only existing hangings move, never jittery, all of it small and slow.
##   market lanterns (strings, porch and wall lamps, brass caps)   swing as little pendulums from the cord they hang on (vertex shader)
##   Junkyard string-light bulbs (70)                              each swings a little on its short drop (vertex shader)
##   Junkyard tarps (5)                                            the skirt's lower edge ripples
##   Mast long cables to the rocks (and their warning orbs)        a slow sideways sway, most at mid-span
##   Junkyard porch chains, Crane Bot arena crane chains + hooks   swing from their tops (a few multimesh instances turned per frame,
##                                                                 only while Vesk is within ~60 m, eased in and out)
## Wind is done in one shader (own copy of life144's idea, with a triplanar normal map so cloth, brass and rubber keep their relief).
## The tarps and mast cables were tiny meshes merged into cell batches by zzz_batcher; the swaying ones are baked once here into one
## mesh per kind (one draw per material) before the batcher looks, so the draw count stays about the same.
## No new nodes except those baked meshes (they replace the originals), no lights, no instance uniforms, no colliders move.
## PC only: phones are left exactly as they were. `--no-life147` leaves it all out, `--life147-log` prints counts,
## `--life147-shots=<prefix>` takes stills (two frames a third of a second apart per spot; `--life147-only=<name>`).
const Y501 := preload("res://scripts/level/yard501/yard501.gd")
const Device := preload("res://scripts/device.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")

const WAKE := 60.0
var L
var _count := {}
var chains: Array = []     # { parts: [{ mm, i, base }], top, amp, speed, ph, k }
var t := 0.0
var _scan := 0.0
var spots: Array = []      # [name, target, camera] for the stills

static var _shader: Shader
static var _cache := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-life147") and not Device.phone()

const SHADER := """
shader_type spatial;
//CULL
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_rough_tex = 0.0;
uniform float use_nrm = 0.0;
uniform float nrm_scale = 1.0;
uniform float tint_vcol = 0.0;
uniform float uv_scale = 0.5;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float rim_amt = 0.0;
uniform float rim_tint_amt = 0.5;
uniform vec4 emit : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emit_energy = 0.0;
uniform float mode = 0.0;     // 0 pendulum from a hang point, 1 sideways sway (vertex colour: rg direction, a weight), 2 skirt ripple (a weight)
uniform float amp = 0.1;
uniform float speed = 1.5;
uniform float hang = 0.8;     // mode 0: the hang point above the piece's origin, in units of its own height scale
varying vec3 tri_pos;
varying vec3 tri_w;
varying vec3 obj_n;
varying vec4 vcol;
void vertex() {
	tri_pos = VERTEX * uv_scale;
	tri_w = pow(abs(NORMAL), vec3(4.0));
	tri_w /= max(dot(tri_w, vec3(1.0)), 0.0001);
	obj_n = NORMAL;
	vcol = COLOR;
	vec3 W = vec3(0.85, 0.0, 0.53);
	vec3 P = vec3(-0.53, 0.0, 0.85);
	if (mode < 0.5) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float ph = o.x * 0.9 + o.z * 1.3;
		float gust = 0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21);
		float sy = length(MODEL_MATRIX[1].xyz);
		vec3 wv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h = max(o.y + hang * sy - wv.y, 0.0);
		float s1 = 0.4 + 0.6 * sin(TIME * speed + ph) + 0.22 * sin(TIME * speed * 1.9 + ph * 1.7);
		float s2 = 0.45 * cos(TIME * speed * 0.8 + ph * 1.2);
		vec3 off = (W * s1 + P * s2) * amp * gust * h;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	} else if (mode < 1.5) {
		float ph = VERTEX.x * 0.31 + VERTEX.z * 0.47;
		float gust = 0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21);
		vec3 lat = vec3(vcol.r * 2.0 - 1.0, 0.0, vcol.g * 2.0 - 1.0);
		float s = sin(TIME * speed + ph) + 0.35 * sin(TIME * speed * 2.2 + ph * 1.6 + 1.0);
		VERTEX += lat * s * amp * vcol.a * gust;
		VERTEX.y += 0.12 * abs(s) * amp * vcol.a * gust;
	} else {
		float ph = VERTEX.x * 0.37 + VERTEX.z * 0.53;
		float gust = 0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21);
		float s = sin(TIME * speed + ph + dot(VERTEX, vec3(1.3, 0.6, 1.1)) * 3.0) + 0.4 * sin(TIME * speed * 1.9 + ph * 1.7 + dot(VERTEX, vec3(0.7, 1.1, 0.4)) * 2.0);
		VERTEX += NORMAL * s * amp * vcol.a * gust;
		VERTEX.y += 0.3 * s * amp * vcol.a * gust;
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
	if (tint_vcol > 0.5) c *= vcol.rgb;
	if (use_tex > 0.5) c *= tri_a().rgb;
	ALBEDO = c;
	float r = rough;
	if (use_rough_tex > 0.5) r = clamp(rough * tri_r(), 0.0, 1.0);
	ROUGHNESS = r;
	METALLIC = metal;
	RIM = rim_amt;
	RIM_TINT = rim_tint_amt;
	EMISSION = emit.rgb * emit_energy;
	if (use_nrm > 0.5) {
		vec3 n = normalize(obj_n);
		vec3 tx = texture(normal_tex, tri_pos.zy).xyz * 2.0 - 1.0;
		vec3 ty = texture(normal_tex, tri_pos.xz).xyz * 2.0 - 1.0;
		vec3 tz = texture(normal_tex, tri_pos.xy).xyz * 2.0 - 1.0;
		tx.xy *= nrm_scale; ty.xy *= nrm_scale; tz.xy *= nrm_scale;
		tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
		ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
		tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
		vec3 on = normalize(tx.zyx * tri_w.x + ty.xzy * tri_w.y + tz.xyz * tri_w.z);
		NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(on, 0.0))).xyz);
	}
}
"""

static func _sh(cull_off: bool) -> Shader:
	var k := "sh_%s" % cull_off
	if not _cache.has(k):
		var s := Shader.new(); s.code = SHADER.replace("//CULL", "render_mode cull_disabled;" if cull_off else "")
		preload("res://scripts/level/o618/once618.gd").ready(s)      # o618: the shared wind from the start
		_cache[k] = s
	return _cache[k]

## a kit StandardMaterial3D as a wind material with the same colour, texture, roughness, normal map, emission
static func wind_from(m: Material, mode: float, amp: float, speed: float, hang := 0.8, tint := false, cull_off := false) -> Material:
	if not (m is BaseMaterial3D): return m
	var key := "%d_%s_%s_%s_%s_%s" % [m.get_instance_id(), mode, amp, speed, hang, tint]
	if _cache.has(key): return _cache[key]
	var b := m as BaseMaterial3D
	var sm := ShaderMaterial.new(); sm.shader = _sh(cull_off or b.cull_mode == BaseMaterial3D.CULL_DISABLED)
	sm.set_shader_parameter("albedo", Color.WHITE if tint else b.albedo_color)
	if b.albedo_texture:
		sm.set_shader_parameter("albedo_tex", b.albedo_texture); sm.set_shader_parameter("use_tex", 1.0)
		sm.set_shader_parameter("uv_scale", b.uv1_scale.x)
	if b.roughness_texture:
		sm.set_shader_parameter("rough_tex", b.roughness_texture); sm.set_shader_parameter("use_rough_tex", 1.0)
	if b.normal_enabled and b.normal_texture:
		sm.set_shader_parameter("normal_tex", b.normal_texture); sm.set_shader_parameter("use_nrm", 1.0)
		sm.set_shader_parameter("nrm_scale", b.normal_scale)
	sm.set_shader_parameter("rough", b.roughness)
	sm.set_shader_parameter("metal", b.metallic)
	if b.rim_enabled:
		sm.set_shader_parameter("rim_amt", b.rim); sm.set_shader_parameter("rim_tint_amt", b.rim_tint)
	if b.emission_enabled:
		sm.set_shader_parameter("emit", b.emission); sm.set_shader_parameter("emit_energy", b.emission_energy_multiplier)
	sm.set_shader_parameter("tint_vcol", 1.0 if tint else 0.0)
	sm.set_shader_parameter("mode", mode)
	sm.set_shader_parameter("amp", amp)
	sm.set_shader_parameter("speed", speed)
	sm.set_shader_parameter("hang", hang)
	_cache[key] = sm
	return sm

func _ready() -> void:
	# the level's pieces are all up a few frames after it is built; the batcher (which would merge the tarps, strings and cables) only
	# looks at the level two frames in and merges after a watch of over a second: this runs in between
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_lanterns()
	_strings_and_tarps_and_cables()
	_find_chains()
	set_physics_process(not chains.is_empty())
	if OS.get_cmdline_user_args().has("--life147-log"): print("[life147] ", _count, " chains=", chains.size())
	if OS.get_cmdline_user_args().has("--life147-quit"): get_tree().quit()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life147-shots="):
			var Sh = load("res://scripts/level/life147/life147_shots.gd")
			var sh: Node = Sh.new(); sh.name = "Life147Shots"; sh.prefix = a.substr(16); sh.D = self
			get_parent().add_child(sh)

# ------------------------------------------------------------------ lanterns
func _lanterns() -> void:
	var body := {}
	for k in ["lantern", "lantern_red", "lantern_teal"]: body[TK.mat(k)] = 0.8
	var caps := { TK.mat("brass_top"): 2.0, TK.mat("brass_bot"): 10.9 }
	var n := 0
	var n_caps := 0
	for node in L.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var mat: Material = null
		if node is MultiMeshInstance3D:
			if (node as MultiMeshInstance3D).multimesh: mesh = (node as MultiMeshInstance3D).multimesh.mesh
			mat = (node as MultiMeshInstance3D).material_override
		elif node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh; mat = (node as MeshInstance3D).material_override
		if mesh == null or mat == null: continue
		if body.has(mat) and mesh is SphereMesh:
			(node as GeometryInstance3D).material_override = wind_from(mat, 0.0, 0.1, 1.6, body[mat]); n += 1
		elif caps.has(mat) and mesh is CylinderMesh:
			(node as GeometryInstance3D).material_override = wind_from(mat, 0.0, 0.1, 1.6, caps[mat]); n_caps += 1
	_count["lantern_meshes"] = n
	_count["cap_meshes"] = n_caps

# ------------------------------------------------------------------ baking helpers
class Bake:
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
	## add a mesh's first surface through a transform; colour_fn(world_pos, world_normal) -> Color
	func add(mesh: Mesh, xf: Transform3D, colour_fn: Callable) -> void:
		var a: Array = (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var base := v.size()
		var nb := xf.basis.inverse().transposed()
		for i in vs.size():
			var p := xf * vs[i]
			var n := (nb * ns[i]).normalized()
			v.append(p); nr.append(n); col.append(colour_fn.call(p, n))
		var idx = a[Mesh.ARRAY_INDEX]
		if idx == null or (idx as PackedInt32Array).is_empty():
			for i in vs.size(): ix.append(base + i)
		else:
			for i in (idx as PackedInt32Array): ix.append(base + i)
	func commit_into(am: ArrayMesh, mat: Material) -> void:
		if v.is_empty(): return
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, mat)

## a span (a string or cable): its points in order, the sideways direction and a closest-point query -> [distance, u 0..1]
class Span:
	var pts := PackedVector3Array(); var lat := Vector3.RIGHT; var cum := PackedFloat32Array()
	func finish() -> void:
		cum.clear(); var s := 0.0; cum.append(0.0)
		for i in range(1, pts.size()):
			s += pts[i].distance_to(pts[i - 1]); cum.append(s)
		var d := pts[pts.size() - 1] - pts[0]; d.y = 0.0
		lat = Vector3(-d.z, 0, d.x).normalized() if d.length() > 0.01 else Vector3.RIGHT
	func closest(p: Vector3) -> Array:
		var best := 1e9; var bu := 0.0
		for i in pts.size() - 1:
			var a := pts[i]; var b := pts[i + 1]
			var ab := b - a
			var f := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := p.distance_to(a + ab * f)
			if d < best: best = d; bu = (cum[i] + f * (cum[i + 1] - cum[i])) / maxf(cum[cum.size() - 1], 0.001)
		return [best, bu]
	func weight(u: float) -> float:
		return pow(sin(PI * clampf(u, 0.0, 1.0)), 0.9)
	func encode(w: float) -> Color:
		return Color(lat.x * 0.5 + 0.5, lat.z * 0.5 + 0.5, 0.5, w)

func _host(nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = ArrayMesh.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.add_child(mi)
	return mi

func _strings_and_tarps_and_cables() -> void:
	var bulb_mat: Material = JK._mats.get("bulb")
	# ---- Junkyard string-light bulbs (one multimesh): each swings a little on its short drop from the wire
	var n_bulbs := 0
	if bulb_mat != null:
		for mmi in L.find_children("*", "MultiMeshInstance3D", true, false):
			var mm := mmi as MultiMeshInstance3D
			if mm.material_override == bulb_mat and mm.multimesh != null and mm.multimesh.mesh is SphereMesh:
				mm.material_override = wind_from(bulb_mat, 0.0, 0.3, 2.1, 0.75); n_bulbs += 1
				if mm.multimesh.instance_count > 10:
					var bp: Vector3 = (mm.global_transform * mm.multimesh.get_instance_transform(10)).origin
					spots.append(["bulbs", bp, bp + Vector3(1.6, 0.5, 2.6)])
	_count["bulb_meshes"] = n_bulbs

	# ---- Junkyard tarps: a node holding a hemisphere of cloth (the top), a skirt and two lumps, all in one cloth colour
	var tb := Bake.new()
	var n_tarps := 0
	var cloth_ref: Material = null
	for node in L.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D or node is CollisionObject3D or node is CollisionShape3D: continue
		var pieces: Array = []
		var top_y := -1.0
		var has_static := false
		for c in node.get_children():
			if c is StaticBody3D: has_static = true
			if c is MeshInstance3D and c.material_override != null and JK._mats.values().has(c.material_override):
				var mn := String(JK._mats.find_key(c.material_override))
				if mn.begins_with("cloth_"):
					pieces.append(c)
					if c.mesh is SphereMesh and (c.mesh as SphereMesh).is_hemisphere: top_y = (c as Node3D).position.y
		if top_y < 0.0 or not has_static or pieces.size() < 3: continue
		n_tarps += 1
		var base_y: float = (node as Node3D).global_position.y
		var hh: float = top_y * 1.02
		if Y501.pc():   # yard501: one draped cloth in place of the dome, drum and lumps
			var sk: Vector3 = Vector3.ONE
			for pc in pieces:
				if pc.mesh is SphereMesh: sk = (pc as Node3D).scale / Vector3(1.08, 0.5, 1.08)
			var dc: Color = (pieces[0].material_override as BaseMaterial3D).albedo_color
			cloth_ref = pieces[0].material_override
			tb.add(Y501.drape(sk), (node as Node3D).global_transform, func(p, _n):
				var q := Y501.drape_col(dc, p.y - base_y)
				q.a = pow(clampf(1.0 - (p.y - base_y) / hh, 0.0, 1.0), 1.6)
				return q)
			for pc in pieces: pc.queue_free()
			continue
		for pc in pieces:
			var m := pc as MeshInstance3D
			var cl: Color = (m.material_override as BaseMaterial3D).albedo_color
			cloth_ref = m.material_override
			tb.add(m.mesh, m.global_transform, func(p, _n):
				var w := pow(clampf(1.0 - (p.y - base_y) / hh, 0.0, 1.0), 1.6)
				return Color(cl.r, cl.g, cl.b, w))
			m.queue_free()
	if n_tarps > 0 and cloth_ref != null:
		var host := _host("Life147Tarps")
		host.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		host.visibility_range_end = 200.0
		tb.commit_into(host.mesh, wind_from(cloth_ref, 2.0, 0.07, 1.5, 0.8, true, true))
		spots.append(["tarp", tb.v[tb.v.size() / 2] + Vector3(0, 0.3, 0), tb.v[tb.v.size() / 2] + Vector3(3.2, 1.2, 3.6)])
	_count["tarps"] = n_tarps

	# ---- Mast cables to the rocks: tubes (6 sides) of 36 vertices a segment under the MastCables node, and the warning orbs on them
	var mc: Node = null
	for c in L.find_children("*Cables*", "Node3D", true, false):
		if not (c is MeshInstance3D) and c.get_child_count() > 5: mc = c; break
	var n_cables := 0
	if mc != null:
		var cspans: Array = []
		var cb := Bake.new()
		var rub_ref: Material = null
		var tubes: Array = []
		for c in mc.get_children():
			if c is MeshInstance3D and (c.mesh is ArrayMesh) and (c.mesh as ArrayMesh).get_surface_count() == 1 and c.material_override is BaseMaterial3D:
				var vs: PackedVector3Array = (c.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				if vs.size() % 36 != 0 or vs.size() < 72: continue
				tubes.append(c)
		for c in tubes:
			var m := c as MeshInstance3D
			var vs: PackedVector3Array = (m.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var nseg := vs.size() / 36
			var ring := PackedVector3Array(); ring.resize(nseg + 1)
			var cnt := PackedInt32Array(); cnt.resize(nseg + 1)
			for j in vs.size():
				var q := j % 6
				var i := j / 36 + (1 if (q == 1 or q == 2 or q == 4) else 0)
				ring[i] += m.global_transform * vs[j]; cnt[i] += 1
			var sp := Span.new()
			for i in nseg + 1: sp.pts.append(ring[i] / float(cnt[i]))
			sp.finish()
			cspans.append(sp)
			rub_ref = m.material_override
			var uu := func(j: int) -> float:
				return float(j / 36 + (1 if (j % 6 == 1 or j % 6 == 2 or j % 6 == 4) else 0)) / float(nseg)
			# per vertex u from its position in the soup: add the mesh vertex by vertex
			var a: Array = (m.mesh as ArrayMesh).surface_get_arrays(0)
			var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var nb := m.global_transform.basis.inverse().transposed()
			for j in vs.size():
				cb.v.append(m.global_transform * vs[j]); cb.nr.append((nb * ns[j]).normalized())
				cb.col.append(sp.encode(sp.weight(uu.call(j)))); cb.ix.append(cb.v.size() - 1)
			m.queue_free()
			n_cables += 1
		# the orbs hanging on the first cable: carried by the cable's sway
		var ob := Bake.new(); var orb_mat: Material = null
		for c in mc.get_children():
			if c is MeshInstance3D and c.mesh is SphereMesh and (c.mesh as SphereMesh).radius > 0.25 and not (c.material_override == null):
				var mi := c as MeshInstance3D
				var best: Span = null; var bd := 1.2; var bu := 0.0
				for sp in cspans:
					var r: Array = (sp as Span).closest(mi.global_position)
					if r[0] < bd: bd = r[0]; best = sp; bu = r[1]
				if best == null: continue
				orb_mat = mi.material_override
				var cc: Color = best.encode(best.weight(bu))
				ob.add(mi.mesh, mi.global_transform, func(_p, _n): return cc)
				mi.queue_free()
		if n_cables > 0 and rub_ref != null:
			var host := _host("Life147Cables")
			host.visibility_range_end = 400.0
			cb.commit_into(host.mesh, wind_from(rub_ref, 1.0, 0.3, 0.7))
			if orb_mat != null: ob.commit_into(host.mesh, wind_from(orb_mat, 1.0, 0.3, 0.7))
			var sp0: Span = cspans[0]
			spots.append(["cable", sp0.pts[sp0.pts.size() / 2], sp0.pts[sp0.pts.size() / 2] + sp0.lat * 14.0 + Vector3(0, 1.0, 0)])
	_count["mast_cables"] = n_cables

# ------------------------------------------------------------------ chains (a few multimesh instances turned from their tops)
func _find_chains() -> void:
	var link_mat: Material = JK._mats.get("chain")
	var groups := {}   # "x,z" -> { parts: [], top: Vector3, bottom: float }
	var mms: Array = L.find_children("*", "MultiMeshInstance3D", true, false)
	if link_mat != null:
		for mmi in mms:
			var mm := (mmi as MultiMeshInstance3D).multimesh
			if mm == null or (mmi as MultiMeshInstance3D).material_override != link_mat or not (mm.mesh is TorusMesh): continue
			for i in mm.instance_count:
				var xf: Transform3D = (mmi as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i)
				var key := "%d,%d,%d" % [roundi(xf.origin.x * 20.0), roundi(xf.origin.z * 20.0), int(mmi.get_parent().get_instance_id())]
				if not groups.has(key): groups[key] = { parts = [], top = xf.origin, bottom = xf.origin.y, parent = mmi.get_parent(), x = xf.origin.x, z = xf.origin.z }
				var g: Dictionary = groups[key]
				g.parts.append({ mmi = mmi, i = i, base = mm.get_instance_transform(i) })
				if xf.origin.y > g.top.y: g.top = xf.origin
				g.bottom = minf(g.bottom, xf.origin.y)
	# whatever hangs from the chain's end (gears, hooks) in the same host, straight below it
	for g in groups.values():
		for mmi in mms:
			if mmi.get_parent() != g.parent: continue
			var mm := (mmi as MultiMeshInstance3D).multimesh
			if mm == null or (mmi as MultiMeshInstance3D).material_override == link_mat: continue
			if mm.instance_count > 40: continue
			for i in mm.instance_count:
				var o: Vector3 = ((mmi as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i)).origin
				if absf(o.x - g.x) < 0.02 and absf(o.z - g.z) < 0.02 and o.y < g.bottom + 0.05 and o.y > g.bottom - 0.6:
					g.parts.append({ mmi = mmi, i = i, base = mm.get_instance_transform(i) })
	for g in groups.values():
		if g.parts.size() < 3: continue
		_add_chain(g.parts, g.top, g.top.y - g.bottom + 0.4, g.parent)
	_count["link_chains"] = chains.size()
	# the arena's proscenium chains (look52): a thin cable box 'chain' with a hook and a hook tip under it
	var host: Node = null
	var cm: Array = []; var hk: Array = []
	for mmi in mms:
		var nm := String(mmi.name)
		if nm.begins_with("L52_chain"): cm.append(mmi)
		elif nm == "L52_hook" or nm == "L52_hook_t": hk.append(mmi)
	var before := chains.size()
	for cmi in cm:
		var mm := (cmi as MultiMeshInstance3D).multimesh
		if mm == null or mm.instance_count > 40: continue
		for i in mm.instance_count:
			var b := mm.get_instance_transform(i)
			var wxf: Transform3D = (cmi as MultiMeshInstance3D).global_transform * b
			if wxf.basis.y.length() < 1.5 or wxf.basis.y.length() > 9.0 or absf(wxf.basis.x.length() - 0.1) > 0.02: continue   # (the long junction cables are not these)
			var top := wxf.origin + wxf.basis.y * 0.5
			var parts := [{ mmi = cmi, i = i, base = b }]
			for hmi in hk:
				var hm := (hmi as MultiMeshInstance3D).multimesh
				if hm == null: continue
				for j in hm.instance_count:
					var o: Vector3 = ((hmi as MultiMeshInstance3D).global_transform * hm.get_instance_transform(j)).origin
					if absf(o.x - top.x) < 0.05 and absf(o.z - top.z) < 0.5 and o.y < top.y and o.y > top.y - wxf.basis.y.length() - 1.2:
						parts.append({ mmi = hmi, i = j, base = hm.get_instance_transform(j) })
			_add_chain(parts, top, wxf.basis.y.length(), cmi.get_parent())
	_count["proscenium_chains"] = chains.size() - before

func _add_chain(parts: Array, top: Vector3, length: float, _host_node) -> void:
	var len := maxf(length, 0.6)
	var ph := top.x * 0.83 + top.z * 0.61
	chains.append({ parts = parts, top = top, amp = 0.05 if len < 2.0 else 0.038, speed = 1.9 / sqrt(maxf(len, 0.5)), ph = ph, k = 0.0, awake = false })
	if len > 3.0 and spots.filter(func(s): return s[0] == "chains").is_empty():
		spots.append(["chains", top + Vector3(0, -len * 0.6, 0), top + Vector3(5.0, -len * 0.4, 5.0)])
	if len < 2.0 and spots.filter(func(s): return s[0] == "porch").is_empty() and top.y < 4.0 and absf(top.x + 4.2) < 0.1:
		spots.append(["porch", top + Vector3(0, -0.6, 0), top + Vector3(1.0, -0.3, 3.2)])

func _physics_process(dt: float) -> void:
	t += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		var pl: Node3D = Game.player
		var p := Vector3(1e6, 0, 0)
		if pl != null and is_instance_valid(pl): p = pl.global_position
		for c in chains: c.awake = (c.top as Vector3).distance_squared_to(p) < WAKE * WAKE
	var vis := P193.first_step(get_instance_id())   # perf193: the sway is drawn once a frame; extra steps only move k
	for c in chains:
		var target := 1.0 if c.awake else 0.0
		if c.k == target and target == 0.0: continue
		c.k = move_toward(c.k, target, dt * 0.7)
		if not vis and c.k != 0.0: continue   # (the step that brings it to rest always writes)
		var w: float = t * c.speed + c.ph
		var a: float = c.amp * c.k
		var s1 := 0.4 + 0.6 * sin(w) + 0.22 * sin(w * 1.9 + 1.0)
		var s2 := 0.45 * cos(w * 0.8 + 0.6)
		var off := Vector3(0.85, 0, 0.53) * s1 + Vector3(-0.53, 0, 0.85) * s2
		var r := Vector3.UP.cross(off) * a
		var rot := Basis()
		if r.length() > 0.00001: rot = Basis(r.normalized(), r.length())
		var top: Vector3 = c.top
		for p in c.parts:
			var mmi: MultiMeshInstance3D = p.mmi
			if not is_instance_valid(mmi): continue
			var gx := mmi.global_transform
			# the part's own transform in the node's space; rotate in world space about the chain's top
			var wb: Transform3D = gx * (p.base as Transform3D)
			var nx := Transform3D(rot * wb.basis, top + rot * (wb.origin - top))
			mmi.multimesh.set_instance_transform(p.i, gx.affine_inverse() * nx)
