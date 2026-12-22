extends Node
## dodger496 logger (`--dodger496-log=<file>`): a timeline of Dodger's lines, body beats and the milestones, with or without
## the pass, beside any driver. Rows: s, what, detail. `hull` rows are drops to 1-2 cells, `over` the fight around Vesk ending.
## `--dodger496-stage=<calm|busy>[,names]` (with --no-title --no-cutscenes --no-capture --no-bots --liberate=all --save=<fresh>, headless
## --fixed-fps 30) stages each milestone through the game's own calls on a new save: first and second find, first and second
## side job, first and second buy, a two-hook swing, a fight survived on one hull cell, one with the hull barely scratched
## and one lost. `continue` among the names loads the save first (firsts must stay quiet). `busy`: a story line starts just before each milestone. Quits at the end. Dev only.
const F := preload("res://scripts/level/flake265/flake265.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const YARD := Vector3(0, 0, 90)
static func arg(k := "--dodger496-log=") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k): return a.substr(k.length())
	return ""

var out: FileAccess
var t := 0.0
var dg: Node
var _hull := 99
var _fight := false
var _swing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = FileAccess.open(arg(), FileAccess.WRITE)
	Snd.line_started.connect(func(id, sp, text): row("line", "%s\t%s\t%s" % [id, sp, text]))
	Game.collectible_found.connect(func(k, id): row("found", "%s:%s" % [k, id]))
	Game.player_downed.connect(func(): row("downed"))
	Game.zone_cleared.connect(func(id): row("zone_cleared", id))
	Game.item_unlocked.connect(func(id): row("unlocked", id))
	if arg("--dodger496-stage=") != "": _stage.call_deferred()

func row(what: String, detail := "") -> void:
	out.store_line("%.2f\t%s\t%s" % [t, what, detail]); out.flush()

func _process(dt: float) -> void:
	t += dt
	if dg == null or not is_instance_valid(dg):
		dg = Game.main.get_node_or_null("Dodger") if Game.main else null
		if dg != null: dg.reacted.connect(func(k, _at): row("beat", k))
	if Game.player == null or Game.combat == null: return
	var h: int = Game.combat.hull
	if h != _hull and h <= 2: row("hull", str(h))
	_hull = h
	var f := V176.fight_on()
	if _fight and not f: row("over", "hull %d" % h)
	_fight = f
	var s: bool = Game.player.swing_hook != null
	if s and not _swing: row("swing")
	_swing = s

# ------------------------------------------------------------------ the staged milestones
func _secs(s: float) -> bool: return await F.wait(self, s, true)      # (game time, also while the shop has the game paused)

func _at(p: Vector3) -> void:
	var pl: CharacterBody3D = Game.player
	pl.swing_hook = null; pl.riding = false
	pl.global_position = p + Vector3(0, 0.3, 0); pl.velocity = Vector3.ZERO; pl.respawn_pos = pl.global_position
	dg.drone.global_position = p + Vector3(0.8, 2.0, 0)

func _stage() -> void:
	var how := arg("--dodger496-stage=").split(",")
	var busy := how[0] == "busy"
	if not await _secs(10.0): return
	if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
	dg.state = "follow"
	if "continue" in how: Game.load_save()
	var col: Node = Game.main.get_node("Collectibles")
	var jobs: Node = Game.main.get_node("SideJobs")
	var shop: Node = Game.main.get_node("Gizmart")
	for m in ["find_1", "find_2", "job_1", "job_2", "buy_1", "buy_2", "chain_1", "chain_2", "escape", "scratch", "knockout"]:
		if how.size() > 1 and not m in how: continue
		if m.begins_with("find"):
			for it in col.items:
				if it is Dictionary and it.kind == "washer" and is_instance_valid(it.node): _at(it.node.global_position + Vector3(6, 0, 0)); break
		elif not m.begins_with("chain"): _at(YARD)
		if not await _secs(6.0): return
		if busy: Snd.voice("s30_out_1"); await _secs(0.5)
		row("stage", m)
		match m:
			"find_1", "find_2":
				for it in col.items:
					if it is Dictionary and it.kind == "washer" and is_instance_valid(it.node): _at(it.node.global_position - Vector3(0, 0.8, 0)); break
			"job_1", "job_2":
				var id := "sprint" if m == "job_1" else "stamps"
				var r: Dictionary = jobs.record(id); r.done = true; jobs._set_record(id, r)
				jobs._pay(id, true, false)
			"buy_1", "buy_2":
				Game.add_nuts(5000)
				shop._open(0); await _secs(0.5)
				shop._buy("scatter_bloom" if m == "buy_1" else "spring_coil"); await _secs(5.0)
				shop._close(); row("shop_closed")
			"chain_1", "chain_2": await _swing_route(Game.level.hooks[0], Game.level.hooks[1])
			"escape", "scratch", "knockout":
				var c: Node = Game.combat
				c.hull = c.max_hull
				var b: Node = Game.main.spawn_bot("roller", YARD + Vector3(6, 0, -4))
				await _secs(1.2)
				row("bot", "%s fight %s" % [is_instance_valid(b) and not b.dead, V176.fight_on()])
				c.hull = 3 if m != "scratch" else c.max_hull
				c.hurt_player(2 if m != "scratch" else 1, null, true)
				await _secs(1.5)
				if m == "knockout": c.hurt_player(2, null, true); await _secs(4.0)
				if is_instance_valid(b) and not b.dead: b.die(true)
				row("bot_down")
		await _secs(22.0)
		if m == "escape" or m == "scratch" or m == "knockout": Game.combat.hull = Game.combat.max_hull
	row("done")
	print("[dodger496] stage done")
	get_tree().quit()

## the two hooks of a route, one after the other, then the ground
func _swing_route(a: Node3D, b: Node3D) -> void:
	var pl: CharacterBody3D = Game.player
	var dir := (b.global_position - a.global_position); dir.y = 0; dir = dir.normalized()
	_at(a.global_position - dir * 7.0 - Vector3(0, 6, 0)); pl.velocity = dir * 7.0
	pl._start_swing(a)
	for i in 120:
		if pl.swing_hook == null: break
		await F.frame(self, true)
	pl._start_swing(b)
	for i in 120:
		if pl.swing_hook == null: break
		await F.frame(self, true)
	for i in 60:
		if pl.grounded: return
		await F.frame(self, true)
	_at(YARD)
