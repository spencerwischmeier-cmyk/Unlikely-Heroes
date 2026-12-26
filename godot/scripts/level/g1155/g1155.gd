extends RefCounted
## g1155 (level 1, PC): the three fight effects that looked worst in film strips on Forward+ (manager/g1155). Same moments, places,
## damage and speed. `--no-g1155` leaves out all of it, `--no-g1155-<part>` one part:
##   flame   the fire in FX.smoke_trail (burning bots, a falling Hornet, the Crane Bot's stacks) was one round card per puff, so bright
##           that it drew as a flat orange ball sitting on the bot. Now two small tongues of fx495's fire that rise, cool to red and go.
##   shot    an enemy's shot: the tail began as wide as the bolt with a cut-off end, a skirt round its middle; seen from the side it
##           now swells out of the bolt. The glowing bolt also threw a black bar of shadow on the ground. The dark outline, the core and
##           the look of a shot that comes at the lens are untouched.
##   blast   when a blast did not start in a physics step (about 1 in 10), its torn plates were partly born where that pooled emitter was last used (fx482 cured the smoke and sparks of
##           this, not the plates): a clump of plates beside the fire, or at the blast before. All are born in the blast now. The first
##           flash was a flat pale disc with an edge; it falls off softly now (g1061's glow), at the same size.
const G1061 := preload("res://scripts/level/g1061/g1061.gd")
static var _off := {}

static func on(part: String) -> bool:
	if not _off.has(part):
		var a := OS.get_cmdline_user_args()
		_off[part] = preload("res://scripts/device.gd").tier() != "pc" or a.has("--no-g1155") or a.has("--no-g1155-" + part)
	return not _off[part]

## fx.gd smoke_trail (only with fx495, whose fire this is)
static func flame(pos: Vector3, scale: float) -> void:
	var X495 := preload("res://scripts/level/fx495/fx495.gd")
	X495._burst(X495.FIRE, pos, FX._fire_mesh, FX._bill(Color(1.0, 0.44, 0.12), 1.2 if Game.calm() else 2.0, false, true), 2, 0.3, Vector2(0.5, 1.4), 2.5, Vector2(0.3, 0.55) * scale, 35.0)

## fx59 _dress
static func shot(bolt: MeshInstance3D, tail: Material) -> void:
	if not on("shot"): return
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tail is ShaderMaterial: tail.set_shader_parameter("swell", 1.0)

## fx495 explosion: the first flash. The copy goes in FX's looks, so vfx255 gives it the same soft edges at the floor.
static func flash(m: StandardMaterial3D) -> StandardMaterial3D:
	if not on("blast") or not G1061.ON: return m
	var h := G1061.halo(m)
	FX._bills["g1155|%d" % m.get_instance_id()] = h
	return h
