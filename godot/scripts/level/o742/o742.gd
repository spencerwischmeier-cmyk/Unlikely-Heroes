extends Node
## o742 (2026-12-23, PC only, `--no-o742` = off): records of things that are gone are let go during play.
## A 60-minute free roam after the boss (manager/o742/report.md) is flat in nodes and nearly flat in memory, but a few passes keep a
## record per instance id and never drop it when that thing is freed: occl363 gains about 45 numbers a minute (one record per one-shot
## sound), the others a few. soak258_drop.gd does the same clean-up, but only when a level starts, so one long session never got it.
## Ids are never used again, so a record of a freed object can never be asked for. Once every EVERY seconds the lists are gone
## through, STEP keys a frame. `--o742-log` prints each round.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o742") and Device.tier() == "pc"
## script -> its dictionaries keyed by instance id alone (the nodes stand right under the level)
const LISTS := {
	"res://scripts/level/occl363/occl363.gd": ["st", "_heard"],
	"res://scripts/level/emit347/emit347.gd": ["_ride", "_phased"],
	"res://scripts/level/vfix498/vfix498.gd": ["_ends"],
	"res://scripts/level/citlook497/citlook497.gd": ["_seen"],
	"res://scripts/level/anim505/anim505.gd": ["_asleep"],
	"res://scripts/level/mix233/mix233.gd": ["_state"],
	"res://scripts/level/crowd488/crowd488.gd": ["_last", "_done_ids"],
	"res://scripts/level/foes205/foes205.gd": ["_last"],
	"res://scripts/level/eground328/eground328.gd": ["parts"],
}
const EVERY := 60.0
const STEP := 200

var _t := EVERY
var _todo: Array = []          # [dictionary, its name] still to go through this round
var _keys: Array = []          # what is left of the first one's keys
var _gone := {}                # name -> records dropped this round (log)
var _log := OS.get_cmdline_user_args().has("--o742-log")

func _process(dt: float) -> void:
	if _todo.is_empty():
		_t -= dt
		if _t > 0.0: return
		_t = EVERY; _gone.clear()
		for n in get_parent().get_children():
			var s: Script = n.get_script()
			if s == null or not LISTS.has(s.resource_path): continue
			for v in LISTS[s.resource_path]:
				if n.get(v) is Dictionary: _todo.append([n.get(v), s.resource_path.get_file().get_basename() + "." + v])
		if not _todo.is_empty(): _keys = _todo[0][0].keys()
		return
	var d: Dictionary = _todo[0][0]
	for i in mini(STEP, _keys.size()):
		var id = _keys.pop_back()
		if id is int and not is_instance_id_valid(id) and d.erase(id): _gone[_todo[0][1]] = int(_gone.get(_todo[0][1], 0)) + 1
	if not _keys.is_empty(): return
	if _log: print("[o742] %s: %d left, %d dropped" % [_todo[0][1], d.size(), _gone.get(_todo[0][1], 0)])
	_todo.pop_front()
	if not _todo.is_empty(): _keys = _todo[0][0].keys()
