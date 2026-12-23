extends RefCounted
## g783 (`--no-g783` = off, PC only): the Crane Bot arena's floor up close. Same places and sizes, nothing with a collider, no new props.
##   - the four oil stains were solid black 16-sided discs: now soaked-in oil (the floor's own oil stain picture)
##   - the plates under the floor grates burnt out to flat white: now slag, dark crust with glowing seams, lying deeper than the bars
##   - the paint brackets round the cover were two see-through boxes, doubled where they crossed: now one worn L each
##   - the cover bales stood on a clean floor and seemed to hover: now dark grime gathers at their feet
##   - the long floor cracks have the soft shadow and ragged edge of g745's impact star, twice as fine
## Pictures: textures/g783, made by g783_gen.gd.
const Device := preload("res://scripts/device.gd")
const Kit := preload("res://scripts/level/yard/look52_kit.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g783")
static var _slag: ShaderMaterial

static func on() -> bool:
	return ON and not Device.lite()

static func tex(key: String) -> Texture2D:
	return load("res://textures/g783/%s.png" % key) if on() else null

## the plate under a grate
static func slag() -> ShaderMaterial:
	if _slag == null: _slag = ShaderMaterial.new(); _slag.shader = load("res://scripts/level/g783/slag.gdshader"); _slag.resource_name = "g783_slag"
	return _slag

## `st`: a flat disc of radius `r` (its own scale makes it an ellipse). The stain fills about 3/4 of its picture
static func oil(st: MeshInstance3D, r: float) -> void:
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE * r * 2.6
	var m := Kit.decal_mat("oil", load("res://textures/ground/decals/oil1.png"), Color(1, 1, 1, 0.92))      # g815: matt; at 0.4 it glared white facing the sun
	m.render_priority = 0      # under the paint and the cracks
	st.mesh = pm; st.material_override = m; st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## grime at the feet of a cover block (2.5 m square) and the four paint brackets round it; `p` = the block's middle on the floor
static func cover(D, p: Vector3) -> void:
	D.add("foot", Kit.uquad(), Kit.decal_mat("foot", tex("foot"), Color.WHITE), Kit.floor_tf(p + Vector3(0, 0.026, 0), 3.7, 3.7))
	var m := Kit.decal_mat("bracket", tex("bracket"), Color(0.95, 0.78, 0.25, 0.7), false, 0.9)
	for i in 4:
		var s: Vector2 = [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)][i]      # the picture's corner is at -x, -z
		D.add("bracket", Kit.uquad(), m, Kit.floor_tf(p + Vector3(s.x * 1.7125, 0.034, s.y * 1.7125), 0.925, 0.925, i * PI / 2))
