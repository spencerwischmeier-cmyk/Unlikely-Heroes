extends Node
## l1082 test, on a copy of a finished save: `--auto-continue --no-cutscenes --save=<copy> --l1082-test`, in real time. With `--no-l1082`
## the FAIL rows show what was wrong.
const L := preload("res://scripts/level/l1082/l1082.gd")
const V498 := preload("res://scripts/level/voice498/voice498.gd")
const L858 := preload("res://scripts/level/l858/l858.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const L978 := preload("res://scripts/level/l978/l978.gd")
const L61 := preload("res://scripts/systems/lines61.gd")
var _fails := 0
var _heard: Array = []

func _ready() -> void: _go.call_deferred()

func _row(what: String, ok: bool, more := "") -> void:
	if not ok: _fails += 1
	print("[l1082-test] ", "PASS " if ok else "FAIL ", what, "" if more == "" else " (%s)" % more)

func _go() -> void:
	while V498._roam() == null: await get_tree().process_frame
	await get_tree().create_timer(15.0).timeout
	# FIT: 200 picks of each set
	var talk: Dictionary = {}
	for i in 200:
		var e: Array = L61.inst._pick("idle", ""); talk[e[1][0]] = true
		var u: Array = L61.inst.used.get("idle", []); u.append(e[0]); L61.inst.used["idle"] = u
	_row("quiet talk leaves out Grudd's bots", not talk.has("l61_idle_5_1"), "%d exchanges in turn" % talk.size())
	_row("the other six are still told", talk.size() >= 6)
	L61.inst.used.erase("idle")
	for s in [["vesk", "hurt", "vesk_hurt_5"], ["gizmart", "poor", "gizmart_poor_1"]]:
		_heard.clear()
		for i in 14: await _bark(s[0], s[1])
		_row("%s %s: %s is not said" % s, not _heard.has(s[2]), "%d said" % _heard.size())
		_row("%s %s still speaks" % [s[0], s[1]], _heard.size() >= 6)
	for id in ["dodger_hurt_3", "l61_worry_2_1", "vesk_hurt_5"]: _row("%s is held back" % id, L.untrue(id))
	for id in ["dodger_ping_1", "l61_worry_1_1", "vesk_hurt_1", "l61_idle_1_1"]: _row("%s may be said" % id, not L.untrue(id))
	var b := Node3D.new(); b.add_to_group("bots"); add_child(b); b.global_position = Game.player.global_position + Vector3(8, 0, 0)
	_row("with a bot near \"Watch it, tin can!\" is back", not L.untrue("vesk_hurt_5")); b.free()
	# END: nobody takes the citizen to be done while the voice is still going
	var lib: Node = L978._voice.get_parent() if is_instance_valid(L978._voice) else Game.main.find_child("Liberation", true, false)
	if lib == null: lib = Game.level.find_child("Liberation", true, false)
	Snd.voice_queue.clear(); Snd.voice_player.stop()
	while lib.voice.playing or L858.citizen_talks(): await get_tree().process_frame
	lib.voice_cd = 60.0
	lib._say({ pos = Game.player.global_position, species = "bird" }, "lib_bird_tip_plaza"); lib.voice.pitch_scale = 0.9
	var early := 0; var n := 0
	while lib.voice.playing:
		n += 1
		if not L858.citizen_talks(): early += 1
		await get_tree().process_frame
	_row("a citizen counts as talking to the last word", early == 0 and n > 10, "%d of %d frames too early" % [early, n])
	_row("and no longer", not L858.citizen_talks())
	print("[l1082-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails); get_tree().quit()

## one bark with every rest over; the line that was let through goes into _heard
func _bark(who: String, kind: String) -> void:
	var set_ := who + "_" + kind
	Snd._ensure_voice(); Snd.voice_queue.clear(); Snd.voice_player.stop(); Snd._bark_t.erase(set_); Snd._bark_last.erase(set_)
	V176._until = -99.0; V176._last_start.clear(); V176._hist.clear(); V176._world_t.erase("amb_until")     # its limit on talk per minute
	for id in Snd.script_lines: if id.begins_with(set_ + "_"): preload("res://scripts/level/repeat271/repeat271.gd")._heard.erase(id)
	Snd.bark(who, kind)
	if Snd._bark_last.has(set_): _heard.append(Snd._bark_last[set_])
	await get_tree().process_frame
