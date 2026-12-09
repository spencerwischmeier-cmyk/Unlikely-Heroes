extends RefCounted
## fix161: make look46's roof clutter (and all its other dressing) land in the same places every run.
## Root cause: look46 walks the scanned wall list in a random order, and it shuffled that list with Array.shuffle(),
## which uses Godot's GLOBAL random generator (seeded differently every launch) instead of look46's own seeded
## generator (_rng, seed 4646). Which walls won the capped roof / crate / pipe slots therefore changed every run.
## The shuffle now uses _rng (a Fisher-Yates), so the picks are identical on every run and machine.
##   --no-fix161       restore the old random shuffle
##   --look46-dump     print every placed look46 prop (kind, position) and collider, for diffing runs

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fix161")

static func shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]; a[i] = a[j]; a[j] = t

static func dump(root: Node3D, placed: Dictionary) -> void:
	var kinds: Array = placed.keys(); kinds.sort()
	for k in kinds:
		for p: Vector3 in placed[k]:
			print("[look46-dump] %s %.2f %.2f %.2f" % [k, p.x, p.y, p.z])
	for b: Node in root.get_children():
		if b is StaticBody3D:
			var p: Vector3 = (b as Node3D).position
			var cs: CollisionShape3D = b.get_child(0)
			print("[look46-dump] solid %.2f %.2f %.2f %s" % [p.x, p.y, p.z, str((cs.shape as BoxShape3D).size)])
	# a dump run only wants the numbers: quit once they are printed
	root.get_tree().quit()
