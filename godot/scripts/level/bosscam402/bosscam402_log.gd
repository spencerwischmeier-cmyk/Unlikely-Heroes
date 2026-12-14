extends Node
## bosscam402 logger (beta pass 52 fix-back: in the boss fight the camera pulled in until Vesk's back filled the lens):
## `--bosscam402-log=<file>` with a boss run (--no-title --save=x --enemy-test=zone --story-from=yard --et-bot
## --no-cutscenes --et-secs=...). Every frame after the camera rig: the boom length, the lens-to-Vesk distance, and who
## shortened it: cam331's big-bot cap (with the bot), the world (a cast along the arm), or another limiter.
## CLOSE lines for every frame under CLOSE_M; SUM at the end (min, frames under 1.5/1.8/2.2 m, by cause).
const CLOSE_M := 2.0
var out := ""
var f: FileAccess
var t := 0.0
var n := 0
var under := {"1.5": 0, "1.8": 0, "2.2": 0}
var by := {}
var dmin := INF
var low := 0           # frames the lens is under LOW_M above the floor below it (pass 53: floor-level drop by a roller)
var near_bot := 0      # frames a bot is within BOT_M of the lens (pass 53: a roller right at the lens)
var bmin := INF
var hmin := INF
const LOW_M := 0.7
const BOT_M := 1.0
var _q := PhysicsShapeQueryParameters3D.new()

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--bosscam402-log"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	for a in OS.get_cmdline_user_args(): if a.begins_with("--bosscam402-log="): out = a.substr(17)
	if out == "": out = "user://bosscam402.log"
	f = FileAccess.open(out, FileAccess.WRITE)
	var s := SphereShape3D.new(); s.radius = 0.16; _q.shape = s; _q.collision_mask = 1

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _process(dt: float) -> void:
	t += dt
	var rig = Game.cam
	if rig == null or not is_instance_valid(rig) or Game.player == null or not is_instance_valid(Game.player): return
	if get_tree().paused or Game.input_locked: return
	var arm: SpringArm3D = rig.arm
	var L := arm.spring_length
	var vesk: Vector3 = Game.player.global_position + Vector3(0, 1.2, 0)
	var lens: Vector3 = rig.camera.global_position
	var d := lens.distance_to(vesk)
	n += 1
	dmin = minf(dmin, d)
	for k in under: if d < float(k): under[k] += 1
	var rq := PhysicsRayQueryParameters3D.create(lens, lens + Vector3(0, -6, 0)); rq.collision_mask = 1
	rq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var hh := (rig as Node3D).get_world_3d().direct_space_state.intersect_ray(rq)
	var lh: float = lens.y - (hh.position as Vector3).y if hh else 6.0
	hmin = minf(hmin, lh)
	var bd := 1e9; var bn := ""
	for e in get_tree().get_nodes_in_group("targets"):
		if e is Node3D and e.get("dead") != true:
			var c: Vector3 = (e as Node3D).global_position + Vector3(0, 0.5, 0)
			var dd := c.distance_to(lens)
			if dd < bd: bd = dd; bn = String((e as Node).name)
	bmin = minf(bmin, bd)
	if lh < LOW_M:
		low += 1
		_w("LOW t %.2f lens %.2f m above floor (%s), %.2f m above Vesk's feet, %.2f m from Vesk, boom %.2f pitch %.2f nearest bot %s %.2f m" % [t, lh, String((hh.collider as Node).name) if hh and hh.collider is Node else "-", lens.y - Game.player.global_position.y, d, L, rig.pitch_node.rotation.x, bn, bd])
	if bd < BOT_M:
		near_bot += 1
		_w("BOT t %.2f %s %.2f m from the lens, lens %.2f m from Vesk, boom %.2f" % [t, bn, bd, d, L])
	if d >= CLOSE_M: return
	var C := preload("res://scripts/level/cam331/cam331.gd")
	var cause := "other"
	var who := ""
	if C._cap < INF and absf(L - C._cap) < 0.06:
		cause = "cam331"
		var best := 1e9
		for e in get_tree().get_nodes_in_group("targets"):
			if e is Node3D and not (e as Node).is_in_group("boss"):
				var dd: float = (e as Node3D).global_position.distance_to(lens)
				if dd < best: best = dd; who = "%s(%s) %.1f m" % [(e as Node).name, (e as Node).get_class(), dd]
	else:
		var from := arm.global_position
		var dir := arm.global_basis.z
		_q.transform = Transform3D(Basis(), from); _q.motion = dir * 4.5
		var ex: Array[RID] = [(Game.player as CollisionObject3D).get_rid()]
		for b in get_tree().get_nodes_in_group("targets"): if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
		_q.exclude = ex
		var r: PackedFloat32Array = (rig as Node3D).get_world_3d().direct_space_state.cast_motion(_q)
		var free: float = 4.5 * (r[0] if r.size() > 0 else 1.0)
		if free < L + 0.4: cause = "world"
	var back: Vector3 = arm.global_basis.z; back.y = 0.0; back = back.normalized()
	var off: Vector3 = Game.player.global_position - (rig as Node3D).global_position
	var behind := Vector3(off.x, 0, off.z).dot(back)     # > 0: Vesk is behind the pivot, toward the lens
	var pv: Vector3 = Game.player.velocity if "velocity" in Game.player else Vector3.ZERO
	who += " behind-pivot %.2f dy %.2f vesk-speed %.1f gnd %s" % [behind, off.y, Vector3(pv.x, 0, pv.z).length(), str(Game.player.get("grounded"))]
	by[cause] = int(by.get(cause, 0)) + 1
	_w("CLOSE t %.2f lens %.2f m boom %.2f cap331 %s cause %s %s pitch %.2f" % [t, d, L, ("%.2f" % C._cap) if C._cap < INF else "-", cause, who, rig.pitch_node.rotation.x])

func _exit_tree() -> void:
	var B := preload("res://scripts/level/bosscam402/bosscam402.gd")
	_w("SUM held %d " % B.held + "frames %d lens min %.2f m under1.5 %d under1.8 %d under2.2 %d close-by-cause %s low %d (min %.2f m) bot-at-lens %d (min %.2f m)" % [n, dmin, under["1.5"], under["1.8"], under["2.2"], by, low, hmin, near_bot, bmin])
