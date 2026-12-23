extends Node
## a799 check: `--a799-test` (headless, with --no-title --no-bots --no-cutscenes), quits; exit 1 on a FAIL. `--a799-tall` = a 16:10 screen.
const F := preload("res://scripts/level/flake265/flake265.gd")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
var fails := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()
func _check(n: String, ok: bool) -> void:
	print("[a799-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: fails += 1
func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		if not await F.frame(self): return
func _say(sp: String, text: String) -> void: Snd.line_started.emit("a799_none", sp, text)

func _run() -> void:
	get_window().size = Vector2i(1280, 800 if OS.get_cmdline_user_args().has("--a799-tall") else 720)
	await _secs(12.0)
	var A = get_parent(); var shop = A.shop; var h = Game.hud
	Snd.voice_queue.clear(); (func(): if Snd.voice_player: Snd.voice_player.stop()).call(); await _secs(6.0)
	for big in [false, true]:
		var tag := "large" if big else "normal"
		h.sub_large = big
		S322.cleared(); S322.pending.clear(); shop.hello_cd = 99.0
		_say("tourist", "Attention, Skyharbor. All off-world flights are now boarding at the Cargo Docks. Please proceed calmly. Calmly. That means no running.")
		await _secs(0.3); shop._open(0); await _secs(0.4)
		var r: Rect2 = A.get_meta(&"box", Rect2()); var vis: Rect2 = get_viewport().get_visible_rect()
		_check("%s: a line under way moves under the shop" % tag, A.drawn.begins_with("Attention") and not h.subs.visible)
		_check("%s: on the screen, clear of the shop's buttons (%s)" % [tag, r], vis.encloses(r) and r.position.y >= shop.panel.get_global_rect().end.y - 10.0)
		shop._open_bench(); await _secs(0.3); r = A.get_meta(&"box", Rect2())
		_check("%s: over the bench it stays above the buttons (%s)" % [tag, r], shop.bench.visible and r.end.y <= shop.bench._off.y + 836.0 * shop.bench._sc and r.end.y > 700.0)
		shop.bench.visible = false; shop._bench_closed(); await _secs(0.2)
		S322.cleared(); _say("gizmart", "Welcome, welcome, valued customer!"); await _secs(0.2)
		_check("%s: a line that starts in the shop shows" % tag, A.drawn.begins_with("Welcome"))
		await _secs(S322.need(A.drawn) + 1.0)
		_check("%s: and goes when it has been read" % tag, A.drawn == "")
		_say("gizmart", "Two for one! Today only! Some restrictions apply!"); await _secs(0.2)
		shop._close(); S322.shown_id = ""; await _secs(0.15)
		_check("%s: leaving hands the rest back to the HUD (%.1f s)" % [tag, h.sub_t], A.drawn == "" and h.subs.visible and h.sub_a > 0.9 and h.sub_t > 0.5 and h.sub_t < 6.0)
		await _secs(7.0)
	S322.cleared(); shop._open(0); await _secs(0.3); S322.cleared(); await _secs(0.2)
	h.sub_t = 5.0; shop._close(); await _secs(0.05)
	_check("nothing said: nothing comes up after the shop", h.sub_t <= 5.0 and (h.sub_t <= 0.0 or S322.shown_text != ""))
	print("[a799-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails > 0 else 0)
