extends Node
## `--f973-test[=<seconds paused>]` (dev): starts 20 waits a player meets, opens the real pause menu for that long, and checks after it
## that each is where it was: nothing has run out, nothing plays twice, nothing went off under the menu.
##   godot --headless --path . -- --no-title --no-bots --no-cutscenes --f973-test=40        (exits 1 on a FAIL)
## `=0` = the same without a pause (what each should say); `--no-f973` / `--no-f939` = the older clocks, which must fail.
const F973 := preload("res://scripts/level/f973/f973.gd")
const C := preload("res://scripts/level/f939/f939.gd")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const L77 := preload("res://scripts/level/life77/life77.gd")
const A212 := preload("res://scripts/level/ai212/ai212.gd")
const S495 := preload("res://scripts/level/story495/story495.gd")
const S219 := preload("res://scripts/level/stack219/stack219.gd")
const L210 := preload("res://scripts/level/lines210/lines210.gd")
const Crew := preload("res://scripts/level/crew194/crew194.gd")
const B388 := preload("res://scripts/level/bark388/bark388.gd")

class Bot extends Node3D:      # enough of an enemy for the hazards' and the shot turns' books
	var dead := false
	func center() -> Vector3: return global_position
	func damage(_a: float, _p: Vector3, _d: Vector3) -> void: pass

var bad := 0
var n := 0
var rew: Node = null
var stamped := false
var under: Array = []          # lines that started while the menu was up

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _process(_dt: float) -> void: stamped = stamped or (rew != null and rew.stamp_t > 0.0)

func _row(what: String, ok: bool, more := "") -> void:
	n += 1
	if not ok: bad += 1
	print("[f973] %s %s%s" % ["ok  " if ok else "FAIL", what, "" if more == "" else "  (%s)" % more])

func _real(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout

func _go() -> void:
	var secs := 40.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f973-test="): secs = float(a.get_slice("=", 1))
	await _real(28.0)
	while Game.input_locked: await _real(0.5)
	var M: Node = Game.main; var hurt: Node = Game.level.get_node("Hurt298"); var cb = Game.combat
	rew = M.get_node("FightReward"); var haz: Node = M.get_node("Hazards"); var ban: Node = M.get_node("LandmarkBanter")
	var calls: Node = M.get_node("VeskCalls"); var dod: Node = M.get_node("Dodger")
	var b := Bot.new(); add_child(b); b.global_position = Game.player.global_position + Vector3(3, 0, 0)
	Snd.voice_queue.clear(); if Snd.voice_player: Snd.voice_player.stop()
	Snd.line_started.connect(func(id, _s, _t): if get_tree().paused: under.append(id))
	# a roller that has waited 3 s of its 5
	var r0 := C.sec()
	while C.sec() - r0 < 3.0: A212.stalled(b); await get_tree().process_frame
	Snd.voice_queue.clear(); if Snd.voice_player: Snd.voice_player.stop()
	# ---- start them all
	Game.hud.zone_run = { name = "test", kills = 0, hits = 0, start = C.ms(), nuts = 0 }
	Snd._bark_t["dodger_low"] = C.sec(); hurt._low_said = -99.0
	Snd._bark_t["vesk_hurt"] = C.sec()
	Crew._last_bump_ms = C.ms()
	cb.aimers.clear(); cb.aimers[b.get_instance_id()] = C.ms() + 1500
	cb.ready_ms["f973"] = C.ms() + 2000
	haz.hurt_bot(b, 0.0, Vector3.RIGHT, null)
	Game.close_call.emit()
	rew.begin_fight(); rew.finish_fight("TEST CLEAR")
	S322.shown("", "vesk", "A line that is up on the screen while the game is paused, long enough to need its time.")
	S322.pending.clear(); S322.pending.append({ id = "", sp = "crew", text = "Waiting.", end = S322.now() + 8.0, text_only = true })
	Game.story._clear_banner_at = Game.story._now()
	var person := { d364_go = true, d364_until = D364.now() + 1.5 }
	D364.booms.clear(); D364.boom(Vector3(900, 0, 900), 1.0)
	dod.call_cd["f973"] = C.sec() + 10.0
	calls.next_ok["crack"] = calls._now() + 6.0
	ban.quiet_until = ban._now() + 6.0
	S495._talk_t = S495.now(); S219._hold_t = S219.now()
	L210.asked["f973"] = L210.now()
	B388.ev.hit = B388.now()
	var one := [0]; F973.timer(get_tree(), 1.5).timeout.connect(func(): one[0] += 1)
	var cheer := L77.now() + 2.0
	Snd.hold_voice(6.0, true)
	await _real(0.2)
	# ---- the pause
	A212.stalled(b); var due := 5.0 - (F973.sec() - float(b.get_meta("a212_since")))      # (a hitch over 0.6 s starts its wait over, pause or not)
	var t0 := Time.get_ticks_msec()
	if secs > 0.0:
		M.get_node("Menus").open_pause()
		await _real(secs)
		_row("the menu was up", get_tree().paused, "%.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		_row("no line started under the menu", under.is_empty(), str(under))
		_row("a 1.5 s wait did not end under the menu", one[0] == 0)
		_row("the fight stamp did not come up under the menu", rew.stamp_t <= 0.0)
		M.get_node("Menus").close_pause()
		await get_tree().process_frame
	var r2 := C.sec(); A212.stalled(b)
	# ---- where are they now
	_row("fight card time", (C.ms() - int(Game.hud.zone_run.start)) < 3000, "%.1f s" % ((C.ms() - int(Game.hud.zone_run.start)) / 1000.0))
	_row("crew bump: Vesk still has his grace", not Crew.can_bump(b))
	_row("an enemy keeps its turn to shoot", cb.is_aiming(b))
	_row("a holstered gun is still cooling", int(cb.ready_ms["f973"]) > C.ms())
	var k: int = haz.env_kills; haz._on_killed(b, b.global_position, "roller")
	_row("a hazard still gets the credit for a kill", haz.env_kills == k + 1)
	_row("the close call bonus still counts", rew._now() - rew.close_t < 2.0)
	_row("the line on screen keeps its box", S322.busy())
	_row("the line waiting for the box is still due", S322.pending.size() > 0 and float(S322.pending[0].end) > S322.now())
	_row("the next area's banner still waits for AREA CLEAR", Game.story._clear_banner_at + 2.4 - Game.story._now() > 1.0, "%.1f s left" % (Game.story._clear_banner_at + 2.4 - Game.story._now()))
	_row("a citizen is still looking at the danger", D364.holding(person))
	_row("a blast is still fresh to the crowd", D364.now() - float(D364.booms[-1][0]) < 4.0)
	_row("a citizen's cheer goes on", cheer > L77.now())
	_row("Dodger's call still rests", float(dod.call_cd["f973"]) > C.sec())
	_row("Vesk's call still rests", not calls.leads("crack"))
	_row("landmark talk still keeps quiet", ban.quiet_until > ban._now())
	_row("the breath between story lines", S495.now() - S495._talk_t < S495.ZONE_BREATH)
	_row("a zone waiting for talk has not run into its cap", S219.now() - S219._hold_t < S219.HOLD_CAP)
	_row("a queued tip is not stale", L210.now() - float(L210.asked.get("f973", -99.0)) < L210.STALE)
	_row("praise still fits the last hit", B388._ago("hit") < 5.0)
	_row("the loudspeaker's hold", float(Snd._hold_until) - S322.now() > 4.0, "%.1f s left" % (float(Snd._hold_until) - S322.now()))
	# a roller: what it had waited by the pause counts on, up to its 5 s
	while C.sec() - r2 < 7.0 and not A212.stalled(b): await get_tree().process_frame
	_row("a roller waits out the rest of its turn", absf(C.sec() - r2 - due) < 0.6, "%.1f s more, %.1f due" % [C.sec() - r2, due])
	# the low-hull warning: played a moment before the pause, so not again
	var low := int(hurt.stats.low_queued); await hurt._low_check()
	_row("low-hull warning not twice", int(hurt.stats.low_queued) == low)
	# and when it does play, the next one is due 22 s on, not 22 s and the pause
	Snd._bark_t.erase("dodger_low"); hurt._low_said = -99.0; await hurt._low_check()
	var ahead: float = float(Snd._bark_t.get("dodger_low", -1.0)) - C.sec()
	_row("the next low-hull warning is not put off", int(hurt.stats.low_queued) == low + 1 and ahead < 0.5, "%.1f s too late" % maxf(ahead, 0.0))
	for i in 100:      # (a busy box: the game's own time runs behind the clock)
		if one[0] > 0 and stamped: break
		await _real(0.1)
	_row("the 1.5 s wait ended once", one[0] == 1)
	_row("the fight stamp came up", stamped)
	print("[f973] %s: %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
	get_tree().quit(1 if bad else 0)
