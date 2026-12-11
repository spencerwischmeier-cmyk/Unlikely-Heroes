extends Node
## boss198 `--boss198-log`: which Crane Bot attack each hit on Vesk came from, how much hull it took, and whether
## where it came from was on screen. Prints "[boss198] hit ..." per hit and a "[boss198] tally" line at exit.

var spray_t := -99.0          # last time the boss was in its rivet fan
var spray_seen := true        # was the cab on screen in the fan's last frame (when it fired)
var pending := {}             # the hit being reported (filled by player_hurt, finished by player_hit_from)
var tally := {}               # attack -> [hits, hull]
var dmg_before := 0

func _ready() -> void:
	Game.player_hurt.connect(_on_hurt)
	Game.player_hit_from.connect(_on_from)

func _boss() -> Node:
	return get_tree().get_first_node_in_group("boss")

func _physics_process(_dt: float) -> void:
	var b := _boss()
	if b and String(b.get("state")) == "spray":
		spray_t = _now()
		var cam := get_viewport().get_camera_3d()
		spray_seen = cam != null and cam.is_position_in_frustum(b.call("center"))

func _now() -> float: return Time.get_ticks_msec() / 1000.0

func _on_hurt(h: int) -> void:
	var b := _boss()
	var lost: int = Game.combat.dmg_taken - dmg_before if Game.combat else 1
	if Game.combat: dmg_before = Game.combat.dmg_taken
	var src := "?"
	for f in get_stack():
		var s := String(f.source).get_file()
		if s in ["boss198_log.gd", "combat.gd", "game.gd"] and not (s == "combat.gd" and String(f.function) == "_physics_process"): continue
		src = "%s:%s" % [s, f.function]; break
	var atk := src
	if src.begins_with("cranebot.gd:_magnet_slam"): atk = "slam"
	elif src.begins_with("cranebot.gd:_sweep_hit"): atk = "sweep"
	elif src.begins_with("cranebot.gd:_intro"): atk = "intro drop"
	elif src.begins_with("cranebot.gd"): atk = "quake ring"
	elif src.begins_with("combat.gd:_physics_process"): atk = "rivet fan" if _now() - spray_t < 3.0 else "bot shot"
	elif src.begins_with("enemy_roller"): atk = "roller blast"
	elif src.begins_with("magnet_crate"): atk = "crate"
	elif src.begins_with("crane_polish"): atk = "live deck"
	elif src.begins_with("crane_finale"): atk = "finale kit"
	elif src.begins_with("yard_life"): atk = "crate drop"
	if atk == "rivet fan": atk = "rivet fan (cab %s)" % ("on screen" if spray_seen else "OFF screen")
	pending = { atk = atk, lost = lost, state = String(b.get("state")) if b else "-", phase = int(b.get("phase")) if b else 0, seen = "?" }
	call_deferred("_report")

func _on_from(pos: Vector3) -> void:
	if pending.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	pending.seen = str(cam != null and cam.is_position_in_frustum(pos))

func _report() -> void:
	if pending.is_empty(): return
	var p := pending; pending = {}
	var e: Array = tally.get(p.atk, [0, 0]); e[0] += 1; e[1] += p.lost; tally[p.atk] = e
	print("[boss198] hit %s lost %d state %s phase %d from-on-screen %s" % [p.atk, p.lost, p.state, p.phase, p.seen])

func _exit_tree() -> void:
	print("[boss198] tally ", tally)
