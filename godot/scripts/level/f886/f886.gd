extends RefCounted
## f886 (2026-12-23): two things in the same moment. A cutscene that starts while something else has the screen used to play
## underneath it: under the pause menu (the outro starts 4 s after the Crane Bot falls, paused or not), under the shop, or behind
## a knockout's black, and a second scene asked for during a first one never played, with the story waiting for it for good.
## Now the scene waits until the screen is free. A set piece's camera look can no longer take the picture from a scene or hand
## Vesk back during it, and a knockout in a scene's first moments is patched up out of sight. `--no-f886` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-f886")

static func _node(n: String) -> Node:
	return Game.main.get_node_or_null(n) if Game.main else null

## a cutscene has the screen (from its first dip to black to its end)
static func scene() -> bool:
	if not ON: return false
	var c := _node("Cutscenes")
	return c != null and str(c.get("playing")) != ""

static func _taken(c: Node, id: String) -> bool:
	if c.playing != "": return c.playing != id
	var m := _node("Menus"); var g := _node("Gizmart"); var k := _node("Knockout")
	if m and c.get_tree().paused and not str(m.state) in ["", "title"]: return true
	return (g != null and int(g.open_i) >= 0) or (k != null and bool(k.busy))

## cutscenes.gd: true = the screen is taken, the scene starts by itself once it is free
static func hold(c: Node, id: String) -> bool:
	if not ON or not _taken(c, id): return false
	_later(c, id)
	return true

static func _later(c: Node, id: String) -> void:
	while _taken(c, id) or c.get_tree().paused:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(c): return
	c._on_started(id)

## knockout.gd: a knockout as a scene begins: a full hull at the checkpoint once the scene covers the picture, no fade of its own
static func patch_up(n: Node) -> void:
	var c := _node("Cutscenes")
	while scene() and c.scene == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(n): return
	if Game.combat: Game.combat.revive()
