extends Node
## `--f939-test[=<seconds paused>]`: opens the real pause menu in the middle of a story fight and says what each clock did.
##   godot --headless --path . -- --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-god --et-secs=900 --f939-test=60
## (the bots stay up, so the fight goes on). With `--no-f939` it prints the old behaviour.
const M495 := preload("res://scripts/level/music495/music495.gd")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
const S383 := preload("res://scripts/level/smoke383/smoke383.gd")
const L77 := preload("res://scripts/level/life77/life77.gd")
var secs := 60.0
var step := 0
var t := 0.0
var at := 0
var a := {}
var smoke: GPUParticles3D = null
var fired := [0, 0]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for x in OS.get_cmdline_user_args(): if x.begins_with("--f939-test="): secs = float(x.get_slice("=", 1))

func _say(s: String) -> void: print("[f939] ", s)

func _look() -> Dictionary:
	var run: Dictionary = Game.hud.zone_run
	return { card = (preload("res://scripts/level/f939/f939.gd").ms() - int(run.get("start", 0))) / 1000.0, life = L77.now(),
		sub = S322.shown_text, wait = S322.pending.size(), hold = float(Snd.get("_hold_until")) - S322.now(), queue = Snd.voice_queue.size() }

func _process(dt: float) -> void:
	t += dt
	match step:
		0:
			if Game.hud == null or Game.level == null or Game.player == null or Snd.director == null or t < 20.0: return
			if Game.hud.zone_run.is_empty() or Game.input_locked:
				if t > 60.0: t = 20.0; _say("waiting: fight %s, locked %s" % [Game.hud.zone_run, Game.input_locked])
				return
			step = 1; t = 0.0
			for n in Game.level.find_children("*", "GPUParticles3D", true, false):
				if n.visible and n.emitting and n.lifetime > 3.0 and S383.classify(n) != "": smoke = n; break
			if smoke and S383.linger(smoke): smoke.emitting = false
			else: smoke = null
			M495.live = false; M495.fight = ""; M495.last = ""; M495.end_zone = M495._zone(); M495.end_ms = preload("res://scripts/level/f939/f939.gd").ms()
			a.theme = M495.theme("plaza", "combat_a"); M495.live = false

			Snd.hold_voice(8.0, true); Snd.voice("dock_intro_1")
			get_tree().create_timer(3.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): fired[0] = Time.get_ticks_msec())
		1:
			if t < 1.0: return
			for b in get_tree().get_nodes_in_group("bots"): Game.combat.aimers[b.get_instance_id()] = preload("res://scripts/level/f939/f939.gd").ms() + 5000; break     # one enemy is taking aim
			a.merge(_look()); at = Time.get_ticks_msec(); step = 2
			Game.main.get_node("Menus").open_pause()
			_say("paused: %s" % a)
		2:
			if Time.get_ticks_msec() - at < secs * 1000.0: return
			step = 3; t = 0.0
			Game.main.get_node("Menus").close_pause(); at = Time.get_ticks_msec()
			var turns := 0
			for k in Game.combat.aimers: if Game.combat.is_aiming(instance_from_id(k)): turns += 1
			_say("enemies still holding their turn to shoot: %d of %d" % [turns, Game.combat.aimers.size()])
		3:
			if t < 0.3: return
			step = 4
			var b := _look()
			_say("resumed after %.0f s: %s" % [secs, b])
			_say("fight clock went on by %.1f s, people's by %.1f, the hold for the loudspeaker had %.1f s left of %.1f" % [b.card - a.card, b.life - a.life, b.hold, a.hold])
			_say("same fight's music: %s then %s" % [a.theme, M495.theme("plaza", "combat_a")])
			_say("smoke in the air: %s" % ("none here" if smoke == null else "still fading" if smoke.visible else "gone at once"))
			_say("a 3 s game timer: %s" % ("waited" if fired[0] == 0 else "ran out under the menu" if fired[0] < at else "waited, fired"))
			get_tree().quit()
