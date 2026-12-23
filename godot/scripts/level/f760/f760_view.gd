extends Node
## f854 census (`--f760-view`, with a Chief fight and --et-god): once the Chief has landed the game is held, and a lens is put
## behind Vesk at every angle on every free place of the deck. What stays in front of Vesk, or of the Chief, after chief423 has
## hidden all it can? `--f760-view-late`: the counterweight's crane is hidden until his fight is on, as cam92 does when the lens stands
## by it: does chief423 still know its post afterwards? A place the real boom would never leave the lens at counts too, so read it as a list of what to look at.
const F := preload("res://scripts/level/f760/f760.gd")
const Census := preload("res://scripts/level/f760/f760_census.gd")
const STEP := 0.9               # m between Vesk's places
const ARM := [2.2, 3.8]         # m from his shoulders to the lens
const PITCH := [-5.0, 12.0, 30.0]
var t := 0.0

var late := OS.get_cmdline_user_args().has("--f760-view-late")
var crane: Array = []

func _physics_process(dt: float) -> void:
	if late and crane.is_empty() and Engine.get_physics_frames() % 30 == 0:
		var h: Node = Game.main.find_child("Hazard_counterweight*", true, false)
		if h: crane = h.find_children("*", "MeshInstance3D", true, false); print("[f854] crane pieces held hidden: %d" % crane.size())
	for m in crane: if m.get_parent().get("crate") != null: m.visible = load("res://scripts/level/chief423/chief423.gd").inst.fight
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("lane") != null and b.is_on_floor() and b.global_position.y < 14.0: t += dt; if t > 0.5: set_physics_process(false); _go(b); return

## the first thing between a and p that chief423 doesn't hide, "" = a clear look
func _left(a: Vector3, p: Vector3, ex: Array[RID], units: Dictionary) -> String:
	var q := PhysicsRayQueryParameters3D.create(a, p, 1); var e := ex.duplicate()
	for k in 12:
		q.exclude = e
		var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if h.is_empty() or (h.position as Vector3).distance_to(p) < 0.3: return ""
		if not F.open_fence(h.collider): return "%s<%s%s" % [h.collider.name, h.collider.get_parent().name, " (unit)" if units.has(h.rid) else ""]
		e.append(h.rid)
	return "many"

func _go(ch: Node3D) -> void:
	var pl: CharacterBody3D = Game.player
	var c423 = load("res://scripts/level/chief423/chief423.gd").inst
	var ex: Array[RID] = [pl.get_rid(), ch.get_rid()]
	var cen := Census.new()
	add_child(cen); cen.set_physics_process(false)
	var spots: Array = cen._spots(ch.zone, STEP, 0.38, 0.5, ch.global_position.y, ex)
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var space := get_viewport().world_3d.direct_space_state
	var n := 0; var bad := {}; var cbad := {}; var where := {}
	var home := pl.global_position
	for v: Vector3 in spots:
		pl.global_position = v
		for k in 24:
			for pi in PITCH:
				for arm in ARM:
					var d := Basis(Vector3.UP, k * TAU / 24.0) * Vector3(0, sin(deg_to_rad(pi)), cos(deg_to_rad(pi)))
					var a: Vector3 = v + Vector3(0, 1.5, 0) + d * float(arm)
					var pq := PhysicsPointQueryParameters3D.new(); pq.position = a; pq.collision_mask = 1
					if a.y < ch.global_position.y + 0.2 or not space.intersect_point(pq, 1).is_empty(): continue
					cam.global_position = a; n += 1
					var seen: Array[RID] = ex.duplicate()
					for r in c423._blockers(): seen.append(r)
					var one := _left(a, v + Vector3(0, 1.0, 0), seen, c423.units)
					if one != "":
						var two := _left(a, v + Vector3(0, 1.5, 0), seen, c423.units)
						if two != "":
							var w := "%s | %s" % [one, two]; bad[w] = int(bad.get(w, 0)) + 1
							if not where.has(w): where[w] = "lens %s vesk %s" % [a.snapped(Vector3.ONE * 0.1), v.snapped(Vector3.ONE * 0.1)]
					var cc := _left(a, ch.center(), seen, c423.units)
					if cc != "": cbad[cc] = int(cbad.get(cc, 0)) + 1
	pl.global_position = home
	for o in [["Vesk", bad], ["the Chief", cbad]]:
		var ks: Array = o[1].keys(); ks.sort_custom(func(x, y): return o[1][x] > o[1][y])
		print("[f854] %s still hidden in %d of %d looks" % [o[0], o[1].values().reduce(func(x, y): return x + y, 0), n])
		for w in ks.slice(0, 14): print("[f854]   %5d  %s  %s" % [o[1][w], w, where.get(w, "")])
	get_tree().quit()
