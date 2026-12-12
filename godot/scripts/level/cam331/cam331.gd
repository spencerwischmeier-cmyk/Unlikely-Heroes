extends RefCounted
## cam331 (`--no-cam331` = off): the camera vs moving things (follow-on from cam325; logger: cam331_log.gd). What the logger found
## across the seven level 1 fights and the boss, and what is done here (each through the existing camera code):
##  - BREAK-APART DEBRIS (the beta's "lens inside a roller's head"): a broken bot's own model parts (a roller's head cap, plates, a
##    hornet's wings) are thrown by scrap_burst.gd and tumble for ~2 s under Main, where no lens director looks. A thrown cap filled the
##    whole picture (15 of 15 rays) in the docks and terrace fights. A thrown model part that comes within 1.8 m in front of the lens
##    (or holds it) is now hidden for the rest of its short life (`debris_hide`; it is debris, not an enemy).
##  - MAGNET CRATES (the beta's "thrown crate_large"): cam160 hides them near the lens but listed them only every 2.5 s, so a crate the
##    boss had just dropped in was not hidden. cam160 now relists when the set of crates changes (checked every 0.25 s).
##  - GIZMART: the shopkeeper robot (GizmartActor, a bobbing model with no collider; the kiosk's collider is smaller) was nobody's unit:
##    the lens went inside it in the plaza fight (26 of 500 frames). Each kiosk's actor is now a cam187 unit.
##  - BREAKABLE CRATES (systems/crates.gd and the area kits' crates, group "crate"): too low for cam146's recorded blocks, so a crate
##    beside the lens covered a third of the picture now and then. Each is a cam187 unit (cam187 never hides what Vesk stands on).
## Live enemies and the boss are never hidden here; they were never inside or at the lens in the runs (only passing across the
## picture for a frame or two), and the boss's parts are cam269's.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam331")

const DEBRIS_R := 1.8

## cam187._refresh: the Gizmart actors and the breakable crates as units
static func units(L: Node) -> Array:
	var out: Array = []
	if not ON or L == null: return out
	for k in L.get_children():
		if not String(k.name).begins_with("Gizmart"): continue
		var a := k.get_node_or_null("GizmartActor")
		if a == null: continue
		var ms := _meshes(a)
		if not ms.is_empty(): out.append({ ms = ms, box = AABB(), name = "gizmart331:" + String(k.name), key = hash("gizmart331:" + String(k.name)) })
	for c in L.get_tree().get_nodes_in_group("crate"):
		if c.is_in_group("magnet_crate") or not (c is Node3D) or c.get("dead") == true or not (c as Node).is_inside_tree(): continue
		var ms := _meshes(c)
		if not ms.is_empty(): out.append({ ms = ms, box = AABB(), name = "crate331:" + String(c.name), key = hash(c) })
	return out

static func _meshes(n: Node) -> Array:
	var ms: Array = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh != null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: ms.append(mi)
	return ms

## scrap_burst.gd _process: hide a thrown model part (p.part) that is at or just in front of the lens, for the rest of its life
static func debris_hide(b: Node3D, p: Dictionary) -> void:
	if not ON or p.get("h331", false): return
	var n: Node3D = p.node
	var cam := b.get_viewport().get_camera_3d() if b.is_inside_tree() else null
	if cam == null: return
	var lens := cam.global_position
	var c := n.global_position
	var d := c.distance_to(lens)
	if d > DEBRIS_R + 1.0: return
	var fwd := -cam.global_transform.basis.z
	var inside := false
	if d < DEBRIS_R + 1.0:
		for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
			var mi := m as MeshInstance3D
			if mi.mesh != null and (mi.global_transform * mi.get_aabb()).grow(0.3).has_point(lens): inside = true; break
	if inside or (d < DEBRIS_R and fwd.dot((c - lens) / maxf(d, 0.01)) > 0.2):
		n.visible = false; p.h331 = true
