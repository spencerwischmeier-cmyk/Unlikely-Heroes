extends Node
## tri502 (2026-12-22): walls, props and platforms cost the graphics card far less on PC, same picture. `--no-tri502` = off.
## Ranked in the PC renderer without the level (each material over the whole view, llvmpipe): the plain triplanar StandardMaterial3Ds were the
## dearest surfaces by far, 45-130 ms over a flat colour against 4-8 ms for the level's own shaders. The engine's triplanar_texture() reads
## each texture from all three sides at every pixel, up to 8 textures x 3, each with anisotropic filtering, though nearly every surface here
## faces one way and two of the three reads are multiplied by 0; and an empty texture slot reads the engine's 4x4 white three times too.
## This rewrites that one function in the engine's own shader text: a side is read only where it has a share of the pixel (more than
## MIN_SHARE), and a slot with a 4x4 texture once. The reads take the same gradients, so the same mip and filtering.
## The materials stay StandardMaterial3D: nothing in the game sees a difference. The engine keeps one shader for each set of switches,
## shared by every material with them, so one rewrite a set covers all, also the ones made later. PC renderer only.
## How the shader is reached: Material.inspect_native_shader_code() hands its id to a node in the group below (the editor's code viewer).
## `--tri502-log`: what was rewritten, and any set of switches that got away 30 s in.
static var ON := not OS.get_cmdline_user_args().has("--no-tri502")
const Device := preload("res://scripts/device.gd")
const LOG := preload("res://scripts/level/warm500/warm500_log.gd")    # key(): the switches that pick the shader
const GROUP := &"_native_shader_source_visualizer"
const MIN_SHARE := "0.002"
const OLD := """	vec4 samp = vec4(0.0);
	samp += texture(p_sampler, p_triplanar_pos.xy) * p_weights.z;
	samp += texture(p_sampler, p_triplanar_pos.xz) * p_weights.y;
	samp += texture(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
"""
const NEW := """	if (textureSize(p_sampler, 0).x <= 4) return textureLod(p_sampler, vec2(0.5), 0.0);   // tri502: an empty slot
	vec4 samp = vec4(0.0);
	vec3 dx = dFdx(p_triplanar_pos); vec3 dy = dFdy(p_triplanar_pos);
	if (p_weights.z > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.xy, dx.xy, dy.xy) * p_weights.z;
	if (p_weights.y > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.xz, dx.xz, dy.xz) * p_weights.y;
	if (p_weights.x > SHARE) samp += textureGrad(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0), dx.zy * vec2(-1.0, 1.0), dy.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
"""

## The same for the two shaders of our own that read all three sides (shade503, `--no-shade503`): worn_surface.gdshader, the dearest surface
## left (100 ms on that scale, 68 pieces: the docks' weathered decks and walls), and life147's cloth. worn_surface also read its colour three
## times over and worked out rust, moss, grime and wet noise (20 octaves) where their share is 0: on its sides, or with the amount set to 0.
## Each line: [text that must be there, what it becomes]. A shader where any is missing is left alone.
static var ON503 := not OS.get_cmdline_user_args().has("--no-shade503")
const PICK := """{
	vec3 dx = dFdx(p); vec3 dy = dFdy(p);
	vec4 s = vec4(0.0);
	if (w.x > SHARE) s += textureGrad(t, p.zy, dx.zy, dy.zy) * w.x;
	if (w.y > SHARE) s += textureGrad(t, p.xz, dx.xz, dy.xz) * w.y;
	if (w.z > SHARE) s += textureGrad(t, p.xy, dx.xy, dy.xy) * w.z;
	return s;
}"""
const OURS := {
	"worn": [
		["vec4 tri(sampler2D t, vec3 p, vec3 w) {\n\treturn texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;\n}", "vec4 tri(sampler2D t, vec3 p, vec3 w) " + PICK],
		["vec3 base = tri(albedo_tex, p, w).rgb * tint.rgb;", "vec3 tex502 = tri(albedo_tex, p, w).rgb;\n\tvec3 base = tex502 * tint.rgb;"],
		["smoothstep(0.6, 0.3, dot(tri(albedo_tex, p, w).rgb, vec3(0.333)))", "smoothstep(0.6, 0.3, dot(tex502, vec3(0.333)))"],
		["float lum = dot(tri(albedo_tex, p, w).rgb, vec3(0.333));", "float lum = dot(tex502, vec3(0.333));"],
		["float g = smoothstep(0.32, 0.62, fbm(wpos * 0.22 + 3.1)) * grime;", "float g = grime > 0.0 ? smoothstep(0.32, 0.62, fbm(wpos * 0.22 + 3.1)) * grime : 0.0;"],
		["float streak = smoothstep(0.55, 0.85, fbm(vec3(wpos.x * 1.6, wpos.y * 0.18, wpos.z * 1.6))) * side * grime;",
			"float streak = side * grime > 0.0005 ? smoothstep(0.55, 0.85, fbm(vec3(wpos.x * 1.6, wpos.y * 0.18, wpos.z * 1.6))) * side * grime : 0.0;"],
		["float rr = smoothstep(0.56, 0.76, fbm(wpos * 0.6 + 11.0)) * rust;", "float rr = rust > 0.0 ? smoothstep(0.56, 0.76, fbm(wpos * 0.6 + 11.0)) * rust : 0.0;"],
		["float rspeck = smoothstep(0.7, 0.9, noise(wpos * 6.0)) * rr;", "if (rr > 0.0) {\n\tfloat rspeck = smoothstep(0.7, 0.9, noise(wpos * 6.0)) * rr;"],
		["clamp(rr * 0.65 + rspeck * 0.5, 0.0, 1.0));", "clamp(rr * 0.65 + rspeck * 0.5, 0.0, 1.0));\n\t}"],
		["float m = smoothstep(0.5, 0.72, fbm(wpos * 0.35 + 7.0)) * up * moss;", "float m = up * moss > 0.0005 ? smoothstep(0.5, 0.72, fbm(wpos * 0.35 + 7.0)) * up * moss : 0.0;"],
		["base = mix(base, moss_col * (0.75 + 0.5 * noise(wpos * 4.0)), clamp(m, 0.0, 1.0));", "if (m > 0.0) base = mix(base, moss_col * (0.75 + 0.5 * noise(wpos * 4.0)), clamp(m, 0.0, 1.0));"],
		["float wet = smoothstep(0.68, 0.74, fbm(wpos * 0.15 + 21.0)) * up;", "float wet = up > 0.0005 ? smoothstep(0.68, 0.74, fbm(wpos * 0.15 + 21.0)) * up : 0.0;"],
	],
	"cloth": [      # (two copies of the function: one can't take textures with different filters)
		["vec4 tri_a() {\n\treturn texture(albedo_tex, tri_pos.zy) * tri_w.x + texture(albedo_tex, tri_pos.xz) * tri_w.y + texture(albedo_tex, tri_pos.xy) * tri_w.z;\n}",
			"vec4 pick502(sampler2D t, vec3 p, vec3 w) " + PICK + "\nvec4 tri_a() { return pick502(albedo_tex, tri_pos, tri_w); }"],
		["float tri_r() {\n\treturn texture(rough_tex, tri_pos.zy).r * tri_w.x + texture(rough_tex, tri_pos.xz).r * tri_w.y + texture(rough_tex, tri_pos.xy).r * tri_w.z;\n}",
			"vec4 pick502r(sampler2D t, vec3 p, vec3 w) " + PICK + "\nfloat tri_r() { return pick502r(rough_tex, tri_pos, tri_w).r; }"],
	],
}

## orm516 (`--no-orm516`): the props from model files keep roughness and metal in one picture, and the engine's shader reads it once for each at every
## pixel (4 reads, all anisotropic, where 3 do). Read once here; the pixels come out identical. The shader is shared by every material with the
## same switches, so one with no metal picture (the engine's 4x4 white) must still get 1. One with two different pictures would come out wrong:
## if the level has any (none on 2026-12-22, models included), nothing is rewritten.
static var ON516 := not OS.get_cmdline_user_args().has("--no-orm516")
const ORM_OLD := ["float metallic_tex = dot(texture(texture_metallic, base_uv), metallic_texture_channel);", "float roughness_tex = dot(texture(texture_roughness, base_uv), roughness_texture_channel);"]
const ORM_NEW := ["vec4 orm516 = texture(texture_roughness, base_uv);\n\tfloat metallic_tex = textureSize(texture_metallic, 0).x <= 4 ? dot(vec4(1.0), metallic_texture_channel) : dot(orm516, metallic_texture_channel);",
	"float roughness_tex = dot(orm516, roughness_texture_channel);"]
var _orm := {}              # switches -> a material whose metal and roughness are one picture
var _two := 0               # materials with two different ones
var n_orm := 0
var _ready_done := false
var edits = null            # tri502_ab.gd: every rewrite as [flag's number, Shader or RID, old text, new text], so it can be undone and redone

static func orm_kind(m: BaseMaterial3D) -> int:       # 1: one picture for both, 2: a metal picture that isn't the roughness one, 0: neither
	if not (m is StandardMaterial3D) or m.uv1_triplanar or m.metallic_texture == null: return 0
	return 1 if m.metallic_texture == m.roughness_texture else 2

static var _held := {}      # switches -> one material with them: it keeps the engine's shader (and the rewrite) alive for the session
static var inst: Node
var _seen := {}             # material ids looked at
var n_set := 0
var n_odd := 0
var n_ours := 0
var _us := 0
var _log := OS.get_cmdline_user_args().has("--tri502-log")

static func wanted() -> bool:
	return (ON or ON503 or ON516) and Device.tier() == "pc" and DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	inst = self
	add_to_group(GROUP)
	if OS.get_cmdline_user_args().has("--tri502-ab"):
		edits = []
		var ab: Node = load("res://scripts/level/tri502/tri502_ab.gd").new(); ab.name = "Tri502AB"; ab.tri = self; get_parent().add_child.call_deferred(ab)
	var t := Time.get_ticks_usec()
	_walk(get_parent())            # (the calls are handed over at the end of this frame, before it is drawn)
	_ready_done = true
	if _two == 0: for k in _orm: (_orm[k] as Material).inspect_native_shader_code()
	_us = Time.get_ticks_usec() - t
	if _log:
		get_tree().create_timer(1.0).timeout.connect(func(): print("[tri502] %d sets of switches rewritten, %d with another text, %d shaders of our own, %d of %d for model files (%d with two pictures), %.0f ms to find them among %d materials" % [n_set, n_odd, n_ours, n_orm, _orm.size(), _two, _us / 1000.0, _seen.size()]))
		get_tree().create_timer(30.0).timeout.connect(_check)

func _exit_tree() -> void:
	if inst == self: inst = null

func _walk(n: Node) -> void:
	if n is GeometryInstance3D:
		take(n.material_override); take(n.material_overlay)
		if n is MeshInstance3D and n.mesh:
			for s in n.mesh.get_surface_count(): take(n.get_active_material(s))
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for s in n.multimesh.mesh.get_surface_count(): take(n.multimesh.mesh.surface_get_material(s))
	for c in n.get_children(): _walk(c)

## have this material's shader rewritten, if it is a triplanar one with switches not seen before (warm500 hands over the looks to come)
func take(m: Material) -> void:
	if m is ShaderMaterial and ON503: _ours((m as ShaderMaterial).shader); return
	if not (m is BaseMaterial3D): return
	var id := m.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if ON516:
		var o := orm_kind(m)
		if o == 2: _two += 1
		elif o == 1:
			var ko := LOG.key(m)
			if not _orm.has(ko):
				_orm[ko] = m.duplicate()
				if _ready_done and _two == 0: (_orm[ko] as Material).inspect_native_shader_code()
	if not ON or not ((m as BaseMaterial3D).uv1_triplanar or (m as BaseMaterial3D).uv2_triplanar): return
	var k := LOG.key(m)
	if _held.has(k): return
	_held[k] = m.duplicate()       # (a copy: the level's own may change its switches later)
	(_held[k] as Material).inspect_native_shader_code()

static func shorten(code: String) -> String:       # "" = not one of ours, or its text has changed
	if code.contains("textureGrad("): return ""
	for fam in OURS:
		if not code.contains(OURS[fam][0][0]): continue
		for r in OURS[fam]: if not code.contains(r[0]): return ""
		for r in OURS[fam]: code = code.replace(r[0], (r[1] as String).replace("SHARE", MIN_SHARE))
		return code
	return ""

func _ours(sh: Shader) -> void:
	if sh == null or _seen.has(sh.get_instance_id()): return
	_seen[sh.get_instance_id()] = true
	var code := shorten(sh.code)
	if code == "": return
	if edits != null: edits.append([503, sh, sh.code, code])
	sh.code = code; n_ours += 1

func _inspect_shader(shader: RID) -> void:
	var code := RenderingServer.shader_get_code(shader)
	if code.contains("// tri502") or code.contains("orm516"): return
	if ON516 and code.contains(ORM_OLD[0]) and code.contains(ORM_OLD[1]):
		var orm := code.replace(ORM_OLD[0], ORM_NEW[0]).replace(ORM_OLD[1], ORM_NEW[1])
		if edits != null: edits.append([516, shader, code, orm])
		RenderingServer.shader_set_code(shader, orm)
		n_orm += 1; return
	if not code.contains(OLD): n_odd += 1; return
	var short := code.replace(OLD, NEW.replace("SHARE", MIN_SHARE))
	if edits != null: edits.append([502, shader, code, short])
	RenderingServer.shader_set_code(shader, short)
	n_set += 1

func _check() -> void:
	var before := _held.size()
	_seen.clear(); _walk(get_tree().root)
	print("[tri502] 30 s in: %d sets of switches, %d of them new since the start: %s" % [_held.size(), _held.size() - before, str(_held.keys().slice(before))])
