extends RefCounted
## i947 (level 1, PC tier; `--no-i947` = off): shots at the plaza's houses answer like the part they hit. plaza.gd joins its houses itself,
## one mesh a material and up to 44 m wide, so a shot took one box round the whole square for every steel, stone or cloth part in it. Now the boxes
## of the parts are written down on the joined mesh before they go, as i831 has the static batcher do; its index picks them up from there.
## Existing sounds, sparks and marks only. Report: /mnt/project-files/manager/i947/report.md
const I831 := preload("res://scripts/level/i831/i831.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i947")

static func on() -> bool: return ON and I831.usable()

## one more part of a mesh being joined: `m` at `place`
static func add(cubes: Array[Transform3D], m: Mesh, place: Transform3D) -> void:
	if on(): cubes.append(I831.part(m, place))

static func note(joined: MeshInstance3D, cubes: Array[Transform3D]) -> void:
	if not cubes.is_empty(): joined.set_meta(I831.PARTS, cubes)

## the static batcher: a piece that was joined already brings its own parts
static func parts(n: Node, m: Mesh, place: Transform3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if on() and n.has_meta(I831.PARTS): for c: Transform3D in n.get_meta(I831.PARTS): out.append(place * c)
	else: out.append(I831.part(m, place))
	return out
