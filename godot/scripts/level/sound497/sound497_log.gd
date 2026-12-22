extends Node
## sound497 logger (`--sound497-log[=<out.tsv>]`): what Vesk's body does and what is heard for it. Runs under any play, drive or
## probe (`--traverse=all`, `--grind495-probe`, `--swing380-probe`, `--vesk278-drive`, sound497_drive.gd). Rows, t in physics seconds:
##   E  t kind floor vy speed x y z note     something Vesk's body did, read off the player each physics tick:
##        land, skid, dash, slide, ledge, vault, rail_on, rail_jump, rail_off, swing_on, swing_off
##   S  t key file db bus                    one of Vesk's own sounds started (Snd._play2 / _play3, vesksnd401's hook)
## Read with tools/sound497_sum.py.
const V := preload("res://scripts/level/vesksnd401/vesksnd401.gd")
var out := "user://sound497.tsv"
var _f: FileAccess
var _prev := {}
var _air := 0.0
var _vy := 0.0
static var inst: Node = null

func _ready() -> void:
	inst = self
	V.inst = self; V.LOG = true
	process_physics_priority = 170          # after the player and foley353
	for a in OS.get_cmdline_user_args(): if a.begins_with("--sound497-log="): out = a.substr(15)
	_f = FileAccess.open(out, FileAccess.WRITE)

func _exit_tree() -> void:
	if inst == self: inst = null
	if V.inst == self: V.inst = null
	if _f: _f.close()

static func t_now() -> float: return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)

## (vesksnd401.heard) a sound started on player p: 3D ones only right at Vesk (a bot's own landing is not his)
func heard(p: Node, key: String, c: String) -> void:
	if _f == null: return
	if p is AudioStreamPlayer3D:
		if Game.player == null or not V.is_vesk(key) and not key.begins_with("s497") or p.global_position.distance_to(Game.player.global_position) > 1.5: return
	_f.store_line("S\t%.4f\t%s\t%s\t%.1f\t%s" % [t_now(), key, c, p.volume_db, p.bus])

func mark(s: String) -> void:
	if _f: _f.store_line("M\t%.4f\t%s" % [t_now(), s])

func _ev(kind: String, note := "") -> void:
	var p = Game.player
	var v: Vector3 = p.velocity
	_f.store_line("E\t%.4f\t%s\t%s\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%s" % [t_now(), kind, Snd.director.surface() if Snd._dir() else "?", _vy, Vector2(v.x, v.z).length(),
		p.global_position.x, p.global_position.y, p.global_position.z, note])

func _physics_process(dt: float) -> void:
	V.inst = self                           # (V.LOG also brings in vesksnd401's own logger, which would take the hook)
	var p = Game.player
	if _f == null or p == null or not is_instance_valid(p): return
	var n := { g = bool(p.grounded), ride = bool(p.riding), sw = p.swing_hook != null, sl = bool(p.sliding), va = float(p.vault_dur) > 0.0,
		le = bool(p.ledge_used), da = float(p.since_dash), sk = float(p.skid_t), rc = float(p.rail_cool), at = p.global_position }
	if _prev.is_empty() or (n.at as Vector3).distance_to(_prev.at) > 3.0:      # first tick, or put somewhere by a test
		_prev = n; _air = 0.0; _vy = 0.0; return
	if n.g and not _prev.g and _air > 0.05 and not _prev.va: _ev("land", "air %.2f" % _air)
	if n.ride and not _prev.ride: _ev("rail_on")
	if _prev.ride and not n.ride: _ev("rail_jump" if p.jumps == 1 and Input.is_action_pressed("jump") else "rail_off")
	if n.sw and not _prev.sw: _ev("swing_on")
	if _prev.sw and not n.sw: _ev("swing_off")
	if n.sl and not _prev.sl: _ev("slide")
	if n.va and not _prev.va: _ev("vault")
	if n.le and not _prev.le: _ev("ledge")
	if n.da < _prev.da and n.da < 0.05: _ev("dash", "ground" if n.g else "air")
	if n.sk > _prev.sk + 0.1: _ev("skid")
	_air = 0.0 if n.g or n.ride or n.sw else _air + dt
	_vy = minf(p.velocity.y, _vy) if not n.g and not _prev.g else p.velocity.y
	_prev = n
