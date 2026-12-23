extends Node
## f887 dev logger (`--f887-walk`, best with `--fixed-fps 15` against 60, --no-bots): from 20 s to 50 s of game time, how fast the
## townsfolk who are walking get along (metres a second, all of them), and how fast they are meant to.
var t := 0.0
var was := {}
var dist := 0.0; var meant := 0.0; var secs := 0.0
var crowds: Array = []

func _process(dt: float) -> void:
	t += dt
	if t < 20.0 or not is_instance_valid(Game.level): return
	if crowds.is_empty():
		for n in Game.level.find_children("*", "Node3D", true, false):
			if n.get_script() and String(n.get_script().resource_path).ends_with("panic/crowd.gd"): crowds.append(n)
	for c in crowds:
		for p in c.people:
			var k: int = p.get_instance_id() if p is Object else int(hash([p.phase, p.rate]))
			var at: Vector3 = p.pos
			if p.state == "walk" and was.has(k):
				var d: float = Vector2(at.x - was[k].x, at.z - was[k].z).length()
				if d < 1.0: dist += d; meant += float(p.speed) * dt; secs += dt
			if p.state == "walk": was[k] = at
			else: was.erase(k)
	if t > 50.0:
		print("[f887] walking %.0f person-seconds: %.2f m/s, meant %.2f m/s" % [secs, dist / maxf(secs, 0.01), meant / maxf(secs, 0.01)])
		get_tree().quit()
