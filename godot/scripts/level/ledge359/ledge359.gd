extends RefCounted
## ledge359 (2026-12-13): the ledge assist (player.gd _ledge_assist) only catches lips that look like something you
## could climb onto. Found with ledge359_probe.gd (every edge in level 1 Vesk can jump up to, human approaches, the lip
## each catch used). The assist found its lip with one down ray 0.62 m in from Vesk and took anything with a normal over
## 0.75 and room above, so it also popped him onto:
##   - sloped tops (normal 0.75-0.9): the market awnings, the docks shed roof, greenhouse panes
##   - rope / cable / pipe / sign / flag / tree pieces: the junkyard hull's rope edge, the docks pipe run, the gardens'
##     fruit-tree canopies and the peaked roofs of the greenhouse sheds (their box colliders are flat at the peak)
##   - the top of a trunk or post (an upright cylinder 0.5 m or thinner, 2 m+ tall)
##   - tops too narrow to stand on (a rail or bar top under 0.3 m deep through the hit point)
## deny() is checked after ledge252's lip check: true = no pop. `--no-ledge359` turns it off.
## Step up (0.42 m), the wrench vault and rails31's rail-top hop are left as they are: the probe found nothing wrong
## with them that a rule could fix without changing routes.
const MIN_NY := 0.93         # a top flatter than ~22 deg (the market awnings are 0.904)
const MIN_DEPTH := 0.3       # metres of top through the hit point (back to its rim + on ahead)
const DENY := ["rope", "cable", "pipe", "sign", "flag", "banner", "cloth", "awning", "canopy", "umbrella", "tree", "leaf", "foliage", "bush", "greenhouse"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ledge359")

static func _ray(pl: CharacterBody3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

## what kind of piece the collider is: its own name, its parent's and its meta keys (area nodes left out)
static func _kw(co: Object) -> String:
	var nd := co as Node
	for k in 2:
		if nd == null or nd.name == &"Level" or nd.name == &"Main" or String(nd.name).begins_with("Spread_"): break
		var s := String(nd.name).to_lower()
		for m in nd.get_meta_list(): s += "/" + String(m).to_lower()
		if k == 1:   # the model the collider was made for (a kit / plaza model() holder: the .glb beside it)
			for c in nd.get_children():
				if c.scene_file_path != "": s += "/" + c.scene_file_path.get_file().to_lower()
		for w in DENY:
			if s.contains(w): return w
		nd = nd.get_parent()
	return ""

## the depth of top through `at` along `into`, within 0.1 m of its height (up to 0.5 m each way)
static func depth(pl: CharacterBody3D, at: Vector3, into: Vector3) -> float:
	var d := 0.0
	for sgn in [1.0, -1.0]:
		var r := 0.1
		while r <= 0.5:
			var q: Vector3 = at + into * r * sgn
			var g := _ray(pl, q + Vector3(0, 0.3, 0), q - Vector3(0, 0.3, 0))
			if g.is_empty() or absf((g.position as Vector3).y - at.y) > 0.1: break
			d += 0.1; r += 0.1
	return d + 0.05

## "" = the assist may pop him onto this lip, else why not (the probe logs it)
static func why(pl: CharacterBody3D, into: Vector3, hit: Dictionary) -> String:
	if not ON or hit.is_empty(): return ""
	if (hit.normal as Vector3).y < MIN_NY: return "slope"
	var co = hit.get("collider")
	if co is CollisionObject3D and hit.has("shape"):
		var cs = (co as CollisionObject3D).shape_owner_get_owner((co as CollisionObject3D).shape_find_owner(int(hit.shape)))
		if cs is CollisionShape3D and (cs as CollisionShape3D).shape is CylinderShape3D:
			var cy := (cs as CollisionShape3D).shape as CylinderShape3D
			if cy.radius <= 0.5 and cy.height >= 2.0: return "pole"     # a trunk / post top (the gardens trees' trunks end inside the crown)
	var w := _kw(co)
	if w != "": return "kw:" + w
	if depth(pl, hit.position, into) < MIN_DEPTH: return "narrow"
	return ""

static func deny(pl: CharacterBody3D, into: Vector3, hit: Dictionary) -> bool:
	return why(pl, into, hit) != ""
