extends Node
## anim505 (2026-12-22): townsfolk who are switched invisible stop animating until they show again.
## The scene groups of life43 / life48 / life70 / life102 (people to rescue, the ferry's riders, watchers) are built once and
## hidden while their moment is not on. Their AnimationPlayers and skeletons still ran every frame: 22-28 of the 50-60
## players running in the level. Now a player stops when its person is hidden. When the person shows, it is moved on by the
## time it missed before that frame is drawn, so the clip is where it would have been (they only play looping clips, and
## nothing waits for one to end). The panic crowd (crowd.gd has its own rules), bots, Vesk and Dodger are not touched.
## `--no-anim505` = off, `--anim505-log` counts, `--anim505-dump` (dev, anim505_dev.gd) compares with copies that never stop; `--anim505-ab` times it.
const GROUPS := ["Life43", "Life48", "Life70", "Life102"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-anim505")
static var LOG: bool = OS.get_cmdline_user_args().has("--anim505-log")
static var AB: bool = OS.get_cmdline_user_args().has("--anim505-ab")
var t0 := 0

var clock := 0.0                # s of play (stops with the tree and follows time_scale, as the players do)
var _asleep := {}               # player's instance id -> the clock when it stopped
var stats := {people = 0, slept = 0, woke = 0}
var _t := 0.0

func _ready() -> void:
	process_priority = -1000

func _process(dt: float) -> void:
	clock += dt
	if AB: t0 = Time.get_ticks_usec()
	if _t >= 0.0:
		_t += dt
		if _t > 3.0: _t = -1.0; _find()       # (the groups are built with the level)

func _find() -> void:
	for g in GROUPS:
		var root := get_parent().get_node_or_null(g)
		if root == null: continue
		for ap in root.find_children("*", "AnimationPlayer", true, false):
			var body := ap.get_parent() as Node3D
			if body == null: continue
			stats.people += 1
			body.visibility_changed.connect(_changed.bind(ap, body))
			_changed(ap, body)
	if LOG: print("[anim505] %d people watched, %d hidden and stopped" % [stats.people, _asleep.size()])

func _changed(ap: AnimationPlayer, body: Node3D) -> void:
	if not is_instance_valid(ap) or not body.is_inside_tree(): return
	var id := ap.get_instance_id()
	if body.is_visible_in_tree():
		if not _asleep.has(id): return
		var missed: float = clock - float(_asleep[id]); _asleep.erase(id)
		ap.active = true
		if ap.is_playing() and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE: ap.advance(missed)
		stats.woke += 1
	elif ap.active and not _asleep.has(id):
		ap.active = false
		_asleep[id] = clock
		stats.slept += 1
