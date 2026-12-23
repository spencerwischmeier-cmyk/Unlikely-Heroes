extends RefCounted
## spark516 (`--no-spark516` leaves it out; PC only): the pop where a shot lands on a bot was a plain white disc, and an
## enemy's shot in flight was a six-sided brick with a hard-edged five-sided cone behind it. The pop is now a spark burst
## (four shapes, art/spark516_textures.py) and the shot a round bolt with a soft tail (shaders/spark516_tail.gdshader).
## Same sizes, colours, places and life; the shot's dark outline, length and speed stay, so it reads as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spark516") and preload("res://scripts/device.gd").tier() == "pc"
static var _tail: ShaderMaterial
static var _bursts: Array[Texture2D] = []
static var _next := 0

## fx59's capsule and cone, rounded.
static func smooth(cap: CapsuleMesh, cone: CylinderMesh) -> void:
	if not ON: return
	cap.radial_segments = 16; cap.rings = 5
	cone.radial_segments = 20; cone.rings = 1

static func tail(old: Material) -> Material:
	if not ON: return old
	if _tail == null:
		_tail = ShaderMaterial.new(); _tail.shader = load("res://shaders/spark516_tail.gdshader")
		if preload("res://scripts/level/g997/g997.gd").ON: _tail.set_shader_parameter("calm", 1.0)     # g997
	_tail.set_shader_parameter("still", 1.0 if preload("res://scripts/level/a11y495/a11y495.gd").still678() else 0.0)     # i678
	return _tail

## The next burst shape, or fx59's soft dot when off.
static func burst(old: Texture2D) -> Texture2D:
	if not ON: return old
	if _bursts.is_empty(): for i in 4: _bursts.append(load("res://textures/fx/spark516_%d.png" % i))
	_next = (_next + 1) % 4
	return _bursts[_next]
