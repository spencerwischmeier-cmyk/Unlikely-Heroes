extends Node
## dodger496 (`--no-dodger496` = off): Dodger notices the player's firsts and close calls. Measured before (dodger496_log.gd,
## `--dodger496-stage`): the first side job, the first thing bought and a fight survived on the last hull cell got nothing
## from him; the first find sounded like every other find. Report: manager/dodger496/.
##   FIRST FIND   the first washer or page of the save: its own line in place of the ordinary find bark
##   FIRST JOB    the first side job cleared: a cheer at once, then a line
##   FIRST BUY    the first thing bought from Gizmart: a cheer when the shop closes, then a line
##   ESCAPE       a fight that ends within RECENT s of hull 1-2, with no knockout: a happy twirl, then a line
##   CHAIN        CHAIN+ swings without touching down (every swing route of level 1 has two hooks): dodger495 cheers at the
##                landing; the line is added here
## Every line goes through lines61's scheduler (never over anyone, after the story's lines, dropped when it is late) with a
## hop and a look at Vesk as it starts. Firsts are said once per save, and not at all in a save that already had one;
## escapes and chains rest for minutes (lines61.CATS). The boss fight is the story's. Never his eye colour.
## Hooks: collectibles._pickup, side_jobs._pay, gizmart._buy / _buy_mod, dodger's lines in audio/voice/lines61.json.
const Lines := preload("res://scripts/systems/lines61.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const B388 := preload("res://scripts/level/bark388/bark388.gd")
const LOW := 2                   # hull cells that count as nearly gone (the low-hull call-outs use the same)
const RECENT := 12.0             # s: patched up longer ago than this, the fight's end was not a close call
const OVER := 1.5                # s with no bot about before a fight is over
const CHAIN := 2
static var ON: bool = not OS.get_cmdline_user_args().has("--no-dodger496")
static var inst: Node = null

var t := 0.0
var low_at := -99.0              # last moment of this fight with the hull nearly gone
var _over := 0.0
var _poll := 0.0
var _chain := 0
var _swing := false
var _bought := false             # the first buy, said when the shop closes
var stats := {}                  # milestone -> times noticed (the logger prints them)

func _ready() -> void:
	inst = self
	Snd.line_started.connect(_on_line)
	Game.player_hurt.connect(_on_hurt)
	Game.player_downed.connect(func(): low_at = -99.0)
	Game.player_fell.connect(func(): _chain = 0)
	Game.boss_started.connect(func(_n): low_at = -99.0)

func _exit_tree() -> void:
	if inst == self: inst = null

static func _live() -> bool:
	return ON and inst != null and Game.player != null and is_instance_valid(Game.player) and Game.is_complete("dodger_launch")

# ------------------------------------------------------------------ hooks (each called before the game stores the event)
## collectibles._pickup: true when this is the save's first find and its own line takes the place of the find bark
static func first_find(kind: String, id: String) -> bool:
	if id == "test" or not _live() or V176.fight_on(): return false
	for k in Game.data.collected:
		if (":washer:" in str(k) or ":page:" in str(k)) and not ":job_" in str(k): return false
	inst._note("first_find")
	return Lines.now("first_find") or Lines.say("first_find")

## side_jobs._pay: a side job cleared for the first time
static func job_done() -> void:
	if not _live() or preload("res://scripts/systems/side_jobs.gd").done_count().x != 1: return
	inst._note("first_job")
	inst._beat("cheer")
	Lines.say("first_job", {"delay": 1.0})

## gizmart: something bought (`owned` = how many of the shop's things Vesk has now)
static func bought(owned: int) -> void:
	if _live() and owned == 1: inst._bought = true

func _note(k: String) -> void: stats[k] = int(stats.get(k, 0)) + 1

# ------------------------------------------------------------------ gestures
func _life():
	var d: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	return d.get("life") if d else null

func _beat(k: String) -> void:
	var l = _life()
	if l: l.react(k)

## his line starts: a hop, looking at Vesk
func _on_line(id: String, _sp: String, _text: String) -> void:
	if not (id.begins_with("l61_first_") or id.begins_with("l61_escape_") or id.begins_with("l61_chain_")): return
	var l = _life()
	if l == null or Game.player == null: return
	l.poi = Game.player.global_position + Vector3(0, 1.55, 0); l.poi_on = true; l.hold_t = 1.6; l._poi_t = maxf(l._poi_t, 1.6)
	if l.act_t > 0.6 or l.act == "": l.react("hop")

# ------------------------------------------------------------------ watching
func _on_hurt(hull: int) -> void:
	if hull > 0 and hull <= LOW and V176.fight_on() and get_tree().get_nodes_in_group("boss").is_empty(): low_at = t

func _process(dt: float) -> void:
	t += dt
	var pl: Node = Game.player
	if pl == null or not _live(): return
	var sw: bool = pl.swing_hook != null
	if sw and not _swing: _chain += 1
	_swing = sw
	if pl.grounded and not sw and _chain > 0:
		if _chain >= CHAIN and pl.riding != true and not V176.fight_on(): _note("chain"); Lines.say("chain", {"delay": 0.5})
		_chain = 0
	if _bought:
		var g: Node = Game.main.get_node_or_null("Gizmart")
		if g == null or int(g.open_i) < 0:
			_bought = false; _note("first_buy"); _beat("cheer"); Lines.say("first_buy", {"delay": 0.8})
	if low_at < 0.0: return
	_poll -= dt
	if _poll > 0.0: return
	_poll = 0.25
	if Game.combat and int(Game.combat.hull) <= LOW: low_at = t
	_over = 0.0 if V176.fight_on() or B388.fight_running() else _over + 0.25
	if _over < OVER:
		if t - low_at > RECENT: low_at = -99.0
		return
	low_at = -99.0; _over = 0.0
	_note("escape")
	if Lines.say("escape", {"delay": 0.4}): _beat("spin"); Lines.inst.low_hull = false      # (this is the relief line's moment too)
