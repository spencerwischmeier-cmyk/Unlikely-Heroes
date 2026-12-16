extends Node
## death407 driver (`--death407-drive`, with --no-title --no-cutscenes --no-bots and `--death407-log=<tsv>`): kills level 1
## bots in front of Vesk in a fixed order so every kind and blow size is covered. Each batch spawns a few bots of one kind
## ~9 m ahead (they drop in on their cables), waits for them to land, then kills them one at a time 1.5 s apart with a
## light (blaster 1.0), medium (wrench 2.0) or heavy (finisher 3.0) blow through their own damage() (hp set just under the
## blow, plating stripped). Then: rollers killed mid-fuse, and three multi-kills of six bots on one tick. Vesk's hull is
## refilled every tick. Quits when done. Dev only.
var t := 0.0
var steps: Array = []
var cur := 0
var wait := 6.0
var batch: Array = []

func _ready() -> void:
	process_physics_priority = 900
	for kind in ["roller", "plated", "hornet", "crew"]:
		for tier in [0, 1, 2]:
			steps.append({ op = "spawn", kind = kind, n = 3 })
			steps.append({ op = "kills", tier = tier })
	steps.append({ op = "spawn", kind = "roller", n = 3, near = true })
	steps.append({ op = "fuse" })
	steps.append({ op = "spawn", kind = "roller", n = 6 })
	steps.append({ op = "multi", tier = 0 })
	steps.append({ op = "spawn", kind = "hornet", n = 6 })
	steps.append({ op = "multi", tier = 2 })
	steps.append({ op = "spawn", kind = "roller", n = 3 })
	steps.append({ op = "spawn", kind = "hornet", n = 3, keep = true })
	steps.append({ op = "multi", tier = 1 })
	steps.append({ op = "spawn", kind = "chief", n = 1 })
	steps.append({ op = "kills", tier = 2, chief = true })
	steps.append({ op = "quit" })

func _alive() -> Array:
	return batch.filter(func(b): return is_instance_valid(b) and not b.dead and b.is_inside_tree())

func _kill(b: Node, tier: int) -> void:
	var src: String = ["blaster", "wrench", "finisher"][tier]
	var amt: float = [1.0, 2.0, 3.0][tier]
	if b.get("plated") == true: b.set("armor", 0.0)
	b.hp = amt * 0.6
	Game.combat.src = src
	var c: Vector3 = b.center()
	var from: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	b.damage(amt, c, (c - from).normalized())
	Game.combat.src = ""

func _physics_process(dt: float) -> void:
	t += dt
	if Game.combat: Game.combat.hull = Game.combat.max_hull
	if Game.player: Game.player.velocity.x = 0.0; Game.player.velocity.z = 0.0
	wait -= dt
	if wait > 0.0 or cur >= steps.size(): return
	var s: Dictionary = steps[cur]
	match s.op:
		"spawn":
			var p: Node3D = Game.player
			var cam := get_viewport().get_camera_3d()
			var fwd := -cam.global_basis.z if cam else -p.global_basis.z
			fwd.y = 0; fwd = fwd.normalized()
			var side := Vector3(fwd.z, 0, -fwd.x)
			if not s.get("keep", false): batch = []
			for i in s.n:
				var at: Vector3 = p.global_position + fwd * (5.0 if s.get("near", false) else 9.0) + side * (float(i) - (s.n - 1) * 0.5) * 1.6
				var b: Node = Game.main.spawn_bot(s.kind, at, Rect2(at.x - 12, at.z - 12, 24, 24))
				if b == null: continue
				if s.kind == "crew" or b.get("members") != null:
					for m in b.get("members"): batch.append(m)
				else: batch.append(b)
			print("[death407-drive] t=%.1f spawn %d %s (batch %d)" % [t, s.n, s.kind, batch.size()])
			cur += 1; wait = 4.5
		"kills":
			var al := _alive()
			if s.get("chief", false): al = al.filter(func(b): return b.get("lane") != null)
			if al.is_empty():
				cur += 1; wait = 2.5
				for b in _alive(): b.die(true)
				return
			_kill(al[0], s.tier); wait = 1.5
		"fuse":
			var al := _alive()
			if al.is_empty() or s.get("tries", 0) > 2400: cur += 1; wait = 2.5; return
			s.tries = int(s.get("tries", 0)) + 1
			for b in al:
				if b.get("state") == "fuse" and float(b.get("fuse")) < 0.5:
					print("[death407-drive] t=%.1f kill mid-fuse" % t)
					_kill(b, 0); wait = 1.0; return
		"multi":
			var al := _alive()
			print("[death407-drive] t=%.1f multi-kill %d tier %d" % [t, al.size(), s.tier])
			for b in al: _kill(b, s.tier)
			cur += 1; wait = 3.0; batch = []
		"quit":
			print("[death407-drive] done t=%.1f" % t)
			get_tree().quit()
			cur += 1
