extends RefCounted
## s664: the slewing cranes' drums are solid. The four jib cranes at the docks (docks/depot.gd) stand on a 3.2 m plinth with a
## round drum 6.5 m across and about 4 m tall on top, and only the plinth had a collider: Vesk jumped through the drum's wall,
## stood inside it with the lens shut in, and walking on through the far wall dropped him off the plinth (Pier C: 99 m).
## bounds395's sight-against-collision walk lists 13 false floors there. One convex body per drum, in the drum's own outline
## (g655's profile); it is round, so it stands still under the turning crane. Nothing drawn. `--no-s664` turns it off.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s664")

## [radius, height] of the drum on a 12 m crane, from the plinth's top up
const RINGS := [[3.25, 0.0], [3.25, 2.85], [2.62, 3.55], [1.82, 3.87], [1.5, 4.5]]
const SIDES := 24

## tower = the plinth's box (the areas are moved after the build: the body has to move with it), h = the plinth's height,
## height = the crane's
static func drum(tower: Node3D, h: float, height: float) -> void:
	if not ON: return
	var k := height / 12.0
	var pts := PackedVector3Array()
	for r in RINGS:
		for i in SIDES: pts.append(Vector3(sin(TAU * i / SIDES) * r[0], r[1], cos(TAU * i / SIDES) * r[0]) * k)
	var sh := ConvexPolygonShape3D.new(); sh.points = pts
	var cs := CollisionShape3D.new(); cs.shape = sh; cs.position.y = h / 2
	var body := StaticBody3D.new(); body.name = "S664Drum"; body.collision_mask = 0; body.add_child(cs)
	tower.add_child(body)
