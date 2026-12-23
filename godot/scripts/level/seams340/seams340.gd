extends Node
## seams340: no pops or flashes at transitions (level 1). `--no-seams340` turns it off.
## Found with seams340_log.gd + tools/s340_scan.py (report: /mnt/project-files/manager/seams340/report.md).
## QUIT  Quit to title reloaded the level at once: the frame between the old scene and the new one has no camera and
##       no HUD, so the window showed the flat sky-blue clear colour, and it stayed on screen for the whole reload
##       (seconds), then the title camera snapped in. Now the game fades to the knockout's ink black first (0.25 s),
##       the black is held through the reload on a layer that outlives the scene, and it fades out (0.5 s) once the
##       title is up. The level's SFX and voice fade out with it (they were cut dead when the reload freed their
##       players) and come back as the black lifts. menus.gd `_quit_to_title` asks hold_quit() first (one line).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-seams340")
const INK := Color(0.02, 0.03, 0.06)
static var _faded := false
const F1036 := preload("res://scripts/level/f1036/f1036.gd")

## Quit to title: true = "wait, fading first" (the callable runs again once the screen is black)
static func hold_quit(menus: Node, again: Callable) -> bool:
	if not ON or _faded: return false
	var tree := menus.get_tree()
	var old := tree.root.get_node_or_null("Seams340Black")
	var was := {}; var shade := 0.0
	if old:
		if not F1036.stale(old): return true   # (already fading: a second click does nothing)
		was = old.buses; shade = (old.get_child(0) as ColorRect).color.a   # f1036: the quit before is still lifting its black
		tree.root.remove_child(old); old.queue_free()
	var b := _black(tree)
	(b.get_child(0) as ColorRect).color.a = shade
	var tw := b.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(b.get_child(0), "color:a", 1.0, 0.25)
	# the level's sounds (SFX with its Amb/World children, and voice) fade with the picture instead of being cut
	# dead when the reload frees their players; the music carries on into the title as before
	var keep := {}
	for bus in ["SFX", "Voice"]:
		var i := AudioServer.get_bus_index(bus)
		if i < 0: continue
		keep[bus] = was.get(bus, AudioServer.get_bus_volume_db(i))
		tw.parallel().tween_method(func(v: float): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), -60.0, 0.25)
	b.set("buses", keep)
	tw.tween_callback(func():
		_faded = true
		again.call()
		_faded = false)
	return true

static func _black(tree: SceneTree) -> CanvasLayer:
	var L := CanvasLayer.new(); L.name = "Seams340Black"; L.layer = 120
	L.process_mode = Node.PROCESS_MODE_ALWAYS
	var r := ColorRect.new(); r.color = Color(INK, 0.0); r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	L.add_child(r)
	L.set_script(preload("res://scripts/level/seams340/seams340_hold.gd"))
	L.set("old_main", Game.main.get_instance_id() if Game.main else 0)
	tree.root.add_child(L)
	return L

## BEAT  A setpiece camera look (setpieces.gd `_beat`) cuts back to play with the follow camera where it was left: the
##       rig only moves while Vesk ticks, and he is frozen for the look. If Vesk got to the piece fast (a respawn or
##       hop placed him there) the follow camera was still tens of metres away and swooped across the level for ~1 s
##       after the cut (yard gate: 57 m, then 10 m a frame). Now, if the follow camera is far from Vesk on the cut
##       back, it is put behind him first, so the cut lands on the shot play goes on with.
static func beat_end() -> void:
	if not ON or Game.cam == null or Game.player == null: return
	var c: Camera3D = Game.cam.camera
	if c == null or c.global_position.distance_to(Game.player.global_position) < 9.0: return
	if Game.cam.has_method("snap"): Game.cam.snap(Game.player)
	Game.cam.reset_physics_interpolation()
	c.reset_physics_interpolation()

## TAIL  A sound player restarted with a new sound while the old one still rang cut the old one dead (no fade):
##       - the background traffic's one far player (panic/traffic.gd `_sound`): a ship's takeoff roar cut by the next
##         far crash or takeoff, 50-80 times a playthrough, often then dropped again by mix233's 14 s takeoff gap, so
##         the roar just stopped mid-swell;
##       - the music stinger player (Snd.sting): an alert sting cut by the clear/unlock sting a second later.
##       handoff(p) lets the old sound go on, on a copy of the player at the same place and level, to its natural end
##       (fade < 0), or fades it out over `fade` s (the stingers, which would clash). The copy's stream is a shallow copy
##       with no file path, so mix233's start rules (gap/trim, keyed on the file) leave it alone: it is not a new start.
static var _tails := 0
const MAX_TAILS := 6

static func handoff(p: Node, fade := -1.0) -> void:
	if not ON or p == null or not is_instance_valid(p) or not p.is_inside_tree() or not p.playing or p.stream == null: return
	if bool(p.get("stream_paused")) or _tails >= MAX_TAILS: return
	var pos: float = p.get_playback_position()
	var ln: float = p.stream.get_length()
	if ln <= 0.0 or pos >= ln - 0.08: return   # (at its end anyway)
	var c: Node = p.duplicate(0)
	c.name = "Seams340Tail"
	c.set_meta("s340_tail", true)   # (the name can be taken: emit347 reads this)
	c.set_script(null)
	c.stream = p.stream.duplicate()
	p.get_parent().add_child(c)
	if c is Node3D: (c as Node3D).global_transform = (p as Node3D).global_transform
	c.play(pos)
	p.set_meta("s340_h", Engine.get_process_frames())   # (the logger reads this: handed over, not cut)
	_tails += 1
	c.tree_exited.connect(func(): _tails -= 1)
	if fade > 0.0:
		var tw := c.create_tween()
		tw.tween_property(c, "volume_db", float(c.volume_db) - 40.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(c.queue_free)
	else:
		c.finished.connect(c.queue_free)

## mix233 drops a start that came too soon (it sees it a frame late): stop it with a 30 ms fade, not dead.
static func drop(p: Node) -> void:
	if not ON or not p.is_inside_tree():
		p.stop(); return
	var v: float = p.volume_db
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", v - 40.0, 0.03)
	tw.tween_callback(func():
		if p.volume_db <= v - 39.0: p.stop()
		p.volume_db = v)

## VOICE A line still being spoken was stopped dead when a cutscene started or was skipped, and when a story line cut
##       in on a Dodger line (Snd._voice_now: one hand-off line there) (lines cut mid-word with a click). (A Gizmart buy
##       still stops the shopkeeper dead for the buy bark: gizmart.gd is the weapons thread's file, left to them.) The line now fades out over
##       `fade` s on a copy while the player stops at once as before (so the queue, holds and subtitles are unchanged).
static func cut_voice(fade := 0.12) -> void:
	var v: AudioStreamPlayer = Snd.voice_player
	if v == null: return
	if not (v.stream is AudioStreamWAV): handoff(v, fade)   # (a hold's silence needs no tail)
	v.stop()
