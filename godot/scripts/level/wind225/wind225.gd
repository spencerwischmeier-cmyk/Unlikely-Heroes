extends Node
## wind225 (level 1, living world): one wind across the level. Flags, bunting, awnings, cloth, hanging lamps, foliage and grass
## each had their own sway (own direction, own speed), so a flag whipped one way while the bunting beside it hung still and
## the grass swayed against them. Now they all read one shared wind:
##   global shader parameter `wind225` (vec4): xy = the wind's direction over the ground (world x, z), z = strength,
##   w = how gusty it is. Every patched shader asks `w225_g(world pos)` how hard it blows there right now: a broad gust band
##   (~85 m apart) travels downwind at 6 m/s, so a gust is seen to roll across an area (the near flag lifts, then the bunting
##   behind it, then the trees), on top of snd148's heard gust (`wind_gust`, kept). `w225_dir()` turns the direction into the
##   mesh's own space, so cloth, leaves and grass lean and billow downwind instead of each along its own axis.
## The direction sits between the Signal Mast windsocks (+z, gameplay gusts there keep their own push) and is felt everywhere.
## Nothing new is drawn: the existing sway shaders are given the shared uniform once (their vertex lines are rewritten in
## place, exact text; a shader whose text has changed is left as it was and reported). No new nodes, meshes, lights or
## instance uniforms, no per-frame work except one global parameter set when it changes (never, unless a test moves it).
## The sways keep their old size; the lean downwind on top of it is kept small (a few cm), so nothing hung on a wall
## pulls away from it. Banners that fly out along their pole's arm keep their axis and take the gust's strength.
## Families (see FAMILIES): life144 cloth/plants/bunting/pennants, life147 lamps/bulbs/tarps, Roof Gardens leaf clumps, grass
## tufts and kit foliage, terrace kit cloth, route pennants and banners, Signal Mast pennants and bunting.
## Phones keep their cheaper static sway (nothing is patched there). `--no-wind225` leaves everything as it was;
## `--wind225-log` prints what was patched; `--wind225-scan` lists every swaying shader (wind225_scan.gd);
## `--wind225-shots=<prefix>` takes frame strips (wind225_shots.gd).
const Device := preload("res://scripts/device.gd")

const PARAM := "wind225"
const DIR := Vector2(0.35, 0.94)       # normalised below; world x, z (downwind)
const STRENGTH := 1.0
const GUSTY := 0.6
const BAND := 0.075                    # gust band wavenumber along the wind (rad/m): ~84 m apart
const SPEED := 6.0                     # m/s the bands travel downwind

const HELPER := """
global uniform vec4 wind225;   // wind225: shared wind (xy direction over the ground, z strength, w gustiness)
float w225_g(vec3 wp) {        // how hard it blows here and now: a gust band rolling downwind
	float s = dot(wp.xz, wind225.xy) - TIME * 6.0;
	float b = 0.5 + 0.5 * sin(s * 0.075);
	b = b * b * b;
	float n = 0.5 + 0.5 * sin(s * 0.23 + 1.3);
	return wind225.z * (0.7 + wind225.w * (b * 0.75 + n * 0.25));
}
vec3 w225_x(vec3 wd) {        // across the wind (safe when the wind runs along the mesh's own up)
	vec3 x = cross(wd, vec3(0.0, 1.0, 0.0));
	return x / max(length(x), 0.0001);
}
vec3 w225_push(mat4 mm, float down, float across) {   // a push downwind / across it, in world metres x the mesh's own
	vec3 W = vec3(wind225.x, 0.0, wind225.y);           // scale (as the old local sways were), given back in its own space
	vec3 X = vec3(-wind225.y, 0.0, wind225.x);
	float s = 0.5 * (length(mm[0].xyz) + length(mm[2].xyz));
	return inverse(mat3(mm)) * ((W * down + X * across) * s);
}
vec3 w225_dir(mat4 mm) {       // the wind's direction in this mesh's own space
	vec3 d = inverse(mat3(mm)) * vec3(wind225.x, 0.0, wind225.y);
	return d / max(length(d), 0.0001);
}
"""

## name: [signature texts that must all be in the shader, [[old, new], ...]]
const FAMILIES := {
	"life144": [["global uniform float wind_gust;", "} else if (mode < 4.5) {", "float w = vcol.a;"], [
		["float gust = (0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21)) * (1.0 + 0.9 * wind_gust);",
		 "float gust = w225_g(o) * (1.0 + 0.9 * wind_gust);"],
		# hanging nets: billow downwind and swing about it
		["VERTEX.z += (sin(TIME * 1.2 + ph + VERTEX.x * 0.7) + 0.3 * sin(TIME * 2.3 + VERTEX.x * 2.0)) * 0.07 * w * gust * amp;\n\t\tVERTEX.x += sin(TIME * 0.9 + ph * 1.3) * 0.02 * w * gust * amp;",
		 "VERTEX += w225_push(MODEL_MATRIX, (0.75 + 0.6 * sin(TIME * 1.2 + ph + VERTEX.x * 0.7) + 0.2 * sin(TIME * 2.3 + VERTEX.x * 2.0)) * 0.07 * w * gust * amp, sin(TIME * 0.9 + ph * 1.3) * 0.02 * w * gust * amp);"],
		# plants: nod downwind, a little across
		["VERTEX.x += sin(TIME * 1.35 + ph + VERTEX.y * 2.0) * a * w;\n\t\tVERTEX.z += cos(TIME * 1.1 + ph * 1.3 + VERTEX.y * 2.0) * a * w * 0.8;",
		 "VERTEX += w225_push(MODEL_MATRIX, (0.7 + 0.6 * sin(TIME * 1.35 + ph + VERTEX.y * 2.0)) * a * w, cos(TIME * 1.1 + ph * 1.3 + VERTEX.y * 2.0) * a * w * 0.35);"],
		# bunting: the little flags lean downwind as well as fluttering
		["VERTEX += NORMAL * sin(TIME * 2.6 + ph + dot(VERTEX, vec3(1.3, 0.6, 1.1)) * 3.0) * 0.07 * w * gust * amp;",
		 "VERTEX += NORMAL * sin(TIME * 2.6 + ph + dot(VERTEX, vec3(1.3, 0.6, 1.1)) * 3.0) * 0.07 * w * gust * amp;\n\t\tVERTEX += w225_push(MODEL_MATRIX, 0.05 * w * gust * amp, 0.0);"],
	]],
	"life147": [["vec3 W = vec3(0.85, 0.0, 0.53);"], [
		["vec3 W = vec3(0.85, 0.0, 0.53);", "vec3 W = vec3(wind225.x, 0.0, wind225.y);"],
		["vec3 P = vec3(-0.53, 0.0, 0.85);", "vec3 P = vec3(-wind225.y, 0.0, wind225.x);"],
		["float gust = 0.75 + 0.25 * sin(TIME * 0.33 + ph * 0.21);", "float gust = w225_g(MODEL_MATRIX[3].xyz);"],
	]],
	"leaf_clump": [["float outer = info.x;", "* flutter * outer;"], [
		["VERTEX.x += sin(TIME * 1.25 + ph) * sway * outer;\n\tVERTEX.z += cos(TIME * 1.05 + ph * 1.3) * sway * outer * 0.8;\n\tVERTEX += NORMAL * sin(TIME * 4.3 + info.y * 40.0 + ph) * flutter * outer;",
		 "float g225 = w225_g(org);\n\tVERTEX += w225_push(MODEL_MATRIX, (0.6 + 0.55 * sin(TIME * 1.25 + ph)) * sway * outer * g225, cos(TIME * 1.05 + ph * 1.3) * sway * outer * 0.3 * g225);\n\tVERTEX += NORMAL * sin(TIME * 4.3 + info.y * 40.0 + ph) * flutter * outer * (0.4 + 0.6 * g225);"],
	]],
	"grass_tuft": [["uniform float wind = 0.09;"], [
		["float gust = sin(TIME * 1.6 + ph) * 0.7 + sin(TIME * 3.1 + ph * 2.1) * 0.3;\n\tVERTEX.x += gust * wind * k;\n\tVERTEX.z += cos(TIME * 1.3 + ph) * wind * 0.6 * k;",
		 "float g225 = w225_g(org);\n\tfloat gust = 0.65 + 0.45 * sin(TIME * 1.6 + ph) + 0.2 * sin(TIME * 3.1 + ph * 2.1);\n\tVERTEX += w225_push(MODEL_MATRIX, gust * wind * k * g225, cos(TIME * 1.3 + ph) * wind * 0.25 * k * g225);"],
	]],
	"garden_foliage": [["uniform float sway = 0.06;", "float up = clamp(VERTEX.y + 0.6, 0.0, 1.6);"], [
		["VERTEX.x += sin(TIME * 1.3 + ph) * sway * up;\n\tVERTEX.z += cos(TIME * 1.1 + ph * 1.3) * sway * up;",
		 "float g225 = w225_g(wpos);\n\tVERTEX += w225_push(MODEL_MATRIX, (0.6 + 0.55 * sin(TIME * 1.3 + ph)) * sway * up * g225, cos(TIME * 1.1 + ph * 1.3) * sway * up * 0.3 * g225);"],
	]],
	"terrace_cloth": [["float k = clamp(-VERTEX.y * 1.4 + 0.15, 0.0, 1.0);"], [
		["VERTEX.z += s * amp * k * 3.0;\n\tVERTEX.x += sin(TIME * 2.2 + w.z * 1.7) * amp * k;",
		 "float g225 = w225_g(w);\n\tVERTEX += w225_push(MODEL_MATRIX, (0.3 + 0.75 * s) * amp * k * 2.0 * g225, sin(TIME * 2.2 + w.z * 1.7) * amp * k * g225);"],
	]],
	"route_pennant": [["uniform float mode = 0.0;   // 0: hangs down from the origin (pennants), 1: flies out along +X (banners)"], [
		["VERTEX.z += s * w * (mode < 0.5 ? 0.14 : 0.06);\n\tVERTEX.x += mode < 0.5 ? s * w * 0.04 : 0.0;",
		 "float g225 = w225_g(o);\n\tif (mode < 0.5) {\n\t\tVERTEX += w225_push(MODEL_MATRIX, (0.15 + s) * w * 0.12 * g225, s * w * 0.03 * g225);\n\t} else {\n\t\tVERTEX.z += s * w * 0.06 * g225;\n\t}"],
	]],
	"mast_flag": [["uniform float gust = 0.0;", "uniform vec3 wind = vec3(0.0, 0.0, 1.0);"], [
		["float w = 0.4 + gust * 1.1;", "float w = 0.4 * w225_g(MODEL_MATRIX[3].xyz) + gust * 1.1;\n\tvec3 wind_l = w225_dir(MODEL_MATRIX);"],
		["VERTEX += (wind * (0.15 + 0.35 * w) + vec3(0.0, 0.6, 0.0) * sin(ph) * 0.35 * w + cross(wind, vec3(0.0, 1.0, 0.0)) * cos(ph * 1.3) * 0.2 * w) * k;",
		 "VERTEX += (wind_l * (0.15 + 0.35 * w) + vec3(0.0, 0.6, 0.0) * sin(ph) * 0.35 * w + cross(wind_l, vec3(0.0, 1.0, 0.0)) * cos(ph * 1.3) * 0.2 * w) * k;"],
	]],
}

static var patched := {}     # Shader -> family
static var failed := {}      # family -> count of shaders whose text didn't match
var L: Node
var log_on := OS.get_cmdline_user_args().has("--wind225-log")
var _frames := 0
var counts := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-wind225") and not Device.phone()

static func dir() -> Vector2:
	return DIR.normalized()

## the shared wind's strength at a world point right now (same maths as the shaders' w225_g), for script-driven sways
static func strength_at(p: Vector3, time: float) -> float:
	var d := dir()
	var s := p.x * d.x + p.z * d.y - time * SPEED
	var b := 0.5 + 0.5 * sin(s * BAND); b = b * b * b
	var n := 0.5 + 0.5 * sin(s * 0.23 + 1.3)
	return STRENGTH * (0.7 + GUSTY * (b * 0.75 + n * 0.25))

static var _reg := false
## the global parameter must exist before a patched shader compiles (added once per run; it outlives level reloads)
static func ensure() -> void:
	if not _reg:
		_reg = true
		RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(dir().x, dir().y, STRENGTH, GUSTY))
	RenderingServer.global_shader_parameter_set(PARAM, Vector4(dir().x, dir().y, STRENGTH, GUSTY))

func _ready() -> void:
	ensure()
	process_priority = 200

func _physics_process(_dt: float) -> void:
	_frames += 1
	# once the late passes have swapped their materials in (life144/147 bake, gardens look), and once more a bit later
	if _frames == 3 or _frames == 90:
		await _patch_all()
		if _frames >= 90:
			if log_on: print("[wind225] patched %s; failed %s" % [counts, failed])
	# snd148's heard gust comes from upwind of Vesk, the way the cloth moves
	var s148: Node = L.get_node_or_null("Snd148") if L else null
	if s148 and s148.get("wind_dir") != null:
		s148.wind_dir = Vector3(-dir().x, 0, -dir().y)
	if _frames > 90 and s148 == null: set_physics_process(false)

const S498 := preload("res://scripts/level/spike498/spike498.gd")
func _patch_all() -> void:
	if L == null: return
	if preload("res://scripts/level/first506/first506.gd").ON:      # first506: found and patched a few ms a frame
		var mats: Variant = await preload("res://scripts/level/first506/first506.gd").sway_mats(self, L)
		if mats == null: return
		var t0 := Time.get_ticks_usec()
		for m in mats:
			if preload("res://scripts/level/first506/first506.gd").S504.due(t0):
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				t0 = Time.get_ticks_usec()
			_try(m)
		return
	var all: Array = []
	if S498.ON and _frames >= 90:      # spike498: the second pass's search a slice a frame
		var w := S498.Walk.new(L, "GeometryInstance3D")
		while not w.step():
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if L == null or not is_instance_valid(L): return
		all = w.out
	else: all = L.find_children("*", "GeometryInstance3D", true, false)
	for gi in all:
		if (preload("res://scripts/level/hitch241/hitch241.gd").busy()) and not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # hitch241: spread over frames
		if not is_instance_valid(gi): continue
		var g := gi as GeometryInstance3D
		if g.material_override: _try(g.material_override)
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var mi := g as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				_try(mi.get_surface_override_material(s)); _try(mi.mesh.surface_get_material(s))
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			for s in mm.mesh.get_surface_count(): _try(mm.mesh.surface_get_material(s))

static var _seen := {}
func _try(m: Material) -> void:
	if not (m is ShaderMaterial): return
	var sh: Shader = (m as ShaderMaterial).shader
	if sh == null or _seen.has(sh): return
	_seen[sh] = true
	var fam := patch(sh)
	if fam != "": counts[fam] = int(counts.get(fam, 0)) + 1

## rewrites one shader's sway to read the shared wind; returns its family, or "" (not a sway we know / text changed)
static func patch(sh: Shader) -> String:
	var code := sh.code
	if code.contains("wind225"):
		# spike504: patched before a Continue. This list is emptied by the reload, the shader is not: put it back
		# (windsnd365 found no cloth or flag to make a sound after a Continue)
		if sh.has_meta("w225_fam") and preload("res://scripts/level/spike504/spike504.gd").ON: patched[sh] = sh.get_meta("w225_fam")
		return ""
	for fam in FAMILIES:
		if _skip().has(fam): continue
		var sig: Array = FAMILIES[fam][0]
		var ok := true
		for t in sig: if not code.contains(t): ok = false; break
		if not ok: continue
		var out := code
		for r in FAMILIES[fam][1]:
			if not out.contains(r[0]):
				failed[fam] = int(failed.get(fam, 0)) + 1
				return ""
			out = out.replace(r[0], r[1])
		out = load("res://scripts/level/blast393/blast393.gd").extend(_insert_helper(out))   # blast393: blasts push the wind
		if out == "": failed[fam] = int(failed.get(fam, 0)) + 1; return ""
		out = load("res://scripts/level/react495/react495.gd").extend(out, fam)   # react495: Vesk's body, landings and shots push it too
		sh.code = out
		patched[sh] = fam; sh.set_meta("w225_fam", fam)
		return fam
	return ""

static var _skip_l = null
static func _skip() -> Array:   # `--w225-skip=a,b` leaves those families alone (dev: compare one family at a time)
	if _skip_l == null:
		_skip_l = []
		for a in OS.get_cmdline_user_args(): if a.begins_with("--w225-skip="): _skip_l = Array(a.substr(12).split(","))
	return _skip_l

static func _insert_helper(code: String) -> String:
	var lines := code.split("\n")
	var at := -1
	for i in lines.size():
		var s := lines[i].strip_edges()
		if s.begins_with("shader_type") or s.begins_with("render_mode"): at = i
		elif at >= 0 and s != "": break
	if at < 0: return ""
	lines.insert(at + 1, HELPER)
	return "\n".join(lines)
