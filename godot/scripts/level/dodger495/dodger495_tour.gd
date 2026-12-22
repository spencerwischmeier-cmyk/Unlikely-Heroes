extends Node
## dodger495 tour (`--dodger495-tour=<all|1,5,9,...>`, with --no-title --no-cutscenes --no-capture --no-bots --liberate=all
## --save=<fresh> --dodger495-log=<file>, headless --fixed-fps 30): free roam the way a person strolls. From each checkpoint
## of the level Vesk runs RUN s with the camera behind him, bending his way toward the open floor (never off an edge),
## with a jump or a double jump every few seconds, then stands IDLE s with a slow look round. Seeded per checkpoint and
## Dodger can't touch Vesk, so runs with and without the pass play the same walk. Dev only.
const F := preload("res://scripts/level/flake265/flake265.gd")
const RUN := 16.0
const IDLE := 11.0
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger495-tour="): return a.substr(17)
	return ""

var rng := RandomNumberGenerator.new()
var _rq := PhysicsRayQueryParameters3D.new()

func _ready() -> void: _go.call_deferred()

func _hold(a: String, v: bool) -> void:
	if v and not Input.is_action_pressed(a): Input.action_press(a)
	elif not v and Input.is_action_pressed(a): Input.action_release(a)

## metres of open, level-ish floor from `from` along `yaw`
func _open(sp: PhysicsDirectSpaceState3D, from: Vector3, yaw: float) -> float:
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	_rq.from = from + Vector3(0, 0.9, 0); _rq.to = _rq.from + dir * 14.0
	var h := sp.intersect_ray(_rq)
	var far := 14.0 if h.is_empty() else _rq.from.distance_to(h.position)
	var y := from.y
	for i in 6:
		var s := 1.5 + i * 2.0
		if s > far: return far
		var q := from + dir * s
		_rq.from = Vector3(q.x, y + 1.2, q.z); _rq.to = Vector3(q.x, y - 1.3, q.z)
		var g := sp.intersect_ray(_rq)
		if g.is_empty(): return s - 1.5
		y = g.position.y
	return far

func _go() -> void:
	for i in 300:
		if not await F.frame(self, true): return
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await F.frame(self, true): return
	if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
	var dg: Node = Game.main.get_node("Dodger"); dg.state = "follow"
	var p: CharacterBody3D = Game.player
	_rq.collision_mask = 1; _rq.exclude = [p.get_rid()]
	var only := arg()
	var gdt := 1.0 / Engine.physics_ticks_per_second
	var si := 0
	for cp in Game.level.checkpoints:
		si += 1
		if only != "all" and not str(si) in only.split(","): continue
		rng.seed = 49500 + si
		var at: Vector3 = cp.pos
		p.global_position = at + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO; p.respawn_pos = at
		dg.drone.global_position = at + Vector3(0, 2.0, 0)
		Game.input_locked = false
		var yaw := rng.randf() * TAU
		var t := 0.0; var pick := 0.0; var jump := 2.0; var jt := -1.0
		while t < RUN + IDLE:
			if not await F.frame(self, true): return
			t += gdt
			if Game.combat: Game.combat.hull = Game.combat.max_hull
			if t < RUN:
				pick -= gdt
				if pick <= 0.0 and p.grounded:
					pick = 0.25
					var sp := p.get_world_3d().direct_space_state
					var best := yaw; var bs := -INF
					for k in 13:
						var y2 := yaw + (k - 6) * PI / 6.0
						var o := minf(_open(sp, p.global_position, y2), 11.0)
						var sc := o - absf(k - 6) * 0.9 + rng.randf() * 0.6
						if sc > bs: bs = sc; best = y2
					yaw = best
					_hold("move_forward", _open(sp, p.global_position, Game.cam.yaw) > 1.0)
				Game.cam.yaw = lerp_angle(Game.cam.yaw, yaw, 1.0 - exp(-3.5 * gdt))
				jump -= gdt
				if jump <= 0.0 and jt < 0.0 and p.grounded and _open(p.get_world_3d().direct_space_state, p.global_position, Game.cam.yaw) > 9.0:
					jump = rng.randf_range(2.5, 5.0); jt = 0.0
				if jt >= 0.0:
					jt += gdt
					_hold("jump", jt < 0.12 or (jt > 0.3 and jt < 0.42 and si % 2 == 0))      # a double jump at every other stop
					if jt > 0.5: jt = -1.0
			else:
				_hold("move_forward", false); _hold("jump", false)
				Game.cam.yaw += sin((t - RUN) * 0.8) * 0.5 * gdt
	for a in ["move_forward", "jump"]: _hold(a, false)
	print("[dodger495] tour done")
	get_tree().quit()
