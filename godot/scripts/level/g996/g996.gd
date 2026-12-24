extends RefCounted
## g996 (2026-12-23, PC only, `--no-g996` = off): what Vesk sees from above, on the glide lines, rails and swings. Paint and dressing
## without colliders:
##  - steel(): the Crane Yard's girders looked like bark. Their shader eats the paint 0.16 m in from each edge, more than half of a
##    thin bar, and the pitting was deepest where the paint is gone. The band now follows the bar's own width, the pitting is flatter.
##  - seams(): the depot's and the bank's flat, bare roofs get standing seams
##  - vines(): the six flat green discs on Bolt & Blossom's pergola are leaf clumps
##  - FLAG_X: the pennants on the market's masts are tied to their mast (they flew 0.3 m beside it)
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Leaf := preload("res://scripts/level/leaf502/leaf502.gd")
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g996")
static var FLAG_X: float = 0.1 if ON else 0.45

static var ROOF_RELIEF: float = 0.3 if ON else 1.0         # the depot roof's paint looked like leather

const STEEL := [
	["float edge_w = 1.0 - smoothstep(0.0, 0.16, edge_d + (n2 - 0.5) * 0.12);",
		"float g996_t = min(min(half_s.x + abs(lnrm.x) * 100.0, half_s.y + abs(lnrm.y) * 100.0), half_s.z + abs(lnrm.z) * 100.0);\n\tfloat g996_k = half_s.x > 0.0 ? clamp(g996_t * 2.2, 0.12, 1.0) : 1.0;      // g996: 1 from a face 0.9 m wide\n\tfloat edge_w = 1.0 - smoothstep(0.0, 0.16 * g996_k, edge_d + (n2 - 0.5) * 0.12 * g996_k);"],
	["NORMAL_MAP_DEPTH = 0.25 + rr * 1.2 + chipm * 0.5;", "NORMAL_MAP_DEPTH = 0.25 + (rr * 1.2 + chipm * 0.5) * mix(0.25, 1.0, g996_k);"],
]

## before the yard is built, so that every copy made of the shader has it
static func steel() -> void:
	if not ON: return
	var sh := load("res://shaders/painted_steel.gdshader") as Shader
	if sh == null or sh.code.contains("g996_k") or sh.code.contains("float fit = 1.0;"): return      # (g1104: g812 and g967 brought the same band to the shader itself)
	var c := sh.code
	for r in STEEL:
		if not c.contains(r[0]): push_warning("[g996] painted_steel changed, left as it is"); return
		c = c.replace(r[0], r[1])
	sh.code = c

## standing seams on a flat roof: ribs along z every `gap` m from x0 to x1, one mesh
static func seams(L: Node3D, x0: float, x1: float, spans: Array, y: float, gap: float, mat: Material) -> void:
	if not ON: return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := roundi((x1 - x0) / gap)
	for i in range(1, n):
		var x := lerpf(x0, x1, float(i) / n)
		for s: Vector2 in spans:
			# a rib 7 cm high, narrower at its top
			var a := [Vector3(x - 0.055, y, 0), Vector3(x - 0.03, y + 0.07, 0), Vector3(x + 0.03, y + 0.07, 0), Vector3(x + 0.055, y, 0)]
			for k in 3:
				var p: Vector3 = a[k]; var q: Vector3 = a[k + 1]
				var nn := Vector3(0, 0, 1).cross(q - p).normalized()
				if nn.y < 0.0: nn = -nn
				_quad(st, p + Vector3(0, 0, s.x), q + Vector3(0, 0, s.x), q + Vector3(0, 0, s.y), p + Vector3(0, 0, s.y), nn)
			for e in [s.x, s.y]:
				var z := Vector3(0, 0, e)
				_quad(st, a[0] + z, a[1] + z, a[2] + z, a[3] + z, Vector3(0, 0, -1.0 if e == s.x else 1.0))
	var mi: MeshInstance3D = L.mesh_at(st.commit(), mat, Vector3.ZERO)
	mi.name = "G996Seams"; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0; mi.visibility_range_end_margin = 10.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var f := [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(n) > 0.0: f = [a, c, b, a, d, c]      # (front faces are clockwise)
	for v: Vector3 in f: st.set_normal(n); st.add_vertex(v)

## leaves over the pergola's flat discs (part of the house's own model, they stay inside)
static func vines() -> void:
	if not ON or not Leaf.on(): return
	var i := 0
	for x in [-62.6, -60.7, -58.8]:
		for z in [20.98, 23.2]:
			var m := Leaf.shaded(TK.mat("leaf" if i % 2 == 0 else "leaf_dark"))
			TK.add(Leaf.dome(i), m, TK.tf(Vector3(x, 11.42, z), Vector3(1.25, 0.85, 1.15), Vector3(0, i * 1.3, 0)))
			for k in 3:
				var a := i * 0.9 + k * TAU / 3
				TK.add(Leaf.dome(i + k + 1), m, TK.tf(Vector3(x + cos(a) * 0.45, 11.34 - 0.05 * k, z + sin(a) * 0.42), Vector3.ONE * (0.62 + 0.08 * k), Vector3(0, a, 0)))
			i += 1
