extends Node
## econ495 (`--econ495-where`, headless, with --no-bots --no-title --no-cutscenes [--story-from=<zone>]): how far each story
## zone is from each Gizmart kiosk, there and back, in the Dodger Ping's walk graph (ping273) as the level stands, and what
## a full ammo restock costs. Quits by itself.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 5.0): return
	var giz: Node = Game.main.get_node_or_null("Gizmart")
	var g: Node = preload("res://scripts/level/ping273/ping273.gd").inst
	g.bake_now()
	for i in giz.kiosks.size(): print("[econ495] kiosk %d front %s" % [i, (giz.kiosks[i].front as Vector3).snapped(Vector3.ONE * 0.1)])
	for z in Game.level.zones:
		var c: Vector2 = z.rect.get_center()
		var n: int = g.node_near(Vector3(c.x, float(z.get("y", 0.0)) + 0.1, c.y), 8, 3.0, 3.0)
		var line := "[econ495] %-14s" % str(z.id)
		for k in giz.kiosks:
			var m: int = g.node_near(k.front, 4, 3.0, 2.0)
			for way in [[n, m], [m, n]]:
				var p: PackedInt32Array = g.find_path(way[0], way[1], 60000, false)
				var d := 0.0
				for j in range(1, p.size()): d += g._pos(p[j]).distance_to(g._pos(p[j - 1]))
				line += " %5s" % ("%.0f" % d if p.size() > 1 else "-")
			line += " |"
		print(line)
	var c2: Node = Game.combat
	const P := preload("res://scripts/systems/weapons.gd").AMMO_PRICE
	for id in P: print("[econ495] restock %s: %d rounds x %d = %d" % [id, c2.max_ammo_of(id, 0), P[id], c2.max_ammo_of(id, 0) * P[id]])
	get_tree().quit()
