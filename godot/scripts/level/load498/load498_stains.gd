extends Node
## dev check (`--load498-stains`): 20 times a second until 14 s after decal358's pass begins, how many character meshes a floor stain could still be
## drawn on (they share a render layer with a Decal), and how many of those a stain's box really touches. Prints and quits.
const SECS := 14.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var t0 := Time.get_ticks_msec()
	var before := 0; var after := 0; var touch := 0; var n := 0; var last := 0.0
	var decal: Node = get_parent()
	var began := 0
	while began == 0 or Time.get_ticks_msec() - began < SECS * 1000.0:
		if decal.started and began == 0: began = Time.get_ticks_msec()
		await get_tree().create_timer(0.05, true, false, true).timeout
		var mask := 0
		var ds := Game.main.find_children("*", "Decal", true, false)
		for d in ds: mask |= (d as Decal).cull_mask
		var bad := 0; var hit := 0; var who := ""
		for m in Game.main.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.layers & mask == 0 or mi.layers & (1 << 19) != 0 or not _is_char(mi): continue
			bad += 1; who = str(mi.get_path()).right(80)
			var box := mi.global_transform * mi.get_aabb()
			for d in ds:
				if d.cull_mask & mi.layers and box.intersects((d as Decal).global_transform * (d as Decal).get_aabb()): hit += 1; break
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		if decal.started: n += 1; after = maxi(after, bad); touch = maxi(touch, hit)
		else: before = maxi(before, bad); last = s
		if bad and decal.started: print("[load498-stains] %.2f s: %d character meshes open to stains (%d touched), e.g. %s" % [s, bad, hit, who])
	print("[load498-stains] before the pass (up to %.2f s): %d open. After it began: %d looks, most open %d, most touched %d, boxes done: %s. %s" % [last, before, n, after, touch, decal._up, "ALL PASS" if after == 0 and n > 0 and decal._up else "FAIL"])
	get_tree().quit(0 if after == 0 else 1)

func _is_char(m: MeshInstance3D) -> bool:
	if m.skin != null: return true
	var p := m.get_parent()
	for k in 7:
		if p == null: return false
		if p is Skeleton3D or p is CharacterBody3D or p.is_in_group("bots") or p.is_in_group("player"): return true
		p = p.get_parent()
	return false
