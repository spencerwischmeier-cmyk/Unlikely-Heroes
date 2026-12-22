extends Node
## ride496 probe: can the player see the Tow Line lift jump back to Pier C? (with --no-title --no-cutscenes --no-capture)
##  `--ride496-log`            passive (e.g. with --setpiece-test=lift,lift_fail)
##  `--ride496-case=fall,ko`   rides the lift; past u 0.3 Vesk is dropped off the side / runs out of hull (three times each)
## Every render frame: how far the drawn lift moved beyond 20 m/s worth of travel, how black the screen was in that frame and
## the one before (Knockout's fade), and whether the lift was in the picture. A JUMP is seen when neither frame is black.
## Also how long the lift is on its way back after the respawn while the picture is up. `kocp`, `fallcp`: the respawn point is the
## checkpoint on Pier C (as in play) instead of the lift's deck.
var L: Node
var P: CharacterBody3D
var cases: Array = []
var lift: Node3D
var m := {}
var sp: Node
var ko: Node
var _last := Vector3.INF
var _tick := 0
var _black := 1.0
var seen := 0
var jumps := 0
var falls := 0
var away := 0.0
var watch := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 4000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ride496-case="): cases = Array(a.substr(15).split(","))
	Game.player_respawned.connect(func(p): _row("respawn at %s, black %.2f, u %s" % [p, _dark(), str(sp.run.get("u", "-")) if sp else "-"]))
	Game.player_downed.connect(func(): _row("downed (hull out)"))
	Game.player_fell.connect(func(): falls += 1; _row("fell, black %.2f" % _dark()))
	_run.call_deferred()

func _row(s: String) -> void: print("[ride496] t %.2f %s" % [Engine.get_physics_frames() / 120.0, s])
func _dark() -> float: return (ko.fade as ColorRect).color.a if ko and ko.get("fade") else 0.0

func _process(_dt: float) -> void:
	if lift == null or not is_instance_valid(lift): return
	var p: Vector3 = lift.get_global_transform_interpolated().origin
	var n := Engine.get_physics_frames() - _tick; _tick += n
	var dark := _dark()
	if _last != Vector3.INF:
		var d := p.distance_to(_last)
		if d > maxf(n, 1) / 120.0 * 20.0 + 0.02:
			var cam := get_viewport().get_camera_3d()
			var inv := cam != null and (cam.is_position_in_frustum(p) or cam.is_position_in_frustum(_last))
			var vis := inv and maxf(dark, _black) < 0.95
			jumps += 1; seen += int(vis)
			_row("%s lift %.2f m in one frame (%d ticks), black %.2f -> %.2f, in picture %s, Vesk %.1f m away, phase %s" % ["JUMP SEEN" if vis else "jump hidden", d, n, _black, dark, inv, P.global_position.distance_to(p), sp.run.get("phase", "-") if sp else "-"])
	if watch and maxf(dark, _black) < 0.95 and p.distance_to(L.to_global(m.a)) > 0.3: away += n / 120.0
	_last = p; _black = dark

func _until(f: Callable, secs: float) -> bool:
	for k in int(secs * 120.0):
		if f.call(): return true
		await get_tree().physics_frame
	return false

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	L = Game.level; P = Game.player
	for k in 180: await get_tree().physics_frame
	for q in L.movers: if q.id == "cargo_lift": m = q; lift = q.body
	for c in Game.main.get_children(): if "lift_m" in c and "run" in c: sp = c
	ko = Game.main.get_node_or_null("Knockout")
	if cases.is_empty(): return
	while Game.story == null or Game.story.index < 0: await get_tree().physics_frame
	await _until(func(): return false, 8.0)
	sp._goto_zone("sp_lift")
	sp._tp(m.a + Vector3(8.5, 0.45, 0), PI * 0.75)
	sp._lift_home(true); await get_tree().physics_frame
	var near := []
	for c in L.checkpoints: if (c.pos as Vector3).distance_to(m.a) < 40.0: near.append([(c.pos as Vector3).snapped(Vector3.ONE * 0.1), c.r])
	_row("checkpoints within 40 m of the lift's dock: %s" % [near])
	for cs in cases:
		for k in 3:
			sp._tp(m.a + Vector3(0, 0.45, 0), PI * 0.75)
			if not await _until(func(): return sp.run.get("phase", "") == "ride" and float(sp.run.get("u", 0.0)) > 0.3, 25.0): _row("%s %d: never got under way" % [cs, k]); continue
			var r0: int = sp.resets
			var h0: int = Game.combat.hull; var f0 := falls
			if cs.ends_with("cp"):
				for c in L.checkpoints: if absf(c.pos.x - 97.5) < 1.0 and absf(c.pos.z + 38.5) < 1.0: P.respawn_pos = c.pos
			var a0 := away
			_row("case %s %d: lift %.1f m out, respawn point %s" % [cs, k, lift.position.distance_to(m.a), P.respawn_pos])
			if cs.begins_with("fall"): P.global_position += sp._lift_side() * -6.0
			else:
				Game.combat.hull = 1; Game.combat.hurt_player(9, null, true)
			if not await _until(func(): return sp.resets > r0, 20.0): _row("%s %d: no reset" % [cs, k])
			watch = true
			await _until(func(): return false, 2.5)
			watch = false
			_row("%s %d: falls %d (hull was %d, is %d), lift still flying home in view %.2f s, jumps seen so far %d" % [cs, k, falls - f0, h0, Game.combat.hull, away - a0, seen])
	_row("done: %d jumps, %d seen" % [jumps, seen])
	get_tree().quit()
