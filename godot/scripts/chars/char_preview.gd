extends SceneTree
## Character turntable shots in the game renderer, without loading the level (fast).
##   xvfb-run -a godot --path . --rendering-driver vulkan --resolution 960x540 -s res://scripts/chars/char_preview.gd -- \
##       --out=/abs/shot.png --set=bots|welder|welder_tell|welder_seam|plated_before|plated_after|chief|gizmart|dodger|dodger_moods|dodger_turn|grudd|crane [--frames=40]
## Lights the set like Skyharbor at golden hour (warm low sun, blue sky fill).

var out := "/tmp/char_preview.png"
var which := "bots"
var frames := 40
var seq := 0      # --seq=N: also save N more frames (every --step) as <out>_000.png.. for GIFs (run with --fixed-fps 30)
var step := 2
var n := 0
var root3: Node3D
var actors: Array = []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--set="): which = a.substr(6)
		elif a.begins_with("--frames="): frames = int(a.substr(9))
		elif a.begins_with("--seq="): seq = int(a.substr(6))
		elif a.begins_with("--step="): step = int(a.substr(7))
	root3 = Node3D.new(); root.add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.7, 0.85); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.glow_enabled = true
	if which.begins_with("dodger_"): env.tonemap_exposure = 0.9; env.tonemap_white = 6.0   # as in the game (main.gd)
	var we := WorldEnvironment.new(); we.environment = env; root3.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1, 0.84, 0.62); sun.light_energy = 1.6; sun.shadow_enabled = true
	sun.rotation = Vector3(-0.6, 0.7, 0); root3.add_child(sun)
	var floor_ := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); floor_.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.62, 0.58, 0.52); floor_.material_override = fm; root3.add_child(floor_)
	var cam := Camera3D.new(); cam.fov = 40; root3.add_child(cam)
	match which:
		"bots":
			_add_script("res://scripts/enemy_roller.gd", Vector3(-2.4, 0, 0), 0.3)
			_add_script("res://scripts/enemy_crew_roller.gd", Vector3(-0.8, 0, 0), -0.6)
			_add_script("res://scripts/enemy_hornet.gd", Vector3(0.9, 1.3, 0), 0.0)
			var b := _add_script("res://scripts/crew_barricade.gd", Vector3(2.9, 0, -0.4), 0.0)
			b.set("rise", 1.0)
			_aim(cam, Vector3(0.2, 1.7, 7.2), Vector3(0.2, 0.8, 0))
		"variants":
			Engine.set_meta("bot_variant", 1)
			_add_script("res://scripts/enemy_roller.gd", Vector3(-2.6, 0, 0), 0.5)
			_add_script("res://scripts/enemy_crew_roller.gd", Vector3(-0.6, 0, 0), -0.8)
			_add_script("res://scripts/enemy_hornet.gd", Vector3(1.1, 1.3, 0), 0.3)
			_aim(cam, Vector3(0.2, 1.9, 8.2), Vector3(0.2, 1.0, 0))
		"break":
			_add_script("res://scripts/enemy_roller.gd", Vector3(-1.6, 0, 0), 0.3)
			_add_script("res://scripts/enemy_crew_roller.gd", Vector3(0.4, 0, 0), -0.4)
			_add_script("res://scripts/enemy_hornet.gd", Vector3(2.2, 1.3, 0), 0.0)
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 1, 40)
			cs.shape = bx; cs.position.y = -0.5; sb.add_child(cs); root3.add_child(sb)
			_aim(cam, Vector3(0.2, 2.2, 7.5), Vector3(0.2, 0.9, 0))
		"welder":
			# Spot Welder: one hovering, one mid-telegraph (mask down, torch hot) over its seam
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 1, 40)
			cs.shape = bx; cs.position.y = -0.5; sb.add_child(cs); root3.add_child(sb)
			_add_script("res://scripts/enemy_welder.gd", Vector3(-1.1, 1.35, 0), 0.5)
			_add_script("res://scripts/enemy_welder.gd", Vector3(1.2, 1.35, -0.3), -0.35)
			_aim(cam, Vector3(0.1, 1.9, 5.6), Vector3(0.1, 1.0, 0))
		"welder_tell", "welder_seam", "plated_before", "plated_after":
			# close-ups: a Spot Welder mid-telegraph (chalk line) or with its bead running; a Plated Roller
			# whole, and just after its shell cracks (plates flying)
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 1, 40)
			cs.shape = bx; cs.position.y = -0.5; sb.add_child(cs); root3.add_child(sb)
			if which.begins_with("welder"):
				_add_script("res://scripts/enemy_welder.gd", Vector3(0.6, 1.35, -0.6), -0.5)
				_aim(cam, Vector3(-0.6, 1.75, 3.6), Vector3(0.3, 0.55, 0.1))
			else:
				var r: Node3D = load("res://scripts/enemy_roller.gd").new(); r.set("plated", true)
				root3.add_child(r); r.rotation.y = 0.5; actors.append(r)
				_aim(cam, Vector3(0.4, 1.5, 3.4), Vector3(0, 0.6, 0))
		"chief":
			# the Crew Chief (megaphone up, giving an order) with its squad
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(40, 1, 40)
			cs.shape = bx; cs.position.y = -0.5; sb.add_child(cs); root3.add_child(sb)
			_add_script("res://scripts/enemy_chief.gd", Vector3(0, 0, 0), 0.25)
			_add_script("res://scripts/enemy_roller.gd", Vector3(-1.9, 0, 0.9), 0.4)
			_add_script("res://scripts/enemy_welder.gd", Vector3(1.9, 1.35, 0.6), -0.4)
			_aim(cam, Vector3(0.3, 2.1, 6.4), Vector3(0, 1.0, 0))
		"gizmart":
			var g: Node3D = load("res://scripts/chars/gizmart_actor.gd").new(); root3.add_child(g)
			g.rotation.y = 0.35
			actors.append(g)
			_aim(cam, Vector3(0.3, 2.2, 4.6), Vector3(0.1, 1.7, 0))
		"dodger":
			for i in 3:
				var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); root3.add_child(d)
				d.position = Vector3((i - 1) * 0.9, 1.0, 0); d.rotation.y = 0.25
				actors.append(d)
			_aim(cam, Vector3(0, 1.15, 2.0), Vector3(0, 1.0, 0))
		"dodger1":
			for i in 4:
				var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); root3.add_child(d)
				d.position = Vector3((i - 1.5) * 0.62, 1.0, 0)
				actors.append(d)
			_aim(cam, Vector3(0, 1.05, 2.2), Vector3(0, 1.0, 0))
		"dodger_close":
			var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); root3.add_child(d)
			d.position = Vector3(0, 1.0, 0); d.rotation.y = 0.35; actors.append(d)
			_aim(cam, Vector3(0, 1.05, 1.6), Vector3(0, 1.0, 0))
		"dodger_moods", "dodger_turn":
			var n_ := 4 if which == "dodger_turn" else 7
			for i in n_:
				var d: Node3D = load("res://scripts/cutscene/drone_actor.gd").new(); root3.add_child(d)
				if which == "dodger_turn":
					d.position = Vector3((i - 1.5) * 1.25, 1.0, 0); d.rotation.y = [0.0, 0.8, PI * 0.5, PI][i]
				else:
					d.position = Vector3((i % 4 - 1.5) * 1.05 + (0.52 if i >= 4 else 0.0), 1.55 if i < 4 else 0.62, 0)
				actors.append(d)
			_aim(cam, Vector3(0, 1.15, 3.3) if which == "dodger_moods" else Vector3(0, 1.2, 3.6), Vector3(0, 1.08, 0))
		"hornet_in":
			var pl := CharacterBody3D.new(); root3.add_child(pl); pl.position = Vector3(0, 0, 6)
			for i in 3:
				var h := _add_script("res://scripts/enemy_hornet.gd", Vector3((i - 1) * 1.8, 1.4, 0), 0.0)
				h.set("player", pl); h.set("spawn_t", [1.15, 0.72, 0.45][i])
			_aim(cam, Vector3(0, 1.6, 5.5), Vector3(0, 1.3, 0))
		"grudd":
			var m := _add_model("res://models/chars/grudd.glb", Vector3.ZERO)
			var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap and ap.has_animation("talk"): ap.play("talk")
			_aim(cam, Vector3(1.5, 2.6, 7.5), Vector3(0, 2.0, 0))
		"crane":
			var c: Node3D = load("res://scripts/cranebot.gd").new(); root3.add_child(c)
			actors.append(c)
			_aim(cam, Vector3(10, 4.5, 13), Vector3(0, 3.2, 3))

func _aim(cam: Camera3D, pos: Vector3, at: Vector3) -> void:
	cam.transform = Transform3D(Basis.looking_at(at - pos), pos)

func _add_script(path: String, pos: Vector3, yaw: float) -> Node3D:
	var m: Node3D = load(path).new(); root3.add_child(m); m.position = pos; m.rotation.y = yaw
	actors.append(m)
	return m

func _add_model(path: String, pos: Vector3) -> Node3D:
	var m: Node3D = load(path).instantiate(); root3.add_child(m); m.position = pos
	return m

func _process(_dt: float) -> bool:
	n += 1
	if which == "hornet_in":
		for a in actors: a.velocity = Vector3.ZERO; a.set("orbit_r", 0.0)
	if which == "dodger1" and n == 5:
		var moods := ["neutral", "sleepy", "angry", "happy"]
		for i in actors.size(): actors[i].emote(moods[i], 99.0)
	if (which == "dodger_moods" or which == "dodger_turn") and n == 5:
		var moods := ["neutral", "happy", "angry", "surprised", "sad", "smug", "sleepy"]
		for i in actors.size():
			actors[i].emote(moods[i] if which == "dodger_moods" else "neutral", 99.0)
			actors[i].set("look_dir", Vector2(0.001, 0.0))
	if which == "dodger" and n == 5:
		var moods := ["happy", "angry", "sad"]
		for i in actors.size(): if actors[i].has_method("emote"): actors[i].emote(moods[i], 99.0)
	if which == "crane" and n == 3:
		var c: Node3D = actors[0]
		c.visible = true; c.magnet.visible = true
		c.boom.rotation.x = -0.55; c.turn.rotation.y = 0.35; c.rail_path.visible = false; c.lamp_mat.emission_energy_multiplier = 9.0
		c.magnet.global_position = c.tip.global_position + Vector3(0, -1.6, 0)
	if which == "variants" and n == 2:
		for a in actors:
			var c = a.get("cable")
			if c: c.queue_free(); a.set("cable", null)
		Engine.set_meta("bot_variant", 0)
		_add_script("res://scripts/enemy_roller.gd", Vector3(2.9, 1.6, -0.6), -0.3)
	if which == "welder" and n == 2:
		var w: Node3D = actors[1]
		w.set("state", "aim"); w.set("heat", 2); w.mask.rotation.x = 0.35; w.eyes[0].color = Color(0.55, 0.85, 1.0)
		w.tip_mat.emission_energy_multiplier = 10.0
		var sm: Node3D = load("res://scripts/weld_seam.gd").new()
		sm.set("a", Vector3(-2.5, 0.0, 1.2)); sm.set("b", Vector3(3.0, 0.0, 0.9)); root3.add_child(sm)
		sm.set("state", "run"); sm.set("t", 0.0); sm.line.visible = true; sm.bead.visible = true
	if which.begins_with("welder_") and n == 2:
		var w: Node3D = actors[0]
		w.set("state", "aim"); w.set("heat", 2); w.mask.rotation.x = 0.35; w.eyes[0].color = Color(0.55, 0.85, 1.0)
		w.tip_mat.emission_energy_multiplier = 10.0; w.arm.rotation.x = -0.35
		var sm: Node3D = load("res://scripts/weld_seam.gd").new()
		sm.set("a", Vector3(-2.6, 0.0, 0.9)); sm.set("b", Vector3(2.8, 0.0, 0.3)); root3.add_child(sm)
		sm.pose(1.0, 3.2 if which == "welder_seam" else -1.0)
	if which == "plated_after" and n == frames - 8:
		actors[0].call("_crack", actors[0].global_position + Vector3(0.5, 0.5, 0.5), Vector3(-1, 0, -1), true)
	if which == "chief" and n == 3:
		for a in actors:
			var c = a.get("cable")
			if c: c.queue_free(); a.set("cable", null)
		actors[0].horn.rotation.x = -0.9
	if which == "break" and n == 6:
		for a in actors: a.call("_burst")
		for a in actors: a.visible = false
	if which == "gizmart" and n == 5 and actors.size() > 0: actors[0].mood("hello", 99.0)
	if seq > 0 and n >= frames and (n - frames) % step == 0:
		var k := (n - frames) / step
		root.get_viewport().get_texture().get_image().save_png(out.get_basename() + "_%03d.png" % k)
		if k + 1 >= seq:
			print("saved ", seq, " frames")
			return true
	elif n == frames:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		return true
	return false
