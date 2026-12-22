extends RefCounted
## g663: the two g659 left. PC only; `--no-g663` = off (and off with `--no-g659`, whose units these are).
##   - The Crane Yard arena gate: each of its two leaves has a body, so the lens could take one and leave the other half shut in its
##     face. Shut, the leaves are one gate and go together; slid apart they stand 5 m from each other and each goes for itself.
##   - Depot 7's west wall, along the container canyon: cam146 takes the 4-5 m wide pieces beside and over the bays, and the teal trim post on each stayed up in
##     the air. A post goes with the piece it stands on. The long pieces are never hidden, so their posts are left to the
##     batcher; so is the east wall, which is outside the areas cam146 looks after (its pieces are merged and never hidden).
## Only what is drawn: colliders, motion and the camera's own rules are untouched.
const G659 := preload("res://scripts/level/g659/g659.gd")
static var ON: bool = G659.ON and not OS.get_cmdline_user_args().has("--no-g663")
const WIDE := 8.0          # cam146 leaves anything wider alone

## the gate's sliding leaves, as built (shut)
static func gate(a: Node3D, b: Node3D) -> void:
	if ON: G659.pair(a, b)

## the wall along x = `at`: L's children from number `from` on hold the wall pieces, then their trim posts
static func wall(L: Node3D, from: int, at: float) -> void:
	if not ON: return
	var kids: Array = L.get_children().slice(from).filter(func(n): return n is MeshInstance3D and n.mesh is BoxMesh)
	for w: MeshInstance3D in kids:
		var s: Vector3 = w.mesh.size
		if not is_equal_approx(s.x, 0.6) or s.z > WIDE or not is_equal_approx(w.position.x, at): continue
		var on: Array = kids.filter(func(p):
			var q: Vector3 = p.mesh.size
			return is_equal_approx(q.x, 0.3) and is_equal_approx(q.z, 0.5) and absf(p.position.x - w.position.x) < 0.6 and absf(p.position.z - w.position.z) < s.z / 2 \
				and p.position.y - q.y / 2 > w.position.y - s.y / 2 - 0.1)
		for p in on: p.set_meta(&"g663", true)      # (a note: the static batcher leaves it a piece of its own)
		if not on.is_empty(): G659.with(w, on)
