extends RefCounted
## f789 (2026-12-23): Quit to Title and Continue several times in one session give the same level as a fresh launch every time.
## Found with 5 to 6 rounds of quit and Continue at different story steps, each compared with a fresh start on the same save.
##  - LINES: Snd outlives the level, and so did the lines waiting in its queue. Quitting while one waited (the first seconds of most
##    fights) left it there: after the next Continue, stack219 held the first fight back for it (12 s: no bots, the "Head out to"
##    objective, the area's music), and then it was spoken at whatever place he was in. A quit now drops the talk with the level.
##  - PAINT: mat362 leaves some paints to tex143 and took them, with everything built after its first look, 24 s into play: the pale
##    rails and reaction props all over the level went 15% darker in one frame, or were dark from the start, depending on how
##    long the title had been up. It now looks again as soon as tex143 is through, while the title still lets go.
## `--no-f789` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-f789")

## menus.gd _quit_to_title, after the fade: nobody goes on talking from the level that is left
static func quit() -> void:
	if not ON: return
	Snd.voice_queue.clear()
	Snd._hold_until = 0.0
	if Snd.voice_player: Snd.voice_player.stop()
	for v in Snd.extra_voices: if is_instance_valid(v): v.stop()
