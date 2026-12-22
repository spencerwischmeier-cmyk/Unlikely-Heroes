extends Node
## `--spawn521-check` (debug): every kind of enemy created with spawn521 off and on, in turn, from the same random seed.
## Prints what each costs, and checks that both bots are made of the same pieces with the same shapes and paint, before
## and during a hit flash, and that the random stream stands at the same place afterwards.
const S521 = preload("res://scripts/level/spawn521/spawn521.gd")
const PAIRS := 24

func _ready() -> void:
	await get_tree().create_timer(15.0).timeout
	Game.input_locked = false
	var bad := 0; var was := S521.ON
	# Snd skips a sound repeated within its gap by the wall clock, and a skipped sound draws no random numbers: silence them all
	for n in Snd.streams.keys() + Snd.groups.keys(): Snd.muted[n] = true
	for kind in ["roller", "plated", "hornet", "crew"]:
		var ms := {false: [], true: []}; var differ := ""; var copies := {}
		for i in PAIRS:
			var looks := []; var after := []
			var p: Vector3 = Game.player.global_position + Vector3(8.0 * cos(i), 0, 8.0 * sin(i))
			for on in ([false, true] if i % 2 == 0 else [true, false]):
				S521.ON = on
				seed(5210 + i)
				var t := Time.get_ticks_usec()
				var b: Node3D = Game.main._spawn_bot(kind, p, Rect2(-50, -50, 100, 100))
				ms[on].append((Time.get_ticks_usec() - t) / 1000.0)
				after.append(randi())
				var bots: Array = b.members if kind == "crew" else [b]
				var own := {}
				var look := []
				for m in bots: look.append_array(_look(m, own))
				for m in bots: m.flash = 1.0; m.tick_common(0.016)
				for m in bots: look.append_array(_look(m, own))
				looks.append(look); copies[on] = own.size()
				for m in bots: m.queue_free()
				if is_instance_valid(b): b.queue_free()
				for k in 4: await get_tree().physics_frame
			if after[0] != after[1]: differ = "random stream"
			if looks[0].size() != looks[1].size(): differ = "%d and %d pieces" % [looks[0].size(), looks[1].size()]
			else:
				for k in looks[0].size():
					if looks[0][k] != looks[1][k]: differ = "%s / %s" % [looks[0][k], looks[1][k]]; break
		if differ != "": bad += 1
		for on in ms: ms[on].sort()
		var n := PAIRS
		print("[spawn521] %s %s: off %.2f on %.2f ms (median), %.2f and %.2f (90th of 100), materials %d and %d %s" % ["FAIL" if differ != "" else "PASS",
			kind, ms[false][n / 2], ms[true][n / 2], ms[false][n * 9 / 10], ms[true][n * 9 / 10], copies[false], copies[true], differ])
	S521.ON = was
	print("[spawn521] shared shapes %d, %s" % [S521._shapes.size(), "ALL PASS" if bad == 0 else "FAIL"])
	get_tree().quit(0 if bad == 0 else 1)

## Every mesh piece of `bot`: where it sits, its shape and its paint, as text.
func _look(bot: Node3D, own: Dictionary) -> Array:
	var out := []
	for mi: MeshInstance3D in bot.find_children("*", "MeshInstance3D", true, false):
		var row := "%s %s %s" % [mi.get_parent().name if not String(mi.get_parent().name).begins_with("@") else "-", mi.transform, mi.visible]
		if mi.mesh is PrimitiveMesh: row += _props(mi.mesh)
		elif mi.mesh: row += " %s" % mi.mesh.get_rid().get_id()
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m: row += _props(m); own[m] = true
		out.append(row)
	return out

func _props(o: Object) -> String:
	var s := " " + o.get_class()
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and not (p.name in ["resource_path", "resource_scene_unique_id"]):
			var v = o.get(p.name)
			s += " %s=%s" % [p.name, (v as Resource).get_rid().get_id() if v is Resource else v]
	return s
