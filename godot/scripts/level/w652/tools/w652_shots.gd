extends Node
## Dev: `--w652-shots=<dir>` (xvfb, --liberate=all --no-bots --no-title --no-cutscenes --life43-calm --at=docks_plaza): a still of
## each kind of life43 spot, from in front of the people, in the middle of each habit. With --no-w652 the same people from the same
## places without the habits. `--w652-spots=1,2` = those entries of life43's list only. Quits when done.

const DO := {chat = ["point", "watch"], vendor = ["counter"], sweep = ["broom", ""], ladder = ["shade"], fisher = ["sit", ""], hoist = ["crate"]}
var dir := ""
var spots: Array = [1, 2, 3, 4, 6, 27]
var cam := Camera3D.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w652-shots="): dir = a.trim_prefix("--w652-shots=")
		if a.begins_with("--w652-spots="): spots = Array(a.trim_prefix("--w652-spots=").split(",")).map(func(s): return int(s))
	_run()

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await _secs(6.0)
	var l43: Node = get_parent().get_node("Life43")
	var W: Node = get_parent().get_node_or_null("W652")
	add_child(cam); cam.fov = 42.0
	Game.hud.visible = false
	print("[w652-shots] ", range(l43.groups.size()).map(func(i): return "%d %s" % [i, l43.groups[i].d.k]))
	for i in spots:
		var g: Dictionary = l43.groups[i]
		var k := String(g.d.k)
		if not DO.has(k): print("[w652-shots] spot %d is a %s" % [i, k]); continue
		var pl: Node3D = Game.player
		pl.set_physics_process(false)
		pl.global_position = Vector3(g.d.at.x, g.d.at.y + 0.3, g.d.at.z + 9.0)
		for j in 60:
			await _secs(0.25)
			if g.root != null and is_instance_valid(g.root) and j > 8: break
		if g.root == null: print("[w652-shots] spot %d (%s) is not built" % [i, k]); continue
		var it: Dictionary = g.p.who[0] if k == "chat" else (g.p.sig if k == "hoist" else g.p.who)
		var n: Node3D = it.node
		_aim(g, k, n)
		pl.global_position = mid - f * 6.0 if k != "vendor" else mid + f.rotated(Vector3.UP, -1.2) * 7.0
		pl.visible = false
		await _secs(1.0)
		for h in DO[k]:
			var r: Dictionary = {}
			if W != null:
				W.auto = false
				r = W.people.get(n.get_instance_id(), {})
				if h != "" and not r.is_empty():
					for j in 80:
						if W.can(r, pl.global_position): break
						await _secs(0.25)
					W.start(r, h); r.dur = 60.0
			await _secs(4.5 if h == "sit" else 2.4)
			if k == "sweep": _aim(g, k, n)
			cam.current = true
			RenderingServer.render_loop_enabled = true
			for j in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%02d_%s_%s.png" % [dir, i, k, h if h != "" else "plain"])
			RenderingServer.render_loop_enabled = false
			print("[w652-shots] %d %s %s" % [i, k, h])
			if not r.is_empty() and r.h != "":
				r.dur = 0.0
				await _secs(3.5)
	get_tree().quit()

var f := Vector3.BACK
var mid := Vector3.ZERO

func _aim(g: Dictionary, k: String, n: Node3D) -> void:
	var space := n.get_world_3d().direct_space_state
	f = (g.root as Node3D).global_basis.z.normalized() if k in ["chat"] else n.global_basis.z.normalized()
	mid = (g.root as Node3D).global_position + Vector3(0, 0.9, 0) if k == "chat" else n.global_position + Vector3(0, 0.9, 0)
	for ang in ([0.75, -0.75, 0.3, -0.3, 1.2, -1.2, 0.0] if k != "sweep" else [1.1, -1.1, 0.7, -0.7]):      # the first side with nothing in the way
		cam.global_position = mid + (f.rotated(Vector3.UP, ang) * (3.3 if k != "chat" else 3.8)) + Vector3(0, 0.5, 0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + f * 0.6, cam.global_position)).is_empty(): break
	cam.look_at(mid); cam.current = true
