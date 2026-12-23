extends RefCounted
## g1060 (`--no-g1060` = as before; PC only): glows that burnt out to flat cream. Everything molten in the crane yard and behind the arena glowed seven
## times past white, so it lost its orange and all shape. Lying metal (trough, mould, ladle) now has a surface of its own
## (molten.gdshader); the thin and far pieces (chimney mouths, the big gear's inner rim, the seam in the arena floor) keep a plain glow at a
## strength that stays orange. Places, sizes, lamps, sparks and smoke as before; the pouring stream is dimmed too (yellow, not white).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1060") and Device.tier() == "pc" and not Device.lite()
const GLOW := 1.8            # was 7.0
const HOT := 3.0             # the pouring stream, was 9.0
static var _metal := {}

static func glow(was: float) -> float: return GLOW if ON else was
static func stream(was: float) -> float: return HOT if ON else was

## `mi` holds lying molten metal; `flow`: how fast it drifts, m/s along its own x and z
static func pool(mi: MeshInstance3D, flow := Vector2(0.03, 0.015)) -> void:
	if not ON: return
	if not _metal.has(flow):
		var m := ShaderMaterial.new(); m.shader = load("res://scripts/level/g1060/molten.gdshader"); m.resource_name = "g1060_metal"
		m.set_shader_parameter("flow", -flow); _metal[flow] = m
	mi.material_override = _metal[flow]
