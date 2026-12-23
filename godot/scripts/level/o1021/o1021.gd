extends RefCounted
## o1021 (2026-12-23, PC only, `--no-o1021` = off): a look is the same with and without an index list. The renderer picks its program
## by which vertex data there are and how they are packed; an index list is not among them (counted on Forward+: no new pipeline,
## manager/o1021/lay). warm500 drew both behind the title, and its log listed every mesh that o834b gave far versions, seconds into
## play, as something new.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1021")
const WAIT_MS := 8000      # o631_rods waits for g630's search on the worker threads: 900 frames of a title without a frame limit are over in no time on a slow PC
const RODS := "34359767111/3"      # g630's layout: position, normal, tangent, index and its own channel
static var _c := {}

## Looks g630 draws in play that its pieces do not show yet behind the title: Depot 7's and the garden plots' paint gets its worn
## layer later, and the floors' own shader. Made by g630 itself, so play finds these very shader objects.
static func rods(w, g630: Node) -> void:
	var i496 = g630._crisp if is_instance_valid(g630._crisp) else null
	if i496 != null:
		for d: String in ["TRI", "TRI FADE", "TRI DET", "TRI FADE DET"]: _rod(w, g630._with_rods(i496._shader(d).code))
	_rod(w, g630._with_rods((load("res://shaders/ground.gdshader") as Shader).code))

static func _rod(w, sh: Shader) -> void:
	if sh == null: return
	var c := ShaderMaterial.new(); c.shader = sh
	w._want(c, null, RODS)

## warm500's layout names ("<format>/<primitive>", "prim", "kit") with the index list left out
static func same(lay: String) -> String:
	if not ON or not lay.contains("/"): return lay
	if _c.has(lay): return _c[lay]
	var f := int(lay.get_slice("/", 0)) & ~int(Mesh.ARRAY_FORMAT_INDEX)
	var W := load("res://scripts/level/warm500/warm500.gd")
	var out := "%d/%s" % [f, lay.get_slice("/", 1)]
	if out.ends_with("/%d" % Mesh.PRIMITIVE_TRIANGLES):
		if (f & 0xFFFFFFFF) == (W.PRIM_FMT & ~Mesh.ARRAY_FORMAT_INDEX): out = W.PRIM
		elif (f & 0xFFFFFFFF) == ((W.PRIM_FMT & ~Mesh.ARRAY_FORMAT_INDEX) | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | W.KIT_FMT): out = W.KIT
	_c[lay] = out
	return out
