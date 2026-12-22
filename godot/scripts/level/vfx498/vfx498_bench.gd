extends "res://scripts/level/fx495/fx495_bench.gd"
## vfx498 bench (dev, `res://scripts/level/vfx498/vfx498_bench.tscn`): fx495's set, with the blast at a ledge, beside a
## raised slab, on a floor of uneven plates, and a hit on a wall. Same command and flags as fx495_bench.gd, with
## --fx495-kinds=ledge,slab,plates,wallhit,bomb,air.
func _ready() -> void:
	super()
	for c in get_children():      # the plain floor makes way: a deck that ends, with a lower one far below
		if c is StaticBody3D and absf(c.global_position.y + 0.5) < 0.01: c.free(); break
	_box(Vector3(-15, -0.5, 0), Vector3(31, 1, 60), Color(0.46, 0.41, 0.35))            # the deck ends at x = 0.5
	_box(Vector3(20, -4.5, 0), Vector3(40, 1, 60), Color(0.33, 0.35, 0.38))             # the ground 4 m below
	_box(Vector3(-6.0, 0.06, 1.0), Vector3(3, 0.12, 5), Color(0.5, 0.47, 0.42))         # a raised slab
	for i in 5:
		for j in 5:
			_box(Vector3(-13.0 + i * 0.9, 0.0 + 0.012 * ((i * 3 + j * 5) % 4), 1.5 - j * 0.9), Vector3(0.86, 0.04, 0.86), Color(0.4, 0.42, 0.44), 0.5, 0.5)

func _fire(kind: String) -> void:
	var at := Vector3(0, 0, 0)
	match kind:
		"ledge": at = Vector3(0.0, 0.3, 1.0)
		"slab": at = Vector3(-4.3, 0.3, 1.0)
		"plates": at = Vector3(-11.0, 0.3, 0.0)
		"wallhit": at = Vector3(-5.5, 1.5, -6.0)
		"air": at = Vector3(4.0, 3.2, 1.0)
		"bomb": at = Vector3(-2.5, 0.25, 1.0)
	cam.global_position = at + Vector3(0.6, 2.2, 4.2); cam.look_at(at)
	var X59 = load("res://scripts/systems/fx59.gd")
	match kind:
		"wallhit": X59.bot_hit(at, Vector3(0, 0, -1), true)
		"bomb":
			var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.16; s.height = 0.32; b.mesh = s
			add_child(b); b.global_position = at; X59.bomb_trail(b)
			get_tree().create_timer(1.0).timeout.connect(b.queue_free)
		_:
			for i in 40: X59.I._process(0.0)
			X59.I._boom(at, 1.6, false)
