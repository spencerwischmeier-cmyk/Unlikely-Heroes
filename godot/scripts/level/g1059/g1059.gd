extends RefCounted
## g1059 (level 1, PC): two things in the far sky that didn't read as what they are.
##  - The evacuation shuttle (panic/evac.gd) left a puff from each engine every 0.05 s. It leaves at up to 140 m/s, so the
##    puffs stood 7 m apart and its trail hung over the docks as two rows of beads. trail517 mended the same fault on the other
##    ships; the shuttle now uses it too, with puffs that grow with the speed, so the trail stays closed and the pool isn't flooded.
##  - atmos500's far ships (500 to 1,400 m off) were drowned in the haze and turned into flat grey lumps. They keep their own
##    paint now and the sky shows through a little instead, so far off they pale toward the sky behind them, with their shape intact.
## `--no-g1059` = both as before.
const Device := preload("res://scripts/device.gd")
const T517 := preload("res://scripts/level/trail517/trail517.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1059")
const SOLID := 0.62           # how much of a far ship covers the sky behind it

## one frame of the leaving shuttle's trail, an engine at a time
static func trail(tr: Node, engine: Node3D, dt: float) -> void:
	var s: Dictionary = engine.get_meta("g1059", {})
	if s.is_empty(): engine.set_meta("g1059", s)
	var p := engine.global_position
	var v: float = p.distance_to(s.get("at", p)) / maxf(dt, 0.001)
	s.at = p
	T517.lay(tr, s, p, Vector3(0, -1.0, 0), Color(1, 1, 1, 0.42), lerpf(3.0, 5.0, smoothstep(8.0, 90.0, v)), 4.2, 0.05)

## the far ships' paint without the haze
static func far_paint(mesh: Mesh) -> Material:
	var m := mesh.surface_get_material(0) as BaseMaterial3D
	if m == null: return null
	m = m.duplicate()
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	m.albedo_color.a = SOLID
	return m
