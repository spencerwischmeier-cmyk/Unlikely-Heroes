extends Node
## econ495 AHEAD: one small note when Vesk walks up to a kiosk with enough for something he hasn't been told about. It goes
## through the teaching queue (systems/teach.gd), so it waits for a quiet moment and is dropped if none comes.
const T496 := preload("res://scripts/level/text496/text496.gd")   # text496: wording (`--no-text496`)
const E495 := preload("res://scripts/level/econ495/econ495.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const KEY := "econ495:"            # Game.data.collected: told once per item, kept in the save
const GAP := 90.0             # s between two notes, whatever the wallet does
var _t := 0.0
var _quiet := 0.0
var _giz: Node

func _process(dt: float) -> void:
	_t += dt; _quiet -= dt
	if _t < 0.5 or _quiet > 0.0: return
	_t = 0.0
	if _giz == null: _giz = Game.main.get_node_or_null("Gizmart") if Game.main else null
	if _giz == null or Game.player == null or Game.input_locked or _giz.open_i >= 0: return
	var i := near()
	if i < 0: return
	var ids := fresh(i)
	if ids.is_empty(): return
	Teach.request("econ495_ahead", _show.bind(i), { prio = 3, ttl = 12.0, persist = false })

func near() -> int:
	var p: Vector3 = Game.player.global_position
	for i in _giz.kiosks.size():
		var f: Vector3 = _giz.kiosks[i].front
		if absf(p.y - f.y) < 3.0 and Vector2(p.x - f.x, p.z - f.z).length() < E495.AHEAD: return i
	return -1

## what this kiosk sells that the wallet covers and no note has named
func fresh(i: int) -> Array:
	return E495.wants(_giz, _giz.kiosks[i].spot.get("stock", [])).filter(func(id):
		return int(_giz._item(id).price) <= Game.nuts() and not Game.data.collected.get(KEY + id, false) and not (id == "ammo_pouch" and not E495._ammo_gun()))

func _show(i: int) -> float:
	var ids := fresh(i)
	if ids.is_empty() or near() != i or Game.hud == null: return 0.1
	for id in ids: Game.data.collected[KEY + id] = true
	_quiet = GAP
	if T496.on: Game.hud.toast(_giz._item(ids[-1]).name, "You can afford it at Gizmart now.", Color(0.55, 1.0, 0.45), 2.4); return 2.9   # (the longer names ran off the card)
	Game.hud.toast_small("GIZMART: %s IN REACH" % _giz._item(ids[-1]).name, Color(0.55, 1.0, 0.45))
	return 1.9
