extends Node
## find442 (`--no-find442` = off): finding a secret feels like a discovery. find290 already gave the pickup its own beat
## (chime, music sting once per 2.5 s, card, Dodger's washer/page bark, pad buzz) and reach418 measured which finds the
## routes show (many are hidden on purpose: a secret is found off the route). What was missing is the moment a find is
## first SEEN: a washer or page came into view as a small spinning shape with ten faint motes, Dodger never noticed it,
## nothing marked "you found something", and the card at the pickup said the same "LUCKY WASHER n/17" in every area.
## Existing pieces only (no new lines, sounds, HUD styles, collectibles or values):
##   SPOT    the first time a washer or page is on screen with a clear line from the lens and from Vesk's head, within
##           SPOT_R m of Vesk, it twinkles once (a small FX.sparks burst in its colour and its own light swells for a moment),
##           and Dodger turns to look at it (his existing "curious" beat, held on it). If it is still SAY_MIN m off,
##           nobody has spoken for 6 s, no banner, no fight, no cutscene and he has not said it for SAY_REST s, he says
##           his existing ping-find line ("Ooh! Something shiny nearby!"); not for a secret's washer, which has its own
##           chalk-hint line. Once per find per session.
##   CARD    after the first card, a washer's card names the area (the pause menu's area names) and how many of that
##           area's washers are found ("CARGO DOCKS  WASHERS HERE 2/3"; "ALL WASHERS HERE FOUND" on the last), so a
##           find says how many more are hidden nearby. Areas with a single washer keep the plain card.
## `--find442-log` (with `--repeat271-log=<tsv>`) adds a "spot" row into repeat271's table for every first sighting,
## with or without the fix (`--no-find442` keeps the sightings measured but does nothing on them).
const SPOT_R := 18.0
const SAY_MIN := 6.0
const SAY_REST := 90.0
const EDGE := 0.82              # on screen = inside the middle 82% of the frame (not a sliver at the edge)

static var ON: bool = not OS.get_cmdline_user_args().has("--no-find442")
var log_on := OS.get_cmdline_user_args().has("--find442-log")
var col: Node
var dodger: Node
var spotted := {}               # find node id -> true
var _tick := 0.0
var _said_t := -999.0
var stats := { spotted = 0, said = 0, looked = 0 }
var _rq := PhysicsRayQueryParameters3D.new()

var _line_t := -999.0

func _ready() -> void:
	_rq.collision_mask = 1
	Snd.line_started.connect(func(_id, _sp, _tx): _line_t = _now())

func _now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

func _process(dt: float) -> void:
	_tick += dt
	if _tick < 0.15: return
	_tick = 0.0
	if Game.main == null or Game.player == null: return
	if col == null or not is_instance_valid(col): col = Game.main.get_node_or_null("Collectibles")
	if dodger == null or not is_instance_valid(dodger): dodger = Game.main.get_node_or_null("Dodger")
	if col == null or Game.input_locked: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var head: Vector3 = Game.player.global_position + Vector3(0, 1.5, 0)
	var vs := get_viewport().get_visible_rect().size
	var space := Game.player.get_world_3d().direct_space_state
	for it in col.items:
		if not (it is Dictionary) or not is_instance_valid(it.node): continue
		var n: Node3D = it.node
		var id := n.get_instance_id()
		if spotted.has(id): continue
		var p := n.global_position
		if head.distance_to(p) > SPOT_R or not cam.is_position_in_frustum(p) or cam.is_position_behind(p): continue
		var sp := cam.unproject_position(p)
		var m := (1.0 - EDGE) * 0.5
		if sp.x < vs.x * m or sp.x > vs.x * (1.0 - m) or sp.y < vs.y * m or sp.y > vs.y * (1.0 - m): continue
		if not _clear(space, cp, p) or not _clear(space, head, p): continue
		spotted[id] = true
		stats.spotted += 1
		_spot(it, p, Game.player.global_position.distance_to(p))
		return   # one at a time

func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var dir := (b - a)
	if dir.length() < 0.6: return true
	_rq.from = a; _rq.to = b - dir.normalized() * 0.5
	_rq.exclude = [Game.player.get_rid()] if Game.player is CollisionObject3D else []
	return space.intersect_ray(_rq).is_empty()

func _spot(it: Dictionary, p: Vector3, dv: float) -> void:
	var said := false
	if ON:
		var c := Color(1, 0.85, 0.4) if it.kind == "washer" else Color(1, 0.5, 0.75)
		FX.sparks(p, c, 14, 2.2)
		for ch in (it.node as Node3D).get_children():
			if ch is OmniLight3D:
				var l := ch as OmniLight3D
				var e0 := l.light_energy
				var tw := create_tween()
				var up := 0.3 if Game.reduce_flash else 0.18     # reduce-flash: a slower swell
				tw.tween_property(l, "light_energy", e0 * 3.2, up)
				tw.tween_property(l, "light_energy", e0, 0.8)
		_look(p)
		if not str(it.id).begins_with("sec_"): said = _say(dv)   # (a secret's washer has its own chalk hint line)
	if log_on:
		var rl: Node = Game.level.get_node_or_null("Repeat271Log") if Game.level else null
		if rl: rl._row("spot", str(it.kind), str(it.id), p, "%.1f|%s|%s" % [dv, "said" if said else "-", "on" if ON else "off"])

func _look(p: Vector3) -> void:
	if dodger == null or not ("life" in dodger): return
	var life = dodger.get("life")
	if life == null or not life._ok(): return
	life.poi = p; life.poi_on = true; life.hold_t = 2.6
	life.react("curious")
	stats.looked += 1

func _say(dv: float) -> bool:
	if preload("res://scripts/level/open495/open495.gd").grounded(): return false   # open495: he is broken on the scrap pile
	if dv < SAY_MIN or _now() - _said_t < SAY_REST or _now() - _line_t < 6.0: return false
	if Game.hud and float(Game.hud.get("banner_t")) > 0.0: return false
	if Snd.talking() or not Snd.voice_queue.is_empty(): return false
	if Snd.voice_player != null and Snd.voice_player.playing: return false
	var F290 := preload("res://scripts/level/find290/find290.gd")
	if F290.fight(): return false
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(Game.player.global_position) < 30.0: return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs != null and str(cs.get("playing")) != "": return false
	if not Snd.has_voice("dodger_pingFind_1"): return false
	_said_t = _now()
	Snd.voice("dodger_pingFind_1")
	stats.said += 1
	return true

## collectibles._toast_for: the card's sub line. The first card of a kind keeps its tip; after that the area and its
## count ("CARGO DOCKS  FINDS HERE 2/3").
static func card_sub(kind: String, tip: String) -> String:
	if not ON or Game.hud == null or Game.level == null or Game.player == null: return tip
	if not Game.data.collected.get("f290:sub:%d" % tip.hash(), false): return tip   # find290 shows the tip once
	var mn: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if mn == null: mn = (Engine.get_main_loop() as SceneTree).root.find_child("Menus", true, false)
	if mn == null or not mn.has_method("_area_at"): return tip
	var here: int = mn._area_at(Game.player.global_position)
	if here < 0: return tip
	var got := 0
	var n := 0
	var spots = Game.level.get("pickup_spots")
	if not (spots is Array): return tip
	for s in spots:
		if s.get("kind", "") != kind or mn._area_at(s.pos) != here: continue
		n += 1
		if Game.is_collected(kind, s.id): got += 1
	if n <= 1: return tip
	var what := "WASHERS" if kind == "washer" else "PAGES"
	var nm: String = str(mn.FIND_AREAS[here].name)
	return "%s  ALL %s HERE FOUND" % [nm, what] if got >= n else "%s  %s HERE %d/%d" % [nm, what, got, n]

func _exit_tree() -> void:
	if log_on: print("[find442] ", stats)
