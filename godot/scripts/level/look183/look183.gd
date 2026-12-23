extends Node
## look183: three flat-looking things from the audit168 look audit (#6, #11, #15). `--no-look183` restores every old look.
##   breaker ring   the black "hose ring" on the Pier B / C decks is the turbines' keep-clear ring (systems/sky_zones.gd,
##                  SkyBreakerRings): a flat torus drawn unshaded in the dark "off" bulb colour, so between fights it read
##                  as a hard black line drawn on the deck. Now it is a thin dashed ring of worn deck paint that takes the
##                  light, and it still lights up amber / red / cyan with the turbine's state. The cable lamps beside it
##                  get the same treatment: dark glass bulbs while off instead of flat black beads.
##   paper lanterns the terrace / market paper lanterns (terrace/tkit.gd lantern(), "lantern" / "lantern_red" / "lantern_teal")
##                  were plain glowing spheres. life147 turns them into its swaying wind material three frames in, copying
##                  the emission energy then, so glow170's later pass (x0.45 for the warm paper lanterns, "at 3.2 it bloomed
##                  to white") never reached them and they stayed flat white globes. Now each one gets a paper look: tinted
##                  paper albedo, darker bamboo hoops and seams, dimmer caps and edges (so it reads round, not as a disc),
##                  with glow170's own lantern factor (TRIM_WARM) applied to all three colours when glow170 is on.
##                  Same sway (life147's vertex code is reused as is).
##   floor cards    plaza (areas/plaza.gd _floor_art): the gold guide stripes and the gold / teal compass-rose tiles are
##                  plain-colour boxes standing 2.5 cm proud of the cobbles, so they read as loose sheets and planks lying
##                  about. Their merged meshes (PlazaMerged, one per material) now draw as chipped floor paint (world-space
##                  wear, the cobbles show through the chips) and sit half as high; the compass-rose tiles (scattered-
##                  looking boards round (0, 41.5)) are dropped. plaza.gd itself is not edited.
##   chaos cards    the panic props luggage_cart and sign_bent (models/chaos/*.glb) had untextured flat panels: a blank
##                  grey-blue / cream sheet on the viaduct and in the Roof Gardens. Their plain surfaces get the shared
##                  painted-metal texture set (mats.gd surface "paint", object-space triplanar) in their own colours.
static var off: bool = OS.get_cmdline_user_args().has("--no-look183")
var L: Node3D
var _ring_done := false
var _lan_done := false
var _frames := 0
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Glow170 := preload("res://scripts/level/glow170/glow170.gd")
const LAN_KINDS := ["lantern", "lantern_red", "lantern_teal"]
## the paper pattern (UV of a SphereMesh: x around, y top -> bottom); `pat` scales the glow, `paper` the lit albedo
const PAPER_FN := """
float l183_pat(vec2 uv, vec3 n, vec3 v) {
	float hoop = 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.035, abs(fract(uv.y * 7.0 + 0.5) - 0.5)));
	float seam = 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.05, abs(fract(uv.x * 12.0) - 0.5)));
	float band = mix(0.35, 1.0, pow(sin(3.14159 * clamp(uv.y, 0.0, 1.0)), 0.7));
	float face = mix(0.5, 1.0, clamp(dot(normalize(n), normalize(v)), 0.0, 1.0));
	return hoop * seam * band * face;
}
"""
static var _lan_cache := {}
var _wait := 0.0

## instance colour from sky_zones: its "off" colour (0.13, 0.11, 0.09) becomes paint, any lit state keeps its colour and glows
const RING_CODE := """
shader_type spatial;
render_mode cull_back;
varying float ang;
void vertex() { ang = atan(VERTEX.x, VERTEX.z); }
void fragment() {
	float lit = smoothstep(0.2, 0.36, max(COLOR.r, max(COLOR.g, COLOR.b)));
	float dash = step(0.38, fract(ang / 6.2831853 * 28.0));
	if (lit < 0.5 && dash < 0.5) discard;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wear = 0.82 + 0.18 * fract(sin(dot(floor(wp.xz * 6.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 paint = vec3(0.74, 0.62, 0.38) * wear;
	ALBEDO = mix(paint, COLOR.rgb, lit);
	ROUGHNESS = mix(0.9, 0.5, lit);
	EMISSION = COLOR.rgb * lit * 0.9;
}
"""
const BULB_CODE := """
shader_type spatial;
render_mode cull_back;
void fragment() {
	float lit = smoothstep(0.2, 0.36, max(COLOR.r, max(COLOR.g, COLOR.b)));
	ALBEDO = mix(vec3(0.3, 0.24, 0.17), COLOR.rgb, lit);
	ROUGHNESS = mix(0.22, 0.4, lit);
	SPECULAR = 0.6;
	EMISSION = COLOR.rgb * lit;
}
"""
static var _ring_mat: ShaderMaterial
static var _bulb_mat: ShaderMaterial
static func ring_mats() -> void:       # (o727 draws them behind the title)
	if _ring_mat == null: _ring_mat = _sm(RING_CODE); _bulb_mat = _sm(BULB_CODE)
static func _sm(code: String) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = code
	var m := ShaderMaterial.new(); m.shader = sh
	return m

const M := preload("res://scripts/mats.gd")
const Plaza := preload("res://scripts/level/areas/plaza.gd")
const Chaos := preload("res://scripts/level/layout/chaos.gd")
const Spread := preload("res://scripts/level/layout/spread.gd")
const FLOOR_PAINT := ["e8b84a", "3fa6a8"]
const G873 := preload("res://scripts/level/g873/g873.gd")
const CHAOS_TEX := ["luggage_cart", "sign_bent"]
const PAINT_CODE := """
shader_type spatial;
uniform vec4 paint : source_color = vec4(0.9, 0.72, 0.3, 1.0);
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = wp.xz + wp.y * 3.1;
	float n = vn(q * 2.6) * 0.55 + vn(q * 9.0) * 0.3 + vn(q * 31.0) * 0.15;
	if (n < 0.34) discard;
	float edge = smoothstep(0.34, 0.46, n);
	vec3 c = paint.rgb * mix(0.74, 1.0, vn(q * 19.0));
	c = mix(c * 0.72, c, edge);
	ALBEDO = c * 0.9;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
}
"""

func _ready() -> void:
	set_process(true)
	_floor_paint()
	_chaos_textures()

func _floor_paint() -> void:
	var mats := {}
	for k in FLOOR_PAINT:
		if Plaza._mats.has(k): mats[Plaza._mats[k]] = k
	var n := 0
	for c in L.get_children():
		if not (c is MeshInstance3D): continue
		var mi := c as MeshInstance3D
		if not mats.has(mi.material_override): continue
		var src := mi.material_override as StandardMaterial3D
		# the compass rose under the arch (8 tiles 1.4 m round (0, 41.5)) read as loose planks and sheets: dropped
		if mats[mi.material_override] == "3fa6a8": mi.visible = false; n += 1; continue
		_drop_near(mi, Spread.at(Vector3(0, 0, 41.5)), 2.2)
		var pm := _sm(PAINT_CODE)
		pm.set_shader_parameter("paint", src.albedo_color if src else Color.WHITE)
		mi.material_override = pm
		preload("res://scripts/level/g1057/g1057.gd").lane(mi, src.albedo_color if src else Color.WHITE)      # g1057: on the stones, not over them
		mi.scale.y *= 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n += 1
	if OS.get_cmdline_user_args().has("--look183-log"): print("[look183] plaza floor paint meshes: ", n)

## rebuild a merged mesh without the triangles whose centre lies within r (xz) of a world point
func _drop_near(mi: MeshInstance3D, c: Vector3, r: float) -> void:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0: return
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(mi.mesh as ArrayMesh, 0) != OK: return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf := mi.global_transform
	var kept := 0
	for f in mdt.get_face_count():
		var ctr := Vector3.ZERO
		for k in 3: ctr += mdt.get_vertex(mdt.get_face_vertex(f, k))
		var w := xf * (ctr / 3.0)
		if Vector2(w.x - c.x, w.z - c.z).length() < r: continue
		for k in 3:
			var v := mdt.get_face_vertex(f, k)
			st.set_normal(mdt.get_vertex_normal(v)); st.set_uv(mdt.get_vertex_uv(v)); st.add_vertex(mdt.get_vertex(v))
		kept += 1
	if kept == mdt.get_face_count(): return
	mi.mesh = st.commit() if kept > 0 else null

func _chaos_textures() -> void:
	var done := {}
	var n := 0
	for kind in CHAOS_TEX:
		var am := Chaos.mesh_of(kind)
		if am == null: continue
		for i in am.get_surface_count():
			var m := am.surface_get_material(i) as StandardMaterial3D
			if m == null or m.albedo_texture != null or m.emission_enabled or m.transparency != 0: continue
			if not done.has(m):
				# grey / metal sheets get the deck-plate set (rivets and plate seams read at prop size), the rest painted metal
				var greyish := m.albedo_color.s < 0.18
				if kind == "luggage_cart" and G873.wanted(): greyish = false     # g873: a whole hatch grid of building plates on a cart's back panel
				done[m] = M.surface("deck" if greyish else "paint", m.albedo_color * (1.15 if greyish else 1.0), m.metallic, maxf(m.roughness, 0.45), 1.6 if greyish else 1.1)
			am.surface_set_material(i, done[m]); n += 1
	if OS.get_cmdline_user_args().has("--look183-log"): print("[look183] chaos surfaces textured: ", n)

func _process(dt: float) -> void:
	_wait += dt
	if not _ring_done and _wait > 0.5:
		_wait = 0.0
		_breaker_ring()
	_frames += 1
	if not _lan_done and _frames >= 12:   # life147 swaps the lanterns to its wind material three frames in
		_lan_done = true
		_lanterns()
	if _ring_done and _lan_done: set_process(false)

func _breaker_ring() -> void:
	var ring := L.get_node_or_null("SkyBreakerRings") as MultiMeshInstance3D
	if ring == null: return
	_ring_done = true
	ring_mats()
	var old: Material = ring.material_override
	ring.material_override = _ring_mat
	# thinner stripe: same outer edge (the jam radius) but a 0.16 m band instead of 0.3 m
	var tm := ring.multimesh.mesh as TorusMesh
	if tm:
		var t2 := TorusMesh.new(); t2.outer_radius = tm.outer_radius; t2.inner_radius = tm.outer_radius - 0.16; t2.rings = 64; t2.ring_segments = 3
		ring.multimesh.mesh = t2
	# the cable lamps share the ring's old material
	for c in L.get_children():
		if not String(c.name).begins_with("SkyTurbineRun"): continue
		for k in c.get_children():
			if k is MultiMeshInstance3D and (k as MultiMeshInstance3D).material_override == old: (k as MultiMeshInstance3D).material_override = _bulb_mat

## the life147 wind shader with a paper fragment: same vertex code, ALBEDO / EMISSION swapped for the paper versions
static func paper_shader(src: Shader) -> Shader:
	var k := "sh%d" % src.get_instance_id()
	if _lan_cache.has(k): return _lan_cache[k]
	var code := src.code
	code = code.replace("void fragment() {", PAPER_FN + "void fragment() {\n\tfloat l183 = l183_pat(UV, NORMAL, VIEW);")
	code = code.replace("ALBEDO = c;", "ALBEDO = mix(emit.rgb, vec3(1.0, 0.95, 0.85), 0.4) * 0.6 * (0.8 + 0.2 * l183);")
	code = code.replace("EMISSION = emit.rgb * emit_energy;", "EMISSION = emit.rgb * emit_energy * l183;")
	var sh := Shader.new(); sh.code = code
	preload("res://scripts/level/img499/img499.gd").patch(sh)   # img499: hoops and seams average out when they are thinner than a pixel
	_lan_cache[k] = sh
	return sh

func _lanterns() -> void:
	var f := 1.0 if OS.get_cmdline_user_args().has("--no-glow170") else Glow170.TRIM_WARM
	var cols := {}
	for kname in LAN_KINDS:
		var m := TK.mat(kname) as StandardMaterial3D
		if m: cols[kname] = m.emission
	var swapped := 0
	const L501 := preload("res://scripts/level/load501/load501.gd")
	const FL := preload("res://scripts/level/flake265/flake265.gd")
	var nodes: Variant = await L501.all(L, "GeometryInstance3D", self)
	if nodes == null: return
	var ts := Time.get_ticks_usec()
	for node in nodes:
		if L501.ON and Time.get_ticks_usec() - ts > L501.SLICE_US:
			if not await preload("res://scripts/level/o870/o870.gd").frame(self): return
			ts = Time.get_ticks_usec()
		if not is_instance_valid(node): continue
		var gi := node as GeometryInstance3D
		var mesh: Mesh = null
		if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh: mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		elif gi is MeshInstance3D: mesh = (gi as MeshInstance3D).mesh
		if not (mesh is SphereMesh): continue
		var m: Material = gi.material_override
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
		var sm := m as ShaderMaterial
		if not sm.shader.code.contains("uniform float hang"): continue    # life147's wind shader
		var e = sm.get_shader_parameter("emit")
		if not (e is Color): continue
		var hit := false
		for kname in cols:
			var c: Color = cols[kname]
			if absf(c.r - e.r) + absf(c.g - e.g) + absf(c.b - e.b) < 0.01: hit = true
		if not hit: continue
		var key := "m%d" % sm.get_instance_id()
		if not _lan_cache.has(key):
			var nm := sm.duplicate() as ShaderMaterial
			nm.shader = paper_shader(sm.shader)
			nm.set_shader_parameter("emit_energy", float(sm.get_shader_parameter("emit_energy")) * f)
			_lan_cache[key] = nm
		gi.material_override = _lan_cache[key]; swapped += 1
	if OS.get_cmdline_user_args().has("--look183-log"): print("[look183] paper lanterns: ", swapped, " (glow factor ", f, ")")
