extends RefCounted
## img499 (`--no-img499` = off): patterns drawn in shader code don't sparkle or stair-step (PC, Forward+).
## MSAA only smooths the edges of geometry. A window grid, hazard stripe or panel seam that a shader draws with step() is a
## hard yes/no per pixel: jagged up close, and at a distance, where a window or a seam is thinner than a pixel, it blinks
## as the view moves. Here each of those is averaged over the pixel instead (img499_on is the exact share of the pixel the
## stripe covers), and lines thinner than a pixel fade to their average. Where the pattern is many pixels wide nothing
## changes but the one-pixel edge. spec346 did the same for the noise in these shaders; this is the pattern half.
## Shaders built later (look47's mast, look183's lanterns) call patch() where they are made. Patched in place after spec346, so the copies pop222, zfight240 and img497 make later carry it too.
## `--img499-skip=a,b` leaves those families alone. Numbers and stills: manager/img499/report.md.
const Device := preload("res://scripts/device.gd")
static var _args := OS.get_cmdline_user_args()
static var patched := {}      # shader instance id -> family
static var failed := {}

const HELP := """
// img499: how much of a pixel w wide (in x) a stripe covers that is on from a to b in every unit of x
float img499_on(float x, float a, float b, float w) {
	w = max(w, 1e-4);
	vec2 p = vec2(x - 0.5 * w, x + 0.5 * w);
	vec2 c = floor(p) * (b - a) + clamp(fract(p) - a, 0.0, b - a);
	return (c.y - c.x) / w;
}
// step(e, x) with an edge one pixel soft
float img499_step(float e, float x, float w) { return clamp((x - e) / max(w, 1e-5) + 0.5, 0.0, 1.0); }
"""

## family: [signature texts], line put first in fragment(), [[old, new], ...]
const FAMILIES := {
	# docks/skyline_look.gd: the sky city's towers (windows, painted floors, roof caps, spires)
	"towers": [["uniform bool billboards", "uniform float dusk"], """
	vec2 img499_dx = dFdx(lp.xz); vec2 img499_dy = dFdy(lp.xz);      // (not fwidth(u): the angle jumps at the back)
	float img499_u = inst.x * (abs(lp.x * img499_dx.y - lp.z * img499_dx.x) + abs(lp.x * img499_dy.y - lp.z * img499_dy.x)) / max(dot(lp.xz, lp.xz), 1e-6);
	float img499_y = fwidth(wp.y);""", [
		# the seed went through the triangle as a blended number; the last digits differ per pixel and hash() blows them up,
		# so single windows broke into lit and dark specks
		["varying vec4 inst;", "varying flat vec4 inst;"],
		["float win = step(0.2, f.x) * step(f.x, 0.8) * step(0.26, f.y) * step(f.y, 0.8);",
			"float win = img499_on(u / cw, 0.2, 0.8, img499_u / cw) * img499_on(fy, 0.26, 0.8, img499_y / 3.6);"],
		["float band = step(fract((fl + floor(seed * 9.0)) / 9.0), 0.2);",
			"float band = img499_on((fy + floor(seed * 9.0)) / 9.0, 0.0, 2.0 / 9.0, img499_y / 32.4);"],
		["step(below_top, 4.5) + step(abs(below_top - 6.2), 0.45)",
			"1.0 - img499_step(4.5, below_top, img499_y) + 1.0 - img499_step(0.45, abs(below_top - 6.2), img499_y)"],
		["float lit = step(hash(vec2(cl, fl) + seed * 17.0), 0.26 + 0.3 * dusk);",
			"float lit = mix(step(hash(vec2(cl, fl) + seed * 17.0), 0.26 + 0.3 * dusk), 0.26 + 0.3 * dusk, smoothstep(0.4, 1.0, max(img499_u / cw, img499_y / 3.6)));"],
		["float stripe = step(0.55, fract(wp.y * 0.09 - TIME * 0.12 + seed));", "float stripe = img499_on(wp.y * 0.09 - TIME * 0.12 + seed, 0.55, 1.0, img499_y * 0.09);"],
		["step(0.5, fract(lp.y * 3.0 + 0.25))", "img499_on(lp.y * 3.0 + 0.25, 0.5, 1.0, fwidth(lp.y) * 3.0)"],
	]],
	# sharp182/container_crisp.gdshader: the same speckle in the panels' own tint
	"container": [["uniform", "col *= 0.955 + 0.09 * h1("], "", [["varying float seed;", "varying flat float seed;"]]],
	# shaders/skyline_far.gdshader: the painted skyline's window lights
	"skyline": [["uniform float isl_cols", "float wl = step(0.86"], """
	vec2 img499_w = vec2(fwidth(UV.x) * cols * 9.0, fwidth(UV.y) * (top_ev - bot_ev) / (top_ev - horizon_y) * 60.0);""", [
		["step(0.3, fract(wc.x)) * step(0.3, fract(wc.y))", "img499_on(wc.x, 0.3, 1.0, img499_w.x) * img499_on(wc.y, 0.3, 1.0, img499_w.y)"],
	]],
	# shaders/painted_steel.gdshader: the Crane Yard's yellow and black stripes
	"painted_steel": [["uniform float paint_rough", "uniform float hazard"], "\n\tfloat img499_w = fwidth(wpos.x + wpos.y + wpos.z) * 1.4;", [
		["step(0.5, s));", "img499_on((wpos.x + wpos.y + wpos.z) * 1.4, 0.5, 1.0, img499_w));"],
	]],
	# look47/look47_mats.gd: the mast's stripes
	"mast_steel": [["uniform vec3 stripe2", "uniform float stripes"], "\n\tfloat img499_w = fwidth(wp.x + wp.y + wp.z) * 0.9;", [
		["c = s < 0.5 ? stripe : stripe2;", "c = mix(stripe, stripe2, img499_on((h + wp.y) * 0.9, 0.5, 1.0, img499_w));"],
	]],
	# shaders/kitbash.gdshader: plank seams, panel seams (4 cm) and rivets (3 cm)
	"kitbash": [["uniform float panel", "float rivet = big"], "\n\tfloat img499_w = length(fwidth(wpos));\n\tfloat img499_far = smoothstep(0.012, 0.03, img499_w);", [
		["float seam = smoothstep(0.44, 0.49, abs(fract(across / 0.22) - 0.5));",
			"float seam = mix(smoothstep(0.44, 0.49, abs(fract(across / 0.22) - 0.5)), img499_on(across / 0.22 + 0.5, 0.465, 0.535, img499_w / 0.22), img499_far);"],
		["float seam = big * (1.0 - smoothstep(0.012, 0.03, min(gf.x, gf.y)));",
			"float seam = big * mix(1.0 - smoothstep(0.012, 0.03, min(gf.x, gf.y)), max(img499_on(g.x + 0.5, 0.5 - 0.021 / panel, 0.5 + 0.021 / panel, img499_w / panel), img499_on(g.y + 0.5, 0.5 - 0.021 / panel, 0.5 + 0.021 / panel, img499_w / panel)), img499_far);"],
		["float rivet = big * row * (1.0 - smoothstep(0.012, 0.02, length(rv)));",
			"float rivet = big * row * mix(1.0 - smoothstep(0.012, 0.02, length(rv)), 0.03, img499_far);"],
	]],
	# shaders/bale.gdshader: the crushed layers (dark gaps, bright lips)
	"bale": [["float lip = smoothstep(0.75, 0.86, lf)", "uniform float layers"], "\n\tfloat img499_far = smoothstep(0.25, 0.7, fwidth(wpos.y) * layers);", [
		["float gap = smoothstep(0.16, 0.0, lf) + smoothstep(0.88, 1.0, lf) * 0.6;", "float gap = mix(smoothstep(0.16, 0.0, lf) + smoothstep(0.88, 1.0, lf) * 0.6, 0.12, img499_far);"],
		["float lip = smoothstep(0.75, 0.86, lf) * (1.0 - smoothstep(0.9, 1.0, lf));", "float lip = mix(smoothstep(0.75, 0.86, lf) * (1.0 - smoothstep(0.9, 1.0, lf)), 0.145, img499_far);"],
	]],
	# gardens/garden_kit.gd: flagstone joints
	"flagstone": [["// voronoi flagstones", "float grout"], "", [
		["float grout = 1.0 - smoothstep(0.03, 0.09, edge);",
			"float img499_w = length(fwidth(uv));\n\tfloat grout = mix(1.0 - smoothstep(0.03, 0.09, edge), 1.0 - smoothstep(-0.5 * img499_w, 0.12 + img499_w, edge), smoothstep(0.03, 0.09, img499_w));"],
	]],
	# look183/look183.gd: the paper lanterns' hoops and seams (3 to 5 mm)
	"lanterns": [["float l183_pat("], "", [
		["float hoop = 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.035, abs(fract(uv.y * 7.0 + 0.5) - 0.5)));",
			"vec2 img499_w = fwidth(vec2(uv.y * 7.0, uv.x * 12.0)); img499_w.y = min(img499_w.y, 0.5);\n\tfloat hoop = 1.0 - 0.5 * 0.035 / (0.035 + img499_w.x) * (1.0 - smoothstep(0.0, 0.035 + img499_w.x, abs(fract(uv.y * 7.0 + 0.5) - 0.5)));"],
		["float seam = 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.05, abs(fract(uv.x * 12.0) - 0.5)));",
			"float seam = 1.0 - 0.22 * 0.05 / (0.05 + img499_w.y) * (1.0 - smoothstep(0.0, 0.05 + img499_w.y, abs(fract(uv.x * 12.0) - 0.5)));"],
	]],
	# arenafloor/arenafloor_ground.gdshader: the slabs' pale lips and rolled edges
	"arena_floor": [["float af_h(", "float lip = smoothstep(0.035, 0.06, es)"], "\n\tfloat img499_near = 1.0 - smoothstep(0.05, 0.16, length(fwidth(wpos.xz)));", [
		["col = mix(col, col * 1.35 + vec3(0.03), lip * brk * af_arris);", "col = mix(col, col * 1.35 + vec3(0.03), lip * brk * af_arris * img499_near);"],
		["float roll = (1.0 - smoothstep(0.0, 0.12, es)) * af_bevel;", "float roll = (1.0 - smoothstep(0.0, 0.12, es)) * af_bevel * img499_near;"],
	]],
}

static func wanted() -> bool:
	if _args.has("--no-img499"): return false
	if _args.has("--img499-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

static func _skip() -> Array:
	for a in _args: if a.begins_with("--img499-skip="): return Array(a.substr(14).split(","))
	return []

## rewrites one shader in place; returns its family, or "" (not ours, already done, or its text has changed)
static func patch(sh: Shader) -> String:
	if sh == null or patched.has(sh.get_instance_id()) or not wanted(): return ""
	var code := sh.code
	if code.contains("img499"): return ""
	for fam: String in FAMILIES:
		var f: Array = FAMILIES[fam]
		if not f[0].all(func(t: String) -> bool: return code.contains(t)): continue
		if _skip().has(fam): return ""
		var out := code
		for r: Array in f[2]:
			if not out.contains(r[0]): failed[fam] = int(failed.get(fam, 0)) + 1; return ""
			out = out.replace(r[0], r[1])
		var br := out.find("{", out.find("void fragment()"))
		out = out.insert(br + 1, f[1])
		var top := out.find(";", out.find("shader_type")) + 1
		if out.substr(top).strip_edges().begins_with("render_mode"): top = out.find(";", top) + 1
		sh.code = out.insert(top, HELP)
		patched[sh.get_instance_id()] = fam
		return fam
	return ""

## the shipped shaders (things built later use them too), then every shader material in the level
static func patch_all(root: Node) -> Dictionary:
	for p in ["painted_steel", "kitbash", "bale", "skyline_far"]: patch(load("res://shaders/%s.gdshader" % p))
	for p in ["sharp182/container_crisp", "arenafloor/arenafloor_ground"]: patch(load("res://scripts/level/%s.gdshader" % p))
	var seen := {}
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mats := [g.material_override]
		var mesh: Mesh = null
		if g is MeshInstance3D: mesh = g.mesh
		elif g is MultiMeshInstance3D and g.multimesh: mesh = g.multimesh.mesh
		if mesh:
			for s in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(s))
				if g is MeshInstance3D: mats.append(g.get_surface_override_material(s))
		for m in mats:
			if m is ShaderMaterial and m.shader and not seen.has(m.shader.get_instance_id()):
				seen[m.shader.get_instance_id()] = true
				patch(m.shader)
	var counts := {}
	for id in patched: counts[patched[id]] = int(counts.get(patched[id], 0)) + 1
	return counts
