extends Node
## f760 census (`--f760-census`, with a Chief fight and --et-god): once the Chief has landed the game is held, and every pair of
## places on his deck is tried: Vesk on a 0.4 m grid, a Roller / the Chief on another. How many of the places that hurt have
## something solid between them, and what it is?
const F := preload("res://scripts/level/f760/f760.gd")
var t := 0.0

func _physics_process(dt: float) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("lane") != null and b.is_on_floor() and b.global_position.y < 14.0: t += dt; if t > 0.5: set_physics_process(false); _go(b); return

func _free(sh: Shape3D, at: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.transform = Transform3D(Basis(), at); q.exclude = ex
	return get_viewport().world_3d.direct_space_state.intersect_shape(q, 1).is_empty()

func _spots(z: Rect2, step: float, r: float, mid: float, y: float, ex: Array[RID]) -> Array:
	var out := []; var sh := SphereShape3D.new(); sh.radius = r
	var x := z.position.x
	while x < z.end.x:
		var k := z.position.y
		while k < z.end.y:
			var p := Vector3(x, y, k)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 0.4, 0), 1, ex)
			if not get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty() and _free(sh, p + Vector3(0, mid, 0), ex): out.append(p)
			k += step
		x += step
	return out

func _go(ch: Node3D) -> void:
	var pl: CharacterBody3D = Game.player
	var ex: Array[RID] = [pl.get_rid(), ch.get_rid()]
	var y := ch.global_position.y; var z: Rect2 = ch.zone
	var home := pl.global_position
	var vs := _spots(z, 0.4, 0.38, 0.5, y, ex)
	for cs in [["blast", 0.55, 0.6, 2.3], ["charge", 0.9, 0.98, 1.5]]:
		var bs := _spots(z, 0.4, cs[1], cs[2], y, ex)
		var n := 0; var bad := 0; var what := {}
		for v in vs:
			pl.global_position = v
			for b in bs:
				if Vector2(v.x - b.x, v.z - b.z).length() >= float(cs[3]): continue
				n += 1
				var a: Vector3 = b + Vector3(0, cs[2], 0)
				if F.walled(a):
					bad += 1
					var h := F._ray(a, v + Vector3(0, 0.9, 0))
					var nm := "%s<%s" % [h.collider.name, h.collider.get_parent().name]
					what[nm] = int(what.get(nm, 0)) + 1
		print("[f760] %s: %d places for Vesk, %d for it, %d pairs in reach, %d through something solid: %s" % [cs[0], vs.size(), bs.size(), n, bad, JSON.stringify(what)])
	pl.global_position = home
	# his riveter's muzzle at 1.4 m up, about 1.35 m in front of him and 0.9 m to the side
	var poke := 0; var tot := 0; var pw := {}
	var mz: Node3D = ch.model.find_child("crew_muzzle", true, false)
	var off: Vector3 = ch.cap.global_basis.inverse() * (mz.global_position - ch.global_position) if mz else Vector3(-0.9, 1.4, 1.2)
	off *= ch.cap.global_basis.get_scale().x
	print("[f760] muzzle offset ", off, " y ", mz.global_position.y - ch.global_position.y)
	for b in _spots(z, 0.4, 0.9, 0.98, y, ex):
		for k in 16:
			var m: Vector3 = b + Basis(Vector3.UP, k * TAU / 16.0) * Vector3(off.x, 0, off.z); m.y = y + maxf(1.4, mz.global_position.y - ch.global_position.y)
			tot += 1
			var h := F._ray(Vector3(b.x, m.y, b.z), m)
			if not h.is_empty(): poke += 1; var nm := "%s<%s" % [h.collider.name, h.collider.get_parent().name]; pw[nm] = int(pw.get(nm, 0)) + 1
	print("[f760] muzzle: %d of %d stances poke through: %s" % [poke, tot, JSON.stringify(pw)])
	get_tree().quit()
