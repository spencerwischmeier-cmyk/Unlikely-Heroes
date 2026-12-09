extends Node
## walk162 dev trail (`--walk162-trail`): remembers the player's last 3.5 s (position, velocity, grounded) and prints it when he falls out of the world,
## to see what he was doing before each monkey fall.
var buf: Array = []
var acc := 0.0
func _ready() -> void:
	Game.player_fell.connect(_fell)
func _physics_process(dt: float) -> void:
	var p = Game.player
	if p == null: return
	acc += dt
	buf.append([acc, p.global_position, p.velocity, p.is_on_floor(), p.get("dash_t"), p.get("slam"), p.get("jumps")])
	while buf.size() > 0 and acc - buf[0][0] > 3.5: buf.pop_front()
func _fell() -> void:
	print("[trail] ---- fall; last 3.5 s")
	var last := -1.0
	for e in buf:
		if e[0] - last < 0.12: continue
		last = e[0]
		print("[trail] t%+.1f pos %s vel %s floor %s dash %s slam %s jumps %s" % [e[0] - acc, (e[1] as Vector3).snapped(Vector3(.1,.1,.1)), (e[2] as Vector3).snapped(Vector3(.1,.1,.1)), e[3], e[4], e[5], e[6]])
