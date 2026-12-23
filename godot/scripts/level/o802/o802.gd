extends Node3D
## o802 (2026-12-23, PC only, `--no-o802` = off): several bots coming apart in one frame no longer cost it everything at once.
## o731's list named scrap_burst for two spikes. Its shapes are ready at load already (fx_prewarm); what a kill costs is the explosion,
## the sounds, and 10 to 14 new nodes per burst, each announced to some 28 listeners as it comes and again as it goes.
##   POOL   POOL bursts with PIECES bits each stand ready beside the level, hidden. scrap_burst.gd takes one and gives it back;
##          same bits, same paint, same throw (the dice fall in the same order). Bigger bursts, and an empty pool: made fresh, as before.
##   TURN   at most A_FRAME death blasts start in one frame; the rest follow in the next frames (a bot stands 1/60 s longer).
## `--o802-log` prints how many were taken, made fresh and put off.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o802") and Device.tier() == "pc"
const POOL := 12
const PIECES := 14
const A_FRAME := 2

static var inst: Node = null
static var stats := { taken = 0, fresh = 0, put_off = 0 }
var free_: Array = []            # bursts ready to be thrown
var _late: Array = []            # bots whose blast waits for its turn
var _frame := -1
var _n := 0

func _ready() -> void:
	inst = self
	var s: Script = load("res://scripts/chars/scrap_burst.gd")
	for i in POOL:
		var b: Node3D = s.new(); b.name = "ScrapBurst%d" % i; b.visible = false
		for k in PIECES:
			var mi := MeshInstance3D.new(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false
			b.add_child(mi); b.kit.append(mi)
		b.set_process(false)
		add_child(b); free_.append(b)
	set_process(false)

func _exit_tree() -> void:
	if inst == self: inst = null
	if OS.get_cmdline_user_args().has("--o802-log"): print("[o802] ", stats)

## scrap_burst.gd burst(): a ready one for `n` bits, or null (make one)
static func take(parent: Node, n: int) -> Node3D:
	if inst == null or not is_instance_valid(inst) or parent == FX: return null      # (fx_prewarm looks its own up under FX)
	if n > PIECES or inst.free_.is_empty(): stats.fresh += 1; return null
	stats.taken += 1
	return inst.free_.pop_back()

## scrap_burst.gd: all its bits have landed
static func give(b: Node3D) -> void:
	b.visible = false; b.set_process(false)
	for p in b.pieces: if p.has("part") and is_instance_valid(p.node): p.node.queue_free()      # the bot's own parts are not used again
	for mi in b.kit: mi.visible = false
	b.pieces = []; b.t = 0.0; b.ground = -INF
	if inst != null and is_instance_valid(inst): inst.free_.append(b)

## the end of a death: the blast, then the bot is gone
static func end(bot: Node) -> void:
	if ON and inst != null and is_instance_valid(inst) and not inst._turn():
		stats.put_off += 1
		inst._late.append(bot); inst.set_process(true); return
	bot._burst(true); bot.queue_free()

func _turn() -> bool:
	var f := Engine.get_process_frames()
	if f != _frame: _frame = f; _n = 0
	if _n >= A_FRAME: return false
	_n += 1
	return true

func _process(_dt: float) -> void:
	while not _late.is_empty():
		if not is_instance_valid(_late[0]) or not (_late[0] as Node).is_inside_tree() or (_late[0] as Node).is_queued_for_deletion(): _late.pop_front(); continue
		if not _turn(): return
		var bot: Node = _late.pop_front()
		bot._burst(true); bot.queue_free()
	set_process(false)
