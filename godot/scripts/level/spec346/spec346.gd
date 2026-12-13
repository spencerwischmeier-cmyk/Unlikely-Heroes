extends RefCounted
## spec346 (`--no-spec346` = off): shiny surfaces don't sparkle or crawl at a distance (PC, Forward+).
## Measured with spec346_bench.gd (the level's glossiest materials, Vesk, Dodger, a washer, a roller and the Crane Bot
## on the PC renderer; slow sub-pixel camera pans at three distances; frame-to-frame change; report in manager/spec346).
## The sparkle came from the procedural detail in four surface shaders, not from the textures:
##  - noise far finer than a pixel at range (paint speckle 9-31 cycles a metre, dings 17-21, roughness grain 23,
##    garden wood grain 26-70 and bark 13, rust streaks ~10, the 3.5 cm painted-steel bevel) flipped paint to bare metal, or roughness, or (in the gardens) the bump
##    normal, pixel by pixel as the camera moved;
##  - normal maps lose their bumps in the far mips but kept their gloss (no roughness filtering).
## Fix, in the shader text (patched in place, as wind225 does, so copies made by pop222/sway300 are covered too):
##  - each fine noise term fades to its mean once its period is under ~2-3 pixels (screen footprint from fwidth),
##    so near the camera (where it is wider than a pixel) nothing changes;
##  - normal-mapped steel/kitbash/worn surfaces take the lost bumps back as roughness (Toksvig-style, from the length
##    of the mip-filtered normal; zero at full size).
## Grade, tonemap, glow, Vesk's rim and the colours up close are untouched. Forward+ only unless `--spec346-all`.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spec346")
static var patched := {}      # Shader -> family
static var failed := {}

const HELP := """
// spec346: band-limit fine noise by its screen footprint; mip-lost normal bumps back as roughness
float spec346_bl(float f, float fw) { return 1.0 - smoothstep(0.3, 0.6, fw * f); }
float spec346_tok(float r, vec3 nm, float depth) {
	vec3 v = nm * 2.0 - 1.0;
	float len = clamp(length(v), 0.0, 0.9999);
	float var_ = (1.0 - len * len) / (2.0 * max(3.0 * len - len * len * len, 1e-3));
	var_ = max(var_ - 0.006, 0.0) * depth * depth;
	return clamp(sqrt(r * r + var_), 0.0, 1.0);
}
"""
const FW := "\n\tfloat spec346_fw = length(fwidth(wpos));"

## family: [signature texts], [[old, new], ...]
const FAMILIES := {
	"painted_steel": [["uniform float paint_rough", "pit_nrm", "half_s"], [
		["float n2 = noise(wpos * 9.0);", "float n2 = mix(0.5, noise(wpos * 9.0), spec346_bl(9.0, spec346_fw));"],
		["float n3 = noise(wpos * 31.0);", "float n3 = mix(0.5, noise(wpos * 31.0), spec346_bl(31.0, spec346_fw));"],
		["smoothstep(0.88, 0.95, noise(wpos * vec3(17.0, 4.0, 17.0) + 3.0)) * 0.85 * chip", "smoothstep(0.88, 0.95, noise(wpos * vec3(17.0, 4.0, 17.0) + 3.0)) * 0.85 * chip * spec346_bl(17.0, spec346_fw)"],
		["float m82g = noise(wpos * 23.0) - 0.5;", "float m82g = (noise(wpos * 23.0) - 0.5) * spec346_bl(23.0, spec346_fw);"],
		["NORMAL_MAP_DEPTH = 0.25 + rr * 1.2 + chipm * 0.5;", "NORMAL_MAP_DEPTH = 0.25 + rr * 1.2 + chipm * 0.5;\n\tROUGHNESS = spec346_tok(ROUGHNESS, nm, NORMAL_MAP_DEPTH);"],
		["bend = sign(lpos) * w * w * (1.0 - an);", "bend = sign(lpos) * w * w * (1.0 - an) * spec346_bl(0.5 / max(bevel, 1e-3), length(fwidth(wpos)));"],
		["rr = max(rr, smoothstep(0.18, 0.45, streak) * run * vert * streaks);", "rr = max(rr, smoothstep(0.18, 0.45, streak) * run * vert * streaks * spec346_bl(10.0, spec346_fw));"],
	]],
	"kitbash": [["uniform float panel", "pit_nrm", "CLEARCOAT_ROUGHNESS"], [
		["float n2 = noise(wpos * 9.0);", "float n2 = mix(0.5, noise(wpos * 9.0), spec346_bl(9.0, spec346_fw));"],
		["smoothstep(0.92, 0.97, noise(wpos * vec3(21.0, 2.5, 21.0))) * 0.7", "smoothstep(0.92, 0.97, noise(wpos * vec3(21.0, 2.5, 21.0))) * 0.7 * spec346_bl(21.0, spec346_fw)"],
		["float m82g = noise(wpos * 23.0) - 0.5;", "float m82g = (noise(wpos * 23.0) - 0.5) * spec346_bl(23.0, spec346_fw);"],
		["NORMAL_MAP_DEPTH = nd;", "NORMAL_MAP_DEPTH = nd;\n\tROUGHNESS = spec346_tok(ROUGHNESS, pn, nd);"],
	]],
	"garden_surface": [["SPECULAR = 0.35;", "float fine = noise(wpos * 38.0)"], [
		["float n2 = noise(wpos * 7.0);", "float n2 = mix(0.5, noise(wpos * 7.0), spec346_bl(7.0, spec346_fw));"],
		["noise(vec3(g.x * 26.0, g.y * 1.4, g.z * 26.0)) * 0.6 + noise(vec3(g.x * 70.0, g.y * 3.0, g.z * 70.0)) * 0.4",
			"mix(0.5, noise(vec3(g.x * 26.0, g.y * 1.4, g.z * 26.0)), spec346_bl(26.0, spec346_fw)) * 0.6 + mix(0.5, noise(vec3(g.x * 70.0, g.y * 3.0, g.z * 70.0)), spec346_bl(70.0, spec346_fw)) * 0.4"],
		["float speck = smoothstep(0.7, 0.9, noise(wpos * 23.0));", "float speck = smoothstep(0.7, 0.9, noise(wpos * 23.0)) * spec346_bl(23.0, spec346_fw);"],
		["float fur2 = noise(vec3(wpos.x * 13.0, wpos.y * 1.6, wpos.z * 13.0));", "float fur2 = mix(0.5, noise(vec3(wpos.x * 13.0, wpos.y * 1.6, wpos.z * 13.0)), spec346_bl(13.0, spec346_fw));"],
	]],
	"worn_surface": [["uniform sampler2D rough_tex", "tri(normal_tex"], [
		["NORMAL_MAP = nm;", "NORMAL_MAP = nm;\n\tROUGHNESS = spec346_tok(ROUGHNESS, nm, 1.0);"],
	]],
}

static func wanted() -> bool:
	if not ON: return false
	return RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_cmdline_user_args().has("--spec346-all")

static func _skip() -> Array:     # `--spec346-skip=a,b`: leave those families alone (compare one at a time)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--spec346-skip="): return Array(a.substr(15).split(","))
	return []

## rewrites one shader in place; returns its family or "" (not ours, already done, or its text changed)
static func patch(sh: Shader) -> String:
	if sh == null or patched.has(sh): return ""
	var code := sh.code
	if code.contains("spec346_bl"): return ""
	for fam in FAMILIES:
		if _skip().has(fam): continue
		var ok := true
		for t in FAMILIES[fam][0]: if not code.contains(t): ok = false; break
		if not ok: continue
		var out := code
		for r in FAMILIES[fam][1]:
			if not out.contains(r[0]):
				failed[fam] = int(failed.get(fam, 0)) + 1; return ""
			out = out.replace(r[0], r[1])
		var fi := out.find("void fragment()")
		var br := out.find("{", fi)
		var vi := out.find("void vertex()")
		if fi < 0 or br < 0: failed[fam] = int(failed.get(fam, 0)) + 1; return ""
		out = out.insert(br + 1, FW)
		var at := vi if vi >= 0 and vi < fi else fi
		out = out.insert(at, HELP + "\n")
		sh.code = out
		patched[sh] = fam
		return fam
	return ""

## the shipped shaders, then every shader material in the tree (copies made at build time: pop222, sway300, ...)
static func patch_all(root: Node) -> Dictionary:
	for p in ["res://shaders/painted_steel.gdshader", "res://shaders/kitbash.gdshader", "res://shaders/garden_surface.gdshader", "res://shaders/worn_surface.gdshader"]:
		if ResourceLoader.exists(p): patch(load(p))
	var seen := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var mats := [g.material_override]
		var mesh: Mesh = null
		if g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh:
			for s in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(s))
				if g is MeshInstance3D: mats.append((g as MeshInstance3D).get_surface_override_material(s))
		for m in mats:
			if m is ShaderMaterial and (m as ShaderMaterial).shader and not seen.has((m as ShaderMaterial).shader):
				seen[(m as ShaderMaterial).shader] = true
				patch((m as ShaderMaterial).shader)
	var counts := {}
	for sh in patched: counts[patched[sh]] = int(counts.get(patched[sh], 0)) + 1
	return counts
