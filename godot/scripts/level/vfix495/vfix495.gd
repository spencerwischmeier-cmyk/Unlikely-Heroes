extends Node
## vfix495: fixes for the top three findings of the level 1 stills check (visual495). `--no-vfix495` turns all of it off,
## `--no-vfix495-order`, `--no-vfix495-gates` and `--no-vfix495-rails` one part each.
##
##  order   (level/areas.gd) light75, vfx76, below84 and air150 read L.islands while they build. They ran before
##          Spread.apply() moved the areas, so what they made stood where the islands used to be (rocks, roots and pipes
##          hanging in empty sky). They now build right after it.
##  gates   (react/react73.gd) awnings and chimes that found a story gate's force field as their wall are taken away:
##          the field sinks when the gate opens and left them in the air. Every other piece stays where it was.
##  rails   (this node, PC tier with pop222) the grind rails are CSG, which pop222 and pop493 leave alone, and vanished
##          whole at their draw distance. They dither out per pixel past that distance instead.
const GROUPS := ["order", "gates", "rails"]
static var _off := {}

static func on(part: String) -> bool:
	if _off.is_empty():
		var a := OS.get_cmdline_user_args()
		for g in GROUPS: _off[g] = a.has("--no-vfix495") or a.has("--no-vfix495-" + g)
	return not _off[part]

## does this collider belong to a story gate (the field or its posts, which sink with it)?
static func on_gate(L: Node, col: Object) -> bool:
	if not on("gates") or L == null or not ("gates" in L) or not (col is Node): return false
	for g in (L.gates as Dictionary).values():
		if is_instance_valid(g) and ((g as Node) == col or (g as Node).is_ancestor_of(col)): return true
	return false

# ---------------------------------------------------------------- rails
var L: Node
var n_rails := 0
var _t := 0.0

func _ready() -> void:
	L = get_parent()

func _process(dt: float) -> void:
	_t += dt
	if _t < 5.0: return
	var pc: Node = L.get_node_or_null("Pc126")
	if pc and pc.is_processing() and _t < 200.0: return   # pc126 widens the draw distances first
	set_process(false)
	for r in L.rails:
		if not is_instance_valid(r.path): continue
		for c in (r.path as Node).get_children(): if c is CSGPolygon3D: _rail(c)
	if OS.get_cmdline_user_args().has("--pop222-log"): print("[vfix495] dither fade on %d rail tubes" % n_rails)

## Each tube has its own material (level_skyharbor.gd rail()), so the fade goes on that one and a locked rail's red
## glow still follows it. The fade starts at the old draw distance; the cut moves out until the whole rail has faded
## (it is measured from the rail's middle, and the longest rails have an end far nearer than that).
func _rail(c: CSGPolygon3D) -> void:
	var end := c.visibility_range_end
	var m := c.material as StandardMaterial3D
	if end < 60.0 or m == null or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: return
	var ms := c.get_meshes()
	if ms.size() < 2 or ms[1] == null: return
	var r := c.get_aabb().size.length() * 0.5
	var far := end + clampf(r, 16.0, 40.0)
	c.visibility_range_end = far + r + 1.0
	if c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:   # a distance fade also hides it from the sun's view: see pop222 _shadow_twin()
		var t := MeshInstance3D.new(); t.name = "V495Shadow"
		t.mesh = ms[1]; t.transform = ms[0]
		t.material_override = m.duplicate()
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		t.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		t.layers = c.layers                              # set before it enters the tree (pc-crash rule)
		t.visibility_range_end = end; t.visibility_range_end_margin = c.visibility_range_end_margin
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.get_parent().add_child(t)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = far                   # min > max: fades out with distance, gone at `min`
	m.distance_fade_max_distance = end
	c.set_meta(&"pop222", true)                          # the pop222 probe counts it as faded
	n_rails += 1
