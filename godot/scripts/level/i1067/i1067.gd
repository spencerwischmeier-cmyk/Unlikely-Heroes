extends RefCounted
## i1067 (PC only, `--no-i1067` = off): the Roof Gardens' gardening corners answer. The wheelbarrow, the watering can, the rake and the
## two seed sacks were one joined set of meshes with no body, so Vesk ran, dashed and landed right through them and nothing moved, and a
## shot did nothing either. Now each is a piece of its own (same shapes, paints and places), and i656 tips, squashes or shakes it as it
## does every other loose thing. No colliders or props are added.
## And in i948: a solid prop that stops him dead answers too when he hits it off its middle (an invisible corner filler had slid him
## aside), or when its solid box is wider than what is drawn (the docks' crate piles stop him up to a metre short). Report: /mnt/project-files/manager/i1067/report.md
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-i1067") and Device.tier() == "pc"
## as i656's WANT
const ROW := {
	"garden_can": ["rock", "props", 0.06, 17.0, 3.4, "s50_bucket_clang", -17.0, 1.45],
	"garden_rake": ["flat", "light", 0.05, 15.0, 3.0, "s50_crate_thud", -19.0, 1.7],
	"garden_sack": ["sack", "sacks", 0.10, 17.0, 7.0, "s50_crate_thud", -14.0, 0.7],
	"garden_barrow": ["rock", "props", 0.035, 14.0, 3.6, "s50_bucket_clang", -15.0, 0.75],
}

const WIDE := 1.3      # m from his middle to a thing whose own solid box stops him

## is one of the boxes he has just run into this thing's own: about as big as it is and round it, or round a row it stands in (d m from him)
static func stops(pl: Node3D, e: Dictionary, d: float) -> bool:
	for i in pl.get_slide_collision_count():
		var c: KinematicCollision3D = pl.get_slide_collision(i)
		if absf(c.get_normal().y) > 0.7: continue
		var s := c.get_collider_shape() as CollisionShape3D
		if s == null or not s.shape is BoxShape3D: continue
		var z: Vector3 = (s.shape as BoxShape3D).size
		if maxf(z.x, z.z) < float(e.rad) * 2.0 + 1.0 and s.global_position.distance_to(e.at) < float(e.rad) * 0.7: return true
		if d < 0.6 and maxf(z.x, z.z) < 7.0 and AABB(z * -0.5, z).has_point(s.global_transform.affine_inverse() * (e.at as Vector3)): return true
	return false

const MAIN := { "garden_can": "green", "garden_rake": "plank", "garden_sack": "sack", "garden_barrow": "tub" }      # the paint of its biggest part

## sets: [[name in ROW, { paint: mesh }, where it stands]]. The biggest part is what i656 moves, the others hang from it. (Each part keeps a
## node and a material_override of its own: gardens_look and others find what to repaint by that.)
static func put(to: Node3D, sets: Array, mats: Dictionary) -> void:
	for s: Array in sets:
		var ms: Dictionary = s[1]; var top := part(ms, MAIN[s[0]], mats); var box: AABB = top.mesh.get_aabb()
		for k: String in ms:
			if k != MAIN[s[0]]: var c := part(ms, k, mats); top.add_child(c); box = box.merge(c.mesh.get_aabb())
		top.transform = s[2]; top.set_meta(&"i1067", [s[0], box]); to.add_child(top)

static func part(ms: Dictionary, k: String, mats: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = "P532_" + k; mi.mesh = preload("res://scripts/level/o834/o834.gd").far(ms[k]); mi.material_override = mats[k]
	return mi
