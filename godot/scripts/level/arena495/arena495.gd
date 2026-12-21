extends RefCounted
## arena495 (H341, `--no-arena495` = off): fight arenas read clearly, round 2 (after arena406).
## arena495_log.gd's census of the nine level 1 fight floors found nothing added to them by the dressing layers of
## 12-15..12-21, and these older pieces that read as solid but that Vesk, bots and shots all passed through (too tall or
## too low in the deck for arena406's filter):
##   SOLID  the dish's pedestal in the middle of the mast deck (1.8 m wide, 1.2 m tall), the plaza's signposts and the
##          docks' lantern posts. A collider inside what is drawn, layer 1 like every other solid prop.
##   TIDY   the sawhorse barrier standing in the open in the middle of the Yard Gate floor is taken off it (hidden, as
##          arena406 does with the luggage carts).
## Enemy counts, health, damage and timing are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arena495")
const A406 := preload("res://scripts/level/arena406/arena406.gd")
const TIDY := ["Chaos_sawhorse"]
## [node that draws them, radius, height, where they stand]: the post itself, not its foot or its arm. Written out because
## these MultiMeshes can't be read back headless (plaza_hub.gd's POSTS, docks_look.gd's lanterns round the fight floor).
const POSTS := [
	["PlazaHub", 0.2, 5.2, [Vector3(-4.7, 0, 42.4), Vector3(-2.6, 0, 16.8)]],
	["DocksLook", 0.1, 3.5, [Vector3(58.7, 0, 24.7), Vector3(58.7, 0, 35.3), Vector3(79.3, 0, 26.5), Vector3(79.3, 0, 33.5)]],
]
static var LOG := Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--arena495-"))
static var stats := { solid = 0, tidied = 0 }

static func solid(L: Node) -> void:
	if not ON: return
	stats = { solid = 0, tidied = 0 }
	for i in 3:           # (the Spread pass moves the areas after the build, chaos.gd flushes its MultiMeshes a few frames in)
		await L.get_tree().process_frame
		if not is_instance_valid(L): return
	var pv = L.get("dish_pivot")
	if pv is Node3D:      # level_skyharbor's cylinder: 0.55 m wide at the top, 0.9 at the deck, 20.0 to 21.2
		_post(L, (pv as Node3D).global_position - Vector3(0, 3.2, 0), 0.72, 1.2)      # (the pivot is 3.2 m over the deck)
	for e in POSTS:
		if L.find_child(e[0], true, false) == null: continue      # (its look is switched off)
		for p in e[3]: _post(L, p, e[1], e[2])
	var fl := A406._floors(L)
	for m in L.get_tree().root.find_children("Chaos_*", "MultiMeshInstance3D", true, false):
		var mmi := m as MultiMeshInstance3D
		if mmi.multimesh == null or not TIDY.has(String(mmi.name)): continue
		var xfs: Array = mmi.get_meta("xfs", [])
		for i in mini(xfs.size(), mmi.multimesh.instance_count):
			var xf: Transform3D = xfs[i]
			if not A406._on_floor(fl, (mmi.global_transform * xf).origin): continue
			mmi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin + Vector3(0, -50, 0)))
			stats.tidied += 1
	if LOG: print("[arena495] ", stats)

static func _post(L: Node, foot: Vector3, r: float, h: float) -> void:
	var sb := StaticBody3D.new(); sb.name = "Arena495Solid"; sb.collision_layer = 1; sb.collision_mask = 0
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = r; sh.height = h
	cs.shape = sh; cs.position.y = h * 0.5; sb.add_child(cs)
	L.add_child(sb); sb.global_position = foot
	stats.solid += 1
	if LOG: print("[arena495] solid at %s r %.2f" % [foot, r])
