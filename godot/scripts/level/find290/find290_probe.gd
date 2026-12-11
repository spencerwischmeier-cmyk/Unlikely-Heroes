extends Node
## find290 probe (`--find290-log[=out]`, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>): the collection beat of
## each find type, as the player gets it. Each scenario picks the find up (washer, page, secret cache, side-job gold washer), then
## watches 6 s and lists, with the time since the pickup: sounds started (Snd pools), music stings, voice lines, toast cards that
## appeared, the counter pop and the camera shake. Scenarios: calm, a story line already playing, mid fight, and two finds in a row.
## Prints "[find290]" lines and writes them to out, then quits.
const WINDOW := 6.0

var out := ""
var col: Node
var jobs: Node
var sc := -1
var t0 := 0.0
var t := 0.0
var ev: Array = []
var _snd := {}
var _tseen := {}
var _wait := 2.5
var running := false
var lines: Array = []
var _sting_on := false
var _shake_peak := 0.0
var _voice_sig: Callable
var SCEN := [
	["washer calm", "washer", "w3", ""], ["washer, story line playing", "washer", "w2", "line"], ["washer mid fight", "washer", "w1", "fight"],
	["page calm", "page", "p1", ""], ["page, story line playing", "page", "p1", "line"],
	["secret cache + the washer on it, calm", "washer", "sec_sign", ""], ["secret cache + washer, mid fight", "washer", "sec_pop", "fight"],
	["washer calm, collect-line cooldown cleared", "washer", "w_gd1", "l61"],
	["side-job gold washer", "job", "sprint", ""], ["two washers 1.5 s apart", "washer2", "yard_w1", ""],
	["washer right after a Dodger line (collect line pending)", "washer", "dw1", "bark"],
]

func _ready() -> void:
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--find290-log="): out = a.get_slice("=", 1)
	Snd.line_started.connect(func(id, sp, tx): if running: _ev("voice %s (%s) \"%s\"" % [id, sp, str(tx).left(48)]))
	Game.collectible_found.connect(func(k, id): if running: _ev("found %s:%s" % [k, id]))

func _ev(s: String) -> void:
	ev.append("%5.2f  %s" % [t - t0, s]); 

func _row(s: String) -> void:
	lines.append(s); print("[find290] ", s)

func _hud93() -> Node:
	return Game.hud.h93 if Game.hud and "h93" in Game.hud else null

func _physics_process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	t += dt
	_wait -= dt
	if running:
		_watch()
		if t - t0 > WINDOW: _finish()
		return
	if _wait > 0.0: return
	if sc < 0:
		col = Game.main.get_node_or_null("Collectibles")
		for c in Game.main.get_children() + Game.level.get_children():
			if c.get_script() and (c.get_script() as Script).resource_path.ends_with("side_jobs.gd"): jobs = c
		Game.complete("yard"); Game.complete("dodger_launch")
		var g := Game.main.get_node_or_null("Lines61")
		_row("start: Collectibles %s, side jobs %s, items %d" % [col != null, jobs != null, col.items.size() if col else -1])
	sc += 1
	if sc >= SCEN.size(): _done(); return
	_begin(SCEN[sc])

func _item(kind: String, id: String) -> Dictionary:
	for it in col.items:
		if it.kind == kind and it.id == id and is_instance_valid(it.node): return it
	return {}

func _begin(s: Array) -> void:
	ev.clear(); _snd.clear(); _tseen.clear(); _shake_peak = 0.0
	for c in Game.hud.toast_box.get_children(): c.queue_free()
	if Snd.voice_player: Snd.voice_player.stop()
	Snd.voice_queue.clear()
	var p: Node3D = Game.player
	var kind: String = s[1]; var id: String = s[2]; var pre: String = s[3]
	var h := _hud93()
	if pre == "fight" and h: h.combat_t = h.t
	if pre == "l61":
		var L61 = preload("res://scripts/systems/lines61.gd").inst
		if L61: L61.next_ok = {}; L61.chat_ok = {1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0}
	if pre == "line": Snd.voice("dock_intro_1", true)
	if pre == "bark": Snd.voice("dodger_washer_1", true) if Snd.has_voice("dodger_washer_1") else null
	t0 = t; running = true
	_row("--- %s" % s[0])
	var pk := kind.trim_suffix("2")
	match kind:
		"washer", "page", "washer2":
			if kind == "page" and _item("page", "p1").is_empty():
				for sp in Game.level.pickup_spots: if sp.kind == "page": col._spawn("page", "p1", sp.pos)
			var it := _item(pk, id)
			if it.is_empty(): _row("   (no item %s:%s)" % [pk, id]); running = false; return
			p.global_position = it.node.global_position + Vector3(0, -0.8, 0); p.velocity = Vector3.ZERO
			if kind == "washer2":
				get_tree().create_timer(1.5).timeout.connect(func():
					var i2 := _item("washer", "w_gd2")
					if not i2.is_empty(): p.global_position = i2.node.global_position + Vector3(0, -0.8, 0); p.velocity = Vector3.ZERO)
		"cache":
			var live: Node = null
			for n in Game.main.find_children("*", "Node", true, false): if n.get("caches") is Array and not (n.get("caches") as Array).is_empty(): live = n
			if live == null:
				_row("   (no cache node)"); running = false; return
			for c in live.caches: if c.id == id: p.global_position = c.pos + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO; _row("   cache at %s open=%s" % [c.pos, c.open])
		"job":
			if jobs == null: _row("   (no jobs node)"); running = false; return
			jobs._pay(id, true, true)

func _watch() -> void:
	for arr in [Snd.get("pool"), Snd.get("pool3")]:
		for pl in arr:
			var pid: int = pl.get_instance_id()
			var on: bool = pl.playing and pl.get_playback_position() < 0.06
			if on and not _snd.get(pid, false): _ev("sound %s" % str(pl.get_meta("n", "?")))
			_snd[pid] = on
	var sp: AudioStreamPlayer = Snd.sting_player
	if sp:
		var on2: bool = sp.playing and sp.get_playback_position() < 0.1
		if on2 and not _sting_on: _ev("sting %s" % sp.stream.resource_path.get_file())
		_sting_on = on2
	for c in Game.hud.toast_box.get_children():
		if c.is_queued_for_deletion() or _tseen.has(c.get_instance_id()): continue
		_tseen[c.get_instance_id()] = true
		var d: Dictionary = c.get_meta("d", {})
		_ev("toast \"%s\" / \"%s\"" % [d.get("title", ""), d.get("sub", "")])
	if Game.hud.collect_pop > 0.95 and not _tseen.has("pop"): _tseen["pop"] = true; _ev("counter pop")
	var cam = Game.cam
	if cam and "shake" in cam and float(cam.shake) > _shake_peak + 0.05: _shake_peak = cam.shake; _ev("camera shake %.2f" % _shake_peak)

func _finish() -> void:
	running = false
	if ev.is_empty(): _row("   (nothing)")
	for e in ev: _row("   " + e)
	var h := _hud93()
	if h: _row("   queue left: %d" % h.queue.size())
	_wait = 3.0

func _done() -> void:
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n"); f.close()
	get_tree().quit()
