extends RefCounted
## g902: the Market Terrace's three updraft fans (PC only; `--no-g902` = as before). The glowing disc in each fan was four times
## brighter than white can show and stood higher than the middle of the blades, so the fan was a flat white plate with a few
## slivers of blade. Now the housing is open, the disc lies at the bottom of it with a glow of its own that keeps its colour, and
## the blades turn free above it. The two fans over the glide gap also had moss growing up through them: it grows round them now.
## The Wash Nook's tub had its water 2 cm under its own lid, so it looked like a drum: the water lies on top now.
## Looks only: same place, size, collider, lift, light, wind and sound.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g902") and Device.tier() == "pc" and not Device.lite()
const GLOW := 1.0            # the disc's brightness (was 4.0)
const COL := Color(0.16, 0.85, 1.0)
static var _mat: StandardMaterial3D
static var _dark: StandardMaterial3D
static var _tub: StandardMaterial3D
static var _meshes := {}

## an open pipe, 1 m wide and high; `inner` shows its inside
static func _pipe(inner: bool) -> CylinderMesh:
	if not _meshes.has(inner):
		var c := CylinderMesh.new(); c.top_radius = 0.5; c.bottom_radius = 0.5; c.height = 1.0
		c.radial_segments = 32; c.rings = 1; c.cap_top = false; c.cap_bottom = false; c.flip_faces = inner
		_meshes[inner] = c
	return _meshes[inner]

static func _disc(TK) -> StandardMaterial3D:
	if _mat == null: _mat = TK.M.glow(COL, GLOW); _mat.resource_name = "g902_disc"
	return _mat

## the blades: the same teal paint, dark enough to stand out against the disc
static func blade(TK) -> Material:
	if not ON: return TK.mat("teal")
	if _dark == null: _dark = TK.M.paint(Color(0.07, 0.2, 0.2))
	return _dark

## the wash tub's water
static func water(TK) -> Material:
	if _tub == null: _tub = TK.M.std(Color(0.2, 0.5, 0.56), 0.0, 0.08)
	return _tub

## Housing, disc and guard bars of a fan at `pos`; returns [rotor height, blade tilt]. `deep`: nothing stands inside the housing
## (the gap's fans sit on a rock that comes up to 0.34).
static func body(TK, pos: Vector3, r: float, deep: bool) -> Array:
	var w := r * 2.0 + 0.4
	var disc := 0.2 if deep else 0.355; var bars := 0.48 if deep else 0.59
	TK.add(_pipe(false), TK.mat("iron"), TK.tf(pos + Vector3(0, 0.2, 0), Vector3(w, 0.4, w)))
	TK.add(_pipe(true), TK.mat("iron"), TK.tf(pos + Vector3(0, 0.2, 0), Vector3(w - 0.04, 0.4, w - 0.04)), false)
	TK.add(TK.cyl_mesh(20), _disc(TK), TK.tf(pos + Vector3(0, disc - 0.02, 0), Vector3(w - 0.03, 0.04, w - 0.03)), false)
	for i in 4:
		TK.add(TK.box_mesh(), TK.mat("iron"), TK.tf(pos + Vector3(0, bars, 0), Vector3(r * 2, 0.06, 0.08), Vector3(0, i * PI / 4, 0)), false)
	return [0.35, 0.45] if deep else [0.46, 0.3]

## moss round a fan: a clump that stood inside radius `r` becomes a tuft (size at most TUFT) against the housing. Returns [place, size]
const TUFT := 0.75
static func beside(p: Vector3, c: Vector3, r: float, s: float) -> Array:
	var d := Vector3(p.x - c.x, 0, p.z - c.z)
	if d.length() - s * 0.5 >= r: return [p, s]
	return [c + (d.normalized() if d.length() > 0.01 else Vector3.RIGHT) * (r + 0.1), minf(s, TUFT)]
