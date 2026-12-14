extends Node
## use371 check (`--use371-test`, with --no-title --no-cutscenes --no-bots --liberate=all --at=pz_busker): waits for people
## using props near Vesk, then
##   PASS-BY  walks Vesk through a user at 4 m/s: the user must have stopped using before he is within 1.0 m
##   DANGER   a blast (danger364's list) at another user: within 0.6 s nobody within 15 m of it is still using, and
##            nobody near it starts a use for the next 3 s
## Prints [use371-test] lines and quits.
const U := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
var t := 0.0
var stage := 0
var crowd: Node
var who: Dictionary
var a := Vector3.ZERO
var b := Vector3.ZERO
var mt := 0.0
var fails := 0
var boom_at := Vector3.ZERO
var boom_t := 0.0
var passed_close := false

func _users(near: Vector3, r: float) -> Array:
	var out: Array = []
	for p in crowd.people:
		if p.get("u371_on", false) and p.state == "react" and (p.pos as Vector3).distance_to(near) < r: out.append(p)
	return out

func _physics_process(dt: float) -> void:
	t += dt
	if crowd == null: crowd = U.find_crowd(get_tree()); return
	var v: Node3D = Game.player
	if v == null: return
	if t > 400.0: print("[use371-test] FAIL timeout at stage %d" % stage); get_tree().quit(1); return
	match stage:
		0:
			var us := _users(v.global_position, 60.0)
			if us.size() >= 2 and t > 25.0:
				who = us[0]
				var p: Vector3 = who.pos
				var side := Vector3(1, 0, 0)
				a = p - side * 6.0; b = p + side * 6.0
				a.y = p.y + 0.1; b.y = a.y
				v.global_position = a; mt = 0.0; stage = 1
				print("[use371-test] pass-by user at %s" % str(p.snapped(Vector3.ONE * 0.1)))
		1:
			mt += dt
			var q: Vector3 = a.lerp(b, clampf(mt / 3.0, 0.0, 1.0))
			v.global_position = q
			if "velocity" in v: v.velocity = (b - a) / 3.0
			var d := Vector2(q.x - who.pos.x, q.z - who.pos.z).length()
			if d < 1.0 and not passed_close:
				passed_close = true
				var still: bool = who.get("u371_on", false) and who.state == "react"
				print("[use371-test] %s PASS-BY: user %s when Vesk came within 1 m" % ["FAIL" if still else "PASS", "still using" if still else "had stepped off"])
				if still: fails += 1
			if mt > 3.2:
				stage = 2; mt = 0.0
		2:
			mt += dt
			if mt < 8.0: return
			var us2 := _users(v.global_position, 60.0)
			if us2.is_empty():
				if mt > 60.0: print("[use371-test] SKIP DANGER: nobody using"); stage = 4
				return
			boom_at = (us2[0].pos as Vector3)
			D364.boom(boom_at, 1.0)
			boom_t = 0.0; stage = 3
			print("[use371-test] blast by a user at %s (%d users within 15 m)" % [str(boom_at.snapped(Vector3.ONE * 0.1)), _users(boom_at, 15.0).size()])
		3:
			boom_t += dt
			if boom_t > 0.6 and boom_t - dt <= 0.6:
				var n := _users(boom_at, 15.0).size()
				print("[use371-test] %s DANGER: %d still using 0.6 s after the blast" % ["PASS" if n == 0 else "FAIL", n])
				if n > 0: fails += 1
			if boom_t > 0.6 and boom_t < 3.0:
				for p in crowd.people:
					if p.has("u371") and (p.pos as Vector3).distance_to(boom_at) < 15.0 and p.state == "walk" and not p.get("u371_on", false):
						var s: Dictionary = U.inst.spots[int(p.u371)]
						if (s.pos as Vector3).distance_to(boom_at) < 15.0:
							print("[use371-test] FAIL DANGER: someone headed for a spot by the blast"); fails += 1; stage = 4; return
			if boom_t >= 3.0: stage = 4
		4:
			print("[use371-test] done, %d failed" % fails)
			get_tree().quit(1 if fails > 0 else 0)
