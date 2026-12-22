extends Node
## life495 spots (child "Spots" of Life495; `--no-life495-spots` = off): use371 spots by a prop the walk grid cannot see.
## The crowd's grid (panic/crowd.gd _scan) tests one downward ray at each 1 m cell's middle, so a rail or partition
## thinner than a cell that stands between two cell middles leaves the cells on both sides walkable and the step between
## them open. A use371 spot by such a prop is then often reached from the prop's far side: the path runs straight through
## it and, as the last 0.45 m of a path is not walked, the user stops inside it and stays there for the whole use.
## clip231 found one as its biggest "collider:Level" cluster at (-2, 0, -30) (pz_busker / tp_koi tours): the freight
## rail route_freight_rt_rail_freight, a 0.25 x 1.1 x 10.5 m box along x = -2, with its spot at (-1.46, 0, -29.63).
## With life495 on, more people pass there (meetings and greetings move walkers about), so that one spot filled more.
## Here: once use371 has built its spots, each rail / stall / fountain spot is checked: a ray from the spot toward its
## prop finds the prop's face; if every cell from the spot through the prop to 1.5 m past it is walkable, the grid walks
## through that prop there and the spot is retired (nobody is sent to it again). Benches (sitlean373) and drinks
## machines (whose cells use371 closes) are left alone. A one-off check of a few hundred rays.

const U371 := preload("res://scripts/level/use371/use371.gd")
const KINDS := ["rail", "stall", "fountain"]

var crowd: Node = null
var n_seen := 0
var retired := 0
var names: Array = []          # (for the log / test) the props whose spots were retired
var _t := 0.0

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 1.0
	var u = U371.inst
	if u == null or not u.ready_: return
	if crowd == null: crowd = U371.find_crowd(get_tree())
	if crowd == null or not crowd.ready_: return
	var sp: Array = u.spots
	if sp.size() <= n_seen: return
	var space := (crowd as Node3D).get_world_3d().direct_space_state
	var n0 := retired
	for k in range(n_seen, sp.size()):
		var s: Dictionary = sp[k]
		if not String(s.kind) in KINDS: continue
		if _through(space, s):
			s.rest_until = INF; retired += 1
			names.append("%s at %s" % [String(s.prop.get("name", "?")), (s.pos as Vector3).snapped(Vector3.ONE * 0.01)])
	n_seen = sp.size()
	if retired > n0 or OS.get_cmdline_user_args().has("--life495-debug"):
		print("[life495-spots] %d of %d use371 spots retired (the walk grid runs through their prop): %s" % [retired, n_seen, str(names)])

## the walk grid crosses the prop in front of this spot
func _through(space: PhysicsDirectSpaceState3D, s: Dictionary) -> bool:
	var ly: Dictionary = crowd.layers[int(s.layer)]
	var pos: Vector3 = s.pos
	var f: Vector3 = s.face; f.y = 0
	if f.length() < 0.1: return false
	f = f.normalized()
	var a := pos + Vector3(0, 0.75, 0)
	var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + f * 3.0, 1))
	if r.is_empty(): return false
	var far: float = Vector2(r.position.x - pos.x, r.position.z - pos.z).length() + 1.5
	var d := 0.0
	while d <= far:
		if crowd._walk_at(ly, crowd._cell(ly, pos + f * d)) == 0: return false
		d += 0.25
	return true
