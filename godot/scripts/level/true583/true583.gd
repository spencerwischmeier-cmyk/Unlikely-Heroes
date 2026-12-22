extends RefCounted
## true583 (`--no-true583` = off; Spencer OK'd it 2026-12-22): the older colours that came out too pale on PC.
## Vertex, instance and particle colours are read as linear light on Forward+, so a colour written as usual looks washed out there.
## Told otherwise, it looks as written. The Compatibility renderer (website, phones) shows them as written already: no change there.
##   cloth()  shader text: the Signal Mast's and the Market Terrace's flags and pennants
##   std()    a StandardMaterial3D: the ferry and the other life_props pieces, the yard stacks' dark smoke, drifting ash
##   smoke_particle.gdshader has its own switch (`true583`), set by chaos.gd on the dark smoke
static var ON: bool = not OS.get_cmdline_user_args().has("--no-true583")

## The same fault in look64's solid dressing (plaza and docks: shutters, planters, drums, bollards, rope, life rings). `--no-true601` = off.
static var DRESS: bool = not OS.get_cmdline_user_args().has("--no-true601")
## And in look68's solid dressing (the junkyard: drums, crushed cars, striped masts, boxes, bolts and scrap). `--no-true602` = off.
static var YARD: bool = not OS.get_cmdline_user_args().has("--no-true602")

const LINE := "ALBEDO = COLOR.rgb;"
const REAL := """vec3 true583 = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) true583 = mix(pow((true583 + vec3(0.055)) / 1.055, vec3(2.4)), true583 / 12.92, lessThan(true583, vec3(0.04045)));
	ALBEDO = true583;"""

static func cloth(code: String) -> String:
	if not ON or not code.contains(LINE): return code
	return code.replace(LINE, REAL).replace("BACKLIGHT = COLOR.rgb", "BACKLIGHT = true583")

static func std(m: StandardMaterial3D) -> void:
	if ON: m.vertex_color_is_srgb = true

static func dress(m: StandardMaterial3D) -> void:
	if DRESS: m.vertex_color_is_srgb = true

static func yard(m: StandardMaterial3D) -> void:
	if YARD: m.vertex_color_is_srgb = true
