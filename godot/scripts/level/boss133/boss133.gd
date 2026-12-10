extends Node
## boss133 (2026-12-08): the Crane Bot fight reads and feels heavier. Visual/audio only (timings, damage and AI untouched).
## `--no-boss133` turns all of it off. Watches the Crane Bot (cranebot.gd) from outside and adds, using the shared FX pool
## (no new meshes, materials, lights or instance uniforms; nothing built per frame):
##   DRIVE      dust kicked up behind the tracks while it drives, with a low rumble
##   SLAM TELL  while the magnet charges, grit lifts off the floor round the red ring and sparks crawl on the magnet
##   SLAM LAND  a ring of dust rolls out from the impact with flung grit, and a thump
##   SWEEP      the low jib drags a plume of dust along the deck and the floor rumbles as the sweep gets up speed
##   JIB JAM    a dust burst where the jib bites the deck
##   DEFEAT     steam jets hiss out of the wreck for a few seconds after it blows (white, drifting), then a last settling thump
const Device := preload("res://scripts/device.gd")
var boss: Node3D
var prev_state := ""
var prev_pos := Vector3.ZERO
var drive_cd := 0.0
var tell_cd := 0.0
var drag_cd := 0.0
var steam_t := 0.0
var steam_at := Vector3.ZERO
var steam_cd := 0.0
var scale_n := 1.0
var _seek := 0.0   # perf193: look for the boss 4x a second, not every physics step
const P193 := preload("res://scripts/level/perf193/perf193.gd")

func _ready() -> void:
	if Device.tier() == "phone": scale_n = 0.5

func _physics_process(dt: float) -> void:
	if boss == null or not is_instance_valid(boss):
		boss = null
		_seek -= dt
		if P193.ON and _seek > 0.0: _steam(dt); return
		_seek = 0.25
		for b in get_tree().get_nodes_in_group("targets"):
			var sc: Script = b.get_script()
			if sc and sc.resource_path.ends_with("cranebot.gd"): boss = b
		if boss == null: _steam(dt); return
		prev_pos = boss.position
	var st := str(boss.get("state"))
	if st == "off":
		if prev_state == "dying": _start_steam()
		prev_state = st; _steam(dt); return
	var changed := st != prev_state
	drive_cd -= dt; tell_cd -= dt; drag_cd -= dt
	var p: Vector3 = boss.position
	var fl := Vector3(p.x - prev_pos.x, 0, p.z - prev_pos.z)
	var spd := fl.length() / maxf(dt, 0.0001)
	prev_pos = p
	if spd > 0.5 and st in ["idle", "spray"] and drive_cd <= 0.0 and p.y < 0.5 + float(boss.get("floor_y")):
		drive_cd = 0.22
		var back := -fl.normalized()
		var side := Vector3(-back.z, 0, back.x)
		for s in [-1.0, 1.0]:
			FX.dust(p + back * 1.8 + side * s * 2.0, int(4 * scale_n), 0.9, Vector3.UP, 70.0)
	match st:
		"slam":
			var lk: Vector3 = boss.get("lock")
			if tell_cd <= 0.0:
				tell_cd = 0.16
				var a := randf() * TAU
				FX.dust(lk + Vector3(sin(a) * 2.2, 0.0, cos(a) * 2.2), int(3 * scale_n), 0.7, Vector3.UP, 40.0)
				FX.sparks((boss.get("magnet") as Node3D).global_position, Color(1, 0.45, 0.25), 3, 2.5)
		"hold":
			if changed:
				var m: Vector3 = (boss.get("magnet") as Node3D).global_position
				var g := Vector3(m.x, p.y, m.z)
				for i in int(8 * scale_n):
					var a2 := TAU * i / (8.0 * scale_n)
					FX.dust(g + Vector3(sin(a2) * 1.6, 0, cos(a2) * 1.6), 3, 1.3, Vector3(sin(a2), 0.15, cos(a2)), 30.0)
				FX.sparks(g + Vector3(0, 0.3, 0), Color(1, 0.8, 0.5), 14, 7.0)
				Snd.at("explode_small", g, -2, 0.1, 0.15)
		"sweep", "sweep_end":
			if drag_cd <= 0.0 and float(boss.get("spin_v")) > 0.8:
				drag_cd = 0.12
				var mp: Vector3 = (boss.get("magnet") as Node3D).global_position
				FX.dust(Vector3(mp.x, p.y, mp.z), int(3 * scale_n), 1.1, Vector3.UP, 60.0)
				if randf() < 0.3: FX.shake(0.25)
		"jib_stuck":
			if changed:
				var mp2: Vector3 = (boss.get("magnet") as Node3D).global_position
				for i in int(6 * scale_n):
					var a3 := TAU * i / (6.0 * scale_n)
					FX.dust(Vector3(mp2.x, p.y, mp2.z) + Vector3(sin(a3), 0, cos(a3)) * 1.2, 3, 1.2, Vector3(sin(a3), 0.2, cos(a3)), 35.0)
	prev_state = st

func _start_steam() -> void:
	if boss == null: return
	steam_at = boss.position + Vector3(0, 0.8, 0); steam_t = 4.5 * (1.0 if scale_n >= 1.0 else 0.6)
	Snd.at("explode_small", steam_at, -3, 0.2, 0.8)

func _steam(dt: float) -> void:
	if steam_t <= 0.0: return
	steam_t -= dt; steam_cd -= dt
	if steam_cd <= 0.0:
		steam_cd = 0.14
		var o := Vector3(randf_range(-1.8, 1.8), randf_range(0.0, 1.6), randf_range(-1.8, 1.8))
		FX.puff(steam_at + o, Color(0.95, 0.97, 1.0))
		if randf() < 0.5: FX.smoke_trail(steam_at + o, 1.2)
		if randf() < 0.25: Snd.at("explode_small", steam_at, -14, 0.3, 0.9)
	if steam_t <= 0.0: FX.dust(steam_at, 8, 1.6)
