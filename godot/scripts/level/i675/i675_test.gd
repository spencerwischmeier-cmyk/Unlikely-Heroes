extends Node
## `--i675-test[=<folder for stills>]`: a Crew Chief shout, over a cast line and alone, normal and large text.
const I := preload("res://scripts/level/i675/i675.gd")
const S := preload("res://scripts/level/subs322/subs322.gd")
const A := preload("res://scripts/level/a11y440/a11y440.gd")
var dir := ""
var bad := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--i675-test="): dir = a.trim_prefix("--i675-test=")
	get_viewport().disable_3d = true      # only the display is drawn: quick enough for its real-time waits
	_run()

func check(what: String, ok: bool) -> void:
	if not ok: bad += 1
	print("[i675-test] %s %s" % ["ok  " if ok else "FAIL", what])

func wait(sec: float) -> void: await get_tree().create_timer(sec, true, false, true).timeout

func still(n: String) -> void:
	if dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(n + ".jpg"), 0.9)

func quiet() -> void:
	Snd.voice_queue.clear()
	if Snd.voice_player: Snd.voice_player.stop()
	S.pending = []; S.cleared(); I.until = 0.0; Game.hud.sub_t = 0.0

## (not Snd.voice: with no Crew Chief about, the line is dropped as out of place)
func _dodger(id: String) -> void:
	Snd._ensure_voice(); Snd._load_script()
	Snd.voice_player.stream = load(Snd.vpath(id)); Snd.voice_player.play()
	Snd.line_started.emit(id, "dodger", Snd.subtitle(id))

func _run() -> void:
	while Game.hud == null or Game.player == null: await wait(0.5)
	await wait(12.0)
	var h = Game.hud
	var menus: Node = Game.main.get_node("Menus")
	menus.open_pause(); await wait(4.0); menus.close_pause(); await wait(0.5)      # a1085: subs322's clock stands still under the pause menu
	for large in [false, true]:
		h.sub_large = large
		var tag := "large" if large else "normal"
		quiet(); await wait(0.6)
		_dodger("dodger_shieldFirst_1")
		await wait(0.4)
		A.chief_sub("chief_line_2", Game.player.global_position)
		await wait(0.3)
		check("%s: Dodger keeps the box" % tag, String(h.sub_text).begins_with("He's hiding") and h.sub_t > 0.0)
		check("%s: the shout is written" % tag, (I.text == "Nobody gets past!" and I.key().size() == 2) == I.on())
		await still("over_" + tag)
		await wait(2.0)
		check("%s: the shout is gone, the box is not" % tag, I.key().is_empty() and h.sub_t > 0.0)
		quiet(); await wait(0.6)
		A.chief_sub("chief_rally_1", Game.player.global_position)
		await wait(0.3)
		check("%s: alone it has the box" % tag, h.sub_text == "RALLY! RALLY!" and I.key().is_empty())
		A.chief_sub("chief_line_1", Game.player.global_position)
		await wait(0.2)
		check("%s: the next one takes the box from it" % tag, h.sub_text == ("Hold the line!" if I.on() else "RALLY! RALLY!") and I.key().is_empty())
		quiet(); await wait(0.6)
		A.chief_sub("chief_rally_1", Game.player.global_position)
		await wait(0.4)
		_dodger("dodger_rallyFirst_1")
		await wait(0.2)
		if I.key().is_empty(): print("[i675-test] note: box '%s', small line '%s' until %.2f, now %.2f, waiting %d" % [h.sub_text, I.text, I.until, S.now(), S.pending.size()])
		check("%s: a1085: Dodger takes the box, the shout moves up" % tag, String(h.sub_text).begins_with("He's rallying") and (I.text == "RALLY! RALLY!" and I.key().size() == 2) == (I.on() and I.A1085))
		await still("cut_" + tag)
		await wait(1.6)
		check("%s: a1085: and goes" % tag, I.key().is_empty())
		quiet(); await wait(0.6)
		A.chief_sub("chief_rally_1", Game.player.global_position)
		await wait(0.05)
		_dodger("dodger_rallyFirst_1")
		await wait(0.2)
		check("%s: t1095: the same right after the shout began" % tag, String(h.sub_text).begins_with("He's rallying") and (I.text == "RALLY! RALLY!" and I.key().size() == 2) == (I.on() and I.A1085))
		await wait(2.0)
	h.sub_large = false
	print("[i675-test] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(0 if bad == 0 else 1)
