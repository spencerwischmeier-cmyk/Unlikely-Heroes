extends Node
## keel544 (level 1, PC): the rock cones under the islands, pads, ledges and far districts, and the spikes along the
## islands' rims, share one shader (sky171_rock) that only printed a soft pattern on a smooth cone. Same meshes, places,
## sizes and colours: the rock now has uneven layers, faint joints and grain in shape as well, worked out as on the
## floating islets (islet543), and each detail fades out as it nears a pixel. Nothing per frame, nothing added.
## The shader is swapped once vis190 and under500 are done, because vis190 finds these rocks by their shader's file.
## `--no-keel544` leaves them as they were, `--keel544-log` says what was done.

const Flake := preload("res://scripts/level/flake265/flake265.gd")
const Islet := preload("res://scripts/level/islet543/islet543.gd")
const O629 := preload("res://scripts/level/o629/o629.gd")
const Once := preload("res://scripts/level/o618/once618.gd")
static var F821: bool = not OS.get_cmdline_user_args().has("--no-f821")
const FROM := ["void vertex() {\n	lp = VERTEX;",
	"	float strata = 0.5 + 0.5 * sin(wp.y * 2.3 + n * 4.0);",
	"	ALBEDO = c;"]
const TO := ["varying vec3 k544_n;\nvoid vertex() {\n	k544_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);\n	lp = VERTEX;",
	"""	vec3 k_w = normalize(k544_n);
	vec3 k_t = normalize(abs(k_w.y) < 0.95 ? cross(k_w, vec3(0.0, 1.0, 0.0)) : vec3(1.0, 0.0, 0.0));
	vec3 k_b = cross(k_w, k_t);
	float k_px = length(fwidth(wp)); float k_e = max(0.07, k_px * 0.75);
	float k_tone; float k_crack; float k_0; float k_1;
	float k_h = rock(wp, k_px, k_tone, k_crack);
	vec3 k_g = (k_t * (rock(wp + k_t * k_e, k_px, k_0, k_1) - k_h) + k_b * (rock(wp + k_b * k_e, k_px, k_0, k_1) - k_h)) / k_e;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(k_w - clamp(k_g, vec3(-1.1), vec3(1.1)) * 0.6), 0.0)).xyz);
	float strata = mix(0.5, k_tone, 0.8);""",
	"	c *= (1.0 - 0.12 * k_crack) * (0.8 + 0.5 * clamp(k_h, 0.0, 0.7));\n	ALBEDO = c;"]
static var O923 := not OS.get_cmdline_user_args().has("--no-o923")
static var _log := OS.get_cmdline_user_args().has("--keel544-log")

func _ready() -> void:
	_go()

func _go() -> void:
	if not await Flake.wait(self, 2.5): return
	# o923 (`--no-o923`): zzz_sky171.gd puts it right beside this node, so nothing else has to be asked (24,000 nodes in one tick, just after the title)
	var one: Node = get_parent().get_node_or_null("Sky171") if O923 else null
	var src: Array = [one] if one else get_parent().find_children("*", "Node", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("/sky171.gd"))
	var m: ShaderMaterial = src[0].get("_mat") if src.size() else null
	if m == null or m.shader == null:
		if _log: print("[keel544] no rock cones here")
		return
	var sh := shader(m.shader)
	if sh: m.shader = sh
	if _log or sh == null: print("[keel544] ", "rock cones dressed" if sh else "the rock shader has changed, cones left as they were")

static func shader(base: Shader) -> Shader:
	var code := base.code
	for t: String in FROM: if not code.contains(t): return null
	var src := O629.rock(Islet.CODE)
	var i := src.find("float h3("); var j := src.find("void vertex()")
	if i < 0 or j < i: return null
	for k in FROM.size(): code = code.replace(FROM[k], TO[k])
	# (these cones are smoother than the islets' faces: the joints would look drawn on, so they are fainter, and the ledges stronger)
	var rock := src.substr(i, j - i).replace("ledge * 0.3 *", "ledge * 0.55 *").replace("- 0.25 * (1.0", "- 0.08 * (1.0").replace("- crack * 0.2 + grain * 0.12", "- crack * 0.05 + grain * 0.2")
	code = code.replace("float hash(vec3 p)", rock + "float hash(vec3 p)")
	if F821: return Once.of(code)      # f821: the very shader o727 has drawn during loading
	var sh := Shader.new(); sh.code = code
	return sh
