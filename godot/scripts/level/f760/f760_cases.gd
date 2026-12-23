extends Node
## f760 cases (`--f760-cases`, with a Chief fight, no --et-bot): on his real deck, for every crate-sized thing on it: a Roller goes
## off on one side with Vesk against the other, and again with nothing between; the Chief fires with his riveter through it.
## Prints how many hurt. `--no-f760` = the old rules.
const F := preload("res://scripts/level/f760/f760.gd")
var t := 0.0
var hurts := 0

func _ready() -> void:
	Game.player_hit_from.connect(func(_f): hurts += 1)

func _physics_process(dt: float) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("lane") != null and b.is_on_floor() and b.global_position.y < 14.0: t += dt; if t > 0.5: set_physics_process(false); _go(b); return

func _blast(b: Vector3, v: Vector3) -> bool:
	var pl: CharacterBody3D = Game.player
	for o in get_tree().get_nodes_in_group("bots"): if o.get("lane") == null: o.queue_free()
	await get_tree().physics_frame
	var r: Node3D = Game.main.spawn_bot("roller", b, Rect2())
	r.global_position = b; pl.global_position = v; pl.velocity = Vector3.ZERO
	Game.combat.invuln = 0.0; Game.combat.hull = Game.combat.max_hull; Game.combat.dmg_carry = 0.99
	r.set("state", "fuse"); r.set("fuse", 0.03)
	var n := hurts
	for i in 6: await get_tree().physics_frame
	return hurts > n

func _go(ch: Node3D) -> void:
	ch.process_mode = Node.PROCESS_MODE_DISABLED; ch.collision_layer = 0
	var y := ch.global_position.y; var z: Rect2 = ch.zone
	var pl: CharacterBody3D = Game.player
	var ex: Array[RID] = [pl.get_rid(), ch.get_rid()]
	var C: GDScript = load("res://scripts/level/f760/f760_census.gd")
	var c: Node = C.new(); add_child(c); c.set_physics_process(false)
	var vs: Array = c._spots(z, 0.4, 0.42, 0.5, y, ex); var bs: Array = c._spots(z, 0.4, 0.6, 0.65, y, ex)
	var home := pl.global_position
	var shut := []; var open := []
	for v in vs:
		pl.global_position = v
		for b in bs:
			var d := Vector2(v.x - b.x, v.z - b.z).length()
			if d > 1.9 or d < 1.2: continue
			(shut if F.walled(b + Vector3(0, 0.6, 0)) else open).append([b, v])
	seed(7); shut.shuffle(); open.shuffle()
	pl.global_position = home
	for k in [["covered", shut], ["in the open", open]]:
		var hit := 0; var n := 0
		for p in (k[1] as Array).slice(0, 25):
			n += 1; hit += int(await _blast(p[0] + Vector3(0, 0.02, 0), p[1] + Vector3(0, 0.02, 0)))
		print("[f760] blast, Vesk %s: hurt %d of %d" % [k[0], hit, n])
	var far := 0; var tot := 0
	for b in c._spots(z, 0.4, 0.9, 0.98, y, ex):
		ch.global_position = b
		for k in 16:
			var m: Vector3 = b + Basis(Vector3.UP, k * TAU / 16.0) * Vector3(-1.0, 1.4, 1.4)
			if not F.behind(ch, m): continue
			tot += 1; far += int(F.behind(ch, F.muzzle(ch, m)))
	print("[f760] rivet stances with cover in the way %d, leaving from the far side %d" % [tot, far])
	get_tree().quit()
