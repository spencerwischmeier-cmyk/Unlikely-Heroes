extends RefCounted
## boss543 (`--no-boss543` leaves it out; PC only): the Crane Bot's lit parts looked stuck on. The visor bars and the rivet
## port were bare glowing boxes on the cab, the roof lamps two plain balls, and the magnet's light a hoop hanging under it.
## The bars and the port sit in thin frames (the port behind louvres), the lamps are ribbed lenses in guards, and the hoop
## is smooth. Same places, sizes, colours, brightness and warnings; nothing here changes a hit.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-boss543") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const L531 := preload("res://scripts/level/lamp531/lamp531.gd")
static var _kept := {}

## A thin frame round a glowing box `size` (facing +Z), with `slats` upright louvres in front of it.
static func frame(glow: MeshInstance3D, slats := 0) -> void:
	if not ON: return
	var size: Vector3 = (glow.mesh as BoxMesh).size
	if not _kept.has(size):
		var st := J535._tool(); var w := 0.032; var z := 0.012; var deep := size.z + 0.045
		for s in [-1.0, 1.0]:
			J535._box(st, Vector3(size.x + w * 2.0, w, deep), Vector3(0, s * (size.y + w) * 0.5, z), 0.009)
			J535._box(st, Vector3(w, size.y, deep), Vector3(s * (size.x + w) * 0.5, 0, z), 0.009)
			for t in [-1.0, 1.0]: _bolt(st, Vector3(s * (size.x * 0.5 + w * 0.5), t * (size.y + w) * 0.5, z + deep * 0.5))
		for i in slats: J535._box(st, Vector3(0.022, size.y, 0.05), Vector3((float(i + 1) / (slats + 1) - 0.5) * size.x, 0, size.z * 0.5 + 0.012), 0.006)
		_kept[size] = st.commit()
	J535._mesh(glow, _kept[size], L531.steel()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func lamp(ball: MeshInstance3D) -> void:
	if ON: L531.signal_light(ball, 0.1)

## The magnet's glowing hoop: round in section and outline.
static func hoop(ring: MeshInstance3D) -> void:
	if not ON: return
	var t := ring.mesh as TorusMesh; t.rings = 72; t.ring_segments = 16

static func _bolt(st: SurfaceTool, at: Vector3) -> void:
	st.append_from(preload("res://scripts/level/kit511/kit511.gd").tube(0.011, 0.012, 0.012), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), at))
