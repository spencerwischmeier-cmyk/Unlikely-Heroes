extends Node
## f1062 check: `--f1062-test` (headless, with --no-title --no-bots --no-cutscenes), quits; exit 1 on a FAIL. Lines said just before and
## under the level-up card, the card with the weapon wheel held, and the card while the shop is open.
const F := preload("res://scripts/level/flake265/flake265.gd")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
var fails := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()
func _check(n: String, ok: bool) -> void:
	print("[f1062-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: fails += 1
func _secs(t: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		if not await F.frame(self): return
func _say(sp: String, text: String) -> void: Snd.line_started.emit("f1062_none", sp, text)
func _card_over(L: Node) -> void:
	var t0 := Time.get_ticks_msec()
	while (L.cut != null or get_tree().paused) and Time.get_ticks_msec() - t0 < 12000:
		if not await F.frame(self): return

func _run() -> void:
	get_window().size = Vector2i(1280, 720)
	await _secs(12.0)
	var A = get_parent(); var L = A.card; var h = Game.hud
	Snd.voice_queue.clear(); if Snd.voice_player: Snd.voice_player.stop()
	await _secs(6.0)
	for big in [false, true]:
		var tag := "large" if big else "normal"
		h.sub_large = big
		S322.cleared(); S322.pending.clear()
		_say("dodger", "Attention, everybody. All of these flights are now boarding at the Cargo Docks. Please proceed calmly. Calmly. That means no running.")
		await _secs(0.3); L.play("arc_lancer", 3); await _secs(0.4)
		var r: Rect2 = A.get_meta(&"box", Rect2()); var vis: Rect2 = get_viewport().get_visible_rect()
		_check("%s: a line under way shows on the card" % tag, A.drawn.begins_with("Attention") and not h.subs.visible)
		_check("%s: on the screen, between the headline and the stamp (%s)" % [tag, r], vis.encloses(r) and r.position.y > vis.size.y * 0.16 and r.end.y < vis.size.y * 0.45)
		S322.cleared(); _say("dodger", "One less of those!"); await _secs(0.2)
		_check("%s: a line that starts under the card shows" % tag, A.drawn.begins_with("One less"))
		await _card_over(L); await _secs(0.1)
		_check("%s: the card ends, the HUD has the box back (%.1f s left)" % [tag, h.sub_t], A.drawn == "" and h.subs.visible and h.sub_t < 1.0)
		await _secs(5.0)
	S322.cleared(); _say("dodger", "Attention, everybody. All of these flights are now boarding at the Cargo Docks. Please proceed calmly. Calmly. That means no running."); await _secs(0.2)
	L.play("arc_lancer", 3); await _card_over(L); await _secs(0.1)
	_check("the rest of a long line goes back to the HUD (%.1f s left)" % h.sub_t, h.sub_t > 0.5 and h.sub_t < 8.0 and h.sub_a > 0.9)
	await _secs(6.0)
	Input.action_press("weapon_wheel"); await _secs(0.4)
	_check("the weapon wheel is open", Game.combat.wheel_open)
	L.play("arc_lancer", 3); await _secs(1.0); Input.action_release("weapon_wheel"); await _card_over(L); await _secs(1.5)
	_check("the wheel is shut and the game runs at full speed (%.2f)" % Engine.time_scale, not Game.combat.wheel_open and Engine.time_scale > 0.99 and not get_tree().paused)
	print("[f1062-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(1 if fails > 0 else 0)
