extends Node
## sky429 (level 1, PC): the sky and the far view are alive and crisp. Found in still sets from 8 story-route spots and
## 4 lookouts (two times each) plus 20 s sequences at two lookouts (sky429_shots.gd; report in
## /mnt/project-files/manager/sky429/report.md). Everything is done on the existing shaders, in place (exact text, as
## wind225 does; a shader whose text has changed is left alone and named in the log). Nothing new is drawn: no nodes,
## meshes, lights or instance uniforms; no grade, tonemap or glow change; signs and Label3D untouched.
##   sky dome   (shaders/sky_skyharbor.gdshader) its cloud banks and cirrus never moved. They now drift slowly downwind on
##              the shared wind (wind225's direction), driven by one global float `sky429_t` (seconds) that this node sets
##              each frame. The sky shader doesn't read TIME, so the radiance map is still built only when the sun moves,
##              and the drift is skipped in the radiance pass (ambient light unchanged).
##              The planet's ring had fine 38-per-unit stripes on an ellipse squashed 4.2x: at 720-1440p they fell under a
##              pixel across the ring's short axis and crawled as the view turned. The stripes now fade out as they near
##              pixel size (fwidth), the ring's edges are at least a pixel soft and its colour bands blend instead of
##              stepping (fract -> smooth triangle).
##              A screen-space dither (+-0.5/255) on the gradient takes out the banding the compatibility renderer shows
##              in the wide horizon-to-zenith blend (use_debanding is a Forward+ feature).
##   puffs      (docks/sky.gd PUFF, ~260 billboard cloud puffs in the islands' feet and high wisps) a puff's noise could
##              push its blob out to the quad's border, so some showed a straight card edge; where one crossed an island
##              underside or a rock cone it was cut in a hard line. Now each fades out before its quad's edge, softly into
##              whatever is behind it (depth, 6 m) and away within 30 m of the lens; and each sways slowly downwind and
##              back (8-14 m over 2-4 min, own phase) so the banks between the islands' feet are not frozen in place.
##   cloud sea  (docks/sky.gd CLOUD_SEA, the two planes under everything) drifted along its own fixed vector; it now drifts
##              along the shared wind (same speed).
## `--no-sky429` (area file) leaves it all out. `--sky429-log` prints what was patched.

var L: Node3D
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const Device := preload("res://scripts/device.gd")
const G1153 := preload("res://scripts/level/g1153/g1153.gd")
const O629 := preload("res://scripts/level/o629/o629.gd")
const PARAM := &"sky429_t"
var log_on := OS.get_cmdline_user_args().has("--sky429-log")
var patched := {}          # what -> "ok" | "changed" | "missing"
var _t := 0.0
var _tries := 0
static var _reg := false

func _ready() -> void:
	if Device.phone():
		set_process(false); return
	if not _reg:
		_reg = true
		RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_apply.call_deferred()

func _process(dt: float) -> void:
	_t += dt
	RenderingServer.global_shader_parameter_set(PARAM, _t)

## the sky's material and the sky.gd shaders may be built after this late file: try a few times
func _apply() -> void:
	_tries += 1
	if not patched.has("sky"): _sky()
	if not patched.has("puff") or not patched.has("sea"): _sky_gd()
	if (not patched.has("sky") or not patched.has("puff") or not patched.has("sea")) and _tries < 20:
		get_tree().create_timer(0.5).timeout.connect(_apply)
		return
	for k in ["sky", "puff", "sea"]: if not patched.has(k): patched[k] = "missing"
	if log_on or patched.values().any(func(v): return v != "ok"): print("[sky429] ", patched)

func _wind() -> Vector2:
	var d: Vector2 = W225.dir()
	return d.normalized() if d.length() > 0.01 else Vector2(0, 1)

# ---------------------------------------------------------------- sky dome
const SKY_EDITS := [
	["uniform vec3 haze_band : source_color = vec3(1.0, 0.9, 0.74);   // bright thin band right at the horizon",
	 "uniform vec3 haze_band : source_color = vec3(1.0, 0.9, 0.74);   // bright thin band right at the horizon\nglobal uniform float sky429_t;   // sky429: seconds, for the cloud drift (not TIME: the radiance map stays still)\nuniform vec2 sky429_w = vec2(0.0, 1.0);   // sky429: the shared wind's direction"],
	["		ring *= 0.6 + 0.4 * (0.5 + 0.5 * sin(rr * 38.0));",
	 "		float rw = max(fwidth(rr), 1e-5);   // sky429: ring edges at least a pixel soft, stripes fade out near pixel size\n		ring = smoothstep(1.35, 1.35 + max(0.07, rw * 1.5), rr) * (1.0 - smoothstep(2.12, 2.12 + max(0.13, rw * 1.5), rr));\n		ring *= 0.6 + 0.4 * (0.5 + 0.5 * sin(rr * 38.0) * clamp(1.0 - rw * 38.0 / 2.4, 0.0, 1.0));"],
	["			vec3 rc = mix(vec3(0.95, 0.85, 0.72), vec3(0.75, 0.6, 0.55), fract(rr * 3.0)) * 0.95;",
	 "			vec3 rc = mix(vec3(0.95, 0.85, 0.72), vec3(0.75, 0.6, 0.55), abs(fract(rr * 1.5) * 2.0 - 1.0)) * 0.95;   // sky429: blended bands"],
	["		vec2 cp = d.xz / (h + 0.18) * 1.4;",
	 "		float st = AT_CUBEMAP_PASS ? 0.0 : sky429_t;   // sky429: drift downwind, not in the radiance pass\n		vec2 cp = d.xz / (h + 0.18) * 1.4 - sky429_w * st * 0.0022;"],
	["			vec2 hp = d.xz / (h + 0.35) * vec2(0.7, 3.2);",
	 "			vec2 hp = d.xz / (h + 0.35) * vec2(0.7, 3.2) - sky429_w * vec2(0.7, 3.2) * st * 0.0016;"],
	["	COLOR = col * energy;",
	 "	if (!AT_CUBEMAP_PASS) col += (hash(FRAGCOORD.xy) - 0.5) / 255.0;   // sky429: dither the gradient\n	COLOR = col * energy;"],
]

func _sky() -> void:
	var m = Game.main
	var env: Environment = m.get("env") if m else null
	if env == null or env.sky == null or not (env.sky.sky_material is ShaderMaterial): return
	var sm := env.sky.sky_material as ShaderMaterial
	if sm.shader == null: return
	var code := sm.shader.code
	if code.contains("sky429_t"):
		patched["sky"] = "ok"; return
	for e in SKY_EDITS:
		if not code.contains(e[0]):
			patched["sky"] = "changed: " + (e[0] as String).strip_edges().left(40)
			return
	for e in SKY_EDITS: code = code.replace(e[0], e[1])
	code = O629.sky(code)
	var sh := Shader.new(); sh.code = code
	var keep := {}
	for p in sm.shader.get_shader_uniform_list(): keep[p.name] = sm.get_shader_parameter(p.name)
	sm.shader = sh
	for k in keep: if keep[k] != null: sm.set_shader_parameter(k, keep[k])
	sm.set_shader_parameter("sky429_w", _wind())
	patched["sky"] = "ok"

# ---------------------------------------------------------------- docks/sky.gd puffs and cloud sea
const PUFF_SIG := "// camera-facing billboard that keeps the instance scale"
const PUFF_EDITS := [
	["uniform float opacity = 0.85;",
	 "uniform float opacity = 0.85;\nuniform vec2 sky429_w = vec2(0.0, 1.0);   // sky429: the shared wind's direction\nuniform sampler2D sky429_depth : hint_depth_texture, filter_nearest;\nvarying float sky429_vz;"],
	["	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);",
	 "	vec4 sky429_o = MODEL_MATRIX[3];   // sky429: a slow sway downwind and back, own phase and reach\n	float sky429_ph = fract(sin(dot(sky429_o.xz, vec2(12.9898, 78.233))) * 43758.5453);\n	sky429_o.xz += sky429_w * sin(TIME * (0.026 + 0.026 * sky429_ph) + sky429_ph * 6.2832) * (8.0 + 6.0 * sky429_ph);\n	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], sky429_o);"],
	["	seed = INSTANCE_CUSTOM.x;",
	 "	seed = INSTANCE_CUSTOM.x;\n	sky429_vz = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;"],
	["	ALPHA = blob * opacity * COLOR.a;",
	 "	float sky429_edge = 1.0 - smoothstep(0.78, 0.98, max(abs(uv.x), abs(uv.y)));   // sky429: never a card edge\n	float sky429_d = texture(sky429_depth, SCREEN_UV).r;\n#if CURRENT_RENDERER == RENDERER_COMPATIBILITY\n	sky429_d = sky429_d * 2.0 - 1.0;\n#endif\n	vec4 sky429_v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, sky429_d, 1.0);\n	float sky429_scene = -sky429_v.z / sky429_v.w;\n	float sky429_soft = clamp((sky429_scene + VERTEX.z) / 6.0, 0.0, 1.0);   // into what is behind it, not cut\n	float sky429_near = smoothstep(8.0, 30.0, sky429_vz);   // away near the lens\n	ALPHA = blob * opacity * COLOR.a * sky429_edge * sky429_soft * sky429_near;"],
]
const SEA_SIG := "uniform vec2 wind = vec2(0.004, 0.0015);"

func _sky_gd() -> void:
	var seen := {}
	for mi in L.find_children("*", "GeometryInstance3D", true, false):
		var mat = (mi as GeometryInstance3D).material_override
		if not (mat is ShaderMaterial) or (mat as ShaderMaterial).shader == null: continue
		var sm := mat as ShaderMaterial
		if seen.has(sm): continue
		seen[sm] = true
		var code := sm.shader.code
		if code.contains(PUFF_SIG):
			if code.contains("sky429"):
				patched["puff"] = "ok"; continue
			var bad := ""
			for e in PUFF_EDITS: if not code.contains(e[0]): bad = (e[0] as String).strip_edges().left(40)
			if bad != "":
				patched["puff"] = "changed: " + bad; continue
			for e in PUFF_EDITS: code = code.replace(e[0], e[1])
			code = G1153.puff(code)
			_reshade(sm, code)
			sm.set_shader_parameter("sky429_w", _wind())
			patched["puff"] = "ok"
		elif code.contains(SEA_SIG):
			var w: Vector2 = sm.get_shader_parameter("wind") if sm.get_shader_parameter("wind") != null else Vector2(0.004, 0.0015)
			sm.set_shader_parameter("wind", _wind() * w.length())
			patched["sea"] = "ok"

func _reshade(sm: ShaderMaterial, code: String) -> void:
	var keep := {}
	for p in sm.shader.get_shader_uniform_list(): keep[p.name] = sm.get_shader_parameter(p.name)
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(code)   # o618: one object a text
	sm.shader = sh
	for k in keep: if keep[k] != null: sm.set_shader_parameter(k, keep[k])
